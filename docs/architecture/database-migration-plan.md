# Database migration plan

Status: design-only staged plan. **Do not execute these steps as part of this mini-task.** No SQL migration file is created or overwritten. A later authorized implementation must inspect the actual target schema, produce reviewed versioned migrations and validate them in an explicitly separate test project. No production experimentation or project-data reset is permitted.

Use the [dictionary](database-design.md), [FK ERD](database-erd.md), [access matrix](rls-access-matrix.md) and [Storage plan](storage-design.md) together. The seven prior architecture documents and all pre-existing local changes remain untouched.

## 1. Preconditions and read-only discovery

1. Confirm the intended project/environment and explicit test-project reference; never infer test safety from a URL or use production keys by default. Do not print credentials or patient data.
2. Obtain read-only catalog metadata: all application/managed table references, column types/defaults/nullability, PK/UQ/FK/CHECK definitions and validation status, indexes/validity, sequences, triggers/functions/owners/search_path/EXECUTE ACLs, table/column grants, RLS policies and exposed API schemas.
3. Verify PostgreSQL, PostGIS and pgvector versions/install schemas/privileges. Their presence is unknown. Do not assume UUID generation proves any particular extension. Do not drop/relocate an installed extension to fit a naming preference.
4. Inspect actual private bucket settings, named and unexpected object policies, stored object-path versus historic public-URL formats, Realtime publication/private-channel configuration and provider data-cache restrictions.
5. Inspect aggregate request state, legacy missing owners/creators, invalid hashes, orphaned FKs, null timestamps, duplicate candidate keys and storage-manifest coverage. Do not export raw health text/audio/location in an audit report. Repository preflight is a starting point, not a complete catalog or data-loss proof.
6. Compare catalog with README/test fixture and local ownership SQL. Determine which script versions have actually been applied. No current migration ledger or generated DB types can be assumed.
7. Define backup/recovery procedure and test isolated restore with anonymized/synthetic fixtures. Confirm source rights, actor mapping, retention decisions and migration approvals. Stop if actual schema differs materially from this design.

## 2. Expansion order

Keep new tables private/default-deny in the same transaction that creates their grants/policies. An empty table is not justification to leave permissive default Supabase grants in place until a later release.

| Stage | Planned structures | Dependency handling |
| --- | --- | --- |
| A. Prerequisites | Record verified extension/version/schema decisions; enable only necessary supported extensions in test first | No extension is enabled now; choose model dimensions/index strategy after evaluation |
| B. Identity/reference roots | profiles, user_role_grants, incident_categories, jurisdictions, embedding_models, safety_checklists | profiles.id references managed auth.users; create profiles.avatar_asset_id without its FK until media_assets exists; no responder/clinical grants from generic registration |
| C. Operational/source roots | policy_versions, data_sources, media_assets, responder_profiles | FK reviewers/grantors reference profiles; media owner references profiles; add deferred avatar link afterward |
| D. Responder state | responder_verifications, responder_availability, responder_locations | Evidence links require media_assets; no approved verification data is synthesized |
| E. Knowledge/contacts/facilities | sop_documents, sop_chunks, sop_chunk_embeddings, safety_checklist_versions, safety_checklist_items, emergency_contacts, hospitals | SOP self-links added safely after entity creation; registry model dimensions verified before embedding enforcement/indexing |
| F. Existing request expansion | Add nullable identity/category/jurisdiction/timestamps and explicit record_kind/version/generation fields to requests; retain all original columns/PK/FK/function signature | Default old writers to legacy_voice. Use conservative defaults; do not mark existing data complete/verified. Batch backfills only after evidence and lock/runtime assessment |
| G. Request children | request_private_details, help_request_locations, help_request_events, request_dispatch_waves, responder_dispatches | References point to canonical requests; cross-wave/request/generation guards and exclusive accepted-dispatch uniqueness reviewed before activation |
| H. Chat/content | chat_sessions, chat_messages, chat_message_citations; blog_posts, blog_post_versions, blog_reports, blog_bookmarks, optional blog_reactions | Create blog_posts pointer nullable, then versions, then same-post approved-pointer FK/constraint trigger; no default saved public-chat rows |
| I. Operational/reporting | rate_limit_buckets, operation_idempotency, outbox_jobs, abuse_reports, audit_events, moderation_actions; optional notification_subscriptions | Moderation typed FKs added after target tables exist. Retention/outbox dependencies tested; optional transport table stays unused until provider choice |
| J. Functions/types/indexes | Scoped reads, versioned transitions/dispatch, publication/moderation/verification, quotas, Storage manifest lifecycle and worker claims; generated DB types | Grant EXECUTE explicitly, revoke PUBLIC/anon/authenticated by default; test no arbitrary actor/role/state spoofing. Build measured indexes and verify index validity |

The dictionary contains all 41 application tables, including existing requests and optional features. Do not create managed Auth/Storage/Realtime tables. Add circular/self-reference constraints after both sides exist; do not resolve cycles by dropping data or weakening ownership rules.

## 3. Existing request/data preservation

- Keep every existing request UUID, status, private audio path, transcript and assigned responder. Do not rename the table to help_requests or insert copies into a competing canonical table.
- Preserve existing nullable legacy fields, including unknown accepted/resolved times. Missing requester identity is not resolved by choosing a provider, guessing an email or reading a browser ID. Identity association requires explicit validated ownership proof.
- Existing legacy creator hashes and signed draft-token semantics remain on the legacy compatibility path. Legacy provider app_metadata stays valid for existing authorized lifecycle behavior; new community responder eligibility requires a controlled review/mapping, not an automatic grant.
- A new community function explicitly writes record_kind=community_help, identity, supported locale and private details/location. Legacy endpoints must not accept community rows through their looser authorization path.
- Old-writer compatibility is a staging mechanism, not a permanent anonymous-write loophole. Before public community launch, route the recording UI through authenticated creation and require identity or disable new anonymous legacy creation under an explicitly approved compatibility cutover. Existing legacy records retain their scoped read/transition behavior; an attacker cannot opt into a weaker path by submitting record_kind=legacy_voice.
- Keep the old RPC signature available for legacy callers, while adding a versioned stricter community API/function. Before any community row is published, scope old provider dashboard/detail queries or isolate them to legacy projections. An old SELECT * must never expose a newly added sensitive field.
- Existing broad healthcare read access is a documented privacy defect and may be tightened as required by the approved architecture. That does not justify dropping existing ownership or terminal-state protections.
- If copying legacy transcript/path references into new protected structures, use an idempotent per-row mapping, compare checksums/counts and preserve the original until read compatibility is proven. Choose one authoritative writer per record_kind; no unsynchronized dual-write period.
- Inventory/register actual existing media keys without moving bytes, resetting buckets, making files public or inventing ownership/metadata. Missing objects become explicit unavailable cases, not fabricated recordings.
- Historical events may be represented by a legacy_import observation with honest unknowns. Do not invent acceptance, clinical approval, dispatch success, hospital verification or timestamps from a current status alone.

## 4. Constraints, indexes and access rollout

1. Add fields compatibly; review the lock/rewrite effect of defaults and NOT NULL changes for the actual PostgreSQL version/table size. Do not issue long blocking changes blindly.
2. For existing data, add eligible FK/CHECK constraints as NOT VALID where appropriate, inventory violations and validate later in bounded maintenance steps. NOT VALID still protects new/updated rows; it does not repair old rows or prove the constraint has been validated.
3. Unique constraints cannot simply be marked NOT VALID. Identify duplicates first; if building a unique index concurrently, run it outside a wrapping migration transaction, check for invalid remnants and attach/use it only after successful verification. Never deduplicate by deleting an existing request.
4. PK/UQ indexes already exist where declared; compare actual catalog before adding ownership/time, reverse-FK, worker, GIN or GiST indexes. No partial index predicate depending on current time. Query plans must be measured with representative test data.
5. Fix the embedding model/dimension before ANN indexing; prove dimension guards, model filtering and approved-source recall. Do not index a mixed-dimension vector column without a supported fixed-model partition/expression design. Exact search is acceptable until scale justifies ANN.
6. Activate RLS and restrictive grants with each new base table. Install narrowly owned fixed-search_path functions and explicit ACLs. Inspect managed storage.objects policies through supported configuration; do not rewrite managed schemas or assume named policy drops remove all unexpected policies.
7. Database function scope and actual service-backed routes must both pass authorization tests. The service key bypasses RLS; raw policy tests alone cannot certify API privacy.
8. Generate database types only from the verified test schema in a later implementation. Introduce scoped DTOs rather than exposing a whole database row or treating handwritten ProviderRequest as a generated contract.

## 5. Verification gates before switching writers

This task performs documentation/link consistency checks only. The following are future required evidence, not results:

| Gate | Required verification |
| --- | --- |
| Schema equivalence | Confirm expected columns/types/defaults/PK/UQ/FK/CHECK, validation flags, function ACLs and index validity against the reviewed design |
| Legacy regression | Existing draft/confirm/discard, provider accept/clarify/complete/cancel, requester credential reads, private audio and terminal protection still behave correctly |
| Real concurrency | Independent Supabase connections: two responders/one request; one responder/two requests at capacity; duplicate accept; cancel/complete/expiry; eligibility revocation. Exactly one valid owner/terminal outcome with matching events/outbox |
| Authorization | All seven role cases plus extra capabilities, direct table/RPC/Storage attempts, unrelated requester, invited loser, forged role/actor and expired/suspended grants |
| Privacy | No exact points, raw transcripts, requester hashes, signed private media URLs or evidence in coarse invitations/list/search/Realtime/logs. Admin/moderator do not gain routine private access |
| Content | Actual qualified approvals and rights; current approved blog revision only; flagged/archived hidden; multilingual retrieval/citations; withdrawn source excluded even with cached vectors |
| Persistence/failure | Fresh client reads/reload, disconnected Realtime reconciliation, database failures rollback state/event/outbox, lost delivery and job leases retry idempotently |
| Retention/media | Access expiry independent of cleanup; zero-row draft-delete cannot remove confirmed audio; Storage/API partial failures reconcile; account erasure respects FKs and pending obligations |
| Performance | Bounded query plans, keyset pagination, quota contention, job batch size and index overhead under agreed capacity/latency budget |
| Operational readiness | Explicit test/production project designation, approved retention/backup/provider policy, metrics, recovery/runbook and signed owner release decision |

Do not run the live fixture-creating harness as a read-only inspection. Later authorized live tests must use the separate designated test project and clean only their own fixtures; no project reset or existing-data deletion.

## 6. Cutover and rollback

Use an expand -> verify -> switch -> observe -> explicitly approved contract sequence. Feature flags and versioned endpoints are future planned controls, not already installed infrastructure.

Before new writers: deploy compatible readers and scoped authorization, create/test required supporting objects, then enable small test/cohort traffic. Ensure publication/dispatch/retention workers use version/generation and idempotent dedupe rules. Compare aggregate counts/keys and authorized reads; never use production private payloads as test logs.

**Rollback before new writes:** disable new feature/writer, retain additive schema and old signature; revert only the newly deployed app/functions as safe. Do not restore broad provider read grants as a convenience rollback.

**Rollback after new writes:** stop new community writes and affected jobs, retain readable access to existing new states/rows and reconcile leases/outbox. Old code cannot safely interpret on_the_way/expired or new privacy rules. Keep a compatible reader/versioned function or roll forward a fix; do not force states back to pending, remove assignees, drop new columns/tables or restore a pre-cutover backup over live user data.

If index construction fails, inspect validity and recover only the new failed index under an approved maintenance plan. Do not drop constraints/data to make a migration appear successful. Recover object/database divergence through manifest reconciliation, not blanket bucket deletion.

A snapshot restore is destructive to writes since the snapshot; use isolated restoration for verification. Any production recovery requires a separate incident decision and explicit data-loss assessment/approval. Destructive schema contraction is a later owner-approved task after all consumers, old credentials/versions, audit/retention obligations and backup windows are reconciled.

## 7. Potentially destructive changes requiring separate approval

- Renaming/dropping requests, old columns, existing signatures, buckets, objects or unvalidated legacy rows.
- Replacing legacy status/language with restrictive enums or forcing guessed owner/locale/clinical status onto old records.
- Making sensitive tables/buckets public or reinstating broad provider permissions.
- Deleting request history to satisfy a unique/check constraint, moving object keys without mapping, extension DROP CASCADE/relocation or broad rollback restore.
- Expiring legacy creator credentials, automatic provider-role conversion, account erasure or final history/media purge before policy approval.

None is authorized or performed by this design-only task.

## 8. Decision status and Mini-task 1 consistency

**Confirmed from repository:** existing requests contract/ownership SQL and private audio declaration, legacy token/provider code and local test boundaries. **Proposed:** additive 41-table design, function/projection access, typed revisions/private locations, staged versioned compatibility and explicit erasure workflow. **Unresolved:** hosted catalog/version/grants/extensions/data, selected embedding dimension, actual provider cache/transport limits and migration maintenance windows. **Owner approval:** source/proposal reconciliation, legacy ownership/role mapping, privacy/retention/backup/holds, optional media/reactions and launch release.

The design refines rather than silently rewrites Mini-task 1: help_requests is a logical name mapped to requests; SOP editions live in sop_documents; blog flagged visibility is separate from approved revision state; public chat remains transient; new states and account-linked ownership are staged additions. Existing provider-wide reads/sample fallback/missing quotas remain release blockers, not features certified by this plan. No previous architecture document, SQL, code, package or environment file is modified.

Immutability also has a narrowly controlled content-erasure exception when approved privacy/licence obligations require it: withdraw access first, remove text/embeddings while retaining only permitted citation metadata, and never edit instructions in place. Before nulling historical reviewer identity, archive/restrict or genuinely re-review active approvals so identity erasure cannot invalidate publication constraints silently.
