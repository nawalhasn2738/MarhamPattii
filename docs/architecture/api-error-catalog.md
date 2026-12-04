# API error catalogue

Status: target v1 contract only. None of these normalized codes is claimed consistently implemented in today's routes. See [endpoint catalogue](api-contracts.md), [security](api-security-rules.md) and [Realtime](api-realtime-contracts.md).

## Envelope and redaction

```json
{"success":false,"error":"The operation could not be completed.","code":"service_unavailable","details":[],"request_id":"10000000-0000-4000-8000-000000000090"}
```

error is safe localized human text, code is a stable lowercase machine value, details is a bounded array of allowlisted field/reason, retry-after or schema-decision metadata objects, request_id is an opaque correlation UUID. Do not echo values, database statements, constraint names, stack traces, full provider bodies/URLs, session/provider credentials, exact location, health text, evidence or signed media links. A field can be named without returning its submitted value. Production and development public v1 errors have the same redaction boundary.

Malformed JSON/unknown input is 400; semantically invalid allowed fields 422; absent/invalid user identity 401; global missing capability 403; missing or inaccessible object 404. Only an already legitimately visible/owned target may return a state-specific 403/409/410. A genuinely failing database query is 503/500, not an empty list or 404.

Supabase/AI/provider credential failures are server dependency/configuration failures, not the end user's session_expired. Normalize upstream errors; never propagate provider 401/403 or its raw body directly.

## Stable code table

| Code | HTTP | Meaning | Safe recovery/behavior |
| --- | ---: | --- | --- |
| invalid_request | 400 | Malformed JSON, unknown input/filter or incompatible body. | Correct syntax; never echo input values. |
| validation_failed | 422 | Well-formed input violates declared constraints. | Return field names and reason codes only. |
| authentication_required | 401 | Required user identity absent. | Sign in; never put credentials in a URL. |
| session_expired | 401 | Presented Supabase session invalid or expired. | Refresh once through SDK; do not automatically replay writes. |
| invalid_credentials | 401 | Supabase login rejected. | Generic message without account enumeration. |
| account_suspended | 403 | Current account status denies action. | Return no private or clinical payload. |
| permission_denied | 403 | Required capability or scope absent. | Never trust frontend role state. |
| resource_not_found | 404 | Resource missing or outside actor scope. | Identical non-enumerating response. |
| precondition_required | 428 | Required If-Match or creation precondition missing. | Fetch authorized current ETag. |
| precondition_failed | 412 | If-Match fails against locked current resource. | Refresh/reconcile; never overwrite automatically. |
| version_conflict | 409 | Expected version, generation, ordinal or attempts stale. | Fetch current authorized snapshot. |
| resource_conflict | 409 | Unique relation or incompatible existing resource. | Never delete existing data to make retry pass. |
| invalid_transition | 409 | State does not permit action. | Terminal states never reopen. |
| resource_expired | 410 | Own known resource or authorized access expired. | Check ownership first; hidden resources use 404. |
| idempotency_required | 400 | Required UUID Idempotency-Key absent or invalid. | Use one key for the intended operation. |
| idempotency_conflict | 409 | Same actor/operation/key used with different canonical input. | Do not reuse a key for a different operation. |
| operation_in_progress | 409 | Same operation reservation still processing. | Bounded wait then scoped read; no new-key retry. |
| idempotency_expired | 409 | Replay key expired or target tombstoned. | Do not silently recreate a deleted request. |
| idempotency_not_supported | 400 | Replay header supplied to unsupported operation. | Only documented help mutations support replay receipts. |
| rate_limited | 429 | Persistent quota would be exceeded. | Retry-After seconds; static emergency instruction remains available. |
| quota_unavailable | 503 | Shared limiter unavailable. | Fail closed for writes/paid calls, not static emergency guidance. |
| unsupported_locale | 422 | Urdu/English locale cannot be resolved. | Offer explicit selection or correction. |
| unsupported_media_type | 415 | MIME or actual content format unsupported. | Use supported format; no URL ingestion. |
| payload_too_large | 413 | JSON or streaming media exceeds declared maximum. | Reject before full buffering where possible. |
| audio_invalid | 422 | Silent, short, corrupt or undecodable audio. | Retry or type; no fixed sample transcript. |
| empty_transcript | 422 | Real provider returned no usable transcription. | Retry/correct or use text. |
| speech_unavailable | 503 | Required real STT/TTS capability unavailable. | Keep text path; no silent language/provider substitution. |
| speech_grant_invalid | 403 | Approved-text proof has wrong hash, locale, owner, purpose or expiry. | Request a fresh approved response/grant. |
| source_unavailable | 404 | Required approved/current/permitted source unavailable. | Hide unpublished source; chat uses reviewed safe fallback. |
| ai_unavailable | 503 | Neither grounded response nor reviewed fallback available. | No unsupported model output. |
| safety_configuration_unavailable | 503 | Required reviewed rules/fallback configuration unavailable. | Show bundled general emergency instruction; no generated guidance. |
| emergency_contacts_unavailable | 503 | No verified current contact for requested jurisdiction. | Never invent a number or regional coverage. |
| asset_not_ready | 409 | Asset pending, quarantined or wrong purpose. | Wait for actual validation; deny download. |
| asset_in_use | 409 | Asset linked/retained and cannot be independently deleted. | Use authorized parent/erasure workflow. |
| media_unavailable | 503 | Storage/scan/signing dependency unavailable. | Retry safely; reconcile partial writes. |
| ownership_required | 403 | Visible target action requires creator/assignee ownership. | Do not disclose unrelated ownership. |
| responder_ineligible | 403 | Current approval/capability/consent requirements fail. | No exact incident details. |
| capacity_conflict | 409 | Serialized active capacity would be exceeded. | Preserve existing assignments. |
| dispatch_expired | 409 | Own invitation expired or invalidated. | Do not accept a stale invitation. |
| request_not_open | 409 | Request already owned, terminal or not OPEN. | Clear conflict without winning responder's private data. |
| location_invalid | 422 | Coordinate, accuracy, timestamp or origin invalid. | No raw coordinate values in details/logs. |
| location_access_denied | 403 | Known visible case lacks precise-location permission. | Unrelated IDs use 404. |
| consent_required | 422 | Current purpose-specific consent missing. | Do not infer blanket consent. |
| category_not_dispatchable | 422 | Category requires professional escalation instead of volunteer dispatch. | Return reviewed escalation option; no promised responder. |
| duplicate_report | 409 | Reporter already reported this version/target. | Only own minimal receipt if safely resolvable. |
| feature_not_enabled | 501 | Optional module not approved/configured. | No mock registrations/reactions or fake empty history. |
| schema_support_missing | 501 | Authoritative schema lacks required integrity/persistence support. | Resolve documented gap before activation; never silently add columns. |
| checklist_answers_invalid | 422 | Items/clarifications do not match pinned approved version. | Checked boxes are not safety certification. |
| privilege_conflict | 409 | Self-grant, last-admin or unsafe privilege operation blocked. | Use independent approved administrator workflow. |
| review_scope_unconfigured | 503 | Actual assigned-review scope mechanism not established. | No broad draft/evidence read fallback. |
| independent_review_required | 403 | Actor cannot approve its own content/evidence. | Use qualified independent reviewer. |
| content_not_ready | 409 | Chunks/items/approval prerequisites incomplete. | Do not publish or invent retrieval readiness. |
| facility_service_unavailable | 503 | Permitted facility source/catalogue unavailable. | No invented facilities; actual empty search is 200. |
| directions_unavailable | 503 | Real permitted directions integration unavailable. | No fabricated route or ETA. |
| service_configuration_missing | 503 | Required verified runtime/provider/policy prerequisite missing. | Do not expose secret variable values or test/prod hints. |
| worker_auth_required | 401 | Internal worker attestation absent/invalid. | An end-user/admin JWT is not a worker credential. |
| lease_conflict | 409 | Worker does not own current unexpired lease. | No stale or duplicate external effects. |
| deadline_not_due | 409 | Escalation ran before authoritative deadline. | Reschedule; no browser-timer expansion. |
| provider_failed | 502 | External provider failed or returned invalid output. | Normalize and strip raw upstream bodies/headers/URLs. |
| provider_timeout | 504 | Bounded provider/request deadline exceeded. | No automatic non-idempotent retry. |
| service_unavailable | 503 | Database or required dependency unavailable. | Rollback writes; do not mask as empty or not-found. |
| internal_error | 500 | Unexpected failure. | Opaque request ID; minimized server diagnostics only. |
| auth_provider_unavailable | 503 | Supabase Auth service unavailable. | Preserve generic identity errors and clear local session on explicit sign-out failure. |

## Structured examples

### Validation without sensitive values

```json
{"success":false,"error":"Check the submitted fields.","code":"location_invalid","details":[{"field":"location.latitude","reason":"out_of_range"}],"request_id":"10000000-0000-4000-8000-000000000090"}
```

### Competing acceptance

```json
{"success":false,"error":"Request is no longer open; another responder may have accepted it.","code":"request_not_open","details":[],"request_id":"10000000-0000-4000-8000-000000000090"}
```

No winning responder identity, requester address, audio URL or transcript accompanies the conflict. A duplicate new-key acceptance is a conflict; same-key committed replay returns a minimized receipt, not another transition. If an If-Match precondition itself is stale use 412; explicit expected_request_version/generation mismatch uses 409.

### Quota

HTTP 429 includes Retry-After in nonnegative seconds. The number below is illustrative, not an approved quota policy.

```json
{"success":false,"error":"Please wait before retrying.","code":"rate_limited","details":[{"retry_after_seconds":30}],"request_id":"10000000-0000-4000-8000-000000000090"}
```

Only safe reviewed/bundled general emergency instructions remain accessible outside paid generation; never require the user to wait for quota to contact emergency services. An internal quota/provider outage does not produce a mock successful transcript.

### Unsupported persistence

```json
{"success":false,"error":"Saved checklist completion history is not supported by the approved database design.","code":"schema_support_missing","details":[{"decision":"DB-G01"}],"request_id":"10000000-0000-4000-8000-000000000090"}
```

There is no contracted completion-history route in v1. This example defines the error if a future UI asks for unsupported persistence; it is not a new implemented endpoint or invented completion record. E05's real target is transient evaluation with persisted=false.

## Valid safe-answer outcomes are not protocol errors

A reviewed emergency response, clarification, unsafe-request refusal or low-evidence fallback is a valid 200 answer with the [Q response mode](api-contracts.md#3-response-modes-and-typed-contracts). It must not be confused with HTTP permission_denied. There is no diagnosis/prescribing/dosage answer even if a provider would generate one.

Provider outage can become a 200 reviewed fallback only when the application actually has a reviewed appropriate fallback available and labels response_mode/fallback_reason honestly. If policy/fallback itself is unavailable, use 503 and no generated instructions. Invalid files, auth failure and quota errors remain errors, not 200 fake results.

## Retry, concurrency and write outcomes

- GET/authorized status reads are safe to retry with bounded backoff. A network failure has no HTTP response and does not prove the prior write rolled back. B04 emergency answers separately expose confirmed/not_saved/unconfirmed save outcome and never hide reviewed emergency instructions behind optional history failure.
- Help mutations use required UUID Idempotency-Key. Persist request ID/code and replay only an authorized minimized receipt; same-key different input conflicts. New-key retries can create an intentional new operation and must not be automatic.
- Other non-idempotent POST operations cannot promise replay from the request-specific schema. Unsupported idempotency headers fail clearly; do not silently store blog/chat/media IDs in result_request_id.
- 409/412/428 require a fresh authorized snapshot/user reconciliation, not a blind overwrite. Do not retry terminal-to-active transitions.
- Provider/network timeouts may already have consumed quota. No exactly-once billing/refund promise; limit attempts and require explicit retry for costly generation.
- Worker claims/effects use current lease_owner/attempts and domain version/generation. Stale leases fail before effects. Do not expose worker failure bodies to an end user.
- Return success only after the promised database transaction commits. 202 means persisted queued work, never completed notification, scan, erasure or emergency dispatch.
- Failed remote Storage deletion leaves deletion_pending and a retryable job, with access already denied. Do not acknowledge physical erasure prematurely.

## Existing error differences to reconcile later

Current routes mix success/request and bare ASR shapes, errors with/without code, upstream transcription statuses/bodies, database read failures treated as not-found and generic 500s. Groq has normalized timeout/failure handling, but that does not establish this catalogue everywhere. The target v1 adapter must normalize without breaking unversioned clients.

Existing development fallback may return a fixed transcript after some HF errors. That behavior is a release blocker, not an approved safe fallback. Safe RAG fallback is reviewed text that admits missing evidence; invented transcription changes the user's input and is prohibited for real traffic.

## Validation and decision status

This document defines 63 unique error codes. Every explicit endpoint code must appear here with the same HTTP meaning; endpoint-specific and common rules both apply. Numeric quotas, retention, provider settings and schema-blocked operations remain unresolved as recorded in [gap register](api-contracts.md#6-databaseapi-gap-and-decision-register). No endpoint/error behavior, Supabase policy or provider was exercised by this documentation task.

