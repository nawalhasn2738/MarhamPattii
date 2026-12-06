# Complete database design

Status: design only, prepared 2 December 2026. No DDL, migration, seed, database query or application feature is executed by this task. The canonical dictionary below is a proposed design, not a dump of a hosted Supabase project.

Read with [ERD](database-erd.md), [access matrix](rls-access-matrix.md), [Storage design](storage-design.md) and [migration plan](database-migration-plan.md). All seven Mini-task 1 documents were reviewed: [requirements](product-requirements.md), [system](system-architecture.md), [modules](module-responsibilities.md), [workflows](user-workflows.md), [roles](roles-and-permissions.md), [choices](technical-decisions.md), [dependencies](implementation-dependencies.md).

## 1. Existing database inventory and evidence

Hosted database access is unavailable. **All application tables represented in repository SQL, source and database tests were inspected; hosted tables, policies, data, indexes, extensions and versions remain unknown.** Supabase-managed schema internals are not duplicated or changed.

| Structure | Repository evidence | Disposition |
| --- | --- | --- |
| `public.requests` | Base CREATE TABLE is in README, not a tracked base migration; actual API writes and local test fixture use it | Reuse as canonical request master; extend additively |
| `requests.id` | UUID PK, default `gen_random_uuid()` in documented/test schema | Preserve identity and existing references |
| Base columns | `language, audio_url, transcript, intent, urgency, status`: nullable text; `created_at`: nullable timestamptz default now; status default pending | Preserve existing values; legacy language is not an en/ur locale enum |
| Ownership columns | Local uncommitted `database/request_ownership.sql` adds `assigned_responder_id uuid NULL REFERENCES auth.users(id)`, `requester_token_hash text NULL`, `updated_at timestamptz NOT NULL DEFAULT now()` | Preserve ownership and hash semantics; verify application in test project before expansion |
| Existing constraints | `requests_requester_hash_valid`: NULL or 64 lowercase hex; `requests_ownership_valid`: accepted/clarification/completed need owner; pending/draft cannot have owner; latter NOT VALID | Reuse; inspect violations before validating or extending |
| Existing unique/index evidence | PK supplies unique ID/index; no additional application uniqueness/spatial/vector indexes declared in supplied SQL | Actual catalog unknown; inventory before adding nonredundant indexes |
| Existing enums | None declared. Status/urgency/language are text; API narrows some values | Use additive text CHECK constraints and functions, not an unreviewed enum conversion |
| Existing functions | `transition_request(uuid,text,uuid,text)`, SECURITY DEFINER, empty search_path, service_role EXECUTE only | Preserve old signature/semantics for legacy calls; design a separate versioned community entry point |
| Existing transition behavior | Row locked FOR UPDATE; only pending accepts; verified provider app_metadata and ban check; assigned provider clarifies/completes; creator hash or assigned provider cancels active; terminal states cannot reopen | Preserve exclusive assignment and existing transitions; extend only where Mini-task 1 explicitly requires |
| Existing API-only mutations | Draft publish conditional on pending_confirmation; draft DELETE conditional after separate lookup | No corresponding confirmed DB trigger; plan atomic discard+object cleanup receipt to remove identified race |
| Existing triggers | None declared in application SQL; local tests temporarily create a failure trigger only inside in-memory PGlite | Hosted triggers unknown; never confuse test triggers with production schema |
| Old RLS script | `supabase_policies.sql` enables request RLS; provider SELECT/UPDATE predicates trust app_metadata role; removes named public policies | Broad provider access conflicts with new privacy rules; replacement must be deliberate and tested |
| Ownership RLS changes | Revokes all request table access from anon/authenticated; drops broad provider policies | Retain default-deny boundary; service-role bypass still requires scoped DB functions and route checks |
| Storage | Script creates/converts `audio-recordings` private and removes named public object policies; server uploads and signs five-minute URLs | Reuse bucket and existing paths; actual hosted privacy/policies unverified |
| Managed schemas | Code uses Supabase `auth.users`; Storage uses managed `storage.buckets/objects` | Inspect configuration later; never recreate their schema or store passwords/tokens in application tables |
| Extensions | No application CREATE EXTENSION for PostGIS/pgvector; UUID generation alone does not prove pgcrypto is installed | PostGIS, vector, versions, schemas and privileges unknown |
| Database types | No generated Supabase `Database` type found. `ProviderRequest`/backend records in api.ts and AI types are hand-written DTOs; statuses mostly string/null; Supabase clients not schema-parameterized | Generate types from the verified target test schema later; do not treat DTOs as a schema snapshot |
| Database tests | test-request-status.mjs runs actual local ownership SQL in PGlite with isolated Auth/Storage; live harness uses real Auth/PostgREST only when configured | Audit previously reported 25 local passes; no test/migration rerun here; hosted contention and policies remain unverified |

Inspected evidence includes [existing security SQL](../../database/supabase_policies.sql), [ownership SQL](../../database/request_ownership.sql), [read-only preflight](../../database/request_ownership_preflight.sql), [request API](../../frontend/src/app/api/requests/route.ts), [detail API](../../frontend/src/app/api/requests/[id]/route.ts), [local tests](../../frontend/test-request-status.mjs) and [live harness](../../frontend/test-request-ownership-live.mjs). No other application table definition was found.

## 2. Naming, normalization and compatibility

- Physical names are `public.<table>` below. **There is no new physical `help_requests` table**: that requested module name maps to existing `requests`. A second request master would duplicate ownership and break compatibility.
- Move new sensitive text/audio linkage into `request_private_details`; precise incident location into `help_request_locations`. Existing legacy transcript/audio columns remain for legacy rows during a verified cutover. They are not silently dropped or mirrored indefinitely.
- `record_kind=legacy_voice` is the default for old writers; only the new authenticated community creation function produces `community_help`. Legacy IDs, hashes, provider ownership and unknown historical timestamps remain intact. Community access is scoped even if an old legacy provider role exists.
- SOP `sop_documents` rows represent individual immutable locale/version editions; `document_key` groups editions. This meets versioning without also creating a competing SOP-version table. Chunk language/provenance comes from the document.
- Checklist versions and blog versions are separate because their parent containers need stable task/post identity. Published blog pointer and cached search tokens are intentional denormalizations maintained transactionally.
- Approximate incident area is an allowlisted neighborhood/area code, not a precise point, geohash or address. Invitations copy only a coarse distance bucket for privacy and reproducible rank, not raw coordinates.
- `audit_events.resource_id`, `abuse_reports.target_id` and `outbox_jobs.resource_id` are deliberately temporal typed references without polymorphic FKs. Functions validate live targets at creation; minimized metadata can outlive private content. All ordinary domain relationships use actual FKs.
- Do not duplicate Supabase passwords, email-login identities, access/refresh tokens or API keys. Existing requester token hashes are narrowly scoped legacy request credentials, not a replacement account/password store. New requests use authenticated identity.

## 3. Dictionary conventions

Every column is listed. A trailing `?` means nullable; all other proposed fields are NOT NULL. `uuid` single-column surrogate `id` PKs default to a server-generated UUID; identity/FK PKs and composite PKs do not receive random defaults. `created_at` defaults to server time; `updated_at` is server-maintained on actual changes; other timestamps have no automatic fabricated value. All timestamps are `timestamptz` and UTC at rest. Legacy nullability is explicitly retained in `requests`.

All FKs reference the named column; default deletion is **RESTRICT** and update is NO ACTION unless the lifecycle override below says otherwise. Cross-table, actor/time and publication rules are enforced in restricted functions plus constraint triggers where needed: a CHECK cannot query another table or prove a person's clinical competence. Text states use allowlisted CHECKs; no state can be client-set through arbitrary UPDATE. Listed unique constraints include their supporting indexes; do not add a duplicate btree index on the same prefix.

All new state/approval defaults are conservative: draft/pending/unreviewed/imported, availability false, optional verification absent and privileged grants absent. An approved value in this document describes a permitted reviewed state, not invented approval or seed data.

### T01 profiles

**Purpose:** Account profile; Supabase Auth remains the identity/password authority.

**Columns:** `id uuid`; `display_name text`; `preferred_locale text`; `account_status text`; `avatar_asset_id uuid?`; `consent_version text?`; `consented_at timestamptz?`; `deleted_at timestamptz?`; `created_at timestamptz`; `updated_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `id` -> `auth.users.id` (required; deletion per lifecycle rules); `avatar_asset_id` -> `media_assets.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** preferred_locale in en/ur; account_status active/suspended/deletion_pending; a missing consent timestamp cannot authorize location processing. Profile owners cannot update account_status.

**Indexes:** PK supplies own-user lookup; (avatar_asset_id) for reverse attachment/FK checks; (account_status) only if measured admin queues need it.

### T02 user_role_grants

**Purpose:** Controlled additional roles/capabilities; ordinary requester/contributor rights derive from active identity.

**Columns:** `id uuid`; `profile_id uuid`; `capability text`; `scope_code text`; `granted_by uuid?`; `valid_from timestamptz`; `expires_at timestamptz?`; `revoked_at timestamptz?`; `created_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `profile_id` -> `profiles.id` (required; deletion per lifecycle rules); `granted_by` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(profile_id, capability, scope_code) WHERE revoked_at IS NULL; capability allowlist includes community_responder, moderator, administrator, knowledge_editor, clinical_reviewer, responder_verifier, hospital_curator; expires_at > valid_from when supplied; revoked/expired grants cannot authorize. No self-grant of privileged capabilities.

**Indexes:** (profile_id, capability, scope_code) partial unique serves active permission lookup; full (profile_id) is additionally needed for FK/erasure checks across revoked history; (granted_by) for grant audits.

### T03 incident_categories

**Purpose:** Reviewed routing taxonomy and minimum training requirements; no category is preapproved by this plan.

**Columns:** `id uuid`; `code text`; `label_en text`; `label_ur text`; `required_capability text?`; `requires_verified boolean`; `professional_only boolean`; `enabled boolean`; `created_at timestamptz`; `updated_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** None.

**Unique/check/integrity rules:** UQ(code); nonempty labels/code. professional_only categories display escalation instead of volunteer dispatch; required_capability must be in the controlled capability vocabulary.

**Indexes:** Unique code is the lookup index; enabled is filtered with eligibility, not indexed alone initially.

### T04 responder_profiles

**Purpose:** Opt-in responder approval, distinct from generic account membership or legacy provider metadata.

**Columns:** `profile_id uuid`; `application_status text`; `applied_at timestamptz`; `approved_by uuid?`; `approved_at timestamptz?`; `suspended_at timestamptz?`; `created_at timestamptz`; `updated_at timestamptz`.

**Primary key:** `profile_id`.

**Foreign keys:** `profile_id` -> `profiles.id` (required; deletion per lifecycle rules); `approved_by` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** One responder profile per account; application_status pending/approved/rejected/suspended; approved requires approved_by/approved_at and distinct approver. Training qualification is derived from verification rows, not an editable badge.

**Indexes:** PK handles eligibility joins; (application_status, applied_at) review queue; (approved_by) reviewer lookup.

### T05 responder_verifications

**Purpose:** Private evidence and decisions for a specific responder capability.

**Columns:** `id uuid`; `responder_id uuid`; `capability text`; `evidence_asset_id uuid?`; `credential_reference text?`; `submitted_at timestamptz`; `status text`; `reviewed_by uuid?`; `reviewed_at timestamptz?`; `valid_until timestamptz?`; `reason_code text?`; `created_at timestamptz`; `updated_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `responder_id` -> `responder_profiles.profile_id` (required; deletion per lifecycle rules); `evidence_asset_id` -> `media_assets.id` (nullable; deletion per lifecycle rules); `reviewed_by` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** status pending/approved/rejected/revoked/expired; approved requires genuine reviewer, review time, future valid_until and at least evidence_asset_id or credential_reference validated by review function; reviewer != responder. Private credential_reference is actual submitted training evidence, not a Supabase login credential. No approved seed values. UQ(responder_id,capability) WHERE status=approved, including expired-unprocessed rows until worker or review transaction expires them.

**Indexes:** (responder_id, capability, valid_until) for eligibility; (status, submitted_at) queue; (evidence_asset_id), (reviewed_by) for FK maintenance; partial unique for current approval.

### T06 responder_availability

**Purpose:** Current opted-in availability; no location trail.

**Columns:** `responder_id uuid`; `available boolean`; `available_until timestamptz?`; `max_active_requests integer`; `updated_at timestamptz`.

**Primary key:** `responder_id`.

**Foreign keys:** `responder_id` -> `responder_profiles.profile_id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** max_active_requests >= 1; available requires future available_until at mutation time and current approval. Expiry enforced at read/accept time. Changing capacity cannot evade active-assignment checks.

**Indexes:** PK join; partial (available_until) WHERE available for expiry. Do not index boolean alone.

### T07 responder_locations

**Purpose:** One consented latest precise location, accessible only to its owner and matching functions.

**Columns:** `responder_id uuid`; `point geography(Point,4326)`; `accuracy_m double precision`; `observed_at timestamptz`; `consent_version text`; `consented_at timestamptz`; `access_expires_at timestamptz`; `delete_after timestamptz`; `updated_at timestamptz`.

**Primary key:** `responder_id`.

**Foreign keys:** `responder_id` -> `responder_profiles.profile_id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** accuracy_m >= 0 and finite; valid longitude/latitude; observed_at cannot be materially future-dated; access_expires_at > observed_at and <= observed_at + approved freshness interval. Only approved opted-in responders write; off-duty disables matching immediately.

**Indexes:** GiST(point) for matching; (delete_after) cleanup; PK owner lookup.

### T08 data_sources

**Purpose:** Immutable provenance and revocable usage permission for SOP/checklist/facility sources.

**Columns:** `id uuid`; `source_kind text`; `title text`; `publisher text`; `source_uri text`; `licence_reference text?`; `rights_status text`; `allowed_uses text[]`; `reviewed_by uuid?`; `reviewed_at timestamptz?`; `imported_at timestamptz?`; `created_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `reviewed_by` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** source_kind sop/checklist/facility/emergency_contact; rights_status unreviewed/permitted/restricted/withdrawn; permitted requires documented rights decision, reviewer and time. allowed_uses defaults empty and permits only actually licensed ingest/embed/quote/redistribute/cache operations; permission to ingest does not imply permission to distribute a whole file or cache external Places data. Provenance immutable once referenced by published material; rights can be withdrawn without deleting history. Source URIs must not contain credentials or transient signed tokens.

**Indexes:** (source_kind, rights_status); (reviewed_by). No blanket uniqueness on URL: distinct licensed source editions may share a URL.

### T09 embedding_models

**Purpose:** Versioned embedding-space registry; stores model identity, never provider API keys.

**Columns:** `id uuid`; `provider text`; `model_name text`; `model_revision text`; `dimensions integer`; `metric text`; `status text`; `created_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** None.

**Unique/check/integrity rules:** UQ(provider,model_name,model_revision,dimensions,metric); dimensions > 0; metric cosine initially; status candidate/active/retired. Production activation requires real bilingual evaluation, not registry insertion.

**Indexes:** Unique model identity; status lookup only if needed.

### T10 sop_documents

**Purpose:** One immutable source revision in one locale; document_key groups versions, not a second mutable current-content copy.

**Columns:** `id uuid`; `document_key text`; `version integer`; `locale text`; `topic text`; `title text`; `source_id uuid`; `source_reference text`; `jurisdiction_id uuid?`; `translation_of_id uuid?`; `supersedes_id uuid?`; `source_asset_id uuid?`; `created_by uuid?`; `approval_status text`; `reviewed_by uuid?`; `reviewed_at timestamptz?`; `review_due_at timestamptz?`; `published_at timestamptz?`; `withdrawn_at timestamptz?`; `created_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `source_id` -> `data_sources.id` (required; deletion per lifecycle rules); `jurisdiction_id` -> `jurisdictions.id` (nullable; deletion per lifecycle rules); `translation_of_id` -> `sop_documents.id` (nullable; deletion per lifecycle rules); `supersedes_id` -> `sop_documents.id` (nullable; deletion per lifecycle rules); `source_asset_id` -> `media_assets.id` (nullable; deletion per lifecycle rules); `created_by` -> `profiles.id` (nullable; deletion per lifecycle rules); `reviewed_by` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(document_key,locale,version); version > 0; locale en/ur; approval_status draft/pending_review/approved/rejected/archived; approval requires genuine qualified reviewer != creator, time and review_due_at. Publication additionally requires permitted source rights and active review. Translation needs its own review. No self-reference cycles. Approved content immutable; revocation remains possible.

**Indexes:** (approval_status, locale, topic, review_due_at); (source_id), (jurisdiction_id), (translation_of_id), (supersedes_id), (source_asset_id), (created_by), (reviewed_by). Unique revision identity supports history.

### T11 sop_chunks

**Purpose:** Version-bound SOP sections and retrieval text; locale/provenance inherited from the immutable parent.

**Columns:** `id uuid`; `document_id uuid`; `ordinal integer`; `section_reference text`; `content text?`; `content_hash bytea`; `lexical_tokens tsvector`; `token_count integer`; `content_erased_at timestamptz?`; `created_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `document_id` -> `sop_documents.id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(document_id,ordinal); ordinal >= 0; nonempty section; octet_length(content_hash)=32. Normal chunks require nonempty content, token_count > 0 and NULL content_erased_at. A controlled irreversible erasure may instead set content NULL, token_count 0, empty lexical tokens and a genuine erasure time, remove embeddings and deny retrieval, preserving only permitted citation metadata. Inherit document locale and approval; do not create a competing editable locale field. Published content is otherwise immutable.

**Indexes:** Unique document/ordinal supports parent lookup; GIN(lexical_tokens) with a chosen multilingual strategy, initially simple tokenization; no extra document_id index.

### T12 sop_chunk_embeddings

**Purpose:** A chunk vector in one explicitly registered embedding space; no mixed-dimension comparisons.

**Columns:** `chunk_id uuid`; `model_id uuid`; `embedding vector`; `content_hash bytea`; `indexed_at timestamptz`.

**Primary key:** `chunk_id, model_id`.

**Foreign keys:** `chunk_id` -> `sop_chunks.id` (required; deletion per lifecycle rules); `model_id` -> `embedding_models.id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** PK(chunk_id,model_id); constrained write function/trigger checks vector_dims against model registry, nonzero finite vector and matching chunk content_hash. Model/dimension fixed before an ANN index is defined; no invented numeric dimension.

**Indexes:** (model_id,chunk_id) for model scans/rebuilds; cosine HNSW per selected model/dimension only after benchmarking and version/limit checks. PK handles chunk lookup.

### T13 chat_sessions

**Purpose:** Only explicitly saved authenticated chat history; public/default-unsaved chat remains transient.

**Columns:** `id uuid`; `owner_id uuid`; `locale text`; `saved_at timestamptz`; `expires_at timestamptz`; `created_at timestamptz`; `updated_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `owner_id` -> `profiles.id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** locale en/ur; expires_at > saved_at. Insert only after save consent; no automatic public visitor session rows.

**Indexes:** (owner_id,created_at DESC), (expires_at).

### T14 chat_messages

**Purpose:** Saved user/assistant text and normalized safety outcome, not raw provider logs or secrets.

**Columns:** `id uuid`; `session_id uuid`; `ordinal integer`; `speaker text`; `content text`; `locale text`; `response_mode text?`; `policy_version_id uuid?`; `provider_model text?`; `created_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `session_id` -> `chat_sessions.id` (required; deletion per lifecycle rules); `policy_version_id` -> `policy_versions.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(session_id,ordinal); ordinal >= 0; speaker user/assistant; response_mode grounded/emergency/clarify/fallback for assistant, NULL for user; content length bounded by approved policy; user cannot insert fabricated assistant messages/citations.

**Indexes:** Unique session/ordinal supplies history; (policy_version_id).

### T15 chat_message_citations

**Purpose:** Referentially valid citations for a saved assistant message.

**Columns:** `message_id uuid`; `ordinal integer`; `chunk_id uuid`; `label_snapshot text`; `created_at timestamptz`.

**Primary key:** `message_id, ordinal`.

**Foreign keys:** `message_id` -> `chat_messages.id` (required; deletion per lifecycle rules); `chunk_id` -> `sop_chunks.id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** ordinal >= 0; UQ(message_id,chunk_id); function requires assistant message, grounded mode and chunk from the actual retrieval set/current approved revision. label_snapshot is minimized attribution, never hidden source content; retired sources remain identified as withdrawn.

**Indexes:** (chunk_id) for citation retention; PK orders message citations; pair unique prevents duplicate source links.

### T16 requests

**Purpose:** Preserved canonical request aggregate. Logical help_requests maps to this physical table; no duplicate request master.

**Columns:** `id uuid`; `language text?`; `audio_url text?`; `transcript text?`; `intent text?`; `urgency text?`; `status text?`; `created_at timestamptz?`; `assigned_responder_id uuid?`; `requester_token_hash text?`; `updated_at timestamptz`; `record_kind text`; `requester_id uuid?`; `locale text?`; `category_id uuid?`; `jurisdiction_id uuid?`; `coarse_area_code text?`; `version bigint`; `dispatch_generation integer`; `accepted_at timestamptz?`; `resolved_at timestamptz?`; `cancelled_at timestamptz?`; `cancelled_by uuid?`; `cancellation_reason_code text?`; `expires_at timestamptz?`; `closed_at timestamptz?`; `legacy_access_expires_at timestamptz?`; `history_delete_after timestamptz?`.

**Primary key:** `id`.

**Foreign keys:** `assigned_responder_id` -> `auth.users.id` (nullable; deletion per lifecycle rules); `requester_id` -> `profiles.id` (nullable; deletion per lifecycle rules); `category_id` -> `incident_categories.id` (nullable; deletion per lifecycle rules); `jurisdiction_id` -> `jurisdictions.id` (nullable; deletion per lifecycle rules); `cancelled_by` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** Existing legacy nullable fields remain nullable during expansion. record_kind legacy_voice/community_help defaults legacy_voice for old writers. Community rows require requester, locale en/ur, category, jurisdiction, coarse area, created_at and expiry; no exact coordinates/textual address on this row. version/generation >= 0. Target status vocabulary adds on_the_way/expired to existing states, with compatibility handling for legacy invalid rows. Owner required in accepted/clarification_requested/on_the_way/completed for new compliant rows; pending/draft must be unowned; immutable owner after acceptance, no self-acceptance. Terminal timestamps/state and closed_at consistent; time order validated. Legacy token hash format unchanged. New community rows do not populate legacy transcript/audio_url fields.

**Indexes:** (requester_id,created_at DESC); (assigned_responder_id,status,created_at DESC); partial (expires_at,id) WHERE status=pending; (status,created_at DESC) only for real worker/admin need; (category_id), (jurisdiction_id), (cancelled_by), (history_delete_after). Existing PK retained; no uniqueness on assignee because capacity is a separate rule.

### T17 request_private_details

**Purpose:** Sensitive description, transcript and audio reference, separated from invitations/status.

**Columns:** `request_id uuid`; `description text`; `transcript text?`; `audio_asset_id uuid?`; `updated_at timestamptz`.

**Primary key:** `request_id`.

**Foreign keys:** `request_id` -> `requests.id` (required; deletion per lifecycle rules); `audio_asset_id` -> `media_assets.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** Nonempty bounded description; UQ(audio_asset_id) for non-NULL reference. Validate matching media kind/owner and no attachment to another request. Legacy transcript remains in requests only until verified copy/read cutover; never competing authoritative writes.

**Indexes:** PK request lookup; audio_asset_id unique handles reverse media authorization.

### T18 help_request_locations

**Purpose:** Private exact incident point and address; access is narrower than status visibility.

**Columns:** `request_id uuid`; `point geography(Point,4326)`; `address_text text?`; `accuracy_m double precision`; `consent_version text`; `consented_at timestamptz`; `access_expires_at timestamptz`; `delete_after timestamptz`; `updated_at timestamptz`.

**Primary key:** `request_id`.

**Foreign keys:** `request_id` -> `requests.id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** Valid finite point/accuracy; accuracy_m >= 0; consent required; access/deletion deadlines finite and policy-bounded. Creator may replace while OPEN only; replacement increments generation/version and invalidates invitations. Assigned access requires active state and current eligibility; delayed deletion never extends access.

**Indexes:** PK for authorized request detail; (delete_after) cleanup. No spatial index initially: matching probes responder points using this one authorized origin.

### T19 help_request_events

**Purpose:** Append-only state, dispatch expansion and escalation history without raw clinical/location payload.

**Columns:** `id uuid`; `request_id uuid`; `sequence bigint`; `event_kind text`; `from_status text?`; `to_status text?`; `actor_id uuid?`; `actor_kind text`; `request_version bigint`; `reason_code text?`; `created_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `request_id` -> `requests.id` (required; deletion per lifecycle rules); `actor_id` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(request_id,sequence); actor_kind user/system/legacy_import; user requires actor at creation. Insert in same transaction as domain action, never client-authored event. No invented historical actors or timestamps during import; imported unknowns explicitly marked.

**Indexes:** Unique request/sequence orders history; (actor_id,created_at) for minimized audit linkage.

### T20 request_dispatch_waves

**Purpose:** Durable radius/timeout schedule per request generation; preserves radius expansion history.

**Columns:** `id uuid`; `request_id uuid`; `generation integer`; `wave_no integer`; `radius_m integer`; `starts_at timestamptz`; `deadline_at timestamptz`; `state text`; `policy_version_id uuid`; `created_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `request_id` -> `requests.id` (required; deletion per lifecycle rules); `policy_version_id` -> `policy_versions.id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(request_id,generation,wave_no); generation >= 0, wave_no >= 1, radius_m > 0, deadline_at > starts_at; state scheduled/active/closed/cancelled. Partial UQ(request_id) WHERE state=active; job/function checks open state, matching generation and configured maximum radius/deadline.

**Indexes:** Unique request/generation/wave handles parent lookup; partial (deadline_at) WHERE state IN scheduled/active; (policy_version_id).

### T21 responder_dispatches

**Purpose:** Scoped invitations and delivery state, not duplicated exact incident details.

**Columns:** `id uuid`; `request_id uuid`; `wave_id uuid`; `responder_id uuid`; `generation integer`; `invitation_version bigint`; `distance_bucket text`; `rank integer`; `state text`; `expires_at timestamptz`; `sent_at timestamptz?`; `delivered_at timestamptz?`; `accepted_at timestamptz?`; `created_at timestamptz`; `updated_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `request_id` -> `requests.id` (required; deletion per lifecycle rules); `wave_id` -> `request_dispatch_waves.id` (required; deletion per lifecycle rules); `responder_id` -> `responder_profiles.profile_id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(request_id,responder_id,generation); partial UQ(request_id) WHERE state=accepted. state queued/sent/delivered/accepted/closed/failed/expired; rank >= 1; generation/version >= 0. Trigger/function verifies wave's request/generation and assignee consistency. Delivery is not acceptance. No raw distance/point/health text or media URL. Capacity/eligibility rechecked at acceptance.

**Indexes:** (responder_id,state,expires_at); (wave_id,rank); request/responder/generation unique supports request lookup; partial accepted unique supports exclusive winner.

### T22 hospitals

**Purpose:** Sourced facility records; imported facts are not automatically verified or a live-capacity feed.

**Columns:** `id uuid`; `source_id uuid`; `external_id text?`; `name_en text?`; `name_ur text?`; `point geography(Point,4326)`; `address text?`; `phones text[]?`; `facility_kind text`; `verification_status text`; `verified_fields text[]`; `verified_by uuid?`; `verified_at timestamptz?`; `review_due_at timestamptz?`; `source_observed_at timestamptz?`; `imported_at timestamptz?`; `archived_at timestamptz?`; `created_at timestamptz`; `updated_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `source_id` -> `data_sources.id` (required; deletion per lifecycle rules); `verified_by` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(source_id,external_id) for non-NULL IDs; at least one nonempty name; finite valid point; verification_status imported/unverified/verified/rejected; verified requires actual curator and time. verified_fields defaults empty and is an allowlist of actually checked fields, never implies bed availability/opening/response time. Provider terms may prohibit local caching; only persist permitted fields.

**Indexes:** GiST(point); (source_id,external_id) unique; (verification_status,review_due_at); (verified_by). No unique hospital name.

### T23 safety_checklists

**Purpose:** Stable task identity; content lives in approved localized immutable versions.

**Columns:** `id uuid`; `task_code text`; `enabled boolean`; `created_at timestamptz`; `updated_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** None.

**Unique/check/integrity rules:** UQ(task_code); initial intended task categories AC installation, ladder use, household drilling. No checklist content or review is seeded/claimed by this design.

**Indexes:** Unique task_code lookup.

### T24 safety_checklist_versions

**Purpose:** Reviewed checklist edition with hazards, PPE, structured clarifications and professional escalation.

**Columns:** `id uuid`; `checklist_id uuid`; `version integer`; `locale text`; `title text`; `source_id uuid`; `source_reference text`; `hazards text[]`; `ppe_requirements text[]`; `clarification_schema jsonb`; `professional_escalation text`; `created_by uuid?`; `approval_status text`; `reviewed_by uuid?`; `reviewed_at timestamptz?`; `review_due_at timestamptz?`; `published_at timestamptz?`; `withdrawn_at timestamptz?`; `created_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `checklist_id` -> `safety_checklists.id` (required; deletion per lifecycle rules); `source_id` -> `data_sources.id` (required; deletion per lifecycle rules); `created_by` -> `profiles.id` (nullable; deletion per lifecycle rules); `reviewed_by` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(checklist_id,locale,version); locale en/ur; version > 0; approval_status draft/pending_review/approved/rejected/archived; approval/publication guards same as SOP documents, distinct qualified reviewer and permitted source. clarification_schema validated against a fixed versioned format, not arbitrary executable instructions. Published version immutable.

**Indexes:** Unique checklist/locale/version supplies parent history; (approval_status,review_due_at); (source_id), (created_by), (reviewed_by).

### T25 safety_checklist_items

**Purpose:** Ordered approved items; inherit language and publication from the parent version.

**Columns:** `id uuid`; `version_id uuid`; `ordinal integer`; `instruction text`; `hazards text[]`; `ppe_requirements text[]`; `stop_condition text?`; `requires_professional boolean`; `created_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `version_id` -> `safety_checklist_versions.id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(version_id,ordinal); ordinal >= 0; nonempty bounded instruction; requires_professional requires reviewed stop_condition/escalation linkage. Do not let a model or contributor append items to published content.

**Indexes:** Unique version/ordinal supplies parent ordering.

### T26 blog_posts

**Purpose:** Stable author and visibility container; current_approved_version_id selects a reviewed revision only.

**Columns:** `id uuid`; `author_id uuid?`; `display_mode text`; `pseudonym text?`; `visibility text`; `current_approved_version_id uuid?`; `created_at timestamptz`; `updated_at timestamptz`; `archived_at timestamptz?`.

**Primary key:** `id`.

**Foreign keys:** `author_id` -> `profiles.id` (nullable; deletion per lifecycle rules); `current_approved_version_id` -> `blog_post_versions.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** display_mode named/pseudonymous/anonymous; internal author recorded at creation even for anonymous display. visibility active/flagged/archived; current pointer must belong to this post and an approved published revision (deferred trigger/function). Public DTO omits author_id/account identifiers for anonymous display. Authors cannot set visibility/published pointer.

**Indexes:** (author_id,created_at DESC); (visibility,updated_at); (current_approved_version_id) reverse-reference lookup.

### T27 blog_post_versions

**Purpose:** Immutable submitted/published revision; new edits never overwrite the last approved edition.

**Columns:** `id uuid`; `post_id uuid`; `version integer`; `locale text`; `title text`; `body text`; `search_tokens tsvector`; `cover_asset_id uuid?`; `status text`; `submitted_at timestamptz?`; `reviewed_by uuid?`; `reviewed_at timestamptz?`; `rejection_reason_code text?`; `published_at timestamptz?`; `created_at timestamptz`; `updated_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `post_id` -> `blog_posts.id` (required; deletion per lifecycle rules); `cover_asset_id` -> `media_assets.id` (nullable; deletion per lifecycle rules); `reviewed_by` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(post_id,version); version > 0; locale en/ur; status draft/pending_review/approved/rejected/archived. Approved requires non-author authorized reviewer/time; pending requires submitted_at; no autoapproval. Public requires current pointer plus active post and published_at, not status alone. Body sanitized and bounded; published content immutable.

**Indexes:** Unique post/version supplies parent history; partial (submitted_at,id) WHERE status=pending_review; partial GIN(search_tokens) WHERE status=approved plus current-post visibility join; (cover_asset_id), (reviewed_by).

### T28 blog_reports

**Purpose:** Revision-specific private reporting with internal reporter accountability.

**Columns:** `id uuid`; `post_id uuid`; `version_id uuid`; `reporter_id uuid?`; `reason_code text`; `note text?`; `state text`; `assigned_moderator_id uuid?`; `created_at timestamptz`; `resolved_at timestamptz?`.

**Primary key:** `id`.

**Foreign keys:** `post_id` -> `blog_posts.id` (required; deletion per lifecycle rules); `version_id` -> `blog_post_versions.id` (required; deletion per lifecycle rules); `reporter_id` -> `profiles.id` (nullable; deletion per lifecycle rules); `assigned_moderator_id` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(reporter_id,version_id) for non-NULL reporter; reporter required at creation; state open/triaged/dismissed/actioned; version must belong to post (function/trigger). Reporting does not automatically approve/unapprove a post; moderation explicitly sets flagged visibility. Note private, bounded and minimized.

**Indexes:** (state,created_at); (post_id), (version_id), (reporter_id), (assigned_moderator_id), unless an equivalent leading unique key covers the lookup.

### T29 blog_bookmarks

**Purpose:** Private user saved-post relation; no public reading-history list.

**Columns:** `user_id uuid`; `post_id uuid`; `created_at timestamptz`.

**Primary key:** `user_id, post_id`.

**Foreign keys:** `user_id` -> `profiles.id` (required; deletion per lifecycle rules); `post_id` -> `blog_posts.id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** PK(user_id,post_id) prevents duplicates. Target must be currently visible at creation; archived target returns a minimal unavailable stub on owner reads.

**Indexes:** (post_id) for parent cleanup; PK supplies own-user lookups.

### T30 blog_reactions

**Purpose:** Optional helpful reaction; explicit evaluation, not required to launch blogs.

**Columns:** `user_id uuid`; `post_id uuid`; `reaction text`; `created_at timestamptz`.

**Primary key:** `user_id, post_id`.

**Foreign keys:** `user_id` -> `profiles.id` (required; deletion per lifecycle rules); `post_id` -> `blog_posts.id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** reaction helpful initially; PK(user_id,post_id) allows one per account/post. Only published visible targets accept reactions; public counts are projected aggregates, not identities.

**Indexes:** (post_id) for counts/cleanup; PK supplies own-user lookup.

### T31 moderation_actions

**Purpose:** Append-only review decisions against typed targets, distinct from general security audit.

**Columns:** `id uuid`; `actor_id uuid?`; `actor_capability text`; `action text`; `reason_code text`; `sop_document_id uuid?`; `checklist_version_id uuid?`; `blog_version_id uuid?`; `blog_report_id uuid?`; `verification_id uuid?`; `abuse_report_id uuid?`; `created_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `actor_id` -> `profiles.id` (nullable; deletion per lifecycle rules); `sop_document_id` -> `sop_documents.id` (nullable; deletion per lifecycle rules); `checklist_version_id` -> `safety_checklist_versions.id` (nullable; deletion per lifecycle rules); `blog_version_id` -> `blog_post_versions.id` (nullable; deletion per lifecycle rules); `blog_report_id` -> `blog_reports.id` (nullable; deletion per lifecycle rules); `verification_id` -> `responder_verifications.id` (nullable; deletion per lifecycle rules); `abuse_report_id` -> `abuse_reports.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** Exactly one typed target at insertion; action/reason/capability allowlists; actor verified at creation; no self-approval. Decisions appended in same transaction as publication/verification/report change, never editable. Audit only normalized reasons, not full clinical messages or evidence.

**Indexes:** Separate partial indexes on each non-NULL target FK; (actor_id,created_at); no global JSON index.

### T32 media_assets

**Purpose:** Authoritative private object manifest; paths/object states never a public attachment URL.

**Columns:** `id uuid`; `owner_id uuid?`; `kind text`; `bucket_id text`; `object_path text`; `mime_type text`; `byte_size bigint`; `sha256 bytea?`; `state text`; `upload_expires_at timestamptz?`; `access_expires_at timestamptz?`; `delete_after timestamptz?`; `created_at timestamptz`; `deleted_at timestamptz?`.

**Primary key:** `id`.

**Foreign keys:** `owner_id` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(bucket_id,object_path); byte_size > 0 and bounded by kind; state pending_upload/quarantined/ready/deletion_pending/deleted; hash length 32 when present. Kind/bucket allowlist fixed in storage design. Parent linkage, scan state and purpose checked by functions. Never store Supabase access/refresh tokens, passwords or signed URLs. Storage-managed rows are not modified with application SQL.

**Indexes:** (owner_id,created_at); partial (delete_after,id) WHERE state != deleted; unique bucket/path handles object reconciliation.

### T33 jurisdictions

**Purpose:** Launch-area lookup and applicability key; no invented coverage values.

**Columns:** `id uuid`; `code text`; `name_en text`; `name_ur text`; `enabled boolean`; `created_at timestamptz`; `updated_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** None.

**Unique/check/integrity rules:** UQ(code); nonempty names; enabled requires approved launch coverage. No contact numbers hardcoded by migration.

**Indexes:** Unique code lookup.

### T34 emergency_contacts

**Purpose:** Jurisdictional, sourced and reviewed emergency contact configuration.

**Columns:** `id uuid`; `jurisdiction_id uuid`; `locale text`; `service_name text`; `phone text`; `instruction text`; `source_id uuid`; `approval_status text`; `reviewed_by uuid?`; `reviewed_at timestamptz?`; `review_due_at timestamptz?`; `published_at timestamptz?`; `withdrawn_at timestamptz?`; `created_at timestamptz`; `updated_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `jurisdiction_id` -> `jurisdictions.id` (required; deletion per lifecycle rules); `source_id` -> `data_sources.id` (required; deletion per lifecycle rules); `reviewed_by` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** locale en/ur; approval_status draft/pending_review/approved/rejected/archived; approved/publication require actual authorized contact verification, source and review time; no universal service coverage assumption. UQ(jurisdiction_id,locale,service_name) WHERE withdrawn_at IS NULL AND approval_status=approved.

**Indexes:** Unique active-contact key supports published area lookup; full (jurisdiction_id) supports FK checks across drafts/withdrawn rows; (source_id), (reviewed_by), (review_due_at).

### T35 policy_versions

**Purpose:** Immutable approved operational/safety policy versions, containing no secrets.

**Columns:** `id uuid`; `policy_kind text`; `version integer`; `jurisdiction_id uuid?`; `settings jsonb`; `status text`; `approved_by uuid?`; `approved_at timestamptz?`; `effective_at timestamptz?`; `retired_at timestamptz?`; `created_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `jurisdiction_id` -> `jurisdictions.id` (nullable; deletion per lifecycle rules); `approved_by` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(policy_kind,version,jurisdiction_id) with NULL jurisdiction treated as one global scope; implement NULLS NOT DISTINCT only after server-version check, otherwise two partial unique indexes. policy_kind dispatch/retention/rate_limit/safety; settings validated per kind. status draft/approved/retired; genuine approval required; clinical safety changes need qualified reviewer. Single effective active version per kind/scope enforced transactionally.

**Indexes:** (policy_kind,jurisdiction_id,effective_at DESC) for policy resolution; (jurisdiction_id) and (approved_by) for FK checks; unique version identity is not an active-policy guarantee.

### T36 rate_limit_buckets

**Purpose:** Persistent shared quota windows with privacy-preserving subject keys.

**Columns:** `policy_id uuid`; `principal_hash bytea`; `route_key text`; `window_start timestamptz`; `count bigint`; `expires_at timestamptz`.

**Primary key:** `policy_id, principal_hash, route_key, window_start`.

**Foreign keys:** `policy_id` -> `policy_versions.id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** count >= 0; expires_at > window_start; octet_length(principal_hash)=32 for the selected rotating keyed digest, not raw IP/auth token. Subject/route/window derived server-side. Atomic quota reservation; clients cannot decrement/reset counters.

**Indexes:** PK supplies atomic conflict target; (expires_at) cleanup. No per-user identity FK for public quota subjects.

### T37 operation_idempotency

**Purpose:** Deduplicate authenticated mutations using bounded replay records and request fingerprints.

**Columns:** `actor_id uuid`; `operation text`; `idempotency_key uuid`; `request_hash bytea`; `state text`; `result_request_id uuid?`; `result_code integer?`; `created_at timestamptz`; `expires_at timestamptz`.

**Primary key:** `actor_id, operation, idempotency_key`.

**Foreign keys:** `actor_id` -> `profiles.id` (required; deletion per lifecycle rules); `result_request_id` -> `requests.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** octet_length(request_hash)=32; state reserved/committed/failed/tombstoned; same key/different canonical input conflicts; key/actor server-scoped. Result ID/code only, never full response or bearer tokens. Expired replay requires explicit new submission, never silently recreates a deleted case.

**Indexes:** (result_request_id), (expires_at); PK is the duplicate-prevention key.

### T38 outbox_jobs

**Purpose:** Durable work and retry/lease state; not a bucket for sensitive event payloads.

**Columns:** `id uuid`; `kind text`; `request_id uuid?`; `resource_id uuid?`; `dedupe_key text`; `request_version bigint?`; `generation integer?`; `state text`; `available_at timestamptz`; `lease_until timestamptz?`; `lease_owner text?`; `attempts integer`; `error_code text?`; `created_at timestamptz`; `completed_at timestamptz?`.

**Primary key:** `id`.

**Foreign keys:** `request_id` -> `requests.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(dedupe_key); kind allowlist dispatch/notify/status/embedding/retention; state pending/leased/completed/cancelled/dead_letter; attempts >= 0; lease fields consistent. resource_id is a typed job-kind reference validated by server function, intentionally not a polymorphic FK. No arbitrary callback URLs, executable SQL, coordinates, raw messages or secrets.

**Indexes:** Partial (available_at,id) WHERE state=pending; partial (lease_until,id) WHERE state=leased; (request_id); unique dedupe key.

### T39 notification_subscriptions

**Purpose:** Optional private transport registration once a real offline delivery channel is selected.

**Columns:** `id uuid`; `owner_id uuid`; `channel text`; `endpoint_ciphertext bytea`; `endpoint_hash bytea`; `consent_version text`; `enabled boolean`; `expires_at timestamptz?`; `created_at timestamptz`; `updated_at timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `owner_id` -> `profiles.id` (required; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(owner_id,channel,endpoint_hash); channel initially limited to the selected actual transport, not a fake integration. Ciphertext uses managed server-side key reference outside the table; never contains a Supabase login credential. No plaintext endpoint/transport secret in public DTOs/logs. This table is optional until provider selection.

**Indexes:** Unique owner/channel/hash handles ownership/deduplication; (enabled,expires_at) only if worker plan requires it.

### T40 abuse_reports

**Purpose:** Private non-blog abuse intake with a deliberately temporal target reference.

**Columns:** `id uuid`; `reporter_id uuid?`; `target_kind text`; `target_id uuid`; `reason_code text`; `note text?`; `state text`; `assigned_moderator_id uuid?`; `created_at timestamptz`; `resolved_at timestamptz?`.

**Primary key:** `id`.

**Foreign keys:** `reporter_id` -> `profiles.id` (nullable; deletion per lifecycle rules); `assigned_moderator_id` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** UQ(reporter_id,target_kind,target_id) for non-NULL reporter; target_kind request/profile/media; state open/triaged/dismissed/actioned. Creation function checks target existence and actor permission. Target is intentionally not an FK so minimized reports can outlive private target deletion; no target payload snapshot. Reporter required at creation; later erasure may NULL identity.

**Indexes:** (state,created_at); (target_kind,target_id); (reporter_id), (assigned_moderator_id).

### T41 audit_events

**Purpose:** Minimal immutable security/operational audit that can outlive deleted resources.

**Columns:** `id uuid`; `actor_id uuid?`; `actor_kind text`; `actor_capability text?`; `resource_kind text`; `resource_id uuid?`; `action text`; `reason_code text?`; `correlation_id uuid`; `created_at timestamptz`; `delete_after timestamptz`.

**Primary key:** `id`.

**Foreign keys:** `actor_id` -> `profiles.id` (nullable; deletion per lifecycle rules).

**Unique/check/integrity rules:** Actor/action/resource allowlists; actor_kind user/system/legacy_import; no clinical text, exact location, tokens, signed URLs, raw IP or whole before/after row. resource_id is a temporal non-FK reference by design. Append-only except privileged retention deletion after approved deadline.

**Indexes:** (resource_kind,resource_id,created_at); (actor_id,created_at); (delete_after); correlation_id index only if measured troubleshooting needs it.

## 4. Function and transaction contracts

These are **design contracts, not executable SQL or implemented functions**. Background work derives service identity; user actor IDs come only from verified sessions, never an accepted request-body actor. Current DB grants, capability expiry and suspension are checked inside functions even after route authorization. Never infer clinical approval from role names alone.

### Exclusive acceptance

1. New community endpoint reserves/checks `operation_idempotency` for the actor/action/key and canonical request fingerprint. Different input under the same key conflicts.
2. Lock the requesting responder's eligibility/capacity serialization row, then the request row, in a fixed order. Eligibility revocation and capacity changes take the same responder lock; a whole-account suspension uses the same actor serialization convention. Other lifecycle functions use this order where both resources are involved. Worker expiry/cancel that locks only the request cannot then acquire the responder lock.
3. Recheck active account, current responder approval/grants, unexpired required verification, availability, location consent/freshness, category suitability, self-exclusion, capacity, OPEN status, no assignee, expected version/generation, current invitation and deadline. Candidate selection is not authorization.
4. Change the one canonical `requests` row to accepted and set assignee/accepted_at/version. Mark exactly one dispatch accepted, close its competitors/waves, append event and minimal status outbox record in the same transaction. A partial unique accepted-dispatch constraint is secondary protection; it does not replace locking the request.
5. Commit before issuing an authorized detail read. Losers receive conflict; no exact location/audio is returned. A duplicate acceptance still conflicts under existing semantics; a replay of a committed idempotent HTTP operation returns its recorded receipt without a second acceptance event.
6. If any write/event/outbox fails, rollback all ownership/state changes. Do not perform external notification inside the transaction. Realtime is only a hint; fresh scoped reads remain authoritative.

Locking only requests would not prevent one responder overbooking two different requests at once. The responder serialization lock is therefore necessary for the capacity rule. Test simultaneous accepts for the same request, different requests at capacity, cancellation/completion races, capability revocation and job expiry on separate real database connections.

### Restricted mutation/read operations

| Contract | Required invariants and touched tables |
| --- | --- |
| create/confirm/discard community request | Identity and consent; idempotency; requests/details/location/events/outbox commit together; actual successful discard returns cleanup asset IDs, never delete audio after a zero-row delete |
| transition community request | Own creator cancellation or current assignee responder action; compare version; preserve terminal states; update timestamps/event/outbox/deadlines together |
| legacy transition compatibility | Keep `transition_request(uuid,text,uuid,text)` behavior for legacy records; community records use new invitation/capability checks and may never fall through to a permissive legacy path |
| expand dispatch / expire OPEN | Leased worker plus request lock, current generation/deadline, bounded radius, no accepted owner; durable wave/event and deduplicated deliveries; terminal requests cannot expand |
| get request/invitation/location/media | Explicit actor/purpose/current state, allowlisted DTO; creator detail versus eligible invitation versus active assignee; do not serialize full requests row |
| set responder location/availability | Own approved responder, fresh consent, bounded timestamps and actual geo accuracy; withdrawing consent disables matching immediately |
| decide responder verification/grants | Authorized independent verifier/admin, genuine evidence and expiry; no self-approval/role escalation; append moderation/security audit |
| publish/withdraw SOP/checklist | Qualified review grant, independent reviewer, genuine review facts, source rights and review due date; immutable publication and atomic audit; withdrawal filters retrieval immediately |
| match SOP/cite response | Selected embedding model/dimension and locale; published approved nonwithdrawn documents with current reviews/rights; citations restricted to retrieved chunks; no draft/blog retrieval |
| save/append/delete chat | Explicit user save consent; owner session; assistant/citation insert server-only; bounded text; expiry applies to reads even before cleanup |
| submit/moderate blog | Author draft only; submission immutable; independent moderator; published pointer belongs to approved revision; flagged/archived post hidden from all public projections/search |
| import/verify facilities | Source licence/cache policy, actual provenance and per-field verification, independent controlled curator, never invented capacity/availability |
| reserve quota / claim outbox | Atomic shared counters / lease claims; dedupe and fixed job kinds; no arbitrary executable payload; normalized error codes only |
| retention purge / account erasure | Approved policy version and due date; cancel access first, delete Storage through API, then metadata; preserve minimized audits only within approved scope |

### Request status transitions

| Source | Permitted target | Actor |
| --- | --- | --- |
| pending_confirmation | pending; discard | Creator confirmation or existing valid legacy draft authorization; discard must be atomic |
| pending | accepted | Eligible invited responder for community; existing provider rule retained for legacy |
| accepted | clarification_requested; completed | Current eligible assignee; preserve existing behavior |
| clarification_requested | completed | Current eligible assignee; preserve existing behavior |
| accepted / clarification_requested | on_the_way | Current eligible assignee; deliberate new extension |
| on_the_way | completed | Current eligible assignee |
| pending / accepted / clarification_requested / on_the_way | cancelled | Creator, or assigned responder for its own assigned active case |
| pending | expired | Authorized deadline worker; new extension |
| completed / cancelled / expired | No active target | Deny reopen/ownership replacement; explicit new case if needed |

Existing cancellation and completion are not reassigned to creators. `on_the_way`/expiry require versioned RPC and UI support before enabled. `resolved_at` is the completion time; `closed_at` records any terminal time; cancelled/expired states never fabricate resolution. Old completed rows with unknown times remain NULL until genuine evidence exists.

Availability and fresh responder GPS are matching/acceptance gates, not a requirement to keep updating GPS merely to close an already assigned case. Assigned sensitive access and progress still require the current account/grant/category authorization. Expired training, suspension or consent withdrawal during an assignment needs the explicit safe cancellation/escalation policy identified in Mini-task 1; no silent reassignment or privileged ad hoc UPDATE is allowed. Final exception/withdrawal rules require owner approval before implementing that path.

`requests.expires_at` is the OPEN matching deadline, not an automatic completion deadline for an accepted case. Private location `access_expires_at` is independently bounded by the approved active-assistance policy and terminal state; acceptance must not accidentally expire location at the old OPEN-wave deadline or extend access indefinitely. Maximum active-case duration remains an explicit policy decision before release.

## 5. Retrieval and geographic query design

### SOP search and citations

Resolve one evaluated active embedding space and embed the bounded query outside the DB transaction. Within a scoped search function: validate dimensions, match document locale/applicability, filter required source allowed_uses + approved/published/current-review + no withdrawal/content erasure, then rank cosine similarity and lexical relevance. Return only top bounded chunks with document ID/key/version/locale/title, publisher/source reference, section and stable citation identifier. A score is not medical confidence.

Start with exact vector search for small corpora; compare an approximate index against that baseline before selecting HNSW. Use dimension-specific model partitions or a fixed-dimension model-filtered expression index only after selecting the actual model and verifying pgvector version/index limits. Never create an untyped mixed-dimension ANN index or combine scores from incompatible spaces. Urdu tokenization and cross-language retrieval need real evaluation; do not silently apply English stemming to Urdu. [Supabase vector indexes](https://supabase.com/docs/guides/ai/vector-indexes).

Withdrawal/expiry is a query-time guard, not a job that may run late. A later recheck before answer delivery prevents stale publication use. Saved citations FK to immutable chunks; source withdrawal preserves minimal attribution with an unavailable/withdrawn indication, not continued use of withdrawn instructions. Unsaved/public chat stores no transcript/citation history in these tables.

### Nearby discovery

Use private SRID 4326 geography points, finite accuracy/time checks and an indexed responder-radius filter; order candidates by actual metres and deterministic responder ID, then apply consent, freshness, category and capacity checks. The origin comes from the authorized request-location row, never unrestricted caller-supplied scans. Return IDs/coarse buckets only. Recheck eligibility at acceptance.

Hospital locations are public facility facts, not private requester points. Label computed distance as straight-line unless a genuine routing service supplies travel distance. No routing/facility provider is assumed configured. PostGIS is only a proposed prerequisite, not an enabled extension. [Supabase PostGIS](https://supabase.com/docs/guides/database/extensions/postgis).

## 6. Index and performance policy

The dictionary lists table-specific indexes. PK/unique constraints already create indexes. Use a reverse FK index when the FK is not a leading key of an existing suitable index; skip it only with measured evidence that the table is small/static and delete checks remain safe. A status-filtered partial index does not cover FK checks over excluded history; a partial FK index WHERE the FK IS NOT NULL can cover all relevant FK values. Special NULL-target partial indexes avoid indexing all empty moderation references.

- Request ownership/time composites support own-history and active assignment queries; partial OPEN expiry supports worker scans without full-table scans.
- Dispatch recipient/state/expiry and wave/rank indexes support invitation feeds and ordered delivery, not unrestricted geographic browsing.
- GiST responder/hospital points support radius queries. Avoid predicates involving `now()` in partial index definitions; freshness is a query-time filter.
- GIN lexical tokens support selected language search. Public blog queries must still join current approved pointer and visibility; a status index alone is not access control.
- Chat owner/time and ordered message keys support bounded history. Citation/source FKs support referential retention.
- Lease/deletion/window expiry indexes support bounded workers. Use keyset pagination and EXPLAIN on the actual test dataset, not speculative indexes on every state/boolean/JSON field.
- New hot indexes may need concurrent builds on existing populated tables; such builds are planned outside a transaction and verified for validity. No index is built here.

## 7. Lifecycle, deletes and retention

Default FK delete is RESTRICT. Explicit target overrides for later DDL:

| Parent removal | Child behavior |
| --- | --- |
| auth.users -> profiles | RESTRICT; run controlled account-erasure workflow first. No automatic account deletion while requests/roles/reviews require identity |
| requests | CASCADE request_private_details, help_request_locations, help_request_events, request_dispatch_waves and responder_dispatches; cancel jobs first, then CASCADE request-scoped outbox rows. operation_idempotency.result_request_id becomes NULL/tombstoned before deletion |
| profiles | CASCADE private bookmarks, reactions, notification subscriptions, saved chat sessions and own idempotency records. NULL historical actor/reviewer pointers only through approved erasure after pending work is resolved; active requester/responder/grant relationships RESTRICT |
| responder_profiles | CASCADE its availability and latest location; verifications/dispatches RESTRICT until retention/history obligations are resolved |
| chat_sessions / chat_messages | CASCADE messages then citations |
| sop_documents / sop_chunks | Citation FKs prevent deletion of referenced chunks; controlled retention deletes embeddings before unreferenced chunks, then document rows. Rights-driven content erasure may tombstone a referenced chunk while preserving permitted citation metadata. No blanket source cascade |
| safety_checklists / versions | RESTRICT until version/item/review dependencies handled explicitly; published revisions archived, not overwritten |
| blog_posts / versions | No routine hard delete of published/reported content. Private unsubmitted drafts may be discarded through a function after checking incoming FKs. Bookmarks/reactions CASCADE only on approved final post purge |
| media_assets | Incoming attachment FK RESTRICT; unlink or NULL optional attachment fields transactionally before final metadata deletion. Delete actual object through Storage API, not raw storage.objects SQL |
| moderation_actions | Typed targets RESTRICT while decisions are retained. Purge minimized decision rows at approved deadline before hard-deleting target; audit_events may independently survive to their own deadline |
| data_sources, jurisdictions, categories, policy/embedding registries | RESTRICT while referenced; retire/disable rather than delete |

For nullable historical profile FKs, the planned override is SET NULL after the account-erasure workflow proves the reference is historical. Because FK actions themselves cannot distinguish active from historical rows, the workflow and constraints must block premature account removal. Keep the existing assigned_responder_id -> auth.users behavior until requests referencing that identity have been safely retained/purged; never automatically null an active owner.

If a reviewer is being erased, an active approval that requires a reviewer cannot simply have its reviewer FK nulled. Archive/restrict the affected approval or obtain a genuine replacement review first; do not synthesize a substitute reviewer or weaken the publication constraint. Current clinical/source/policy/facility approvals may therefore block final identity deletion pending the approved erasure procedure. Controlled content erasure is a documented privacy/licence exception to immutability, not permission to edit published instructions.

**Retention periods below are Mini-task 1 proposals requiring project-owner/privacy/legal approval, not invented legal requirements or active settings.**

| Data | Planned rule / unresolved aspect |
| --- | --- |
| STT/TTS transient objects | Delete after processing, at most one hour; public speech preferably streams without persistent object/history |
| Help audio | Delete within 24 hours of terminal state; unconfirmed draft expires at two hours |
| Exact incident location | Assignee access ends at terminal transition; creator access limited by retention; physically delete within 24 hours after closure |
| Responder point | Match only within approved freshness (proposed 15 minutes); off-duty/withdrawn consent revokes matching immediately; delete within 24 hours |
| Saved chat | No default persistence; explicitly saved authenticated history expires after proposed 30 days |
| Request metadata/events | Proposed 90 days after closure; transcript/description minimized or erased earlier under approved health-text policy; precise/audio fields never enter events |
| Moderation/security audit | Proposed 180 days, minimized metadata; pending reports/verification evidence may require separately approved limits |
| Blog posts/revisions, reports, bookmarks, optional reactions | No numerical period was approved in Mini-task 1. Archive/hide on policy/account request; exact published/draft/rejected/report retention and purge grace require project-owner approval before release |
| Verification evidence / optional media / notification endpoint | No approved duration yet; purpose-limited deletion on revocation/replacement plus owner-approved maximum needed |
| Quota/idempotency/outbox | Keep only approved replay/abuse/diagnostic window; durations not approved. Replay lifetime must cover retries without resurrecting deleted requests; completed job metadata may be reduced to dedupe tombstones |
| Backups, external providers, holds | Actual maximum retention, deletion procedure and hold authority unresolved; do not promise immediate erasure or invent compliance obligations |

Terminal access denial is synchronous and independent of cleanup availability. Outbox jobs persist deletion retries, recording a normalized failure without object paths/health text in audit. Mark media deletion_pending, retry Storage deletion idempotently, then mark deleted/unlink references; do not claim a PostgreSQL transaction can atomically delete remote Storage objects. Account erasure must reconcile own active requests, assignments, pending reviews, private media and retained attribution before removing Auth/profile rows.

## 8. Discrepancies with existing code and Mini-task 1 clarifications

| Difference | Explicit design treatment |
| --- | --- |
| Token-owned anonymous legacy requests versus target authenticated requester | Preserve legacy behavior and IDs; add requester_id only with verified ownership proof; new community creation requires identity |
| Existing provider role versus community/verified responder capabilities | Controlled review/mapping; do not manufacture training or convert all providers into responders |
| Existing broad provider GET/dashboard versus scoped detail access | New read functions return creator/assignee/invitation projections; restrict old endpoints before community rows become visible. This is a required privacy change, not unrelated refactoring |
| Existing status strings and no on-the-way/expiry | Preserve values/old transitions; add new states only through versioned staged contracts |
| Architecture says request/history timestamps but code does not record accepted/resolved times | Keep legacy unknown times NULL; future transitions populate accurate fields; import event explicitly states unknown history |
| Architecture mentions immutable SOP revisions without table choice | Choose sop_documents as one locale/version edition; no separate sop_document_versions table |
| Architecture requires blog revision approval; task lists blog_posts states | Split stable blog_posts visibility from blog_post_versions review state; flagged is a moderation visibility overlay, not a clinical/publication approval |
| Architecture public chat versus private saved chat | Public/default sessions are transient; DB chat tables only hold explicitly saved authenticated history |
| Exact location hidden before acceptance and broad health reads in old code | Separate private tables and scoped media access; do not rely on hiding UI or table RLS with service-role bypass |
| Existing raw private storage path called audio_url | Retain legacy naming for compatibility; new media manifest stores bucket/path, responses issue short-lived authorized URL only |

No original architecture document is overwritten. The above refines physical modeling and makes existing implementation gaps explicit. Retention values, unresolved providers and proposal-PDF reconciliation remain open as Mini-task 1 stated.

## 9. Decision status

**Confirmed from repository:** one request table contract; existing ownership function/constraints and private-bucket SQL; no generated DB type or declared spatial/vector extensions; old provider/legacy token patterns; architecture's monolith/Supabase and safety boundaries.

**Proposed design decisions:** the 41-table catalogue, canonical requests reuse, typed immutable content revisions, private geography/media manifest, default-deny raw tables with scoped functions, durable waves/outbox, text-state checks, normalized FK relationships and optional reactions/notification registration.

**Unresolved technical decisions:** actual hosted catalog/extensions/versions, embedding space/dimensions, lexical strategy, facility licence/cache terms, notification transport/encryption-key management, qualified reviewers, clinical taxonomy, practical capacity/concurrency policy and generated API types.

**Project-owner approval required:** PDF reconciliation; legacy provider/creator mapping and credential sunset; training eligibility; jurisdiction/contact verification; retention/backup/holds and account erasure; quotas/wave defaults; anonymous blog display policy, optional reactions, public media reuse, moderation appeals and operational budgets. No existing row is assigned clinical approval or a responder qualification by this design.

