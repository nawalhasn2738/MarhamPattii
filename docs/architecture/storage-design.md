# Storage design

Status: design only. Existing repository SQL declares one private bucket, `audio-recordings`; no hosted bucket/policy has been inspected or changed. All other buckets below are proposed. Read with [schema](database-design.md), [permissions](rls-access-matrix.md) and [migration plan](database-migration-plan.md).

## 1. Bucket catalogue

Limits are proposed validation ceilings, not provider/account guarantees or deployed settings. The request-audio ceiling preserves the existing application limit. Other ceilings require product-owner approval and runtime testing. Validate both declared MIME and actual decodable content, with streaming limits before buffering.

| Bucket | Public/private | Permitted content and ceiling | Upload authorization | Download authorization | Retention |
| --- | --- | --- | --- | --- | --- |
| `audio-recordings` | Private; preserve name and existing root/demo paths | WAV, WebM, Ogg, MP3, MP4/M4A audio; canonicalized audio MIME allowlist; maximum 4 MiB and 60 seconds for new request recordings | Creator/valid legacy draft operation through bounded server upload; existing real recording flow preserved until staged cutover | Creator while retained; assigned eligible responder only during active assistance. No invitation-wide/provider-wide/moderator/admin entitlement | Mini-task 1 proposed draft expiry two hours, then cleanup; help audio deleted within 24 hours after terminal state |
| `user-media` | Private, optional feature | JPEG, PNG, WebP images only; proposed 5 MiB; reject SVG/HTML/executables and active document content; normalize/strip metadata | Authenticated owner with authorized profile/blog-draft purpose and quota; quarantine first | Owner; assigned moderator for submitted blog media; public only approved sanitized cover derivative linked to current visible blog revision and with consent. No public bucket listing | Replacement/unlink/account erasure schedules cleanup; maximum draft/published/user-media retention unresolved and must be approved |
| `sop-sources` | Private | PDF or UTF-8 plain text; proposed 20 MiB; validate/scan documents, no arbitrary web URL fetching | Authorized knowledge editor with recorded source rights; never general contributor/public upload | Authorized editors/qualified reviewers; public source-file download only if current approved source explicitly permits redistribution. Citation metadata can be public without disclosing source file | Source licence/withdrawal and citation/audit needs govern retention; source-file maximum and permitted archival unresolved. Withdrawal denies new links immediately |
| `responder-evidence` | Private, separate from public-eligible blog images | PDF, JPEG or PNG; proposed 10 MiB; no active content; malware/privacy validation | Responder submitting its own verification evidence via scoped upload purpose | Applicant and assigned authorized verifier; administrator only with verification capability. Never public or available just because someone is a responder | Delete on approved verification-evidence schedule after expiry/revocation/replacement; exact period and appeal window unresolved |
| `speech-temporary` | Private, optional when streaming is insufficient | Validated input audio or generated audio; proposed 4 MiB per object, bounded duration/text input; supported codecs selected with actual provider | Server speech job only; authenticated save is a separate consented operation. Public speech preferably streams without persistent files | Short-lived job/owner-bound response only; no shared/public speech directory | Delete after processing, maximum one hour including failures, as proposed in Mini-task 1 |

Canonical `media_assets.kind` values are `request_audio`, `user_media`, `sop_source`, `verification_evidence`, `chat_audio` and `tts_audio`. The only allowed kind/bucket pairs are respectively audio-recordings, user-media, sop-sources, responder-evidence and speech-temporary for the final two. Kind cannot be changed to gain a less restrictive download path.

Real speech/provider evaluation is separate from these storage choices. No generated sample audio or fixed transcript may be substituted for a failed real upload. Emergency audio is never public, including during a red-flag case.

## 2. Object identity and manifest

Preserve current legacy object paths and existing request IDs. For new objects, the server allocates an opaque asset UUID and a fixed purpose prefix, for example `requests/{request_id}/{asset_id}.webm`. Never place names, phone numbers, incident descriptions, addresses, coordinates or credentials in an object key. Path guessing is not authorization; owner/request identifiers in a path do not grant access.

`media_assets` stores bucket/path, purpose, byte size, MIME, owner when known, scan/upload state and deletion/access deadlines. It contains no permanent public URL or cached signed URL. Incoming typed links from request details, SOP editions, responder evidence, blog revisions and profile avatar establish the resource relationship. Attachment functions validate purpose, actual ownership, size/type and same-resource constraints; user-supplied asset IDs cannot attach another person's object.

Do not fabricate upload times/ownership for old files. Build a verified manifest inventory later using the existing object path and available metadata, labeling unknown owners as legacy. New assets do not make old private objects public. Demo objects remain explicitly labeled and separate from real request evidence.

## 3. Upload lifecycle

1. Verify actor/purpose/parent access, current quota and consent before allocating an object or expensive provider call. Public transient speech has a bounded request/job context, not a persistent anonymous account or reusable upload credential.
2. Create a pending-upload manifest and immutable opaque key with maximum byte/type/duration constraints. Use the bounded server upload path first; object replacement/upsert is denied by default.
3. If a signed-upload flow is later needed, first verify the actual provider API token lifetime, restrictions and overwrite behavior. An application upload-intent deadline does **not** guarantee an issued Storage token can be revoked. Keep that path disabled until validated; do not invent a configurable short Storage upload TTL.
4. Enforce streaming/application limits and bucket MIME/size restrictions together. Inspect bytes, parse audio/image/document safely and reject unsupported content. Scan/normalize user documents/images and strip image location metadata before publishing a derivative. Record quarantined until validation passes.
5. Finalize only after checking actual object metadata, ownership/purpose and deadline. Change state to ready, attach to the resource transactionally and record minimal audit metadata. A late/quarantined object cannot be signed or attached.
6. On a partial database/upload failure, persist a cleanup/reconciliation job. Storage and Postgres are separate operations: neither rollback nor a successful HTTP response proves both committed. Repeated upload/finalize calls are idempotent and cannot overwrite another asset.

No scan/provider service is assumed configured. Selecting and validating the media inspection/scan implementation is a release prerequisite for user images/PDFs; disabling optional uploads is safer than presenting unscanned files as approved.

## 4. Download and signed URL strategy

All raw Storage listing/CRUD is denied to browser `anon`/`authenticated` identities. Server upload/download functions recheck parent permission and manifest state; service keys bypass Storage RLS and must remain isolated. Do not authorize from `storage.objects.owner_id` or object path alone. [Supabase Storage access control](https://supabase.com/docs/guides/storage/security/access-control).

Target download policy: issue a short URL on demand, proposed 60 seconds, only after a fresh access decision. Keep current five-minute legacy URLs until an explicit compatible change is implemented; no URL is stored as database truth. Verify provider signing behavior and browser playback/range requests before choosing the final TTL. Refresh through the authorized endpoint rather than exposing a long-lived URL when playback expires.

The creator/active-assignee audio check also verifies request state, current account/capability, media readiness and retention deadline. Exact location and raw transcript are returned by their own authorized API, not bundled into a notification or media object metadata.

For public blog covers or licensed SOP files, the route authorizes the **published resource and allowed source use**, not a bare asset ID. An unreviewed draft image, anonymous author's internal profile, responder document or source with no redistribution right never inherits public access. Do not cache private signed responses in shared application/CDN caches; use private/no-store behavior and ensure source/download headers do not leak tokens through logs/referrers.

Terminal request, role revocation, source withdrawal, flagged blog or media expiry denies new links immediately. Already issued URLs and user-downloaded copies have an unavoidable residual lifetime; do not claim instant revocation. A deleted object stops future retrieval but cannot revoke a user's saved copy.

## 5. Retention, deletion and audit

Use the approved policy version to set `access_expires_at` and `delete_after`. A delayed worker never extends read permission. Revoking location consent disables matching immediately independently of object cleanup.

Deletion procedure:

1. Mark access revoked/deletion_pending and enqueue a deduplicated deletion job in the resource transaction.
2. Worker checks current manifest/version and removes the object through the supported Storage API. Do not issue SQL DELETE against managed storage.objects/buckets.
3. Treat already absent objects as successful idempotent removal; record normalized failure/retry state for real failures.
4. Unlink optional resource references or purge dependent content in the required FK order. Keep only permitted minimized tombstone/audit metadata; later remove manifest rows when references and approved deadlines allow.
5. Reconcile orphan pending/quarantined objects and manifests missing bytes in bounded batches. A draft delete that affected zero rows must never remove audio still used by a confirmed request.

Required approval remains outstanding for optional user media, responder evidence, source files, appeals/holds, completed job tombstones and provider/backup retention. Mini-task 1's one-hour/two-hour/24-hour values are proposals, not laws or actual installed lifecycle rules. Source rights withdrawal may require erasing bytes/chunk content while retaining permitted citation metadata; historical attribution does not itself grant perpetual retention of source content.

Audit records include actor/action/resource ID, outcome code and correlation ID only. Never include audio, health transcript, exact coordinates, signed URL, credentials, evidence documents or full object-path payloads. Backups/provider-held copies require a separately documented erasure/expiry procedure; no backup configuration has been verified.

Access to an accepted case is not automatically cut off at its former OPEN matching deadline: use the independent approved active-assistance access bound and terminal-state check. Conversely, keeping a case in an active state cannot bypass the approved maximum media/location access period. That maximum is unresolved rather than an invented unlimited retention grant.

## 6. Required later verification and decisions

- Inspect actual bucket privacy, size/MIME settings, object policy grants and old public URLs before migration.
- Test creator/assignee, notified loser, unrelated user, moderator/admin and expired/revoked grants against both API and direct Storage access.
- Test forged MIME, oversize/streamed upload, unsafe image metadata, invalid audio, late upload/finalize, scan failure, duplicate uploads, interrupted object/database writes and cleanup failure.
- Test status/role change during signing/playback, public-resource withdrawal, signed URL expiry and range behavior without logging the URL.
- Confirm legacy paths still play through scoped authorization; no audio is made public or moved merely to match a new naming convention.

**Confirmed:** private audio bucket declaration and existing five-minute signing in repository code. **Proposed:** manifest, additional private purpose buckets, bounded uploads, scanning and shorter target download URLs. **Unresolved:** actual bucket state, scan/provider capability, upload-token/TTL semantics and optional-media/source retention. **Owner approval:** optional media publication, evidence handling, limits, retention/holds, backup/provider deletion and any budgeted storage/scan service. No bucket or external integration is created by this design.
