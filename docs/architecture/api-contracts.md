# API contracts

Status: **design only**; no target endpoint below is implemented by this task. Prepared 2 December 2026 against local main plus existing uncommitted work. The authoritative database input remains [41 tables / 433 columns / 83 FKs](database-design.md); no schema or previous document is modified.

Read with [error catalogue](api-error-catalog.md), [security rules](api-security-rules.md) and [Realtime contracts](api-realtime-contracts.md). Cross-checks use [requirements](product-requirements.md), [architecture](system-architecture.md), [modules](module-responsibilities.md), [workflows](user-workflows.md), [roles](roles-and-permissions.md), [technical decisions](technical-decisions.md), [dependencies](implementation-dependencies.md), [ERD](database-erd.md), [RLS matrix](rls-access-matrix.md), [Storage](storage-design.md) and [migration plan](database-migration-plan.md).

## 1. Evidence, versioning and counting

All `/api/v1` and `/api/internal/v1` routes in this catalogue are **new target contracts**, even where existing functions can be reused. No hosted Supabase, PostGIS, pgvector, maps, speech or notification service is claimed configured/tested. Documentation-supported capability is not integration evidence.

Existing source routes inspected: GET /api/auth/provider; POST /api/requests; GET /api/requests/dashboard; GET/PATCH/DELETE /api/requests/[id]; POST /api/transcribe; POST /api/demo-request; GET /api/demo-audio. These are **nine existing method/path operations** and are excluded from the target count. No application server-action implementation was found. Existing client/server helpers, provider adapters, validation/error patterns and local/live test harnesses were inspected; no test, provider call, SQL or hosted connection was executed here.

Existing behavior includes Supabase provider login/getUser checks, HMAC draft tokens, SHA-256 requester credentials, private audio paths/signing, Balti HF transcription, Groq structured intent and row-locked legacy ownership. The local test suite previously passed with embedded PostgreSQL and isolated external boundaries; this does not verify hosted policies or real speech/browser behavior.

Keep unversioned contracts unchanged until an explicit compatible implementation/cutover. Do not automatically alias a v1 route to a weaker legacy handler. Preserve `requests` as canonical, `pending` as OPEN and legacy ownership behavior; new community rows use verified requester identity, current responder eligibility and scoped reads. Old anonymous creation cannot become a permanent v1 authentication bypass. No /help_requests replacement table or route entity is introduced.

This catalogue has **110 target method/path contracts**, including conditional optional features and worker-only operations. Parameterized review routes count once per HTTP method/path, not once per kind. SDK refresh/password recovery/verification callbacks, unsupported completion history and existing legacy operations are not additional target endpoints.

| Module | Endpoint count |
| --- | ---: |
| A. Authentication, profiles and responder management | 17 |
| B. First-aid assistant, saved chat, speech and public reference data | 11 |
| C. Community help requests and dispatch receipts | 18 |
| D. Hospital finder and directions | 3 |
| E. Pre-work safety checklists | 5 |
| F. Community blogs | 16 |
| G. Administration, knowledge governance and moderation | 31 |
| H. Shared private media | 4 |
| I. Internal geographic matching, dispatch and durable jobs | 5 |

## 2. Common HTTP and session conventions

### Authentication and sessions

- TLS in deployed environments. User routes require `Authorization: Bearer <Supabase-user-access-token>`; verify session with Supabase and current DB account/grants, not a client role claim or only cached frontend session.
- Public routes may omit auth. If a bearer token is supplied but invalid, reject 401 rather than silently downgrade a sensitive request to public identity.
- A01-A03 are proposed thin application adapters to **Supabase Auth**, not a duplicate identity/password system. Signup may require provider confirmation and returns no fabricated session. Sign-in returns only the user's own token pair, never service/provider keys. The client adopts it through the existing Supabase SDK session mechanism. Recovery, refresh, confirmation and redirect handling remain supported Supabase SDK flows with allowlisted redirects; they are not custom credential tables.
- Existing direct SDK login may remain during migration. Application-wrapper quotas do not secure public Auth APIs by themselves: separately validate Supabase Auth's own limits/anti-abuse settings before claiming protection against direct calls.
- Sign-out clears local credentials and requests the declared provider scope. Access JWTs may remain valid until expiry; the schema has no per-session revocation registry. Current DB suspension/grant revocation still gates authorization. Immediate all-access-token logout revocation is not promised. [Supabase signUp](https://supabase.com/docs/reference/javascript/auth-signup), [password sign-in](https://supabase.com/docs/reference/javascript/auth-signinwithpassword), [signOut](https://supabase.com/docs/reference/javascript/auth-signout).
- Workers use separate validated scheduler/worker attestation with explicit job/kind scope; a user/admin bearer token never authorizes internal routes. The attestation mechanism is an unresolved deployment decision; no secret or environment is provisioned here.
- Bearer authentication is the normative target, consistent with existing clients. Introducing cookie-based auth later requires a separate CSRF/origin/SameSite design, not an undocumented switch. Never accept auth in query strings.

### Wire formats, validation and time

JSON requests use application/json; multipart is explicit. Reject unknown properties and client-supplied actor, owner, role, approval, moderation, assignee and timestamp authority fields unless the endpoint explicitly authorizes a narrowly defined administrative target. Proposed general JSON ceiling: 64 KiB; larger media follows bucket/stream bounds. Bounds are contract recommendations requiring implementation validation, not installed middleware.

Unless an entry says optional/nullable/derived, the keys in its body example are required. PATCH requires at least one allowlisted field; omitted differs from explicit null. Strings are Unicode and length-limited; enums are exact lowercase allowlists. UUID path/foreign IDs must be valid UUID strings. Do not trim/change a password or normalize clinical text in ways that change its meaning. Media descriptor JSON in B07/H01 illustrates multipart field values only: send an actual binary file part, never a JSON file placeholder or URL.

Timestamps use RFC 3339 UTC with Z; servers set created/review/accept/resolve/consent times. Clients may submit observed_at for location but server bounds its age/skew. UI uses the user's locale/timezone (client context Asia/Karachi); storage and API ordering remain UTC. UUIDs are opaque. PostgreSQL bigint `version`, `sequence` and `request_version` serialize as nonnegative decimal **strings**; ordinary bounded integer edition/ordinal/generation fields remain JSON numbers.

Coordinates are explicit latitude/longitude numbers (latitude -90..90, longitude -180..180), finite accuracy_m >=0; server maps to PostGIS longitude/latitude order. Geo search sends sensitive origin in POST body, never query, cursor, event or log. Distance unit is metres; straight-line distance is labeled, never travel time or ETA. Coarse invitations expose a stable area code/bucket only. Review expiry/freshness/access expiry applies during reads even if cleanup jobs are late.

### Success, failure and conditional writes

Target v1 uses one envelope `{success:true,data,meta}`; errors preserve `success:false,error,code` with safe details and request_id. This is an explicitly **new versioned** envelope, not a change to existing `{success,request}` clients. All JSON successes below are examples of intended results after implementation/prerequisites, not real records. Meta request_id is an opaque correlation UUID; ETags/cursors/signed URLs/derived flags are wire metadata, not invented database columns.

```json
{"success":true,"data":{"request":{"id":"10000000-0000-4000-8000-000000000010","status":"pending","version":"1"}},"meta":{"request_id":"10000000-0000-4000-8000-000000000090"}}
```

```json
{"success":false,"error":"Request is no longer open.","code":"request_not_open","details":[],"request_id":"10000000-0000-4000-8000-000000000090"}
```

GET/DELETE have **no request body**; documented JSON null is a notation for no body, not an instruction to send literal null. Successful deletion/revocation uses a JSON receipt rather than silently implying physical erasure; accepted background work uses 202 with actual persisted queued/pending state.

Require strong If-Match ETags where specified. Request ETags derive from ID + requests.version; content/profile ETags derive from the server's full approved representation and updated_at/version/content fingerprint. Recheck under lock; missing precondition 428, stale If-Match 412. Body expected_request_version/ordinal/generation/attempts is an explicit optimistic token checked against actual stored state, not permission or ownership. Stale tokens use 409.

### Pagination, filters, sorting and caching

List endpoints default limit=20, maximum 100, except tighter worker/media limits. Cursor is opaque, tamper-evident, short-lived and bound to actor/scope/filters/sort. Use keyset ordering with a deterministic ID tie-breaker (ordinal for messages; sequence for request events). No offset, arbitrary DB column filters, SQL sort expressions, total counts or precise-location values hidden in a cursor.

A list returns `items` and `next_cursor` (null at end). Fixed small catalogues/items return items without cursor. Unknown filters/sorts fail 400; supported values are specified per endpoint. POST hospital search keeps its cursor/filter inputs in the body. Empty authorized results are 200 empty arrays; database/provider failures are not empty arrays.

Private/request/identity/media/transient AI responses use Cache-Control: private, no-store. Public published content may use a bounded cache only with current visibility/source/review invalidation; if freshness cannot be guaranteed, revalidate/no-store. Default no-store for generated/dynamic examples. Never cache tokens, precise location or private media links.

### Idempotency, quotas and audit

Required Idempotency-Key is a UUID on C01/C04/C06-C09/C13/C14. Scope by verified actor + operation including resource ID; canonical hash includes relevant input and precondition token. Atomically reserve/commit receipt with canonical requests row/event/outbox. Different input conflicts, in-progress returns 409 plus bounded retry advice. Dedupe lifetime is owner-approved policy, not a number invented here.

The database replay record stores only result_request_id/result_code, **not the original response**. Initial help success uses the shown mutation DTO. Same-key replay uses the tagged minimized receipt below, after reauthorization, with original success status; clients then fetch current scoped state. No cached transcript, coordinate, signed URL or stale request snapshot is replayed.

```json
{"success":true,"data":{"operation_receipt":{"request_id":"10000000-0000-4000-8000-000000000010","operation":"request_create","applied":true}},"meta":{"request_id":"10000000-0000-4000-8000-000000000090","replayed":true}}
```

Duplicate acceptance with a new key still conflicts. Expired/tombstoned replay does not recreate a case. PUT/DELETE desired-state relations can be naturally idempotent without replay records. Other POSTs have **no generic replay guarantee** because schema result storage is request-specific (DB-G02). Reject an unsupported Idempotency-Key with 400 idempotency_not_supported rather than pretend dedupe exists; do not automatically retry creation/paid-generation POSTs. Additional non-request dedupe requires an approved schema decision.

Rate classes: AUTH, READ, PUBLIC_READ, AI, SPEECH, HELP_WRITE, LOCATION_WRITE, GEO_SEARCH, CONTENT_WRITE, REPORT_WRITE, ADMIN, MEDIA and WORKER. Each resolves server-side to approved policy_versions/rate_limit_buckets and/or verified ingress/provider limits. Numeric budgets/windows/burst/cost limits are unresolved, not deployed defaults. Use shared atomic counters, keyed privacy-preserving principal digests and per-user/public/provider cost budgets; never raw IP/token keys in outputs. Reserve before costly work; provider charges may occur even if a later optimistic commit conflicts. No automatic refund/exactly-once-billing promise.

Limiter failure blocks costly/write work with 503 quota_unavailable. Static reviewed emergency instructions remain accessible; EMERGENCY_PUBLIC is a separately protected public read path with a bundled general instruction on quota/dependency failure. Workers additionally require current leases and ingress concurrency limits, not public AI quota. Audit normalized actor/action/resource/reason/correlation metadata; no passwords/session tokens, provider keys, exact points, transcripts, private notes/evidence or signed URLs in logs/errors.

### Media and signed access

H01/B07 use bounded multipart parsing, byte/type/duration verification and Storage-plan scanning. Only server selects bucket/object key/owner; attachment functions validate kind and parent. User PDF/image scanning and offline notification transport are conditional capabilities, not verified services.

Download URLs are issued only after current resource/manifest authorization; target TTL proposed 60 seconds, subject to approved policy and actual provider/browser validation. Preserve legacy five-minute behavior until a deliberate compatible change. No permanent public emergency audio or broad pre-signing. Issued URLs may remain usable until expiry; withdrawal cannot revoke a user's saved copy. Signed-upload token lifetimes are not assumed controllable; primary target is bounded server upload.

## 3. Response modes and typed contracts

### Q: First-aid answer

B01/B04 live answers return resolved locale, response_mode, text, citations, persisted and an optional short-lived speech_grant. Grounded responses require nonempty actual retrieval citations. Citations expose immutable document ID/key/version/locale, section/chunk ID, title, publisher and permitted source reference, never a fabricated URL/reviewer.

| User outcome | Persisted response_mode | Live-only fallback_reason | Behavior |
| --- | --- | --- | --- |
| Supported informational answer | grounded | null | Approved-source retrieval only, actual citations and grounded text |
| Red-flag emergency | emergency | null | Reviewed emergency escalation before LLM; no requirement to wait for retrieval/community matching |
| Low-confidence/weak/conflicting evidence | fallback | low_evidence or conflicting_sources | Reviewed safe fallback; no made-up source or model knowledge |
| Unsafe request (diagnosis, prescribing, dosage or hazardous unsupported procedure) | fallback | unsafe_request | Reviewed refusal/escalation; no diagnosis/prescription/dosage |
| Unsupported topic/task | fallback | unsupported_topic | Explain scope and appropriate professional option |
| Clarification needed | clarify | null | Reviewed minimal clarifying question; never suppress emergency escalation |
| Provider unavailable with reviewed fallback available | fallback | provider_unavailable | Honest fallback without claiming successful inference |

All are 200 valid safe-answer outcomes when reviewed text is available, not HTTP authorization errors. Malformed input, exhausted quota, missing required safety policy or inability to produce even a reviewed fallback uses the error catalogue. Emergency response does not automatically create/call/dispatch anything.

```json
{"success":true,"data":{"locale":"en","response_mode":"emergency","fallback_reason":null,"text":"[Reviewed jurisdiction-specific emergency instruction]","citations":[],"emergency":{"contact_id":"10000000-0000-4000-8000-000000000012","community_help_is_additional":true},"persisted":false},"meta":{"request_id":"10000000-0000-4000-8000-000000000090"}}
```

```json
{"success":true,"data":{"locale":"ur","response_mode":"fallback","fallback_reason":"low_evidence","text":"[Reviewed Urdu safe-fallback text]","citations":[],"persisted":false},"meta":{"request_id":"10000000-0000-4000-8000-000000000090"}}
```

```json
{"success":true,"data":{"locale":"en","response_mode":"fallback","fallback_reason":"unsafe_request","text":"[Reviewed refusal of diagnosis, prescribing or dosage advice]","citations":[],"persisted":false},"meta":{"request_id":"10000000-0000-4000-8000-000000000090"}}
```

Saved chat has response_mode but no fallback_reason/emergency-flag columns. Live DTO fields are not claimed persistent; saved history omits unavailable structured fields (DB-G04). Public/unsaved chat is transient; B02 creates only an explicitly saved authenticated session. Do not invent a persistent anonymous chat owner.

B08's speech_grant is signed derived protocol proof over approved text hash, locale, principal/public usage context, policy/source revisions and expiry. It contains no provider credential; client supplies exact displayed text and grant. It is **not one-use** without replay storage; quotas and expiry bound reuse. Signing/context mechanism and key provisioning are a deployment decision (DB-G10); no new DB column/table or environment value is added. Saved/private answers additionally require the same authenticated owner.

For B04, ordinary successful saved responses have persisted=true and save_status=confirmed after the transaction commits. A reviewed emergency answer must not be hidden by an optional history-write failure: return the safe emergency answer with persisted=false/save_status=not_saved only after confirmed rollback, or persisted=null/save_status=unconfirmed if a network failure leaves commit outcome unknown. message_id is the server-allocated attempted message ID, allowing an authorized fresh-history check; do not auto-retry the write or claim successful persistence. These are derived response metadata, not new columns. Other failed saved writes use the error catalogue and explicit reconciliation. The frontend keeps bundled emergency instructions available even if no response is received.

### R: Typed independent review

G05/G06/G07/G29 allowlisted kind values and distinct permissions:

| kind | Parent/target | Required capability | Decision/withdraw semantics |
| --- | --- | --- | --- |
| blog_version | blog_post_versions + blog_posts | Scoped moderator, never author | approve/reject pending_review; approve publishes and sets matching current pointer. No clinical status |
| sop_document | sop_documents + chunks/source | Qualified clinical_reviewer for decisions; knowledge_editor for own draft read/submit | approve/reject; approval requires future review_due_at, source rights and optional explicit publish boolean. Withdraw sets withdrawn_at, not content edits |
| checklist_version | safety_checklist_versions/items/source | Qualified clinical_reviewer for decisions; knowledge_editor for own draft read/submit | Same clinical edition guards; publishing may enable the parent task only under approved task-activation policy and actual approved applicable content |
| responder_profile | responder_profiles | responder_verifier; admin role grants separate | approve/reject application; withdraw suspends profile/matching. Approval does not create a privileged role grant |
| responder_verification | responder_verifications + evidence | responder_verifier, not applicant | approve requires future valid_until and genuine evidence/reference; reject/revoke preserves real review facts |

The G06 body example is the blog_version branch. Clinical approve body is `{"decision":"approve","review_due_at":"2027-01-01T09:00:00Z","publish":true,"reason_code":"<actual-independent-review>"}`; verification approve replaces review_due_at/publish with valid_until. Reject uses decision/reason only. Unsupported kind/field combinations are 400; missing prerequisite 409; wrong capability/self-review 403. G07 excludes blog_version (use G08 visibility). No arbitrary table name or client reviewer ID is accepted.

No review-assignment table exists for clinical editions/applications/verification. Recommendation: use explicit administrator-issued resource-scoped user_role_grants.scope_code for initial manual assignment, if approved. Do not treat reviewed_by as an assigned reviewer or assume a global moderator grant permits all private evidence. Until a real scope policy is selected, private review actions/reads fail closed (DB-G05). Report claiming is separately supported by actual assigned_moderator_id columns.

### P: Policy settings and derived fields

policy_versions.settings is validated against a fixed schema per policy_kind, never arbitrary executable JSON. Dispatch proposal keys are radii_m (strictly increasing positive metre integers), wave_timeout_seconds, max_open_seconds, max_recipients_per_wave, and an owner-approved active-assistance bound before activation. Retention keys map to the documented data categories in seconds; quota keys map to approved rate-class windows/bursts/budgets. Exact values and clinical safety-rule schema require owner/qualified review; unsupported settings fail validation. A draft can be registered, but unresolved active policy must not be enabled. Safety-policy independent-creator audit gap DB-G08 blocks its approval.

Derived wire fields include latitude/longitude from point, distance_m/bucket, permissions/eligibility, queue_time/basis, ETag, cursor, counts, ephemeral speech proof, all_items_checked, directions/download URL and public author display. They are not additional persisted columns. Input consent flags, upload descriptors, review decisions/reasons and expected-version controls map to explicit stored columns/events/audit or transient evaluation, not arbitrary JSON writes.

## 4. Endpoint catalogue

Every entry includes method/path, purpose, auth/capability, path/query parameters, body/success examples, errors/statuses, field validation, authorization, table mapping and rate/idempotency behavior. Global rules above are normative; endpoint rules tighten them. Unshown optional fields require an explicit rule, not client mass-assignment.

**Example safety:** IDs, account names, coordinates, source labels, times, phone examples and URLs below are illustrative independent fixtures/placeholders. They do not assert an actual hospital, SOP approval, responder qualification, external configuration or successful operation. Clinical/checklist text is intentionally placeholder reviewed text, not newly authored medical/procedural advice. No real secret is used.

## A. Authentication, profiles and responder management

### A01 POST /api/v1/auth/sign-up

| Contract item | Definition |
| --- | --- |
| Purpose | Register through Supabase Auth; do not create an application password store. |
| Implementation status | New target; not implemented or verified by this document. Reuse Supabase SDK/client configuration; registration is not implemented. |
| Authentication | Public |
| Required permission | No privileged role assignment |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 202 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 503 auth_provider_unavailable; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Email valid and <=254 characters; password meets configured Supabase policy and never logged; display_name 1..80; preferred_locale en/ur. Reject role/owner/status/verification fields. Bootstrap basic profile only after verified identity. Return generic registration receipt without account enumeration; confirmation and email delivery are not claimed from a generic receipt. Follow actual Supabase confirmation policy. |
| Authorization | No privileged role assignment. Published/public projection only; no private resource privilege. |
| Database tables | `auth.users`, `profiles`, `rate_limit_buckets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | AUTH; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example**

```json
{
  "email": "reader@example.invalid",
  "password": "<user-chosen-password>",
  "display_name": "Reader",
  "preferred_locale": "en"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "registration": "received",
    "session": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### A02 POST /api/v1/auth/sign-in

| Contract item | Definition |
| --- | --- |
| Purpose | Authenticate an existing account through Supabase Auth. |
| Implementation status | New target; not implemented or verified by this document. Reuse signInProvider/Supabase signInWithPassword, removing provider-only restriction in the new authorized flow. |
| Authentication | Public |
| Required permission | Valid Supabase identity |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 invalid_credentials; 503 auth_provider_unavailable; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No role selector grants rights; generic invalid-credentials error. Return the user's own session only over TLS/no-store; actual expiry comes from Supabase, example 3600 is not a configured guarantee. Never log credential/session bodies. |
| Authorization | Valid Supabase identity. Published/public projection only; no private resource privilege. |
| Database tables | `auth.users`, `profiles`, `user_role_grants`, `rate_limit_buckets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | AUTH; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example**

```json
{
  "email": "reader@example.invalid",
  "password": "<user-password>"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "user": {
      "id": "10000000-0000-4000-8000-000000000001",
      "email": "reader@example.invalid"
    },
    "session": {
      "access_token": "<user-session-access-token>",
      "refresh_token": "<user-session-refresh-token>",
      "token_type": "bearer",
      "expires_in": 3600
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### A03 POST /api/v1/auth/sign-out

| Contract item | Definition |
| --- | --- |
| Purpose | Request local Supabase session sign-out; browser clears its local session. |
| Implementation status | New target; not implemented or verified by this document. Reuse signOutProvider and Supabase Auth; no duplicate authentication. |
| Authentication | User |
| Required permission | Own session |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 503 auth_provider_unavailable; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Only scope=local in v1; delegate supported Supabase revocation. No claim that existing JWT access tokens are instantly revoked. On upstream failure return error and instruct client to clear local credentials; never report remote revocation as confirmed. |
| Authorization | Own session. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `auth.users`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | AUTH; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example**

```json
{
  "scope": "local"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "scope": "local",
    "refresh_revocation_requested": true,
    "access_token_revoked_immediately": false
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### A04 GET /api/v1/me

| Contract item | Definition |
| --- | --- |
| Purpose | Retrieve verified current identity with minimized profile state. |
| Implementation status | New target; not implemented or verified by this document. Reuse requireProvider identity-verification pattern, generalized for ordinary accounts. |
| Authentication | User |
| Required permission | Own identity |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Resolve identity via getUser/current DB state; no app_metadata/service credential dump. Missing profile bootstrap must be idempotent and grant no privileged roles. |
| Authorization | Own identity. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `auth.users`, `profiles`, `user_role_grants`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "user": {
      "id": "10000000-0000-4000-8000-000000000001",
      "email": "reader@example.invalid"
    },
    "profile": {
      "display_name": "Reader",
      "preferred_locale": "en",
      "account_status": "active"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### A05 GET /api/v1/me/profile

| Contract item | Definition |
| --- | --- |
| Purpose | Read own profile. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Own profile |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No arbitrary userId query; omit internal grant/review metadata. |
| Authorization | Own profile. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `profiles`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "profile": {
      "id": "10000000-0000-4000-8000-000000000001",
      "display_name": "Reader",
      "preferred_locale": "en",
      "avatar_asset_id": null,
      "consent_version": null,
      "updated_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### A06 PATCH /api/v1/me/profile

| Contract item | Definition |
| --- | --- |
| Purpose | Update own display/language or authorized avatar. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Own allowlisted profile fields |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 asset_not_ready; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match profile ETag; allow display_name, preferred_locale, avatar_asset_id only; avatar must be ready own user_media. Consent to a specific location operation is not inferred from this profile edit. |
| Authorization | Own allowlisted profile fields. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `profiles`, `media_assets`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "display_name": "Community reader",
  "preferred_locale": "ur"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "profile": {
      "id": "10000000-0000-4000-8000-000000000001",
      "display_name": "Community reader",
      "preferred_locale": "ur",
      "avatar_asset_id": null,
      "updated_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### A07 GET /api/v1/me/permissions

| Contract item | Definition |
| --- | --- |
| Purpose | Return current effective capabilities, scopes and expiry. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Own permissions |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Computed DTO, not client-settable roles; expire/revoke grants at read time and do not infer trained status from user metadata. |
| Authorization | Own permissions. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `profiles`, `user_role_grants`, `responder_profiles`, `responder_verifications`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "permissions": [
      {
        "capability": "requester",
        "scope_code": "own",
        "expires_at": null
      },
      {
        "capability": "contributor",
        "scope_code": "own",
        "expires_at": null
      }
    ],
    "responder_eligible": false
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### A08 POST /api/v1/me/responder-profile

| Contract item | Definition |
| --- | --- |
| Purpose | Submit own responder application without approving it. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Own application |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 resource_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Reject profile_id/approved_by/approved_at/status/grant inputs; duplicate existing application conflicts rather than changing approval. |
| Authorization | Own application. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `responder_profiles`, `profiles`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example**

```json
{}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "responder_profile": {
      "profile_id": "10000000-0000-4000-8000-000000000001",
      "application_status": "pending",
      "applied_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### A09 GET /api/v1/me/responder-profile

| Contract item | Definition |
| --- | --- |
| Purpose | Read own application and eligibility summary. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Own responder profile |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No private evidence download links; no unrelated responder records. |
| Authorization | Own responder profile. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `responder_profiles`, `responder_verifications`, `responder_availability`, `user_role_grants`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "responder_profile": {
      "profile_id": "10000000-0000-4000-8000-000000000001",
      "application_status": "pending"
    },
    "eligible": false,
    "blocking_reasons": [
      "application_not_approved"
    ]
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### A10 POST /api/v1/me/responder-verifications

| Contract item | Definition |
| --- | --- |
| Purpose | Submit training evidence for a permitted capability. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Own existing responder application |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 asset_not_ready; 409 resource_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Capability from approved vocabulary; require own ready verification_evidence or bounded real credential_reference. No reviewer, approval, valid_until or verified badge input. Serialize on responder profile and reject an existing pending submission for the same capability; no missing pending-only unique index is assumed. |
| Authorization | Own existing responder application. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `responder_verifications`, `responder_profiles`, `media_assets`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example**

```json
{
  "capability": "<approved-training-capability-code>",
  "evidence_asset_id": "10000000-0000-4000-8000-000000000060",
  "credential_reference": null
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "verification": {
      "id": "10000000-0000-4000-8000-000000000070",
      "responder_id": "10000000-0000-4000-8000-000000000001",
      "status": "pending",
      "capability": "<approved-training-capability-code>",
      "submitted_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### A11 GET /api/v1/me/responder-verifications

| Contract item | Definition |
| --- | --- |
| Purpose | List own submitted verification records. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Own evidence metadata |
| Path parameters | None. |
| Query parameters | cursor optional; limit 1..100 default 20; status optional allowed verification status; sort=submitted_at_desc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Private evidence content requires separately authorized media link; list is own and paginated. |
| Authorization | Own evidence metadata. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `responder_verifications`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000070",
        "capability": "<approved-training-capability-code>",
        "status": "pending",
        "valid_until": null
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### A12 PUT /api/v1/me/responder-availability

| Contract item | Definition |
| --- | --- |
| Purpose | Set own bounded availability and capacity. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Approved responder with current grant |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 403 responder_ineligible; 428 precondition_required; 412 precondition_failed; 409 capacity_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Capacity integer within approved policy; expiry in future within approved maximum; require If-Match when existing. Lock responder serialization row; do not reduce below active assignments or silently cancel them. |
| Authorization | Approved responder with current grant. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `responder_availability`, `responder_profiles`, `user_role_grants`, `requests`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | HELP_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | PUT desired state is idempotent after reauthorization; first creation uses If-None-Match: *, later writes If-Match. No generic replay record. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "available": true,
  "available_until": "2026-12-02T10:00:00Z",
  "max_active_requests": 1
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "availability": {
      "available": true,
      "available_until": "2026-12-02T10:00:00Z",
      "max_active_requests": 1,
      "updated_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### A13 PUT /api/v1/me/responder-location

| Contract item | Definition |
| --- | --- |
| Purpose | Store one consented latest responder point for matching. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Approved responder, current consent |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 403 responder_ineligible; 422 consent_required; 422 location_invalid; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Coordinates finite WGS84; observed_at not materially future-dated, accuracy nonnegative, supplied consent version current. Server sets consented_at/access/delete deadlines; no location history. Never echo point into events/logs. |
| Authorization | Approved responder, current consent. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `responder_locations`, `responder_profiles`, `responder_availability`, `policy_versions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | LOCATION_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | PUT replaces one own latest point; monotonic observed_at rejects stale updates. No generic replay receipt. |

**Request body example**

```json
{
  "latitude": 31.5,
  "longitude": 74.3,
  "accuracy_m": 25,
  "observed_at": "2026-12-02T08:59:50Z",
  "consent_version": "<current-location-policy>",
  "consented": true
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "location": {
      "observed_at": "2026-12-02T08:59:50Z",
      "accuracy_m": 25,
      "matching_enabled": true
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### A14 DELETE /api/v1/me/responder-location

| Contract item | Definition |
| --- | --- |
| Purpose | Revoke own location consent and stop matching. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Own responder location |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Disable matching synchronously; schedule actual purge independently. Existing assignment disposition is not silently changed; DB-G06 business exception applies. |
| Authorization | Own responder location. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `responder_locations`, `responder_availability`, `outbox_jobs`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | LOCATION_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Desired revocation is idempotent; missing own point returns the same safe receipt. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "matching_enabled": false,
    "deletion_scheduled": true
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### A15 POST /api/v1/me/notification-subscriptions

| Contract item | Definition |
| --- | --- |
| Purpose | Register an own optional real notification transport. |
| Implementation status | Conditional new target; optional feature disabled until actual provider/product prerequisites pass. New target endpoint; not present or verified. |
| Authentication | User |
| Required permission | Own identity, selected enabled transport and consent |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 501 feature_not_enabled; 422 consent_required; 503 service_configuration_missing; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Conditional contract: transport/endpoint schema must be selected and documented before activation; until then feature_not_enabled. Validate <=8 KiB provider-defined subscription, endpoint destination allowlist and consent; encrypt endpoint material server-side and store only hash/ciphertext. No arbitrary callback or plaintext endpoint echo. |
| Authorization | Own identity, selected enabled transport and consent. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `notification_subscriptions`, `rate_limit_buckets`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay record; apply stated resource/lease guards. |

**Request body example**

```json
{
  "channel": "<selected-transport>",
  "subscription": {},
  "consent_version": "<current-notification-policy>",
  "consented": true
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "subscription": {
      "id": "10000000-0000-4000-8000-000000000071",
      "channel": "<selected-transport>",
      "enabled": true
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### A16 GET /api/v1/me/notification-subscriptions

| Contract item | Definition |
| --- | --- |
| Purpose | List own minimized optional registrations. |
| Implementation status | Conditional new target; optional feature disabled until actual provider/product prerequisites pass. New target endpoint; not present or verified. |
| Authentication | User |
| Required permission | Own notification registrations |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 501 feature_not_enabled; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Conditional selected transport only; no decrypted endpoint, push secret or token. Empty real registrations is distinct from feature_not_enabled. |
| Authorization | Own notification registrations. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `notification_subscriptions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay record; apply stated resource/lease guards. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": []
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### A17 DELETE /api/v1/me/notification-subscriptions/{subscriptionId}

| Contract item | Definition |
| --- | --- |
| Purpose | Disable/delete own optional registration. |
| Implementation status | Conditional new target; optional feature disabled until actual provider/product prerequisites pass. New target endpoint; not present or verified. |
| Authentication | User |
| Required permission | Own registration |
| Path parameters | subscriptionId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 501 feature_not_enabled; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No cross-user removal; purge encrypted subscription under approved lifecycle; disabling new delivery does not falsely cancel an already sent transport message. |
| Authorization | Own registration. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `notification_subscriptions`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | DELETE desired own registration is idempotent. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "removed": true
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

## B. First-aid assistant, saved chat, speech and public reference data

### B01 POST /api/v1/assistant/questions

| Contract item | Definition |
| --- | --- |
| Purpose | Answer a transient public/user question after rules and approved retrieval. |
| Implementation status | New target; not implemented or verified by this document. Reuse Groq SDK/deadlines and input/audio primitives; RAG/safety/chat are new. |
| Authentication | Public or User |
| Required permission | Public/user AI quota |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 422 unsupported_locale; 503 ai_unavailable; 503 safety_configuration_unavailable; 401 session_expired; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Question 1..4000 characters; bounded recent context <=8 turns/16000 characters; locale en/ur/auto with supported resolved locale returned. Treat submitted prior assistant turns as untrusted. Red flags before LLM; no diagnosis, prescribing or medication dosage; cite only retrieved approved current sources. No saved history or help creation. |
| Authorization | Public/user AI quota. Public capability never widens private-object access; any owner-bound operation requires the matching user. |
| Database tables | `sop_documents`, `sop_chunks`, `sop_chunk_embeddings`, `embedding_models`, `data_sources`, `policy_versions`, `emergency_contacts`, `rate_limit_buckets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | AI; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No automatic paid-call retry or exactly-once guarantee; schema lacks generic response replay. Explicit retry may consume quota again. |

**Request body example**

```json
{
  "question": "Where can I find approved first-aid information?",
  "locale": "en",
  "jurisdiction_id": "10000000-0000-4000-8000-000000000013",
  "context": []
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "response_mode": "grounded",
    "fallback_reason": null,
    "text": "[Illustrative source-grounded answer; not clinical instructions]",
    "citations": [
      {
        "document_id": "10000000-0000-4000-8000-000000000030",
        "document_key": "fixture-sop",
        "version": 1,
        "locale": "en",
        "chunk_id": "10000000-0000-4000-8000-000000000031",
        "section_reference": "section-1",
        "title": "[Approved source title fixture]",
        "publisher": "[Source publisher fixture]",
        "source_reference": "https://example.invalid/source"
      }
    ],
    "speech_grant": "<short-lived-approved-text-grant>",
    "persisted": false,
    "locale": "en"
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### B02 POST /api/v1/chat-sessions

| Contract item | Definition |
| --- | --- |
| Purpose | Create explicitly saved authenticated chat session. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Own save consent |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 422 consent_required; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | save_history must be true; default/public transient chats do not create DB rows. Expiry uses approved retention, example 30 days is proposed not active configuration. No arbitrary owner_id. |
| Authorization | Own save consent. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `chat_sessions`, `profiles`, `policy_versions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example**

```json
{
  "locale": "en",
  "save_history": true
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "session": {
      "id": "10000000-0000-4000-8000-000000000020",
      "locale": "en",
      "saved_at": "2026-12-02T09:00:00Z",
      "expires_at": "2027-01-01T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### B03 GET /api/v1/me/chat-sessions

| Contract item | Definition |
| --- | --- |
| Purpose | List own nonexpired saved sessions. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Own saved history |
| Path parameters | None. |
| Query parameters | cursor optional; limit 1..100 default 20; locale optional en/ur; sort=created_at_desc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No public/transient sessions, titles or summaries invented as DB columns. |
| Authorization | Own saved history. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `chat_sessions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000020",
        "locale": "en",
        "saved_at": "2026-12-02T09:00:00Z",
        "expires_at": "2027-01-01T09:00:00Z"
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### B04 POST /api/v1/chat-sessions/{sessionId}/messages

| Contract item | Definition |
| --- | --- |
| Purpose | Generate and append a saved user/assistant exchange. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Own nonexpired saved session |
| Path parameters | sessionId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 version_conflict; 410 resource_expired; 503 ai_unavailable; 503 safety_configuration_unavailable; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Expected ordinal is null for empty session or nonnegative integer. Reuse B01 safety rules with server-read history. Generate outside transaction; lock session and recheck ordinal/expiry before atomically appending user, assistant and citations. Concurrent stale append conflicts; no held DB lock during provider call. |
| Authorization | Own nonexpired saved session. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `chat_sessions`, `chat_messages`, `chat_message_citations`, `sop_documents`, `sop_chunks`, `sop_chunk_embeddings`, `embedding_models`, `data_sources`, `policy_versions`, `rate_limit_buckets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | AI; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Optimistic ordinal prevents duplicate commits on retry; no exactly-once billing/response replay. DB-G02/DB-G04 schema limits apply. |

**Request body example**

```json
{
  "question": "Where can I find approved first-aid information?",
  "expected_last_ordinal": null
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "answer": {
      "response_mode": "grounded",
      "fallback_reason": null,
      "text": "[Illustrative source-grounded answer; not clinical instructions]",
      "citations": [
        {
          "document_id": "10000000-0000-4000-8000-000000000030",
          "document_key": "fixture-sop",
          "version": 1,
          "locale": "en",
          "chunk_id": "10000000-0000-4000-8000-000000000031",
          "section_reference": "section-1",
          "title": "[Approved source title fixture]",
          "publisher": "[Source publisher fixture]",
          "source_reference": "https://example.invalid/source"
        }
      ],
      "speech_grant": "<short-lived-approved-text-grant>",
      "persisted": true,
      "save_status": "confirmed",
      "message_id": "10000000-0000-4000-8000-000000000021",
      "ordinal": 1,
      "locale": "en"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### B05 GET /api/v1/chat-sessions/{sessionId}/messages

| Contract item | Definition |
| --- | --- |
| Purpose | Read own saved messages and valid citation metadata. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Own nonexpired session |
| Path parameters | sessionId: UUID |
| Query parameters | cursor optional; limit 1..100 default 20; sort=ordinal_asc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 410 resource_expired; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Order by ordinal ascending; source withdrawals yield unavailable attribution, not newly served erased instructions. Saved machine-readable fallback_reason is not in schema and is omitted (DB-G04). |
| Authorization | Own nonexpired session. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `chat_sessions`, `chat_messages`, `chat_message_citations`, `sop_chunks`, `sop_documents`, `data_sources`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000021",
        "ordinal": 1,
        "speaker": "assistant",
        "content": "[Previously saved answer fixture]",
        "locale": "en",
        "response_mode": "grounded",
        "citations": [
          {
            "document_id": "10000000-0000-4000-8000-000000000030",
            "document_key": "fixture-sop",
            "version": 1,
            "locale": "en",
            "chunk_id": "10000000-0000-4000-8000-000000000031",
            "section_reference": "section-1",
            "title": "[Approved source title fixture]",
            "publisher": "[Source publisher fixture]",
            "source_reference": "https://example.invalid/source"
          }
        ]
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### B06 DELETE /api/v1/chat-sessions/{sessionId}

| Contract item | Definition |
| --- | --- |
| Purpose | Delete own saved session and cascade its messages/citations. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | User |
| Required permission | Own saved session |
| Path parameters | sessionId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No other user's session; repeat authorized deletion returns safe receipt; no restore/persistence promise for transient chat. |
| Authorization | Own saved session. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `chat_sessions`, `chat_messages`, `chat_message_citations`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | DELETE desired state, not generic replay; inaccessible IDs still return non-enumerating not-found. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "deleted": true
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### B07 POST /api/v1/speech/transcriptions

| Contract item | Definition |
| --- | --- |
| Purpose | Transcribe bounded real Urdu/English audio without fabricated fallback. |
| Implementation status | New target; not implemented or verified by this document. Reuse /api/transcribe adapter/validation and recording controls; target bilingual service/failure policy is new. |
| Authentication | Public or User |
| Required permission | Public/user speech quota |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 422 audio_invalid; 413 payload_too_large; 415 unsupported_media_type; 503 speech_unavailable; 422 empty_transcript; 422 consent_required; 401 session_expired; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Actual wire is multipart/form-data, not this descriptor JSON. Supported audio bytes <=4 MiB / <=60 seconds, MIME/decode checks, no URL ingestion, consent required. Provider metadata may justify uncertainty; never fabricate confidence. Run red-flag checks when transcript is used for guidance; transcript is not itself medical advice. Apply reviewed red-flag rules to available transcription before correction; flagged/uncertain returns reviewed escalation signal, unavailable rules returns status=unavailable rather than a false negative. Not flagged is not a clinical clearance; B01 reruns safety on corrected text. jurisdiction_id optional for scoped contact selection. |
| Authorization | Public/user speech quota. Public capability never widens private-object access; any owner-bound operation requires the matching user. |
| Database tables | `rate_limit_buckets`, `media_assets`, `policy_versions`, `emergency_contacts`, `data_sources`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | SPEECH; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example (multipart descriptor, not JSON wire)**

```json
{
  "file": "<binary multipart audio part>",
  "locale": "ur",
  "consented": true,
  "jurisdiction_id": "10000000-0000-4000-8000-000000000013"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "transcript": "[Actual provider transcript fixture]",
    "locale": "ur",
    "confidence": null,
    "uncertainty": "unknown",
    "persisted": false,
    "emergency_signal": {
      "status": "not_flagged",
      "contact_id": null
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### B08 POST /api/v1/speech/synthesis

| Contract item | Definition |
| --- | --- |
| Purpose | Speak approved displayed output, not arbitrary submitted clinical text. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | Public or User |
| Required permission | Valid approved-text grant bound to same user/public usage context |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 503 speech_unavailable; 403 speech_grant_invalid; 410 resource_expired; 404 source_unavailable; 401 session_expired; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Verify grant signature, text hash, locale, owner/context, expiry and source/policy freshness. Signed transient grant is derived protocol data, not a DB session or provider key; replay is quota-limited, not promised one-use. Text-only fallback on voice unavailability; no silent translation. |
| Authorization | Valid approved-text grant bound to same user/public usage context. Public capability never widens private-object access; any owner-bound operation requires the matching user. |
| Database tables | `rate_limit_buckets`, `policy_versions`, `sop_documents`, `data_sources`, `media_assets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | SPEECH; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example**

```json
{
  "text": "[Illustrative source-grounded answer; not clinical instructions]",
  "locale": "en",
  "speech_grant": "<short-lived-approved-text-grant>"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "audio_url": "https://media.example.invalid/ephemeral-audio",
    "expires_at": "2026-12-02T09:01:00Z",
    "locale": "en",
    "persisted": false
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### B09 GET /api/v1/sop-documents/{documentId}

| Contract item | Definition |
| --- | --- |
| Purpose | Read published SOP edition and permitted citation sections. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | Public |
| Required permission | Published source rights/current review |
| Path parameters | documentId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 404 source_unavailable; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Immutable edition ID; filter withdrawn/expired/erased/source-disallowed content on every read. Citation access does not grant full source-file redistribution. |
| Authorization | Published source rights/current review. Published/public projection only; no private resource privilege. |
| Database tables | `sop_documents`, `sop_chunks`, `data_sources`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | PUBLIC_READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "document": {
      "id": "10000000-0000-4000-8000-000000000030",
      "document_key": "fixture-sop",
      "version": 1,
      "locale": "en",
      "title": "[Approved source title fixture]",
      "publisher": "[Source publisher fixture]",
      "source_reference": "https://example.invalid/source"
    },
    "sections": [
      {
        "chunk_id": "10000000-0000-4000-8000-000000000031",
        "section_reference": "section-1",
        "content": "[Permitted approved section fixture]"
      }
    ]
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### B10 GET /api/v1/emergency-contacts

| Contract item | Definition |
| --- | --- |
| Purpose | Return reviewed contacts for an explicit supported jurisdiction. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; underlying domain/API implementation required. |
| Authentication | Public |
| Required permission | Published jurisdictional contact configuration |
| Path parameters | None. |
| Query parameters | jurisdiction_id required UUID; locale required en/ur; no geographic coordinates in query. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 503 emergency_contacts_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | 1122 example is illustrative and not a universal-coverage claim. Unconfigured jurisdiction returns emergency_contacts_unavailable with safe general fallback, not invented phone data. No login required. |
| Authorization | Published jurisdictional contact configuration. Published/public projection only; no private resource privilege. |
| Database tables | `jurisdictions`, `emergency_contacts`, `data_sources`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | EMERGENCY_PUBLIC; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No Idempotency-Key replay support; reads are safe, and mutation retry behavior is specified here. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "contacts": [
      {
        "id": "10000000-0000-4000-8000-000000000012",
        "service_name": "[Verified local emergency service fixture]",
        "phone": "1122",
        "instruction": "[Reviewed jurisdiction-specific instruction fixture]"
      }
    ],
    "community_help_is_additional": true
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### B11 GET /api/v1/jurisdictions

| Contract item | Definition |
| --- | --- |
| Purpose | List enabled supported launch-area labels without private locations. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | Public |
| Required permission | Published enabled areas |
| Path parameters | None. |
| Query parameters | locale required en/ur. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Empty unconfigured list is not a promise of coverage. No polygons inferred from names/codes. |
| Authorization | Published enabled areas. Published/public projection only; no private resource privilege. |
| Database tables | `jurisdictions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | PUBLIC_READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": []
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

## C. Community help requests and dispatch receipts

### C01 POST /api/v1/requests

| Contract item | Definition |
| --- | --- |
| Purpose | Create and explicitly publish one authenticated community help request. |
| Implementation status | New target; not implemented or verified by this document. Reuse request persistence and private audio concepts; authenticated JSON/community transaction and dispatch are new. |
| Authentication | User |
| Required permission | Own requester identity |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 422 consent_required; 422 location_invalid; 422 category_not_dispatchable; 409 asset_not_ready; 400 idempotency_required; 409 idempotency_conflict; 409 operation_in_progress; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Description 1..2000; confirmed/consented true; finite validated point; enabled category/jurisdiction; owner, record_kind, coarse area, times/state and deadlines server-derived. New row pending, never help_requests duplicate table. Audio only ready own request_audio. Transaction persists details/location/event/idempotency/outbox; queued is not delivered. Professional-only category returns reviewed escalation and rejects community dispatch. |
| Authorization | Own requester identity. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `requests`, `request_private_details`, `help_request_locations`, `help_request_events`, `operation_idempotency`, `outbox_jobs`, `incident_categories`, `jurisdictions`, `media_assets`, `policy_versions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | HELP_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Required Idempotency-Key UUID; actor + operation (including request/dispatch ID) + canonical body hash. Store only canonical result_request_id/code; replay a minimized operation receipt, then GET fresh state. Never cache precise data or treat replay as a fresh transition. |

**Request body example**

```json
{
  "locale": "en",
  "category_id": "10000000-0000-4000-8000-000000000012",
  "jurisdiction_id": "10000000-0000-4000-8000-000000000013",
  "description": "I need supplementary community assistance.",
  "location": {
    "latitude": 31.5,
    "longitude": 74.3,
    "accuracy_m": 25,
    "address_text": null,
    "consent_version": "<current-location-policy>",
    "consented": true
  },
  "audio_asset_id": null,
  "confirmed": true
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "request": {
      "id": "10000000-0000-4000-8000-000000000010",
      "status": "pending",
      "locale": "en",
      "category_id": "10000000-0000-4000-8000-000000000012",
      "jurisdiction_id": "10000000-0000-4000-8000-000000000013",
      "coarse_area_code": "<server-derived-area-code>",
      "version": "1",
      "dispatch_generation": 0,
      "assigned_responder_id": null,
      "accepted_at": null,
      "resolved_at": null,
      "cancelled_at": null,
      "created_at": "2026-12-02T09:00:00Z"
    },
    "dispatch_queued": true,
    "community_help_is_additional": true
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### C02 GET /api/v1/requests/{requestId}

| Contract item | Definition |
| --- | --- |
| Purpose | Read a scoped request detail snapshot. |
| Implementation status | New target; not implemented or verified by this document. Reuse existing GET detail/client patterns; replace provider-wide reads before exposing community rows. |
| Authentication | User |
| Required permission | Creator or current authorized active assignee |
| Path parameters | requestId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 403 ownership_required; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No broad provider role. No exact coordinates here; C05 separately authorizes location. Full detail denied to unrelated/notified-only/terminal former assignee; only minimal own dispatch receipt remains. No hashes/raw object paths or automatically signed audio URLs. |
| Authorization | Creator or current authorized active assignee. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `requests`, `request_private_details`, `incident_categories`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "request": {
      "id": "10000000-0000-4000-8000-000000000010",
      "status": "pending",
      "locale": "en",
      "category_id": "10000000-0000-4000-8000-000000000012",
      "jurisdiction_id": "10000000-0000-4000-8000-000000000013",
      "coarse_area_code": "<server-derived-area-code>",
      "version": "1",
      "dispatch_generation": 0,
      "assigned_responder_id": null,
      "accepted_at": null,
      "resolved_at": null,
      "cancelled_at": null,
      "created_at": "2026-12-02T09:00:00Z",
      "description": "[Private requester description fixture]",
      "transcript": null,
      "audio_asset_id": null
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### C03 GET /api/v1/me/requests

| Contract item | Definition |
| --- | --- |
| Purpose | List own requester request summaries. |
| Implementation status | New target; not implemented or verified by this document. Reuse tracking UI; account-backed list/query is new. |
| Authentication | User |
| Required permission | Own requester_id |
| Path parameters | None. |
| Query parameters | cursor; limit 1..100 default 20; status optional allowed request state; sort=created_at_desc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Return only summary allowlist, no description/transcript/audio/point. Canonical stored status strings; do not return waiting_for_provider as a DB status. |
| Authorization | Own requester_id. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `requests`, `incident_categories`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000010",
        "status": "pending",
        "locale": "en",
        "category_id": "10000000-0000-4000-8000-000000000012",
        "jurisdiction_id": "10000000-0000-4000-8000-000000000013",
        "coarse_area_code": "<server-derived-area-code>",
        "version": "1",
        "dispatch_generation": 0,
        "assigned_responder_id": null,
        "accepted_at": null,
        "resolved_at": null,
        "cancelled_at": null,
        "created_at": "2026-12-02T09:00:00Z"
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### C04 PATCH /api/v1/requests/{requestId}

| Contract item | Definition |
| --- | --- |
| Purpose | Edit own OPEN description/category/location before assignment. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | User |
| Required permission | Creator of pending request |
| Path parameters | requestId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 request_not_open; 422 location_invalid; 422 consent_required; 400 idempotency_required; 409 idempotency_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match request ETag; allow description, category_id and a complete newly consented location object only. Unknown owner/status/assignee fields reject. Atomic edit increments version/generation, closes old invitations/waves and queues re-evaluation. No silent assigned-location change. |
| Authorization | Creator of pending request. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `requests`, `request_private_details`, `help_request_locations`, `help_request_events`, `operation_idempotency`, `outbox_jobs`, `responder_dispatches`, `request_dispatch_waves`, `incident_categories`, `policy_versions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | HELP_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Required Idempotency-Key UUID; actor + operation (including request/dispatch ID) + canonical body hash. Store only canonical result_request_id/code; replay a minimized operation receipt, then GET fresh state. Never cache precise data or treat replay as a fresh transition. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "description": "Updated private assistance description."
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "request": {
      "id": "10000000-0000-4000-8000-000000000010",
      "status": "pending",
      "locale": "en",
      "category_id": "10000000-0000-4000-8000-000000000012",
      "jurisdiction_id": "10000000-0000-4000-8000-000000000013",
      "coarse_area_code": "<server-derived-area-code>",
      "version": "2",
      "dispatch_generation": 1,
      "assigned_responder_id": null,
      "accepted_at": null,
      "resolved_at": null,
      "cancelled_at": null,
      "created_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### C05 GET /api/v1/requests/{requestId}/location

| Contract item | Definition |
| --- | --- |
| Purpose | Read exact incident location only after a current scoped access check. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | User |
| Required permission | Creator within retention or committed active eligible assignee |
| Path parameters | requestId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 403 location_access_denied; 410 resource_expired; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No invitation-only/moderator/admin access. Check current owner, active state, active-assistance expiry and consent; no-store; no URL/query coordinates. Point is an illustrative test coordinate, not a live incident. |
| Authorization | Creator within retention or committed active eligible assignee. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `requests`, `help_request_locations`, `profiles`, `user_role_grants`, `responder_profiles`, `responder_verifications`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "location": {
      "latitude": 31.5,
      "longitude": 74.3,
      "address_text": null,
      "accuracy_m": 25,
      "access_expires_at": "2026-12-02T10:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### C06 POST /api/v1/requests/{requestId}/cancel

| Contract item | Definition |
| --- | --- |
| Purpose | Perform the cancel lifecycle action atomically. |
| Implementation status | New target; not implemented or verified by this document. Reuse legacy lifecycle invariants/transaction logic; v1 identity/scoping/events are new. |
| Authentication | User |
| Required permission | Creator in allowed active state, or its assigned responder |
| Path parameters | requestId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 403 ownership_required; 409 invalid_transition; 400 idempotency_required; 409 idempotency_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match. Cancel only pending/accepted/clarification_requested/on_the_way; never completed/cancelled/expired. Retain any existing assignee rather than clearing it. Set only truthful corresponding timestamps, event/outbox and privacy deadlines.  |
| Authorization | Creator in allowed active state, or its assigned responder. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `requests`, `help_request_events`, `operation_idempotency`, `outbox_jobs`, `request_dispatch_waves`, `responder_dispatches`, `help_request_locations`, `media_assets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | HELP_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Required Idempotency-Key UUID; actor + operation (including request/dispatch ID) + canonical body hash. Store only canonical result_request_id/code; replay a minimized operation receipt, then GET fresh state. Never cache precise data or treat replay as a fresh transition. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "reason_code": "requester_cancelled"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "request": {
      "id": "10000000-0000-4000-8000-000000000010",
      "status": "cancelled",
      "locale": "en",
      "category_id": "10000000-0000-4000-8000-000000000012",
      "jurisdiction_id": "10000000-0000-4000-8000-000000000013",
      "coarse_area_code": "<server-derived-area-code>",
      "version": "3",
      "dispatch_generation": 0,
      "assigned_responder_id": null,
      "accepted_at": null,
      "resolved_at": null,
      "cancelled_at": "2026-12-02T09:00:00Z",
      "created_at": "2026-12-02T09:00:00Z",
      "closed_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### C07 POST /api/v1/requests/{requestId}/on-the-way

| Contract item | Definition |
| --- | --- |
| Purpose | Perform the on-the-way lifecycle action atomically. |
| Implementation status | New target; not implemented or verified by this document. New state and route; explicitly gated. |
| Authentication | User |
| Required permission | Current authorized assignee only |
| Path parameters | requestId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 403 ownership_required; 409 invalid_transition; 400 idempotency_required; 409 idempotency_conflict; 501 schema_support_missing; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match. Validate source-state table; requester cannot perform this action. Reason is a bounded approved code, never diagnosis or outcome free text. Set only truthful corresponding timestamps, event/outbox and privacy deadlines. New target state is gated until schema, RPC and UI support are verified. |
| Authorization | Current authorized assignee only. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `requests`, `help_request_events`, `operation_idempotency`, `outbox_jobs`, `request_dispatch_waves`, `responder_dispatches`, `help_request_locations`, `media_assets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | HELP_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Required Idempotency-Key UUID; actor + operation (including request/dispatch ID) + canonical body hash. Store only canonical result_request_id/code; replay a minimized operation receipt, then GET fresh state. Never cache precise data or treat replay as a fresh transition. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "reason_code": "responder_on_the_way"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "request": {
      "id": "10000000-0000-4000-8000-000000000010",
      "status": "on_the_way",
      "locale": "en",
      "category_id": "10000000-0000-4000-8000-000000000012",
      "jurisdiction_id": "10000000-0000-4000-8000-000000000013",
      "coarse_area_code": "<server-derived-area-code>",
      "version": "3",
      "dispatch_generation": 0,
      "assigned_responder_id": "10000000-0000-4000-8000-000000000002",
      "accepted_at": "2026-12-02T08:59:00Z",
      "resolved_at": null,
      "cancelled_at": null,
      "created_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### C08 POST /api/v1/requests/{requestId}/clarification

| Contract item | Definition |
| --- | --- |
| Purpose | Perform the clarification lifecycle action atomically. |
| Implementation status | New target; not implemented or verified by this document. Reuse legacy lifecycle invariants/transaction logic; v1 identity/scoping/events are new. |
| Authentication | User |
| Required permission | Current authorized assignee only |
| Path parameters | requestId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 403 ownership_required; 409 invalid_transition; 400 idempotency_required; 409 idempotency_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match. Validate source-state table; requester cannot perform this action. Reason is a bounded approved code, never diagnosis or outcome free text. Set only truthful corresponding timestamps, event/outbox and privacy deadlines.  |
| Authorization | Current authorized assignee only. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `requests`, `help_request_events`, `operation_idempotency`, `outbox_jobs`, `request_dispatch_waves`, `responder_dispatches`, `help_request_locations`, `media_assets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | HELP_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Required Idempotency-Key UUID; actor + operation (including request/dispatch ID) + canonical body hash. Store only canonical result_request_id/code; replay a minimized operation receipt, then GET fresh state. Never cache precise data or treat replay as a fresh transition. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "reason_code": "clarification_needed"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "request": {
      "id": "10000000-0000-4000-8000-000000000010",
      "status": "clarification_requested",
      "locale": "en",
      "category_id": "10000000-0000-4000-8000-000000000012",
      "jurisdiction_id": "10000000-0000-4000-8000-000000000013",
      "coarse_area_code": "<server-derived-area-code>",
      "version": "3",
      "dispatch_generation": 0,
      "assigned_responder_id": "10000000-0000-4000-8000-000000000002",
      "accepted_at": "2026-12-02T08:59:00Z",
      "resolved_at": null,
      "cancelled_at": null,
      "created_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### C09 POST /api/v1/requests/{requestId}/complete

| Contract item | Definition |
| --- | --- |
| Purpose | Perform the complete lifecycle action atomically. |
| Implementation status | New target; not implemented or verified by this document. Reuse legacy lifecycle invariants/transaction logic; v1 identity/scoping/events are new. |
| Authentication | User |
| Required permission | Current authorized assignee only |
| Path parameters | requestId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 403 ownership_required; 409 invalid_transition; 400 idempotency_required; 409 idempotency_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match. Validate source-state table; requester cannot perform this action. Reason is a bounded approved code, never diagnosis or outcome free text. Set only truthful corresponding timestamps, event/outbox and privacy deadlines.  |
| Authorization | Current authorized assignee only. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `requests`, `help_request_events`, `operation_idempotency`, `outbox_jobs`, `request_dispatch_waves`, `responder_dispatches`, `help_request_locations`, `media_assets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | HELP_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Required Idempotency-Key UUID; actor + operation (including request/dispatch ID) + canonical body hash. Store only canonical result_request_id/code; replay a minimized operation receipt, then GET fresh state. Never cache precise data or treat replay as a fresh transition. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "reason_code": "assistance_finished"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "request": {
      "id": "10000000-0000-4000-8000-000000000010",
      "status": "completed",
      "locale": "en",
      "category_id": "10000000-0000-4000-8000-000000000012",
      "jurisdiction_id": "10000000-0000-4000-8000-000000000013",
      "coarse_area_code": "<server-derived-area-code>",
      "version": "3",
      "dispatch_generation": 0,
      "assigned_responder_id": "10000000-0000-4000-8000-000000000002",
      "accepted_at": "2026-12-02T08:59:00Z",
      "resolved_at": "2026-12-02T09:00:00Z",
      "cancelled_at": null,
      "created_at": "2026-12-02T09:00:00Z",
      "closed_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### C10 GET /api/v1/requests/{requestId}/events

| Contract item | Definition |
| --- | --- |
| Purpose | Read minimized persisted request event history. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | User |
| Required permission | Creator or current active assignee |
| Path parameters | requestId: UUID |
| Query parameters | cursor; limit 1..100 default 20; sort=sequence_asc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No client event-write endpoint. Server/transaction appends events; no exact point, transcript, actor profile payload or fabricated historical timestamps. |
| Authorization | Creator or current active assignee. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `requests`, `help_request_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "sequence": "1",
        "event_kind": "created",
        "from_status": null,
        "to_status": "pending",
        "request_version": "1",
        "reason_code": null,
        "created_at": "2026-12-02T09:00:00Z"
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### C11 GET /api/v1/me/dispatches

| Contract item | Definition |
| --- | --- |
| Purpose | List own authorized coarse invitation/status receipts. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | User |
| Required permission | Intended responder; current eligibility for active invitations |
| Path parameters | None. |
| Query parameters | cursor; limit 1..100 default 20; state optional dispatch state; sort=created_at_desc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 403 responder_ineligible; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Closed own receipts remain minimal; active rights rechecked. No lists of other responders or precise origin/distance. |
| Authorization | Intended responder; current eligibility for active invitations. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `responder_dispatches`, `requests`, `incident_categories`, `responder_profiles`, `user_role_grants`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000011",
        "request_id": "10000000-0000-4000-8000-000000000010",
        "state": "sent",
        "generation": 0,
        "invitation_version": "1",
        "distance_bucket": "<coarse-distance-band>",
        "expires_at": "2026-12-02T09:01:30Z",
        "request_summary": {
          "status": "pending",
          "category_id": "10000000-0000-4000-8000-000000000012",
          "coarse_area_code": "<server-derived-area-code>",
          "locale": "en"
        }
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### C12 GET /api/v1/dispatches/{dispatchId}

| Contract item | Definition |
| --- | --- |
| Purpose | Read own invitation or minimal terminal receipt. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | User |
| Required permission | Intended responder only |
| Path parameters | dispatchId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Request status may be a minimal computed field, not permission for full request details. State=closed does not persist a distinct declined reason (DB-G03). |
| Authorization | Intended responder only. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `responder_dispatches`, `requests`, `incident_categories`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "dispatch": {
      "id": "10000000-0000-4000-8000-000000000011",
      "request_id": "10000000-0000-4000-8000-000000000010",
      "state": "sent",
      "generation": 0,
      "invitation_version": "1",
      "distance_bucket": "<coarse-distance-band>",
      "expires_at": "2026-12-02T09:01:30Z",
      "request_summary": {
        "status": "pending",
        "category_id": "10000000-0000-4000-8000-000000000012",
        "coarse_area_code": "<server-derived-area-code>",
        "locale": "en"
      }
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### C13 POST /api/v1/dispatches/{dispatchId}/accept

| Contract item | Definition |
| --- | --- |
| Purpose | Atomically accept an exclusive OPEN request. |
| Implementation status | New target; not implemented or verified by this document. Reuse row-locking/exclusive legacy ownership; invitation, capacity and current capability checks are new. |
| Authentication | User |
| Required permission | Eligible current intended responder, never creator |
| Path parameters | dispatchId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 request_not_open; 409 dispatch_expired; 403 responder_ineligible; 409 capacity_conflict; 409 version_conflict; 400 idempotency_required; 409 idempotency_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Lock responder serialization row then canonical request; recheck invitation/version/generation/deadline, profile/grants/verification, availability/fresh consent, capacity and no existing owner. Commit assignee, accepted dispatch, event/outbox and close other waves in one transaction. One winner; loser never gets private data. No coordinates/audio in acceptance response; fetch details separately. |
| Authorization | Eligible current intended responder, never creator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `requests`, `responder_dispatches`, `request_dispatch_waves`, `responder_profiles`, `responder_verifications`, `responder_availability`, `responder_locations`, `user_role_grants`, `profiles`, `incident_categories`, `help_request_events`, `operation_idempotency`, `outbox_jobs`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | HELP_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Required Idempotency-Key UUID; actor + operation (including request/dispatch ID) + canonical body hash. Store only canonical result_request_id/code; replay a minimized operation receipt, then GET fresh state. Never cache precise data or treat replay as a fresh transition. |

**Request body example**

```json
{
  "expected_request_version": "1",
  "generation": 0
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "request": {
      "id": "10000000-0000-4000-8000-000000000010",
      "status": "accepted",
      "version": "2",
      "assigned_responder_id": "10000000-0000-4000-8000-000000000002",
      "accepted_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### C14 POST /api/v1/dispatches/{dispatchId}/decline

| Contract item | Definition |
| --- | --- |
| Purpose | Close one's own live invitation without cancelling the request. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | User |
| Required permission | Intended responder |
| Path parameters | dispatchId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 dispatch_expired; 409 invalid_transition; 409 version_conflict; 400 idempotency_required; 409 idempotency_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Only queued/sent/delivered and still-current open-case invitation. Persist closed plus normalized dispatch_declined event; do not invent state=declined/declined_at. Repeated new operations or already accepted/closed invitations conflict; same-key replay returns prior minimal receipt. Durable per-dispatch decline reason is a documented schema gap DB-G03. |
| Authorization | Intended responder. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `responder_dispatches`, `requests`, `help_request_events`, `operation_idempotency`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | HELP_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Required Idempotency-Key UUID; actor + operation (including request/dispatch ID) + canonical body hash. Store only canonical result_request_id/code; replay a minimized operation receipt, then GET fresh state. Never cache precise data or treat replay as a fresh transition. |

**Request body example**

```json
{
  "generation": 0,
  "expected_request_version": "1"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "dispatch": {
      "id": "10000000-0000-4000-8000-000000000011",
      "state": "closed"
    },
    "operation": "dispatch_decline",
    "applied": true
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### C15 POST /api/v1/abuse-reports

| Contract item | Definition |
| --- | --- |
| Purpose | Submit own private non-blog abuse report. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | User |
| Required permission | Authenticated reporter with target visibility |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 duplicate_report; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Whitelist request/profile/media target, validate existence/actor scope; note <=1000; no public reporter identity. Duplicate reporter+target conflicts; moderators cannot mutate unrelated lifecycle state through a report. |
| Authorization | Authenticated reporter with target visibility. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `abuse_reports`, `requests`, `profiles`, `media_assets`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | REPORT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Unique reporter/target prevents duplicate report rows; no generic replay receipt. |

**Request body example**

```json
{
  "target_kind": "request",
  "target_id": "10000000-0000-4000-8000-000000000010",
  "reason_code": "<approved-report-reason>",
  "note": "[Bounded private report note]"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "report": {
      "id": "10000000-0000-4000-8000-000000000052",
      "state": "open",
      "created_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### C16 GET /api/v1/requests/{requestId}/dispatch-status

| Contract item | Definition |
| --- | --- |
| Purpose | Show creator aggregate matching progress without responder tracking. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | User |
| Required permission | Creator only |
| Path parameters | requestId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Counts reflect persisted sent/delivery evidence, not queued entries. No responder identities, live locations, guaranteed arrival or ETA. Wave/radius example is proposed pilot configuration, not deployed policy. |
| Authorization | Creator only. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `requests`, `request_dispatch_waves`, `responder_dispatches`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "request_id": "10000000-0000-4000-8000-000000000010",
    "status": "pending",
    "wave_no": 1,
    "radius_m": 2000,
    "notified_count": 0,
    "next_deadline_at": "2026-12-02T09:01:30Z",
    "responder_confirmed": false
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### C17 GET /api/v1/me/responder-assignments

| Contract item | Definition |
| --- | --- |
| Purpose | List one's own active assignment summaries. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | User |
| Required permission | Authorized assigned responder |
| Path parameters | None. |
| Query parameters | cursor; limit 1..100 default 20; status optional accepted/clarification_requested/on_the_way; sort=created_at_desc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 403 responder_ineligible; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No broad published-request feed; full details/location remain independently authorized. Closed receipts come through own dispatches. |
| Authorization | Authorized assigned responder. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `requests`, `responder_profiles`, `user_role_grants`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000010",
        "status": "accepted",
        "version": "2",
        "category_id": "10000000-0000-4000-8000-000000000012",
        "coarse_area_code": "<server-derived-area-code>"
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### C18 GET /api/v1/incident-categories

| Contract item | Definition |
| --- | --- |
| Purpose | List enabled reviewed help categories and constraints. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | Public |
| Required permission | Published taxonomy only |
| Path parameters | None. |
| Query parameters | locale required en/ur. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No fabricated clinical taxonomy. Locale resolves label_en/label_ur; current configuration required. |
| Authorization | Published taxonomy only. Published/public projection only; no private resource privilege. |
| Database tables | `incident_categories`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | PUBLIC_READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000012",
        "code": "<approved-category>",
        "label": "[Localized category label]",
        "requires_verified": false,
        "professional_only": false
      }
    ]
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

## D. Hospital finder and directions

### D01 POST /api/v1/hospitals/search

| Contract item | Definition |
| --- | --- |
| Purpose | Search sourced facilities and label computed distance. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | Public or User |
| Required permission | Purpose-bound location consent and public/user discovery quota |
| Path parameters | None. |
| Query parameters | None; cursor and filters are POST-body fields. Additional body options: cursor, verification_status, facility_kind; only documented allowlists. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 422 location_invalid; 422 consent_required; 503 facility_service_unavailable; 401 session_expired; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Finite consented origin from device or an explicitly chosen manual pin using the same latitude/longitude shape; area-name-only search requires an actual configured resolver and is otherwise unavailable. Radius bounded by configured discovery policy, limit 1..100. Distances computed server-side; imported/unverified labels preserved. Coordinates in POST body, never query/cursor/log. Empty catalogue returns real empty list; missing source/service returns unavailable, not fake facilities. |
| Authorization | Purpose-bound location consent and public/user discovery quota. Public capability never widens private-object access; any owner-bound operation requires the matching user. |
| Database tables | `hospitals`, `data_sources`, `rate_limit_buckets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | GEO_SEARCH; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example**

```json
{
  "origin": {
    "latitude": 31.5,
    "longitude": 74.3,
    "accuracy_m": 25,
    "consented": true
  },
  "radius_m": 5000,
  "locale": "en",
  "sort": "distance_asc",
  "limit": 20
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [],
    "next_cursor": null,
    "distance_kind": "straight_line"
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### D02 GET /api/v1/hospitals/{hospitalId}

| Contract item | Definition |
| --- | --- |
| Purpose | Read available sourced facility details. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | Public |
| Required permission | Active permitted facility record |
| Path parameters | hospitalId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 503 facility_service_unavailable; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Record is an illustrative shape, not invented hospital data. Public facility coordinates are distinct from private incident points. No claimed beds/open status/emergency capability/ETA without source evidence; no origin means no distance. |
| Authorization | Active permitted facility record. Published/public projection only; no private resource privilege. |
| Database tables | `hospitals`, `data_sources`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | PUBLIC_READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "hospital": {
      "id": "10000000-0000-4000-8000-000000000100",
      "name_en": "<source-provided name>",
      "name_ur": null,
      "coordinates": {
        "latitude": 31.5,
        "longitude": 74.3
      },
      "address": null,
      "phones": null,
      "verification_status": "imported",
      "verified_fields": [],
      "source_observed_at": null,
      "source_reference": "https://example.invalid/facility-source"
    },
    "distance_m": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### D03 POST /api/v1/hospitals/{hospitalId}/directions

| Contract item | Definition |
| --- | --- |
| Purpose | Produce an explicit directions handoff for a sourced destination. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | Public or User |
| Required permission | User consent to selected external directions transport |
| Path parameters | hospitalId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 503 facility_service_unavailable; 503 directions_unavailable; 422 consent_required; 401 session_expired; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Provider must actually be configured/permitted; route does not invent integration. With share_origin=true require consented finite origin and disclose origin/destination transfer. Destination-only link may let external maps ask permission; no health text/tokens in URL. |
| Authorization | User consent to selected external directions transport. Public capability never widens private-object access; any owner-bound operation requires the matching user. |
| Database tables | `hospitals`, `data_sources`, `rate_limit_buckets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | GEO_SEARCH; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example**

```json
{
  "provider": "configured",
  "origin": null,
  "share_origin": false
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "destination_id": "10000000-0000-4000-8000-000000000100",
    "directions_url": "https://maps.example.invalid/directions?destination=fixture",
    "origin_shared": false
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

## E. Pre-work safety checklists

### E01 GET /api/v1/checklist-categories

| Contract item | Definition |
| --- | --- |
| Purpose | List enabled tasks that have approved applicable checklist content. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | Public |
| Required permission | Published task catalogue |
| Path parameters | None. |
| Query parameters | locale required en/ur. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Task_code is the existing checklist task identity, not a new category table. AC installation, ladder use and drilling require real reviewed content before listed. |
| Authorization | Published task catalogue. Published/public projection only; no private resource privilege. |
| Database tables | `safety_checklists`, `safety_checklist_versions`, `data_sources`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | PUBLIC_READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "checklist_id": "10000000-0000-4000-8000-000000000040",
        "task_code": "ac_installation",
        "title": "[Approved AC-installation checklist title]"
      }
    ],
    "completion_history_supported": false
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### E02 GET /api/v1/checklists/{checklistId}/versions

| Contract item | Definition |
| --- | --- |
| Purpose | List published locale-specific checklist editions. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | Public |
| Required permission | Current permitted source/review |
| Path parameters | checklistId: UUID |
| Query parameters | locale required en/ur; cursor; limit 1..100 default 20; sort=version_desc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Published approved current-review versions only; no drafts/pending content. Immutable ID pins the edition used. |
| Authorization | Current permitted source/review. Published/public projection only; no private resource privilege. |
| Database tables | `safety_checklists`, `safety_checklist_versions`, `data_sources`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | PUBLIC_READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000041",
        "version": 1,
        "locale": "en",
        "published_at": "2026-12-02T09:00:00Z"
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### E03 GET /api/v1/checklist-versions/{versionId}

| Contract item | Definition |
| --- | --- |
| Purpose | Retrieve approved checklist edition, clarifications and escalation text. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | Public |
| Required permission | Published current reviewed version |
| Path parameters | versionId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 404 source_unavailable; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Content is reviewed source text, never model-authored hazardous steps. Source withdrawal/review expiry hides the version; unsupported task does not trigger procedural generation. |
| Authorization | Published current reviewed version. Published/public projection only; no private resource privilege. |
| Database tables | `safety_checklist_versions`, `safety_checklists`, `data_sources`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | PUBLIC_READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "checklist_version": {
      "id": "10000000-0000-4000-8000-000000000041",
      "checklist_id": "10000000-0000-4000-8000-000000000040",
      "version": 1,
      "locale": "en",
      "title": "[Approved checklist title]",
      "hazards": [],
      "ppe_requirements": [],
      "clarification_schema": {},
      "professional_escalation": "[Reviewed professional-escalation text]",
      "source_reference": "https://example.invalid/checklist-source"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### E04 GET /api/v1/checklist-versions/{versionId}/items

| Contract item | Definition |
| --- | --- |
| Purpose | Retrieve ordered approved items for a pinned edition. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | Public |
| Required permission | Published reviewed parent version |
| Path parameters | versionId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 404 source_unavailable; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Order ordinal ascending; same edition/source guards as E03; no invented actual checklist approvals or content. |
| Authorization | Published reviewed parent version. Published/public projection only; no private resource privilege. |
| Database tables | `safety_checklist_versions`, `safety_checklist_items`, `data_sources`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | PUBLIC_READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay receipt; read operations are safe. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000042",
        "ordinal": 0,
        "instruction": "[Approved instruction fixture]",
        "hazards": [],
        "ppe_requirements": [],
        "stop_condition": null,
        "requires_professional": false
      }
    ]
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### E05 POST /api/v1/checklist-versions/{versionId}/completion-check

| Contract item | Definition |
| --- | --- |
| Purpose | Validate submitted checklist progress transiently; do not save completion history. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; existing primitives may be reused as stated. |
| Authentication | Public or User |
| Required permission | Published version and quota |
| Path parameters | versionId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 404 source_unavailable; 422 checklist_answers_invalid; 401 session_expired; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Unique item IDs must belong to pinned approved edition; answers conform to clarification_schema. Any unknown/stop/professional condition returns reviewed escalation. Checked boxes certify nothing. No completion ID, timestamp record, saved results or fabricated empty history: DB-G01 requires separate schema approval for persistence. |
| Authorization | Published version and quota. Public capability never widens private-object access; any owner-bound operation requires the matching user. |
| Database tables | `safety_checklist_versions`, `safety_checklist_items`, `data_sources`, `rate_limit_buckets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Pure bounded evaluation; no persisted completion and no generic replay record. |

**Request body example**

```json
{
  "checked_item_ids": [
    "10000000-0000-4000-8000-000000000042"
  ],
  "answers": {}
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "checklist_version_id": "10000000-0000-4000-8000-000000000041",
    "all_items_checked": true,
    "persisted": false,
    "completion_history_supported": false,
    "safety_certification": false,
    "professional_escalation_required": false
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

## F. Community blogs

### F01 POST /api/v1/blogs

| Contract item | Definition |
| --- | --- |
| Purpose | Create own stable post and initial private draft revision. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Ordinary contributor |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 asset_not_ready; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Derive author ID; display_mode named/pseudonymous/anonymous, pseudonym required only for pseudonymous. Title 1..160, body 1..20000; sanitize stored/rendered body. No visibility/status/reviewer/current-approved-pointer input. Atomic parent+draft; DB-G02 means transport retry may duplicate creation. |
| Authorization | Ordinary contributor. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_posts`, `blog_post_versions`, `profiles`, `media_assets`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic resource-result replay is supported by current operation_idempotency; do not auto-retry non-idempotent POST. |

**Request body example**

```json
{
  "display_mode": "anonymous",
  "pseudonym": null,
  "locale": "en",
  "title": "Community preparedness",
  "body": "A community contribution awaiting review.",
  "cover_asset_id": null
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "post": {
      "id": "10000000-0000-4000-8000-000000000050",
      "visibility": "active",
      "display_mode": "anonymous",
      "current_approved_version_id": null
    },
    "version": {
      "id": "10000000-0000-4000-8000-000000000051",
      "post_id": "10000000-0000-4000-8000-000000000050",
      "version": 1,
      "locale": "en",
      "title": "Community preparedness",
      "body": "A community contribution awaiting review.",
      "status": "draft",
      "cover_asset_id": null,
      "updated_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### F02 POST /api/v1/blogs/{postId}/versions

| Contract item | Definition |
| --- | --- |
| Purpose | Create a new private draft without changing the current approved edition. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Post author |
| Path parameters | postId: UUID |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 resource_conflict; 409 asset_not_ready; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match post ETag; lock parent to allocate next integer version. No edits to a submitted/published old revision; no new author assignment or implicit publication. |
| Authorization | Post author. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_posts`, `blog_post_versions`, `media_assets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic resource-result replay is supported by current operation_idempotency; do not auto-retry non-idempotent POST. |

**Request body example**

```json
{
  "locale": "en",
  "title": "Updated preparedness contribution",
  "body": "New text awaiting independent moderation.",
  "cover_asset_id": null
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "version": {
      "id": "10000000-0000-4000-8000-000000000051",
      "post_id": "10000000-0000-4000-8000-000000000050",
      "version": 2,
      "locale": "en",
      "title": "Community preparedness",
      "body": "A community contribution awaiting review.",
      "status": "draft",
      "cover_asset_id": null,
      "updated_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### F03 PATCH /api/v1/blogs/{postId}/versions/{versionId}

| Contract item | Definition |
| --- | --- |
| Purpose | Edit own unsubmitted draft only. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Author, matching post/version, status=draft |
| Path parameters | postId: UUID; versionId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 invalid_transition; 409 asset_not_ready; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match version ETag; allow locale/title/body/cover_asset_id only; reject status/approval/author/visibility fields. Pending/approved/rejected/archived revision content is not edited in place. |
| Authorization | Author, matching post/version, status=draft. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_posts`, `blog_post_versions`, `media_assets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic resource-result replay is supported by current operation_idempotency; do not auto-retry non-idempotent POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "title": "Revised draft title"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "version": {
      "id": "10000000-0000-4000-8000-000000000051",
      "post_id": "10000000-0000-4000-8000-000000000050",
      "version": 1,
      "locale": "en",
      "title": "Revised draft title",
      "body": "A community contribution awaiting review.",
      "status": "draft",
      "cover_asset_id": null,
      "updated_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### F04 GET /api/v1/me/blogs

| Contract item | Definition |
| --- | --- |
| Purpose | List own posts/revision summaries, including private drafts. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Own author ID |
| Path parameters | None. |
| Query parameters | cursor; limit 1..100 default 20; visibility and revision_status optional allowlisted states; sort=created_at_desc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Own route only; no private author/reviewer evidence from other posts. |
| Authorization | Own author ID. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_posts`, `blog_post_versions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic resource-result replay is supported by current operation_idempotency; do not auto-retry non-idempotent POST. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000050",
        "visibility": "active",
        "display_mode": "anonymous",
        "current_approved_version_id": null,
        "latest_version": {
          "id": "10000000-0000-4000-8000-000000000051",
          "version": 1,
          "status": "draft",
          "title": "Community preparedness"
        }
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### F05 GET /api/v1/blogs

| Contract item | Definition |
| --- | --- |
| Purpose | Search and list only current approved public revisions. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | Public |
| Required permission | Current approved revision + active visibility |
| Path parameters | None. |
| Query parameters | cursor; limit 1..100 default 20; locale en/ur optional; q optional; sort=published_at_desc. No arbitrary SQL/filter fields. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | q <=200; search current approved version only, never pending edits; active parent/current pointer, safe cover and sanitized excerpts. Anonymous author ID/profile link/internal pseudonym mapping omitted. Optional counts only if reactions enabled. |
| Authorization | Current approved revision + active visibility. Published/public projection only; no private resource privilege. |
| Database tables | `blog_posts`, `blog_post_versions`, `profiles`, `blog_reactions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | PUBLIC_READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic resource-result replay is supported by current operation_idempotency; do not auto-retry non-idempotent POST. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000050",
        "version_id": "10000000-0000-4000-8000-000000000051",
        "locale": "en",
        "title": "[Approved contribution title fixture]",
        "display_mode": "anonymous",
        "author_display": null,
        "published_at": "2026-12-02T09:00:00Z"
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### F06 GET /api/v1/blogs/{postId}

| Contract item | Definition |
| --- | --- |
| Purpose | Read one public current approved contribution. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | Public |
| Required permission | Active post and current approved published revision |
| Path parameters | postId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Draft/pending/flagged/archived and withdrawn public content return 404 even to author on this public route; use F07 for own private preview. Do not expose internal author ID when display mode anonymous. |
| Authorization | Active post and current approved published revision. Published/public projection only; no private resource privilege. |
| Database tables | `blog_posts`, `blog_post_versions`, `profiles`, `media_assets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | PUBLIC_READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic resource-result replay is supported by current operation_idempotency; do not auto-retry non-idempotent POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "post": {
      "id": "10000000-0000-4000-8000-000000000050",
      "visibility": "active",
      "display_mode": "anonymous",
      "author_display": null
    },
    "version": {
      "id": "10000000-0000-4000-8000-000000000051",
      "version": 1,
      "locale": "en",
      "title": "[Approved contribution title fixture]",
      "body": "[Sanitized approved contribution fixture]",
      "published_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### F07 GET /api/v1/blogs/{postId}/versions/{versionId}

| Contract item | Definition |
| --- | --- |
| Purpose | Read own private revision; authorized reviewers use G29. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Post author only |
| Path parameters | postId: UUID; versionId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Match parent ownership and child ID; no public draft/pending preview URL. No implicit moderator access from entering an author's route. |
| Authorization | Post author only. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_posts`, `blog_post_versions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic resource-result replay is supported by current operation_idempotency; do not auto-retry non-idempotent POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "version": {
      "id": "10000000-0000-4000-8000-000000000051",
      "post_id": "10000000-0000-4000-8000-000000000050",
      "version": 1,
      "locale": "en",
      "title": "Community preparedness",
      "body": "A community contribution awaiting review.",
      "status": "draft",
      "cover_asset_id": null,
      "updated_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### F08 POST /api/v1/blogs/{postId}/versions/{versionId}/submit

| Contract item | Definition |
| --- | --- |
| Purpose | Submit own immutable draft revision for moderation. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Post author, status=draft |
| Path parameters | postId: UUID; versionId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 invalid_transition; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match; lock revision/post, set submitted_at server-side; repeated submission is a conflict, not a second queue entry. Current approved public revision remains unchanged. |
| Authorization | Post author, status=draft. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_posts`, `blog_post_versions`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic resource-result replay is supported by current operation_idempotency; do not auto-retry non-idempotent POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "version": {
      "id": "10000000-0000-4000-8000-000000000051",
      "post_id": "10000000-0000-4000-8000-000000000050",
      "version": 1,
      "locale": "en",
      "title": "Community preparedness",
      "body": "A community contribution awaiting review.",
      "status": "pending_review",
      "cover_asset_id": null,
      "updated_at": "2026-12-02T09:00:00Z",
      "submitted_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### F09 PUT /api/v1/me/bookmarks/{postId}

| Contract item | Definition |
| --- | --- |
| Purpose | Bookmark a currently public contribution. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Own user ID and visible published target |
| Path parameters | postId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Use user/post unique key; no supplied user_id. Existing bookmark returns same relation, not a duplicate. |
| Authorization | Own user ID and visible published target. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_bookmarks`, `blog_posts`, `blog_post_versions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | PUT desired relation is idempotent; no replay table required. |

**Request body example**

```json
{}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "bookmark": {
      "post_id": "10000000-0000-4000-8000-000000000050",
      "created_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### F10 DELETE /api/v1/me/bookmarks/{postId}

| Contract item | Definition |
| --- | --- |
| Purpose | Remove own bookmark. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Own bookmark |
| Path parameters | postId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No deletion of another user's relation; target need not still be public. Missing own relation is safe success. |
| Authorization | Own bookmark. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_bookmarks`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | DELETE desired relation is idempotent. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "removed": true
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### F11 GET /api/v1/me/bookmarks

| Contract item | Definition |
| --- | --- |
| Purpose | List own bookmarks with only presently visible post previews. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Own user ID |
| Path parameters | None. |
| Query parameters | cursor; limit 1..100 default 20; sort=created_at_desc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Hidden/deleted target yields minimal unavailable stub, never cached private/rejected revision content. |
| Authorization | Own user ID. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_bookmarks`, `blog_posts`, `blog_post_versions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic resource-result replay is supported by current operation_idempotency; do not auto-retry non-idempotent POST. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "post_id": "10000000-0000-4000-8000-000000000050",
        "created_at": "2026-12-02T09:00:00Z",
        "available": false,
        "post": null
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### F12 PUT /api/v1/blogs/{postId}/reaction

| Contract item | Definition |
| --- | --- |
| Purpose | Set own optional helpful reaction. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Visible published target; optional feature approved/enabled |
| Path parameters | postId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 501 feature_not_enabled; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Only helpful in current table contract, one per user/post; no public identity list. Until owner enables optional module return feature_not_enabled, not a pretend stored reaction. |
| Authorization | Visible published target; optional feature approved/enabled. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_reactions`, `blog_posts`, `blog_post_versions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | PUT unique relation is idempotent. |

**Request body example**

```json
{
  "reaction": "helpful"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "reaction": {
      "post_id": "10000000-0000-4000-8000-000000000050",
      "reaction": "helpful"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### F13 DELETE /api/v1/blogs/{postId}/reaction

| Contract item | Definition |
| --- | --- |
| Purpose | Remove own optional reaction. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Own reaction; feature enabled |
| Path parameters | postId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 501 feature_not_enabled; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No cross-user deletion; no hidden target content returned. |
| Authorization | Own reaction; feature enabled. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_reactions`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | DELETE own relation is idempotent. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "removed": true
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### F14 POST /api/v1/blogs/{postId}/reports

| Contract item | Definition |
| --- | --- |
| Purpose | Report a visible specific blog revision privately. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Authenticated reporter |
| Path parameters | postId: UUID |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 duplicate_report; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Version must belong to post and be legitimately visible; note <=1000. Unique reporter/version; report does not set approval or automatically expose/hide content. |
| Authorization | Authenticated reporter. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_reports`, `blog_posts`, `blog_post_versions`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | REPORT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Unique reporter/version prevents duplicates; no generic replay response. |

**Request body example**

```json
{
  "version_id": "10000000-0000-4000-8000-000000000051",
  "reason_code": "<approved-content-report-reason>",
  "note": "[Private bounded report note]"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "report": {
      "id": "10000000-0000-4000-8000-000000000052",
      "state": "open",
      "created_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### F15 POST /api/v1/blogs/{postId}/archive

| Contract item | Definition |
| --- | --- |
| Purpose | Remove one's own contribution from public visibility. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Post author |
| Path parameters | postId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 invalid_transition; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match; archive parent and invalidate public search/cover eligibility, do not erase moderation history or edit old approvals. Restore requires approved workflow, not author status injection. |
| Authorization | Post author. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_posts`, `blog_post_versions`, `audit_events`, `outbox_jobs`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic resource-result replay is supported by current operation_idempotency; do not auto-retry non-idempotent POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "post": {
      "id": "10000000-0000-4000-8000-000000000050",
      "visibility": "archived",
      "archived_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### F16 DELETE /api/v1/blogs/{postId}/versions/{versionId}

| Contract item | Definition |
| --- | --- |
| Purpose | Discard own unsubmitted, unreferenced draft revision. |
| Implementation status | New target; not implemented or verified by this document. New functionality; no corresponding module exists in current code. |
| Authentication | User |
| Required permission | Author, status=draft, no retained dependencies |
| Path parameters | postId: UUID; versionId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 invalid_transition; 409 resource_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match; no delete of current approved/submitted/reported revision. Check inbound references before cleanup; do not remove shared ready covers still linked elsewhere. |
| Authorization | Author, status=draft, no retained dependencies. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_posts`, `blog_post_versions`, `media_assets`, `outbox_jobs`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | CONTENT_WRITE; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | DELETE with conditional resource state; no general replay receipt. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "deleted": true
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

## G. Administration, knowledge governance and moderation

### G01 GET /api/v1/admin/users

| Contract item | Definition |
| --- | --- |
| Purpose | List minimized profile/account management records. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Current administrator |
| Path parameters | None. |
| Query parameters | cursor; limit 1..100 default 20; account_status optional; capability optional allowlisted; sort=created_at_desc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No passwords/tokens, healthcare content, exact location or verification documents; do not bulk-copy auth.users. |
| Authorization | Current administrator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `profiles`, `user_role_grants`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000001",
        "display_name": "Reader",
        "account_status": "active",
        "preferred_locale": "en"
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G02 PATCH /api/v1/admin/users/{userId}

| Contract item | Definition |
| --- | --- |
| Purpose | Suspend/reactivate an account through controlled administration. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Administrator; self-lockout safeguards |
| Path parameters | userId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 privilege_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match profile ETag; only active/suspended states accepted here, no password/email/role or hard-delete field. Serialize with acceptance; disable new matching on suspension; do not silently transfer active assignments. Protect last administrator; active-case disposition unresolved DB-G06 business gate. |
| Authorization | Administrator; self-lockout safeguards. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `profiles`, `responder_availability`, `user_role_grants`, `audit_events`, `outbox_jobs`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "account_status": "suspended",
  "reason_code": "<approved-account-action-reason>"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "user": {
      "id": "10000000-0000-4000-8000-000000000001",
      "account_status": "suspended"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### G03 POST /api/v1/admin/users/{userId}/role-grants

| Contract item | Definition |
| --- | --- |
| Purpose | Grant a controlled capability and scope. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Administrator, independent approval where required |
| Path parameters | userId: UUID |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 privilege_conflict; 409 resource_conflict; 503 review_scope_unconfigured; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Capability/scope allowlists; no public/self-service grant. No self-grant/verification. Basic account membership is not responder approval; trained status needs actual verification. Clinical grants require defined qualified-review process. Resource-scoped review assignment namespace remains owner decision DB-G05. |
| Authorization | Administrator, independent approval where required. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `profiles`, `user_role_grants`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example**

```json
{
  "capability": "community_responder",
  "scope_code": "<approved-scope>",
  "expires_at": null
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "grant": {
      "id": "10000000-0000-4000-8000-000000000071",
      "profile_id": "10000000-0000-4000-8000-000000000001",
      "capability": "community_responder",
      "scope_code": "<approved-scope>",
      "expires_at": null
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G04 DELETE /api/v1/admin/users/{userId}/role-grants/{grantId}

| Contract item | Definition |
| --- | --- |
| Purpose | Revoke a grant without deleting grant history. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Administrator |
| Path parameters | userId: UUID; grantId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 privilege_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Match target user and grant; protect last active admin; revoke future privileges synchronously. Active-case disposition remains explicit, not reassignment. DELETE denotes revoke, not physical DELETE row. |
| Authorization | Administrator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `user_role_grants`, `profiles`, `audit_events`, `responder_availability`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Repeated revoke is safe desired state; no fabricated second grant/audit decision. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "grant": {
      "id": "10000000-0000-4000-8000-000000000071",
      "revoked_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G05 GET /api/v1/moderation/review-queue

| Contract item | Definition |
| --- | --- |
| Purpose | List authorized minimal pending review tasks by explicit kind. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Moderator or kind-specific reviewer/verifier/editor |
| Path parameters | None. |
| Query parameters | kind required review-kind enum; cursor; limit 1..100 default 20; sort=queue_time_asc with resource ID tie-breaker. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 503 review_scope_unconfigured; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Supported kinds and capabilities are in typed review contract R. Only minimal metadata until assignment/scope is authorized; no broad evidence or clinical draft feed. Persisted review assignment absent for several kinds; do not silently use reviewed_by as assignee (DB-G05). queue_time uses blog/verification submitted_at, responder applied_at, or SOP/checklist created_at with queue_time_basis explicitly returned (DB-G11). |
| Authorization | Moderator or kind-specific reviewer/verifier/editor. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_post_versions`, `blog_posts`, `sop_documents`, `safety_checklist_versions`, `responder_profiles`, `responder_verifications`, `user_role_grants`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "kind": "blog_version",
        "resource_id": "10000000-0000-4000-8000-000000000051",
        "status": "pending_review",
        "queue_time": "2026-12-02T09:00:00Z",
        "queue_time_basis": "submitted_at"
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G06 POST /api/v1/moderation/reviews/{kind}/{resourceId}/decision

| Contract item | Definition |
| --- | --- |
| Purpose | Perform typed independent review with real approval evidence. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Per-kind current capability R; independent actor |
| Path parameters | kind: R review-kind enum (withdraw excludes blog_version); resourceId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 invalid_transition; 403 independent_review_required; 404 source_unavailable; 409 content_not_ready; 503 review_scope_unconfigured; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match typed resource ETag. R defines exact kind-specific fields: valid_until for training, review_due_at and explicit publish for clinical editions; blog approve sets current pointer only after matching parent/current-version check. No moderator-to-clinical escalation, self-approval, invented reviewer/time or automatic role grant on application approval. For responder_profile use audit_events, not a nonexistent moderation_actions profile target (DB-G07). Checklist publish may enable the stable task only under approved task-activation policy and actual reviewed applicable content; no task is listed merely because its parent row exists. |
| Authorization | Per-kind current capability R; independent actor. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_posts`, `blog_post_versions`, `sop_documents`, `safety_checklist_versions`, `responder_profiles`, `responder_verifications`, `user_role_grants`, `data_sources`, `moderation_actions`, `audit_events`, `outbox_jobs`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "decision": "approve",
  "reason_code": "<approved-review-reason>"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "review": {
      "kind": "blog_version",
      "resource_id": "10000000-0000-4000-8000-000000000051",
      "status": "approved",
      "published_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### G07 POST /api/v1/moderation/reviews/{kind}/{resourceId}/withdraw

| Contract item | Definition |
| --- | --- |
| Purpose | Revoke current source publication or responder approval by kind. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Clinical reviewer/verifier according to R |
| Path parameters | kind: R review-kind enum (withdraw excludes blog_version); resourceId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 invalid_transition; 503 review_scope_unconfigured; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Only SOP/checklist editions or responder application/verification, never generic arbitrary table mutations. Require If-Match; deny new source retrieval/media or matching immediately; keep immutable content unless controlled erasure applies. Review R maps state/timestamp, no synthetic withdrawn status column. Profile suspension uses audit_events because no typed profile target exists (DB-G07). |
| Authorization | Clinical reviewer/verifier according to R. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `sop_documents`, `safety_checklist_versions`, `responder_profiles`, `responder_verifications`, `responder_availability`, `moderation_actions`, `audit_events`, `outbox_jobs`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "reason_code": "<approved-withdrawal-reason>"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "review": {
      "kind": "sop_document",
      "resource_id": "10000000-0000-4000-8000-000000000030",
      "withdrawn_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### G08 POST /api/v1/moderation/blogs/{postId}/visibility

| Contract item | Definition |
| --- | --- |
| Purpose | Flag, archive or restore visibility independently of revision approval. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Scoped moderator; independent review |
| Path parameters | postId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 invalid_transition; 403 independent_review_required; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match. Restoration to active requires an already current approved visible revision and allowed policy; never approve a pending version by changing visibility. No public author identity leak. Parent visibility change uses audit_events, optionally a valid current blog_version moderation target; no invented blog_post_id FK (DB-G07). |
| Authorization | Scoped moderator; independent review. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_posts`, `blog_post_versions`, `moderation_actions`, `audit_events`, `outbox_jobs`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "visibility": "flagged",
  "reason_code": "<approved-moderation-reason>"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "post": {
      "id": "10000000-0000-4000-8000-000000000050",
      "visibility": "flagged"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### G09 GET /api/v1/moderation/reports

| Contract item | Definition |
| --- | --- |
| Purpose | List report queue within assigned moderation scope. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Moderator or scoped administrator |
| Path parameters | None. |
| Query parameters | kind blog/abuse required; state optional allowed; cursor; limit 1..100 default 20; sort=created_at_asc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Unassigned queue returns minimal IDs/reasons; private notes/identities only after assigned-scope check. No report-linked access to exact request coordinates/audio. |
| Authorization | Moderator or scoped administrator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_reports`, `abuse_reports`, `user_role_grants`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "kind": "blog",
        "id": "10000000-0000-4000-8000-000000000052",
        "state": "open",
        "created_at": "2026-12-02T09:00:00Z"
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G10 POST /api/v1/moderation/reports/{reportKind}/{reportId}/claim

| Contract item | Definition |
| --- | --- |
| Purpose | Claim an unassigned report for authorized review. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Current scoped moderator |
| Path parameters | reportKind: blog or abuse; reportId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 resource_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | reportKind blog/abuse; row-lock and require unassigned/self-assigned; server assigns own identity, not body actor. This uses actual assigned_moderator_id fields; does not create missing clinical-review assignment records. |
| Authorization | Current scoped moderator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_reports`, `abuse_reports`, `moderation_actions`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Repeated own claim is safe; another moderator's claim conflicts. No generic replay receipt. |

**Request body example**

```json
{}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "report": {
      "id": "10000000-0000-4000-8000-000000000052",
      "state": "triaged",
      "assigned_to_current_user": true
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G11 POST /api/v1/moderation/reports/{reportKind}/{reportId}/decision

| Contract item | Definition |
| --- | --- |
| Purpose | Resolve assigned report with a reason and authorized effect. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Assigned moderator; additional capability for any target action |
| Path parameters | reportKind: blog or abuse; reportId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 invalid_transition; 403 independent_review_required; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Row lock; valid state progression. actioned requires an actually authorized recorded target action, not a free text assertion; blog flag/archive can be one transaction. Profile suspension requires administrator and requests cannot be arbitrarily cancelled by a moderator. No self-investigation. |
| Authorization | Assigned moderator; additional capability for any target action. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_reports`, `abuse_reports`, `moderation_actions`, `audit_events`, `blog_posts`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example**

```json
{
  "outcome": "dismissed",
  "reason_code": "<approved-report-decision>"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "report": {
      "id": "10000000-0000-4000-8000-000000000052",
      "state": "dismissed",
      "resolved_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G12 GET /api/v1/moderation/actions

| Contract item | Definition |
| --- | --- |
| Purpose | Read minimized authorized review audit records. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Assigned moderator or scoped administrator |
| Path parameters | None. |
| Query parameters | target_kind and target_id required allowlisted target; cursor; limit 1..100 default 20; sort=created_at_desc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Typed target and scope filters required; never expose verification documents or full content/health payload in audit. |
| Authorization | Assigned moderator or scoped administrator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `moderation_actions`, `user_role_grants`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000071",
        "action": "<review-action>",
        "reason_code": "<approved-review-reason>",
        "created_at": "2026-12-02T09:00:00Z"
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G13 GET /api/v1/admin/operations

| Contract item | Definition |
| --- | --- |
| Purpose | Read privacy-minimized operational counts and lag. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Administrator operations scope |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Aggregate server metrics only; no principal hashes, tokens, exact coordinates, raw object paths, full errors, private documents or arbitrary SQL. Zero counts are illustrative, not live measurement. |
| Authorization | Administrator operations scope. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `outbox_jobs`, `rate_limit_buckets`, `requests`, `media_assets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "jobs": {
      "pending": 0,
      "dead_letter": 0
    },
    "quota_status": "available",
    "deletion_lag_seconds": 0
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G14 POST /api/v1/admin/operations/jobs/{jobId}/retry

| Contract item | Definition |
| --- | --- |
| Purpose | Redrive one permitted dead-letter job with stale-state protection. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Administrator operations scope |
| Path parameters | jobId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 version_conflict; 409 invalid_transition; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Row lock, require dead_letter and matching attempts, fixed known kind; client cannot change recipient/resource/job type or callback. Worker rechecks request/source eligibility before effect. |
| Authorization | Administrator operations scope. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `outbox_jobs`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | A second redrive sees non-dead-letter state and conflicts; it must not create a second job. |

**Request body example**

```json
{
  "expected_attempts": 3
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "job": {
      "id": "10000000-0000-4000-8000-000000000090",
      "state": "pending",
      "available_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G15 POST /api/v1/admin/data-sources

| Contract item | Definition |
| --- | --- |
| Purpose | Register source provenance without approving rights. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Knowledge editor or scoped source administrator |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No fabricated clinical/rights approval; credential-free URI; no automatic arbitrary-URL ingestion. Referenced published provenance immutable; rights operations separate. source_kind allowed schema vocabulary. |
| Authorization | Knowledge editor or scoped source administrator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `data_sources`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example**

```json
{
  "source_kind": "sop",
  "title": "[Source title]",
  "publisher": "[Publisher]",
  "source_uri": "https://example.invalid/source",
  "licence_reference": "[Actual licence reference]"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "source": {
      "id": "10000000-0000-4000-8000-000000000032",
      "rights_status": "unreviewed",
      "allowed_uses": []
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G16 POST /api/v1/admin/data-sources/{sourceId}/rights-decision

| Contract item | Definition |
| --- | --- |
| Purpose | Record documented permitted uses or rights withdrawal. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Authorized source-rights administrator |
| Path parameters | sourceId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 404 source_unavailable; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match; actual documented licence attestation, not clinical authority. Allowed uses exact allowlist; ingestion does not imply redistribution/cache. Source rights decision is recorded in audit_events: moderation_actions has no source_id target (DB-G07). Withdrawal invalidates served content immediately. |
| Authorization | Authorized source-rights administrator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `data_sources`, `sop_documents`, `safety_checklist_versions`, `hospitals`, `audit_events`, `outbox_jobs`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "rights_status": "permitted",
  "allowed_uses": [
    "ingest",
    "embed",
    "quote"
  ],
  "reason_code": "<documented-rights-review>"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "source": {
      "id": "10000000-0000-4000-8000-000000000032",
      "rights_status": "permitted",
      "allowed_uses": [
        "ingest",
        "embed",
        "quote"
      ],
      "reviewed_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### G17 POST /api/v1/admin/sop-documents

| Contract item | Definition |
| --- | --- |
| Purpose | Create a new immutable locale/version SOP edition and draft chunks. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Knowledge editor |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 resource_conflict; 404 source_unavailable; 409 asset_not_ready; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require source identity/actual permitted ingest; sections bounded and ordered; source_asset_id optional own authorized source file instead of inline sections, parser/chunk/index jobs then gate submission. Creator server-derived. No in-place edition-content PATCH: corrections create a new version, not mutate an approved edition. Model/dimension not guessed. |
| Authorization | Knowledge editor. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `sop_documents`, `sop_chunks`, `data_sources`, `media_assets`, `outbox_jobs`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example**

```json
{
  "document_key": "fixture-sop",
  "version": 1,
  "locale": "en",
  "topic": "<reviewed-topic>",
  "title": "[Source-based edition title]",
  "source_id": "10000000-0000-4000-8000-000000000032",
  "source_reference": "https://example.invalid/source",
  "jurisdiction_id": null,
  "supersedes_id": null,
  "translation_of_id": null,
  "sections": [
    {
      "ordinal": 0,
      "section_reference": "section-1",
      "content": "[Source-derived draft text]"
    }
  ]
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "document": {
      "id": "10000000-0000-4000-8000-000000000030",
      "document_key": "fixture-sop",
      "version": 1,
      "locale": "en",
      "approval_status": "draft",
      "published_at": null
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G18 POST /api/v1/admin/sop-documents/{documentId}/submit

| Contract item | Definition |
| --- | --- |
| Purpose | Submit a complete source edition for qualified independent review. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Authorized knowledge editor of edition |
| Path parameters | documentId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 invalid_transition; 409 content_not_ready; 404 source_unavailable; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match; source rights and chunk completeness checked. No publication by submission, no invented review/approval dates. |
| Authorization | Authorized knowledge editor of edition. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `sop_documents`, `sop_chunks`, `data_sources`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "document": {
      "id": "10000000-0000-4000-8000-000000000030",
      "approval_status": "pending_review"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### G19 POST /api/v1/admin/checklists

| Contract item | Definition |
| --- | --- |
| Purpose | Create a stable task identity, initially not publicly enabled. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Knowledge editor |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 resource_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Unique approved task vocabulary; no generated approved checklist body or source, no enable=true input. Public listing requires actually approved applicable content. |
| Authorization | Knowledge editor. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `safety_checklists`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example**

```json
{
  "task_code": "ac_installation"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "checklist": {
      "id": "10000000-0000-4000-8000-000000000040",
      "task_code": "ac_installation",
      "enabled": false
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G20 POST /api/v1/admin/checklists/{checklistId}/versions

| Contract item | Definition |
| --- | --- |
| Purpose | Create a source-based draft checklist edition and items. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Knowledge editor |
| Path parameters | checklistId: UUID |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 resource_conflict; 404 source_unavailable; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Validate fixed clarification JSON format, bounded ordered items and source rights; no executable conditions. Creator derived, no approval fields; later corrections are new immutable editions. Clinical instructions here are placeholders, not authored by this design. |
| Authorization | Knowledge editor. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `safety_checklists`, `safety_checklist_versions`, `safety_checklist_items`, `data_sources`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example**

```json
{
  "version": 1,
  "locale": "en",
  "title": "[Source-derived checklist title]",
  "source_id": "10000000-0000-4000-8000-000000000032",
  "source_reference": "https://example.invalid/checklist",
  "hazards": [],
  "ppe_requirements": [],
  "clarification_schema": {},
  "professional_escalation": "[Reviewed-source draft escalation text]",
  "items": [
    {
      "ordinal": 0,
      "instruction": "[Source-derived draft item]",
      "hazards": [],
      "ppe_requirements": [],
      "stop_condition": null,
      "requires_professional": false
    }
  ]
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "checklist_version": {
      "id": "10000000-0000-4000-8000-000000000041",
      "version": 1,
      "locale": "en",
      "approval_status": "draft"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G21 POST /api/v1/admin/checklist-versions/{versionId}/submit

| Contract item | Definition |
| --- | --- |
| Purpose | Submit a complete checklist edition for clinical/safety review. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Authorized knowledge editor |
| Path parameters | versionId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 invalid_transition; 409 content_not_ready; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match; supported task, complete source/version/items/clarifications. G06 qualified review is separate; no general moderator publication right. |
| Authorization | Authorized knowledge editor. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `safety_checklist_versions`, `safety_checklist_items`, `data_sources`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "checklist_version": {
      "id": "10000000-0000-4000-8000-000000000041",
      "approval_status": "pending_review"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### G22 POST /api/v1/admin/hospitals

| Contract item | Definition |
| --- | --- |
| Purpose | Import/register a sourced facility without claiming verification. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Hospital curator |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 resource_conflict; 404 source_unavailable; 422 location_invalid; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Actual source must allow needed import/cache; finite point and at least one name; unique source/external ID. Reject verified fields/reviewer, beds/open status/ETA. Do not make a network/provider call merely from a user-submitted URL. |
| Authorization | Hospital curator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `hospitals`, `data_sources`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example**

```json
{
  "source_id": "10000000-0000-4000-8000-000000000032",
  "external_id": "<source-record-key>",
  "name_en": "<source-provided name>",
  "name_ur": null,
  "coordinates": {
    "latitude": 31.5,
    "longitude": 74.3
  },
  "address": null,
  "phones": null,
  "facility_kind": "<source-provided category>",
  "source_observed_at": null
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "hospital": {
      "id": "10000000-0000-4000-8000-000000000100",
      "verification_status": "imported",
      "verified_fields": []
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G23 POST /api/v1/admin/hospitals/{hospitalId}/verification

| Contract item | Definition |
| --- | --- |
| Purpose | Record actual per-field facility verification. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Hospital curator |
| Path parameters | hospitalId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 404 source_unavailable; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match; each field genuinely checked against permitted source; future review due. Never infer whole-facility capability, bed availability or emergency response from verified phone number. Log metadata/reference only. |
| Authorization | Hospital curator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `hospitals`, `data_sources`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "verified_fields": [
    "phones"
  ],
  "review_due_at": "2027-01-01T09:00:00Z",
  "reason_code": "<actual-verification-reference>"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "hospital": {
      "id": "10000000-0000-4000-8000-000000000100",
      "verification_status": "verified",
      "verified_fields": [
        "phones"
      ],
      "verified_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### G24 POST /api/v1/admin/jurisdictions

| Contract item | Definition |
| --- | --- |
| Purpose | Register a launch-area identity without assuming coverage. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Administrator |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 resource_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Unique code and bounded real names; no invented polygon/coverage or enabled=true at creation. |
| Authorization | Administrator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `jurisdictions`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example**

```json
{
  "code": "<approved-area-code>",
  "name_en": "<area name>",
  "name_ur": "<Urdu area name>"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "jurisdiction": {
      "id": "10000000-0000-4000-8000-000000000013",
      "enabled": false
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G25 POST /api/v1/admin/emergency-contacts

| Contract item | Definition |
| --- | --- |
| Purpose | Create a sourced draft contact/instruction configuration. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Authorized contact administrator |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 404 source_unavailable; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Source provenance and supported locale required; no unverified regional 1122 coverage assertion or medical generation. Client cannot approve its own fields by setting reviewed_by. |
| Authorization | Authorized contact administrator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `emergency_contacts`, `jurisdictions`, `data_sources`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example**

```json
{
  "jurisdiction_id": "10000000-0000-4000-8000-000000000013",
  "locale": "en",
  "service_name": "<actual local service>",
  "phone": "<verified contact to be reviewed>",
  "instruction": "[Source-based contact instruction draft]",
  "source_id": "10000000-0000-4000-8000-000000000032"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "contact": {
      "id": "10000000-0000-4000-8000-000000000012",
      "approval_status": "draft",
      "published_at": null
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G26 POST /api/v1/admin/emergency-contacts/{contactId}/decision

| Contract item | Definition |
| --- | --- |
| Purpose | Approve/reject genuine jurisdictional contact verification. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Authorized contact administrator |
| Path parameters | contactId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 404 source_unavailable; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match and actual source/coverage evidence; no fabricated review. Contact record absent from moderation_actions typed targets: use audit_events, not a fake FK (DB-G07). Emergency instructions must be reviewed contact/escalation text, not newly prescribed clinical content. |
| Authorization | Authorized contact administrator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `emergency_contacts`, `jurisdictions`, `data_sources`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "decision": "approve",
  "review_due_at": "2027-01-01T09:00:00Z",
  "publish": true,
  "reason_code": "<actual-contact-review>"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "contact": {
      "id": "10000000-0000-4000-8000-000000000012",
      "approval_status": "approved",
      "reviewed_at": "2026-12-02T09:00:00Z",
      "published_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### G27 POST /api/v1/admin/policies

| Contract item | Definition |
| --- | --- |
| Purpose | Propose a versioned dispatch/retention/quota/safety configuration. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Administrator; clinical editor capability for safety draft |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 201 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 resource_conflict; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Validate kind-specific fixed JSON schema P and version uniqueness; examples are proposed pilot values, not approval. No API keys/provider tokens/URLs in arbitrary settings. policy_versions lacks created_by/independent proposal record (DB-G08); do not autoapprove safety rules. |
| Authorization | Administrator; clinical editor capability for safety draft. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `policy_versions`, `jurisdictions`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |

**Request body example**

```json
{
  "policy_kind": "dispatch",
  "version": 1,
  "jurisdiction_id": "10000000-0000-4000-8000-000000000013",
  "settings": {
    "radii_m": [
      2000,
      5000,
      10000
    ],
    "wave_timeout_seconds": 90,
    "max_open_seconds": 600,
    "max_recipients_per_wave": 5
  }
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "policy": {
      "id": "10000000-0000-4000-8000-000000000080",
      "policy_kind": "dispatch",
      "version": 1,
      "status": "draft"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### G28 POST /api/v1/admin/policies/{policyId}/decision

| Contract item | Definition |
| --- | --- |
| Purpose | Activate/retire an actually approved nonclinical policy version. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Administrator; safety path additionally requires qualified independent review |
| Path parameters | policyId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 409 resource_conflict; 501 schema_support_missing; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match and serialized one-effective-policy-per-kind/scope checks. Safety approval blocked with schema_support_missing until independent creator/review evidence gap DB-G08 is resolved; no arbitrary clinical text activation. General policy/contact/source reviews use audit_events, not unsupported moderation target FKs. |
| Authorization | Administrator; safety path additionally requires qualified independent review. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `policy_versions`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "decision": "approve",
  "effective_at": "2026-12-02T09:00:00Z",
  "reason_code": "<owner-approved-policy-review>"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "policy": {
      "id": "10000000-0000-4000-8000-000000000080",
      "policy_kind": "dispatch",
      "status": "approved",
      "approved_at": "2026-12-02T09:00:00Z",
      "effective_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### G29 GET /api/v1/moderation/reviews/{kind}/{resourceId}

| Contract item | Definition |
| --- | --- |
| Purpose | Read a specifically authorized review target with needed private fields. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Per-kind actual assigned review scope, or own knowledge-editor preview as defined in R |
| Path parameters | kind: R review-kind enum (withdraw excludes blog_version); resourceId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 503 review_scope_unconfigured; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Typed allowlisted projection only; private evidence bytes require separate media link. Review assignment must be real, not inferred from reviewed_by; no default broad private read. DB-G05 requires a selected resource-scope assignment policy. Own created SOP/checklist draft preview may use current knowledge_editor plus created_by identity; it does not grant independent decision rights. |
| Authorization | Per-kind actual assigned review scope, or own knowledge-editor preview as defined in R. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `blog_post_versions`, `blog_posts`, `sop_documents`, `sop_chunks`, `safety_checklist_versions`, `safety_checklist_items`, `responder_profiles`, `responder_verifications`, `user_role_grants`, `media_assets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "review": {
      "kind": "blog_version",
      "resource_id": "10000000-0000-4000-8000-000000000051",
      "status": "pending_review",
      "title": "[Submitted draft title]",
      "body": "[Private submitted contribution]"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### G30 PATCH /api/v1/admin/jurisdictions/{jurisdictionId}

| Contract item | Definition |
| --- | --- |
| Purpose | Enable/disable reviewed launch coverage. |
| Implementation status | New target; not implemented or verified by this document. New privileged functionality; reuse server identity/deadline/error patterns only. |
| Authentication | User |
| Required permission | Administrator |
| Path parameters | jurisdictionId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 428 precondition_required; 412 precondition_failed; 503 service_configuration_missing; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Require If-Match; enabling requires actual jurisdiction/contact/operational approval and configured policies. No geography boundaries exist in current schema (DB-G09); do not infer polygon validation or global coverage. |
| Authorization | Administrator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `jurisdictions`, `emergency_contacts`, `policy_versions`, `audit_events`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic non-request replay receipt (DB-G02). Conditional transitions/unique constraints prevent duplicate state changes; never auto-retry creation POST. |
| Response/precondition headers | ETag on authorized snapshot/mutation result; If-Match required where stated. Never include private payload in tag. |

**Request body example**

```json
{
  "enabled": true
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "jurisdiction": {
      "id": "10000000-0000-4000-8000-000000000013",
      "enabled": true
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090",
    "etag": "<server-generated-resource-etag>"
  }
}
```

### G31 GET /api/v1/admin/users/{userId}/role-grants

| Contract item | Definition |
| --- | --- |
| Purpose | List a target user's controlled grants for authorized administration. |
| Implementation status | New target; not implemented or verified by this document. New role administration endpoint. |
| Authentication | User |
| Required permission | Current administrator |
| Path parameters | userId: UUID |
| Query parameters | cursor; limit 1..100 default 20; capability optional allowlisted; revoked boolean optional; sort=created_at_desc. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Minimized grant records only; no evidence, private location, tokens or healthcare data. Role list is not permission to impersonate target or approve clinical qualifications. |
| Authorization | Current administrator. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `profiles`, `user_role_grants`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | ADMIN; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | GET read is safe; no mutation or generic replay record. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "id": "10000000-0000-4000-8000-000000000071",
        "capability": "community_responder",
        "scope_code": "<approved-scope>",
        "valid_from": "2026-12-02T09:00:00Z",
        "expires_at": null,
        "revoked_at": null
      }
    ],
    "next_cursor": null
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

## H. Shared private media

### H01 POST /api/v1/media

| Contract item | Definition |
| --- | --- |
| Purpose | Upload purpose-bound private media through a bounded server path. |
| Implementation status | New target; not implemented or verified by this document. Reuse private Storage upload and audio validation; manifest/scanning/purpose scoping new. |
| Authentication | User |
| Required permission | Own resource purpose or explicit editor/verifier permission |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 202 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 413 payload_too_large; 415 unsupported_media_type; 422 audio_invalid; 409 asset_not_ready; 503 media_unavailable; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Actual wire multipart; kind selects bucket, never client bucket/path/owner. Respect Storage plan limits/scanning; ready only after verified finalize. Pre-request audio has own owner/purpose but no public download until linked. Partial upload/database failures schedule reconciliation; duplicate POST may create an orphan, never a duplicate request. For non-audio/document inspection unavailable, fail closed. |
| Authorization | Own resource purpose or explicit editor/verifier permission. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `media_assets`, `profiles`, `requests`, `blog_posts`, `blog_post_versions`, `sop_documents`, `responder_verifications`, `outbox_jobs`, `rate_limit_buckets`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | MEDIA; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay record; apply stated resource/lease guards. |

**Request body example (multipart descriptor, not JSON wire)**

```json
{
  "kind": "request_audio",
  "parent_type": null,
  "parent_id": null,
  "file": "<binary multipart part>"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "asset": {
      "id": "10000000-0000-4000-8000-000000000060",
      "kind": "request_audio",
      "mime_type": "audio/webm",
      "byte_size": 4096,
      "state": "quarantined"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### H02 GET /api/v1/media/{assetId}

| Contract item | Definition |
| --- | --- |
| Purpose | Read authorized minimal upload/asset status. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; not present or verified. |
| Authentication | User |
| Required permission | Owner or authorized linked-resource reviewer |
| Path parameters | assetId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No object_path/bucket/hash/public URL; linked permission checked. Owner may inspect own pending upload status without thereby obtaining a private download link. |
| Authorization | Owner or authorized linked-resource reviewer. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `media_assets`, `requests`, `request_private_details`, `blog_posts`, `blog_post_versions`, `responder_verifications`, `sop_documents`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | READ; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay record; apply stated resource/lease guards. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "asset": {
      "id": "10000000-0000-4000-8000-000000000060",
      "kind": "request_audio",
      "state": "quarantined",
      "mime_type": "audio/webm",
      "byte_size": 4096
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### H03 POST /api/v1/media/{assetId}/download-link

| Contract item | Definition |
| --- | --- |
| Purpose | Issue a short private download after current parent authorization. |
| Implementation status | New target; not implemented or verified by this document. Reuse createSignedUrl only after replacing broad signing with scoped parent access. |
| Authentication | Public or User |
| Required permission | Ready current published permitted resource, or creator/active-assignee/authorized reviewer |
| Path parameters | assetId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 asset_not_ready; 410 resource_expired; 503 media_unavailable; 404 source_unavailable; 401 authentication_required; 401 session_expired; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Match typed actual parent linkage/purpose; never trust bare ID or owner/prefix. Audio requires creator/active assignee; public only approved visible cover or explicitly redistributable source. Quarantined/expired/unrelated deny. TTL proposed 60 seconds, legacy five minutes preserved until explicit change; actual signing/playback must be verified. |
| Authorization | Ready current published permitted resource, or creator/active-assignee/authorized reviewer. Public capability never widens private-object access; any owner-bound operation requires the matching user. |
| Database tables | `media_assets`, `requests`, `request_private_details`, `blog_posts`, `blog_post_versions`, `responder_verifications`, `sop_documents`, `data_sources`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | MEDIA; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Issuance is not replay-cached; reauthorize each time, no persistent signed URL. |

**Request body example**

```json
{
  "purpose": "request_audio",
  "parent_id": "10000000-0000-4000-8000-000000000010"
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "download_url": "https://storage.example.invalid/signed-object",
    "expires_at": "2026-12-02T09:01:00Z"
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### H04 DELETE /api/v1/media/{assetId}

| Contract item | Definition |
| --- | --- |
| Purpose | Request authorized removal and durable Storage reconciliation. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; not present or verified. |
| Authentication | User |
| Required permission | Own removable unlinked/draft asset or approved resource erasure workflow |
| Path parameters | assetId: UUID |
| Query parameters | None. |
| Success HTTP status | 202 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 409 asset_in_use; 401 authentication_required; 401 session_expired; 403 account_suspended; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No arbitrary deletion of active shared/approved/retained assets; check incoming references and consent/account workflow. Revoke access synchronously, actual bytes deleted via supported Storage API/job, not raw SQL. |
| Authorization | Own removable unlinked/draft asset or approved resource erasure workflow. Verify active session/current grants and object ownership or assigned review scope; no client-submitted role/actor authority. |
| Database tables | `media_assets`, `outbox_jobs`, `request_private_details`, `blog_post_versions`, `profiles`, `sop_documents`, `responder_verifications`; shared rate_limit_buckets/policy_versions as appropriate. |
| Rate limits | MEDIA; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Repeated desired removal is idempotent; pending/deleted own asset returns safe receipt. |

**Request body example (no body)**

```json
null
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "asset": {
      "id": "10000000-0000-4000-8000-000000000060",
      "state": "deletion_pending"
    },
    "deletion_scheduled": true
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

## I. Internal geographic matching, dispatch and durable jobs

### I01 POST /api/internal/v1/jobs/claim

| Contract item | Definition |
| --- | --- |
| Purpose | Claim bounded due outbox jobs with durable leases. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; not present or verified. |
| Authentication | Worker |
| Required permission | Authenticated scheduler/worker kind allowlist |
| Path parameters | None. |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 worker_auth_required; 503 service_configuration_missing; 403 permission_denied; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No user/moderator/admin token accepted. Atomic SKIP LOCKED-style claim, fixed allowed kinds, configured bounded batch/lease duration; lease_owner changes each claim to fence expired workers. Payload IDs only; no sensitive content. Worker attestation/transport selection is unresolved, so not activated by this document. |
| Authorization | Authenticated scheduler/worker kind allowlist. Server/job identity and lease/kind checked; end-user roles never suffice. |
| Database tables | `outbox_jobs`; operational worker identity is not an end-user DB role. |
| Rate limits | WORKER; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Lease fencing prevents same-job concurrent effect; repeated claim can return a different job and is not generic HTTP replay. |

**Request body example**

```json
{
  "kinds": [
    "dispatch"
  ],
  "limit": 10
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "items": [
      {
        "job_id": "10000000-0000-4000-8000-000000000090",
        "kind": "dispatch",
        "request_id": "10000000-0000-4000-8000-000000000010",
        "lease_owner": "<new-opaque-lease>",
        "lease_until": "2026-12-02T09:00:30Z",
        "attempts": 1
      }
    ]
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### I02 POST /api/internal/v1/requests/{requestId}/match-responders

| Contract item | Definition |
| --- | --- |
| Purpose | Find eligible nearest-first candidates without exposing a public responder directory. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; not present or verified. |
| Authentication | Worker |
| Required permission | Current matching job lease |
| Path parameters | requestId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 worker_auth_required; 409 lease_conflict; 409 request_not_open; 503 service_configuration_missing; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Use authorized stored origin and approved wave policy, no caller-supplied origin/radius/recipients. Fresh consent/capability/capacity/self-exclusion checks; internal result contains no points/raw distance/transcript. Geographic provider/extension prerequisites unverified; acceptance rechecks all rights. |
| Authorization | Current matching job lease. Server/job identity and lease/kind checked; end-user roles never suffice. |
| Database tables | `requests`, `help_request_locations`, `incident_categories`, `responder_profiles`, `responder_verifications`, `responder_availability`, `responder_locations`, `user_role_grants`, `profiles`, `policy_versions`; operational worker identity is not an end-user DB role. |
| Rate limits | WORKER; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | No generic replay record; apply stated resource/lease guards. |

**Request body example**

```json
{
  "job_id": "10000000-0000-4000-8000-000000000090",
  "lease_owner": "<current-server-lease>",
  "expected_attempts": 1,
  "generation": 0
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "candidates": [
      {
        "responder_id": "10000000-0000-4000-8000-000000000002",
        "distance_bucket": "<coarse-distance-band>",
        "rank": 1
      }
    ],
    "generation": 0
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### I03 POST /api/internal/v1/requests/{requestId}/dispatch

| Contract item | Definition |
| --- | --- |
| Purpose | Create bounded eligible wave/invitations and delivery jobs. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; not present or verified. |
| Authentication | Worker |
| Required permission | Current dispatch lease, OPEN request/version/generation |
| Path parameters | requestId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 worker_auth_required; 409 lease_conflict; 409 request_not_open; 409 version_conflict; 503 service_configuration_missing; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Server recomputes/validates candidates via I02; no public manual broadcast list. Wave and unique recipient/generation invitations + deduped notify jobs commit together. Already notified recipients not duplicated; queued_count is not transport success. |
| Authorization | Current dispatch lease, OPEN request/version/generation. Server/job identity and lease/kind checked; end-user roles never suffice. |
| Database tables | `requests`, `request_dispatch_waves`, `responder_dispatches`, `outbox_jobs`, `help_request_events`, `policy_versions`; operational worker identity is not an end-user DB role. |
| Rate limits | WORKER; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Outbox dedupe + unique wave/recipient/generation; repeated job resumes persisted work instead of resending blindly. |

**Request body example**

```json
{
  "job_id": "10000000-0000-4000-8000-000000000090",
  "lease_owner": "<current-server-lease>",
  "expected_attempts": 1,
  "expected_request_version": "1",
  "generation": 0
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "request_id": "10000000-0000-4000-8000-000000000010",
    "wave_no": 1,
    "queued_count": 1,
    "delivered_count": 0
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### I04 POST /api/internal/v1/requests/{requestId}/escalate

| Contract item | Definition |
| --- | --- |
| Purpose | Handle a due no-responder deadline and bounded radius expansion/expiry. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; not present or verified. |
| Authentication | Worker |
| Required permission | Current timeout lease and authoritative deadline |
| Path parameters | requestId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 worker_auth_required; 409 lease_conflict; 409 request_not_open; 409 version_conflict; 409 deadline_not_due; 503 service_configuration_missing; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | No client-chosen radius/expiry. Lock request, reject accepted/cancelled/completed/expired/stale job; use configured radius/deadline bounds. Final expiry is terminal; emergency instruction is available immediately, never only after this timeout. No guaranteed arrival. |
| Authorization | Current timeout lease and authoritative deadline. Server/job identity and lease/kind checked; end-user roles never suffice. |
| Database tables | `requests`, `request_dispatch_waves`, `responder_dispatches`, `help_request_events`, `outbox_jobs`, `policy_versions`; operational worker identity is not an end-user DB role. |
| Rate limits | WORKER; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Deduped deadline/generation job with atomic event/outbox; stale retry cannot reopen or expand a terminal request. |

**Request body example**

```json
{
  "job_id": "10000000-0000-4000-8000-000000000090",
  "lease_owner": "<current-server-lease>",
  "expected_attempts": 1,
  "expected_request_version": "1",
  "generation": 0
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "request_id": "10000000-0000-4000-8000-000000000010",
    "action": "next_wave_queued",
    "status": "pending",
    "emergency_reminder_queued": true
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

### I05 POST /api/internal/v1/dispatches/{dispatchId}/delivery-results

| Contract item | Definition |
| --- | --- |
| Purpose | Record actual transport outcome and emit minimized private status hint. |
| Implementation status | New target; not implemented or verified by this document. New target endpoint; not present or verified. |
| Authentication | Worker |
| Required permission | Authenticated delivery worker/current matching lease |
| Path parameters | dispatchId: UUID |
| Query parameters | None. |
| Success HTTP status | 200 |
| Error responses | 400 invalid_request; 422 validation_failed; 429 rate_limited; 503 service_unavailable; 500 internal_error; 401 worker_auth_required; 409 lease_conflict; 409 invalid_transition; 503 service_configuration_missing; 403 permission_denied; 404 resource_not_found; 503 quota_unavailable. Common envelope and safe recovery in [error catalogue](api-error-catalog.md). |
| Validation | Only sent/delivered/failed with actual signed/provider evidence; delivered requires actual acknowledgement, never assumed from queueing. No client accepted state. Reject stale lease/version, do not regress closed/accepted/expired state; selected transport adapter may impose extra callback validation, not configured here. |
| Authorization | Authenticated delivery worker/current matching lease. Server/job identity and lease/kind checked; end-user roles never suffice. |
| Database tables | `responder_dispatches`, `outbox_jobs`, `notification_subscriptions`, `requests`; operational worker identity is not an end-user DB role. |
| Rate limits | WORKER; resolve actual approved limits server-side, not client input. |
| Idempotency / duplicates | Idempotent monotonic delivery outcome under dispatch/outbox identity; no raw callback payload retained. |

**Request body example**

```json
{
  "job_id": "10000000-0000-4000-8000-000000000090",
  "lease_owner": "<current-server-lease>",
  "expected_attempts": 1,
  "outcome": "sent",
  "error_code": null
}
```

**Successful response example**

```json
{
  "success": true,
  "data": {
    "dispatch": {
      "id": "10000000-0000-4000-8000-000000000011",
      "state": "sent",
      "sent_at": "2026-12-02T09:00:00Z"
    }
  },
  "meta": {
    "request_id": "10000000-0000-4000-8000-000000000090"
  }
}
```

## 5. Required sequences

### Cited first-aid answer

```mermaid
sequenceDiagram
  participant U as Browser user
  participant A as Next.js API
  participant S as Reviewed safety rules
  participant R as Approved SOP retrieval
  participant L as Groq adapter
  participant D as Supabase
  U->>A: B01 question + locale or corrected transcript
  A->>A: Validate, authorize context and apply bounded cheap abuse checks
  A->>S: Check current turn/context before generated guidance
  alt Emergency red flag
    S-->>A: Reviewed emergency response mode
    A->>A: Prepare reviewed emergency instruction; optional separate help action
  else No emergency trigger
    A->>A: Reserve paid-service quota before retrieval/provider calls
    A->>R: Retrieve current approved permitted editions
    R->>D: Scope, rights, review expiry, locale and vector/lexical search
    D-->>R: Bounded evidence and citation IDs
    alt Weak, absent or conflicting evidence
      A->>A: Prepare reviewed safe fallback
    else Adequate approved evidence
      A->>L: Minimal question and retrieved approved text
      L-->>A: Constrained draft answer/citation references
      A->>R: Recheck grounding, IDs and current source publication
      A->>A: Prepare grounded text and actual citations
    end
  end
  opt Explicit saved session
    A->>D: Owner/ordinal check; atomic messages and citation append
    D-->>A: Confirm commit or explicitly report failed/unknown save
  end
  A-->>U: Answer + actual citations; truthful persistence outcome or save error
  opt User requests audio
    U->>A: B08 exact displayed text + bound speech grant
    A->>A: Revalidate proof, source/policy freshness and quota
    A-->>U: Approved-language audio or explicit text-only failure
  end
```

For B04 saved messages, commit the atomic append **before** claiming successful persistence. A reviewed emergency answer may still return with the explicit failed or unknown save outcome defined in section 3; ordinary failed saved writes return the documented error. The optional block depicts an alternative saved-session path, not storing transient chat without consent. Provider failure never turns into a fixed sample transcript/answer.

### Dispatch and exclusive acceptance

```mermaid
sequenceDiagram
  participant Q as Requester
  participant A as Next.js API
  participant D as Supabase transaction
  participant W as Authorized worker
  participant R1 as Eligible responder 1
  participant R2 as Eligible responder 2
  Q->>A: C01 confirmed authenticated request + Idempotency-Key
  A->>D: Create canonical requests/details/private point/event/outbox
  D-->>A: Commit pending request
  A-->>Q: 201 persisted; delivery only queued
  W->>A: I02/I03 with current job lease
  A->>D: Eligible nearest-first candidates and bounded invitations
  A-->>R1: Private coarse invitation hint
  A-->>R2: Private coarse invitation hint
  par Concurrent acceptance
    R1->>A: C13 own dispatch + version/generation/key
    A->>D: Lock responder capacity then request; recheck eligibility
  and Competing acceptance
    R2->>A: C13 own dispatch + version/generation/key
    A->>D: Same canonical request lock and invariant checks
  end
  D-->>A: Exactly one owner; events/outbox committed
  A-->>R1: 200 accepted receipt if winner
  A-->>R2: 409 request_not_open if loser
  Note over R1,R2: Winner labels illustrative; either eligible responder may win
  R1->>A: C02/C05/H03 fresh scoped detail/location/media read
  A->>D: Recheck current active assignment and deadlines
  A-->>R1: Only authorized necessary private information
  Note over A,W: Deadline jobs stop on acceptance; no community response replaces emergency service
```

The diagram simplifies winner identity; actual code must handle either result and real database contention. Notifications/Realtime do not carry exact location or audio and cannot grant acceptance. Decline closes only one's own invitation. Timeout I04 expands bounded waves or expires an OPEN case; it never reopens a terminal case.

## 6. Database/API gap and decision register

These are explicit reconciliations with the unchanged authoritative design, not schema changes hidden in DTOs.

| Gap | Finding | Contract recommendation / activation gate |
| --- | --- | --- |
| DB-G01 | No checklist completion/history tables or columns | E05 is stateless progress checking with persisted=false; no completion ID/history endpoint. Persisted history needs a separately approved schema addition. Do not return fake empty history as working persistence |
| DB-G02 | operation_idempotency stores only result_request_id/result_code | Help mutations replay minimized request receipts. No generic blog/chat/media/admin response replay or exact-once billing; approve generalized result storage before promising it |
| DB-G03 | Dispatch state has no declined value, declined_at or close_reason; events have no dispatch_id FK | C14 closes own invitation and records normalized request-level decline event. C12 persists/reports closed, not a fictitious declined state. Detailed per-dispatch decline analytics/history requires approved model extension |
| DB-G04 | chat_messages persists four response_mode values, not fallback_reason/structured emergency outcome | Live Q distinguishes low-evidence/unsafe/unsupported/provider failure; saved history omits unavailable structured reason. Add explicit schema support before claiming machine-readable historical safety analytics |
| DB-G05 | No durable clinical/application/verification review-assignment table | Reports use assigned_moderator_id. Recommend actual resource-scoped user_role_grants for initial manual assignments only if approved; otherwise private review reads/decisions fail closed, not broad access |
| DB-G06 | Revocation/expired training/consent during an active assignment and maximum active assistance duration unresolved | Preserve ownership/terminal safety; no silent reassign or automatic completion. Approve exception/cancellation/access policy before activating affected flows; OPEN timeout is not accepted-case expiry |
| DB-G07 | moderation_actions lacks source/contact/policy/hospital/responder-profile/blog-parent targets | Use existing audit_events typed resource metadata for those operations; never put the ID into an unrelated FK. Typed blog-version/SOP/checklist/verification/report decisions use supported moderation targets |
| DB-G08 | policy_versions has no created_by/proposal-review record | Do not invent persisted proposer or infer independent clinical-policy review from ephemeral logs. Safety-policy approval blocked until identity/review evidence model is approved; nonclinical approval still needs actual owner decision |
| DB-G09 | Jurisdictions have names/code but no boundary polygons or area catalogue | Do not claim geofence validation. Coarse-area/coverage derivation needs a verified configured strategy/provider; public region selection alone does not prove operational coverage |
| DB-G10 | No persistent transient chat or one-use speech-grant store | Public chat/context is transient; short-lived signed approved-text proof is quota-limited, not one-use or saved history. Approve signing/context/key handling before implementation; no provider credentials exposed |
| DB-G11 | SOP/checklist editions have no submitted_at or precise queued-review timestamp | G05 queue_time explicitly uses created_at fallback/basis for these kinds. Accurate submission-age metrics require an approved field/event model; do not invent timestamps |
| DB-G12 | Immediate per-session JWT revocation not modeled | Logout follows Supabase token semantics; cannot promise instant invalidation. Separate session-revocation design only if owner requires it |

No compatibility decision automatically links legacy token requests to accounts or grants legacy providers community privileges. No hosted catalogue, extension, Storage/Realtime policy, reviewer qualification or external provider is assumed verified.

**Unresolved business/deployment decisions:** proposal reconciliation; jurisdiction/emergency coverage and source rights; qualified reviewers/training taxonomy and assigned scopes; active-case revocation/cancellation/retention; quotas, timeouts, capacity/wave budgets; embeddings/speech/maps/notification choices; backup/erasure and anonymous display; optional reactions; exact worker attestation and future auth-cookie decisions. Unsupported or unapproved operation paths fail closed, never return mock success.

## 7. Reuse, new work and verification standard

- Reuse existing Next.js/Supabase foundation, SDK session verification, audio controls/validation/private storage, Groq/HF adapter structure and row-locked ownership invariants. Reuse does not mean the target route or bilingual/clinical feature exists.
- New implementation is required for all target v1 handlers/projections, account/profile/capability flows, RAG/citations/emergency safety, Urdu/English STT/TTS, dispatch geography/jobs/status delivery, hospitals, checklist evaluation, blogs/moderation/administration and scoped media manifests.
- Preserve existing APIs through a staged compatible migration; new DTOs do not authorize editing application files in this task.
- Release blockers remain fixed sample transcription fallback, provider-wide reads and missing shared API quotas. Also test legacy downgrade attempts, races, invalid states, empty data, provider/DB outages and refresh/reconnect independently.
- Documentation validation checks route uniqueness, counts, JSON syntax, local links, error references, referenced table names and unchanged pre-existing file hashes. It is not endpoint, DB, browser, speech, maps or Realtime verification. No implementation/test execution or Mini-task 4 is started.

