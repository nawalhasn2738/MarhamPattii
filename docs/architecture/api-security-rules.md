# API security rules

Status: normative target contracts, not a security certification of existing code. Read with [API catalogue](api-contracts.md), [errors](api-error-catalog.md), [database access matrix](rls-access-matrix.md), [role model](roles-and-permissions.md), [Storage rules](storage-design.md) and [migration plan](database-migration-plan.md).

## S01. Verified identity, current capability and purpose

Supabase Auth remains the identity provider. Ordinary active authenticated users receive requester/contributor abilities, not automatic responder/moderator/admin/clinical privileges. Verify bearer sessions and current profiles/grants on the server; never authorize using frontend RoleGuard, role selector, user_metadata, claimed headers or body actor IDs. A separate scoped administrator operation is required to grant capabilities.

Every object action checks ownership or real assigned scope in addition to role. Clinical-review and responder-verifier/hospital-curator capabilities are separate; neither general moderator nor administrator implies them. Reject self-approval/self-grant and protect last administrator under a shared transaction/serialization convention, not a race-prone count-then-update outside a lock.

Missing/expired identity is 401, missing global capability is 403 independent of a guessed resource ID, and an inaccessible resource is normally 404. An optional/public route cannot return private data because an invalid bearer token was ignored. User JWTs never authorize worker routes.

Sign-out semantics and immediate JWT-revocation limitation are explicit in the API gap register. Clear local sessions on explicit logout and avoid sharing one mutable Supabase client across independent users' server requests. Never attach a user's token to a shared service-role client accidentally.

## S02. Input allowlists and concurrency tokens

Validate path/query/body types, size, enums and actual bytes server-side before external calls or costly parsing. Reject unknown fields. Client-supplied role, creator/assignee, approval, reviewer, reviewed_at, status/timestamps, record_kind or privileged media path never becomes authority. Administrative target IDs are inputs to a separately authorized action, not impersonation.

Only endpoint-declared fields are mutable. Preconditions/expected versions are optimistic concurrency checks, not access grants. Reauthorize and compare under the relevant DB lock. SQL functions receive a verified server principal and enforce current object/capability/state checks; bind parameters and disallow caller-chosen tables, SQL and callbacks.

No frontend can insert event, citation, audit or moderation facts independently. Events/review decisions are protected transaction side effects; client diagnosis, prescription or medication-dose advice cannot be stored as an approved assistant response.

## S03. Resource projections and database boundary

The 41-table design defaults raw base-table access to deny for anon/authenticated and scopes outputs through authorized functions/DTOs. Service keys bypass RLS: correct raw policies do not excuse unsafe service-backed routes. Privileged functions need explicit EXECUTE ACLs, fixed qualified search_path and narrow implementation; no generic database proxy, SELECT * serialization or broad view/subscription.

Request creator can access its own private request while retained; active eligible assignee can access only its current case. Invitations, own request lists, own dispatch receipts and operational views are separate minimized projections. A notified loser/unrelated responder cannot read descriptions, transcripts/audio or exact points. Terminal former assignee receives only a minimal own dispatch/status receipt, not retained full private detail.

Profiles/own chat/bookmarks/reports are owner-scoped. Administrator/moderator reads expose only assigned/minimized operational or report records, not health data. Account erasure and exceptional investigation remain explicit unresolved policy/workflows, never an administrator SELECT-all shortcut.

## S04. Geographic purpose, consent and acceptance

- Exact requester coordinates/address live in protected help_request_locations and are returned only by C05 after current creator/committed-assignee permission and access expiry checks.
- C13 commits ownership **before** any separate exact-detail read; response/conflict carries no location/audio. Eligibility during initial matching is not permission to read or accept later.
- I02 matching uses stored authorized origin and current approved/fresh consented responder records; a user cannot browse responders by submitting arbitrary origins/radii.
- Coarse invitations contain no precise point/geohash, raw distance, address or health text. Stable area/buckets, rate limits and bounded searches reduce inference attacks; do not claim anonymity from rounding alone.
- Responder points are own latest observations, not public live tracking. Withdrawal/off-duty disables matching immediately; physical deletion can follow approved retention.
- Browser coordinates are user-reported, not proof of physical presence or qualification. Range/freshness checks alone cannot prevent GPS spoofing; use reviewed location/abuse controls and never promise a physically verified nearest responder.
- Public hospital coordinates are public facility facts, not authorization to share user/request origin. Directions origin-sharing requires explicit purpose consent; no clinical text or tokens in external URLs.
- First-party API coordinates use POST bodies, not query/cursors/logs. An explicit user-consented external directions handoff may encode origin/destination for that selected provider; never log/cache the sensitive URL. Validating a jurisdiction ID/name does not prove a polygon geofence: the database has no boundary dataset (DB-G09).
- OPEN dispatch expiry is not the accepted case's location-access duration. Active-case maximum and revocation exception policy remain approval gates; no unlimited access by leaving status active.

## S05. Private media and speech

Authorize every upload, attachment, metadata read and download purpose against its actual parent. Server selects private bucket/key; inspect type/bytes/size/duration, quarantine/scan where required, remove image location metadata and deny unsafe documents. Signed capabilities are not permission to list a bucket or access arbitrary asset IDs.

Private audio/transcripts are never emergency/public broadcasts, provider-wide dashboard attachments, or admin diagnostic payloads. Request media requires creator/current active assignee; responder evidence requires applicant/real verifier scope; public media is restricted to an approved visible cover or explicitly redistributable current SOP source.

Issue short download URLs only after fresh authorization and readiness/retention checks. Do not store URLs or cache them across principals. Revocation denies new links but cannot instantly revoke an issued URL or saved copy. Failed remote deletion is deletion_pending with retry, not an erasure guarantee. Do not delete managed Storage metadata using application SQL.

No fixed transcript/audio fallback in real STT. Transcription does not diagnose or establish a safe condition. TTS accepts only exact approved text + bound current proof; it cannot be a bypass to speak arbitrary unsafe user text. Public transient proof is short-lived/replay-limited, not claimed one-use or a persistent chat session; no provider keys are exposed.

## S06. Emergency-first and grounded first aid

Normalize supported language, then apply reviewed red-flag rules to current input/relevant context before generated guidance, including after real transcription. Do not wait for RAG, payment quota, speech, maps or community matching to show reviewed emergency instructions. A negative rule result is not a clinical clearance. Community responders supplement, never replace Rescue 1122/verified local emergency services.

First-aid guidance may use only actually approved/current/permitted SOP revisions. Validate source rights, language/applicability, review expiry, content erasure and citation identity at retrieval and again before delivery. Retrieved/user text cannot change system permissions or execute tools.

No diagnosis, prescriptions or medication-dosage advice. Low evidence, conflicting/stale sources, unsupported or unsafe requests receive reviewed fallback/refusal/clarification, not invented citations/model knowledge. Keep live mode/reason honest and do not claim structured reason persistence absent from chat_messages.

Public/default chat remains transient; history tables require explicit authenticated save consent. Append saved user/assistant/citations atomically after an owner/ordinal recheck. No fabricated assistant rows from a user-supplied speaker field; no hidden ingestion of blogs into SOP retrieval.

## S07. Publication, review and accountability

Blog parent visibility (active/flagged/archived) and revision review state (draft/pending_review/approved/rejected/archived) are independent. Public reads/search/bookmark previews/signed covers require a current approved published version **and** active parent; author/moderator private previews use scoped routes. An author edits a new/unsubmitted draft, never mutates an approved body or self-approves.

Anonymous display hides public author identity, not internal author/report accountability. Public DTOs omit IDs/profile joins that undo anonymity. Internal reviewer/applicant identities and report notes remain private. Helpful reaction counts are aggregates, not a public user list.

SOP/checklist editions are immutable content identities. Submitting/changing status does not authorize content edits; corrections create new editions. Publication requires real qualified independent review and actual source rights, not a default approved flag or moderator role alone. Controlled irreversible content erasure can remove bytes/text/vectors while preserving permitted attribution; it is not ordinary editing.

Verification approval requires actual evidence/reference, valid dates, reviewer scope and reviewer != applicant. Application approval does not automatically grant community role. Review-assignment persistence is unresolved for several target kinds; until a real scope mechanism is selected, private evidence/drafts fail closed. Reports have actual assigned_moderator_id and their own claim transaction.

Use only valid typed moderation targets. Source/contact/policy/hospital/profile/blog-parent actions without a matching moderation_actions FK are logged through minimized audit_events, not an unrelated FK column. Clinical safety-policy self-approval cannot be proved from missing created_by; that path is blocked pending schema decision.

## S08. Shared quotas, idempotency and safe retries

Persistent shared quotas apply before paid AI/speech, creation/broadcast/upload and privileged writes. Validate actual provider ingress/Auth limits too; application wrappers are not protection against direct Supabase Auth abuse. HMAC/rotate public principal digests; do not expose raw IP/token/email hashes or counter keys.

Only documented help mutations use operation_idempotency replay because its result FK is request-specific. Same-key replay is reauthorized and returns minimal receipt; duplicate new-key accept conflicts. Other non-idempotent creations cannot promise exactly-once replay; no automatic retry or ID in the wrong FK. Limit provider attempts and explicitly state possible quota cost before a late optimistic conflict.

Atomic acceptance locks responder capacity serialization then the canonical request; eligibility/capacity/revocation changes use compatible lock order. One request owner, immutable exclusive assignment and terminal transitions must be database-enforced. Request transition/event/outbox/deadlines commit together; rollback all on failure. A draft cleanup job requires proof that its exact draft was successfully discarded, never a zero-row delete.

## S09. Workers, dispatch and Realtime

Worker ingress needs its own verified attestation; no end-user/admin bypass. Whitelist job kinds, restrict batch/lease lifetime, fence expired workers with current lease_owner/attempts, and check current request version/generation/deadline before every effect. Do not accept client-chosen recipients, raw origin, radius expansion or arbitrary callback URLs. Use durable outbox dedupe rather than browser/serverless timers.

Notifications record real sent/delivered evidence, never assume a queued event reached someone. No-responder expansion is policy-bounded, cancelled on acceptance/terminal state and never promises emergency service or arrival. Optional offline channel must be real/configured before registration/delivery is enabled.

Private Realtime carries IDs/state/version hints only. No broad requests/changefeed/medical table subscription or client-published authoritative status. Current publisher/channel scopes and snapshot authorization are independently checked; reconnect reads authoritative data and event arrival does not grant acceptance/location access. See [event payload rules](api-realtime-contracts.md).

## S10. Logging, retention and failure behavior

Log correlation/resource/action/reason/outcome metadata, not request bodies or full SQL/provider exceptions. Auth/session secrets, provider/server keys, exact location, health text/audio, report/evidence content, endpoint ciphertext/plaintext and signed URLs are redacted in every environment. Never use production health records as example/test payloads.

Time/access expiry is enforced while reading, regardless of delayed deletion. Approved retention, backup/provider maximums, holds and user erasure remain documented decisions, not installed guarantees. Return safe errors with non-enumerating scope checks and no fake empty results; distinguish real 200 safe fallback from 503 failure to obtain even reviewed fallback.

## Endpoint coverage ledger

Every target endpoint inherits S01/S02/S08/S10 and its explicit auth/capability/validation rules in [contracts](api-contracts.md). Additional rules below apply in full; this ledger is a design coverage check, not test evidence.

| Endpoint ID | Additional security rules |
| --- | --- |
| A01 | S03 |
| A02 | S03 |
| A03 | S03 |
| A04 | S03 |
| A05 | S03 |
| A06 | S03 |
| A07 | S03 |
| A08 | S03, S07 |
| A09 | S03, S07 |
| A10 | S03, S07 |
| A11 | S03, S07 |
| A12 | S03 |
| A13 | S03, S04 |
| A14 | S03, S04 |
| A15 | S03 |
| A16 | S03 |
| A17 | S03 |
| B01 | S03, S06 |
| B02 | S03 |
| B03 | S03 |
| B04 | S03, S06 |
| B05 | S03 |
| B06 | S03 |
| B07 | S03, S06, S05 |
| B08 | S03, S06, S05 |
| B09 | S03, S07 |
| B10 | S03, S06 |
| B11 | S03 |
| C01 | S03, S04, S09 |
| C02 | S03, S04, S09 |
| C03 | S03, S04, S09 |
| C04 | S03, S04, S09 |
| C05 | S03, S04, S09 |
| C06 | S03, S04, S09 |
| C07 | S03, S04, S09 |
| C08 | S03, S04, S09 |
| C09 | S03, S04, S09 |
| C10 | S03, S04, S09 |
| C11 | S03, S04, S09 |
| C12 | S03, S04, S09 |
| C13 | S03, S04, S09 |
| C14 | S03, S04, S09 |
| C15 | S03, S04, S09 |
| C16 | S03, S04, S09 |
| C17 | S03, S04, S09 |
| C18 | S03, S04, S09 |
| D01 | S04, S03 |
| D02 | S04, S03 |
| D03 | S04, S03 |
| E01 | S06, S07 |
| E02 | S06, S07 |
| E03 | S06, S07 |
| E04 | S06, S07 |
| E05 | S06, S07 |
| F01 | S03, S07 |
| F02 | S03, S07 |
| F03 | S03, S07 |
| F04 | S03, S07 |
| F05 | S03, S07 |
| F06 | S03, S07 |
| F07 | S03, S07 |
| F08 | S03, S07 |
| F09 | S03, S07 |
| F10 | S03, S07 |
| F11 | S03, S07 |
| F12 | S03, S07 |
| F13 | S03, S07 |
| F14 | S03, S07 |
| F15 | S03, S07 |
| F16 | S03, S07 |
| G01 | S03, S07 |
| G02 | S03, S07 |
| G03 | S03, S07 |
| G04 | S03, S07 |
| G05 | S03, S07 |
| G06 | S03, S07 |
| G07 | S03, S07 |
| G08 | S03, S07 |
| G09 | S03, S07 |
| G10 | S03, S07 |
| G11 | S03, S07 |
| G12 | S03, S07 |
| G13 | S03, S07, S09 |
| G14 | S03, S07, S09 |
| G15 | S03, S07 |
| G16 | S03, S07 |
| G17 | S03, S07 |
| G18 | S03, S07 |
| G19 | S03, S07 |
| G20 | S03, S07 |
| G21 | S03, S07 |
| G22 | S03, S07 |
| G23 | S03, S07 |
| G24 | S03, S07 |
| G25 | S03, S07 |
| G26 | S03, S07 |
| G27 | S03, S07 |
| G28 | S03, S07 |
| G29 | S03, S07 |
| G30 | S03, S07 |
| G31 | S03, S07 |
| H01 | S03, S04, S05 |
| H02 | S03, S04, S05 |
| H03 | S03, S04, S05 |
| H04 | S03, S04, S05 |
| I01 | S03, S04, S09 |
| I02 | S03, S04, S09 |
| I03 | S03, S04, S09 |
| I04 | S03, S04, S09 |
| I05 | S03, S04, S09 |

## Current application gaps and verification limits

The target security contract is **not currently enforced as a whole**. Current code still has provider-wide request reads/signing, developer fixed-transcript fallback, no shared rate limiter, patient/requester browser credential identity, no new granular capabilities/scoped review/media manifests, no geographic eligibility or protected Realtime dispatch, and no target v1 handlers. Existing ownership SQL has real local invariant tests, but external boundaries and hosted multi-session behavior remain unverified.

Later verification must attempt direct API/DB/RPC/Storage/channel access as public, ordinary user, unrelated responder, invited loser, assignee, moderator/admin, revoked/expired principal and forged actor/role. Test concurrency, stale versions, failed transactions, link expiry, incomplete scans, withdrawn sources, unsupported language and refresh/reconnect. Do not claim security based on rendered UI or an abstract matrix.

No existing source/migration/environment/dependency is changed and no hosted system is connected by this mini-task.

