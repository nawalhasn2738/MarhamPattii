# API Realtime contracts

Status: proposed Supabase Realtime integration, not an enabled project configuration or tested channel. Read [API contracts](api-contracts.md), [security rules](api-security-rules.md), [RLS matrix](rls-access-matrix.md) and [architecture](system-architecture.md).

## 1. Transport and authorization

Use Supabase Realtime **private broadcast**, not a broad Postgres Changes subscription to requests, locations, transcripts, evidence, media or role tables. Browser initializes the SDK with the normal public Supabase key and subscribes with its own verified user session; the public key is not a membership grant. Service-role and AI/provider secret keys never enter the browser, channel auth or event payload.

Initial topic convention: `user:{auth_user_uuid}:notifications`, private=true. A browser may join only its own topic while its account/session is active. Server publisher resolves intended recipients and current object/capability scope from the committed database state; owning one's topic does not entitle it to every request or review event. Worker service identity is distinct from end-user subscription identity.

Channel authorization policies/helpers must inspect the verified auth.uid/topic and current state safely; browser cannot supply actor identity, role or request membership. Any helper reading default-denied application tables needs deliberate narrow privilege/EXECUTE review. No private-room membership table is assumed to exist; this design starts with per-user topics and server recipient scoping. Actual channel policy and revocation/disconnect behavior require hosted verification before activation.

No client may publish authoritative lifecycle/delivery/review events. Client operations go through authenticated HTTP/domain transactions. End-user/admin tokens cannot call worker emission APIs. Public published blog/SOP pages use scoped HTTP validation/cache invalidation, not an unauthenticated raw content subscription.

Official capability reference only: [Supabase Realtime authorization](https://supabase.com/docs/guides/realtime/authorization). Documentation is not project integration evidence.

## 2. Envelope, persisted sources and forbidden data

Each event has schema_version=1, stable event_id UUID, allowlisted event name and occurred_at RFC3339 UTC. Event IDs are actual help_request_events IDs where available or persisted outbox job IDs; retries preserve identity. An event body is a wire DTO constructed from approved stored fields, not a new database payload column/table.

Existing outbox_jobs has kind/resource_id/request_id/version/generation/dedupe_key, not a generic JSON payload/event-name column. Define a server-owned allowlisted dedupe namespace for each status-emission subtype and resolve resource_id according to kind/subtype; do not put full messages or arbitrary executable event JSON in dedupe_key. User input cannot select a subtype or recipient. A future dedicated event log/structured outbox payload would require separate schema approval, not an assumption in this contract.

Every event excludes: exact coordinates/address/geohash/raw distance; audio, transcript, description and health content; signed media URLs/bucket/object paths; provider/session/worker/legacy requester credentials; verification documents/credential references; author/reporter identity that undoes anonymous display; unrelated users' profile/grant details; vectors/raw source text; callback/notification endpoint material. Event-specific additions are allowlisted below; schema validation rejects any extra sensitive property.

Request_version is a decimal bigint string; generation/wave/edition numbers are bounded integers. Non-request resources lack a uniform monotonic event sequence. Do not invent persisted event_version, dispatch_sequence, declined_at or review-assignment columns.

## 3. Event catalogue

Examples below are independent illustrative fixtures, not successful delivery evidence. Each event obeys the common exclusion list above in addition to its recipient rule.

### RT01 request.status_changed

| Contract item | Definition |
| --- | --- |
| Trigger | Committed C01/C06-C09/C13 or I04 state transition, not optimistic browser action. |
| Authorized subscribers | Creator; committed assignee while permitted, plus a minimized final receipt at terminal close. No other invitee gets this request-detail channel authority. |
| Persisted source | help_request_events.id for stable event_id, real created_at, request version/state; event/outbox committed together. |
| Excluded private fields | All exclusions in section 2; no additional fields beyond the example schema. |

**Payload example**

```json
{
  "schema_version": 1,
  "event_id": "20000000-0000-4000-8000-000000000001",
  "event": "request.status_changed",
  "occurred_at": "2026-12-02T09:00:00Z",
  "request_id": "10000000-0000-4000-8000-000000000010",
  "request_version": "2",
  "status": "accepted"
}
```

### RT02 dispatch.available

| Contract item | Definition |
| --- | --- |
| Trigger | I03 commits an intended eligible recipient's coarse invitation. |
| Authorized subscribers | Intended eligible responder's private user channel only; fetch C12 for coarse summary. |
| Persisted source | Persisted status outbox job ID; responder_dispatches identity/generation/version/expiry. Presence/queueing does not prove actual notification delivery. |
| Excluded private fields | All exclusions in section 2; no additional fields beyond the example schema. |

**Payload example**

```json
{
  "schema_version": 1,
  "event_id": "20000000-0000-4000-8000-000000000002",
  "event": "dispatch.available",
  "occurred_at": "2026-12-02T09:00:00Z",
  "dispatch_id": "10000000-0000-4000-8000-000000000011",
  "request_id": "10000000-0000-4000-8000-000000000010",
  "generation": 0,
  "invitation_version": "1",
  "expires_at": "2026-12-02T09:01:30Z"
}
```

### RT03 dispatch.updated

| Contract item | Definition |
| --- | --- |
| Trigger | I05 records actual sent/delivered/failed outcome, or permitted invitation status change. |
| Authorized subscribers | Intended recipient only. Requester gets aggregate invalidation RT06, not recipient identity/delivery list. |
| Persisted source | Outbox job ID + actual responder_dispatches updated_at/state. No per-dispatch monotonic sequence exists; this is an invalidation hint, never authoritative ordered history. |
| Excluded private fields | All exclusions in section 2; no additional fields beyond the example schema. |

**Payload example**

```json
{
  "schema_version": 1,
  "event_id": "20000000-0000-4000-8000-000000000003",
  "event": "dispatch.updated",
  "occurred_at": "2026-12-02T09:00:00Z",
  "dispatch_id": "10000000-0000-4000-8000-000000000011",
  "request_id": "10000000-0000-4000-8000-000000000010",
  "state": "delivered",
  "generation": 0,
  "invitation_version": "1",
  "dispatch_updated_at": "2026-12-02T09:00:00Z"
}
```

### RT04 dispatch.accepted

| Contract item | Definition |
| --- | --- |
| Trigger | C13 commits the exclusive winning assignment. |
| Authorized subscribers | Winning intended responder only; creator independently receives RT01; losers receive RT05. |
| Persisted source | Outbox job ID and committed request/dispatch snapshot. Exact details must be read separately with current rights. |
| Excluded private fields | All exclusions in section 2; no additional fields beyond the example schema. |

**Payload example**

```json
{
  "schema_version": 1,
  "event_id": "20000000-0000-4000-8000-000000000004",
  "event": "dispatch.accepted",
  "occurred_at": "2026-12-02T09:00:00Z",
  "dispatch_id": "10000000-0000-4000-8000-000000000011",
  "request_id": "10000000-0000-4000-8000-000000000010",
  "request_version": "2",
  "state": "accepted"
}
```

### RT05 dispatch.closed

| Contract item | Definition |
| --- | --- |
| Trigger | C14 declines by closing its own invitation; another responder wins; or a request/timeout invalidates a recipient invitation. |
| Authorized subscribers | That invitation's intended recipient only. No winner/requester identity or closure inference from another user's private event. |
| Persisted source | Outbox job ID + own dispatch closed/expired state. No fabricated state=declined/close_reason/declined_at; detailed reason persistence is DB-G03. |
| Excluded private fields | All exclusions in section 2; no additional fields beyond the example schema. |

**Payload example**

```json
{
  "schema_version": 1,
  "event_id": "20000000-0000-4000-8000-000000000005",
  "event": "dispatch.closed",
  "occurred_at": "2026-12-02T09:00:00Z",
  "dispatch_id": "10000000-0000-4000-8000-000000000011",
  "request_id": "10000000-0000-4000-8000-000000000010",
  "state": "closed",
  "generation": 0,
  "invitation_version": "1"
}
```

### RT06 request.dispatch_progress

| Contract item | Definition |
| --- | --- |
| Trigger | Wave/actual delivery changes require creator aggregate refresh. |
| Authorized subscribers | Creator only; fetch C16 for authorized real aggregate counts/deadline, not locations or responder identities. |
| Persisted source | Outbox job ID + request_dispatch_waves current metadata. No invented delivered_count from queued rows. |
| Excluded private fields | All exclusions in section 2; no additional fields beyond the example schema. |

**Payload example**

```json
{
  "schema_version": 1,
  "event_id": "20000000-0000-4000-8000-000000000006",
  "event": "request.dispatch_progress",
  "occurred_at": "2026-12-02T09:00:00Z",
  "request_id": "10000000-0000-4000-8000-000000000010",
  "generation": 0,
  "wave_no": 1
}
```

### RT07 request.escalation_changed

| Contract item | Definition |
| --- | --- |
| Trigger | I04 commits a due bounded next-wave or final-expiry decision and reminder. |
| Authorized subscribers | Creator only. No responder receives another person's escalation/health context. |
| Persisted source | help_request_events/outbox stable identity and current version. Actual event/deadline state, not a browser timer or promised external rescue. |
| Excluded private fields | All exclusions in section 2; no additional fields beyond the example schema. |

**Payload example**

```json
{
  "schema_version": 1,
  "event_id": "20000000-0000-4000-8000-000000000007",
  "event": "request.escalation_changed",
  "occurred_at": "2026-12-02T09:00:00Z",
  "request_id": "10000000-0000-4000-8000-000000000010",
  "request_version": "1",
  "action": "next_wave_queued",
  "emergency_reminder_required": true
}
```

### RT08 review.status_changed

| Contract item | Definition |
| --- | --- |
| Trigger | F08/G06/G07 commits authorized submission, approval, rejection or withdrawal for a typed review resource. |
| Authorized subscribers | Actual author/applicant and independently scoped assigned reviewer where configured; private user channels. No public reviewer queue or evidence channel. |
| Persisted source | Outbox job ID and allowlisted current review-state projection. status is a wire mapping of the target's actual status/approval_status; no invented universal DB review table. |
| Excluded private fields | All exclusions in section 2; no additional fields beyond the example schema. |

**Payload example**

```json
{
  "schema_version": 1,
  "event_id": "20000000-0000-4000-8000-000000000008",
  "event": "review.status_changed",
  "occurred_at": "2026-12-02T09:00:00Z",
  "resource_kind": "blog_version",
  "resource_id": "10000000-0000-4000-8000-000000000051",
  "status": "approved"
}
```

## 4. Acceptance and decline semantics

The winner receives C13 HTTP success only after the ownership/event/outbox transaction commits. RT04/RT01 is a later hint, not the acceptance authority. A competing loser receives HTTP 409, then its own invitation may close via RT05; no winning responder ID, exact point or audio is disclosed. The winning responder must call C02/C05/H03, each reauthorized against active assignment.

C14 decline persists state=closed plus a normalized request-level event and returns an explicit decline-operation receipt. RT05 can notify that the invitation closed; it does **not** prove a durable close_reason=declined field. No distinct dispatch.declined event with guaranteed historical reason is promised under the current schema. If product requires that distinction after reload, approve DB-G03 model changes first; do not fake it from any closed invitation.

Requester progress uses RT06/RT07 and C16 aggregate snapshots; it never tracks all responders. Emergency instructions are visible before timeout and remain available without a Realtime connection. No event represents community help as emergency-service dispatch, confirmed delivery or arrival.

## 5. Outbox, ordering, dedupe and reconnect

1. Persist domain transition/event and deduplicated outbox work together. No pre-commit emit, DB transaction held across network call or local timer as authority.
2. Worker claims a bounded lease, revalidates current state/version/generation and recipients, constructs the minimal DTO, then sends private broadcast. If a crash/retry occurs, at-least-once delivery may duplicate an event; no exactly-once or offline-delivery guarantee.
3. Client deduplicates event_id in a bounded local cache. Duplicates must not trigger repeated acceptance, cancellation or user-visible side effects.
4. Events are invalidation/status hints. For request versions, lower/equal observed versions can be ignored as state updates, while explicit progress hints at the same aggregate version may still require a snapshot refresh. Never overwrite fresh HTTP state from a delayed event.
5. Dispatch/review hints have no DB-backed uniform event sequence. updated_at is not a guaranteed commit-order counter. On any relevant hint, fetch the scoped current resource; do not merge event state as authoritative or invent missed history.
6. After reconnect/session refresh/topic rejoin, use C03/C11/C12/C16/B03/F04 or the authorized review queue/snapshot as appropriate. Use C10's sequence pagination only where authorized, not a fabricated global Last-Event-ID replay API.
7. If HTTP shows resource no longer accessible, discard private cached detail and stop its active UI. A terminal assignee may still retrieve its own minimized dispatch receipt; it cannot keep fetching full location/audio.
8. If Realtime is unavailable, bounded polling of scoped endpoints provides explicit degraded status tracking. Durable dispatch deadlines/outbox continue server-side even when all browsers are closed.
9. Missed/duplicate events do not change the database result. Polling/reconnect must not submit a new request, create a new acceptance or auto-replay a non-idempotent operation.

No channel event authorizes an HTTP action; role/ownership/location checks are repeated server-side. Publisher checks current recipient rights before each send. Private channel authorization may be evaluated on join; token/role changes do not justify promising instantaneous removal of every in-flight event. Revoke/disconnect/rejoin per actual provider capability, retain minimal payloads, and reauthorize all sensitive reads. Already received content cannot be remotely erased from a browser copy.

## 6. Other live update limits

RT08 may support private author/applicant review-status UX. Actual clinical/private reviewer assignment is unresolved (DB-G05); do not expose content or evidence in a global moderator topic while waiting for a policy decision. Report queues can use authorized polling and real assigned_moderator_id rather than inventing another unpersisted membership state.

Signed audio/precise location/source contents are never pushed, even after acceptance. Requester/responder/private-profile details are fetched only when needed. Public hospital map data is fetched through its sourced API; no general live user-location feed is offered.

Supabase Realtime is not push/SMS/offline notification delivery. A15-A17/I05 remain conditional on a selected real transport and endpoint schema. Delivery receipts require actual transport evidence; online presence or successful broadcast enqueue is not delivered/accepted.

## 7. Required future tests and unresolved decisions

- Unrelated/public users cannot join private user topics or publish authoritative events; changing a claimed user/request ID does not grant access.
- Same event ID is stable on retry; duplicate/out-of-order events do not regress state or repeat actions.
- Concurrent acceptance has one true DB winner and correctly scoped closure hints; no losing responder receives private detail/media.
- Cancel/expire/revoke/withdraw during delivery stops unauthorized recipients and denies later detail/source/media reads; test residual issued-URL/in-flight-event limits honestly.
- Offline/no-response cases expand only from persisted deadlines, respect policy radius/capacity and never reopen terminal cases.
- Reconnect gets fresh status through real authorized HTTP; no fabricated replay cursor or dispatch decline history.
- Event schema/log inspection proves exact coordinates, transcripts, audio URLs, requester hashes and unrelated identity are absent.
- Source/blog withdrawal invalidates served content without relying on a browser receiving a live event.

Actual Realtime private-channel policies, function privileges, publication/ACL configuration, account/token revocation behavior, lease/scheduler settings, transport delivery and browser subscriptions require separate hosted/integration testing. None was connected or verified here. No table, payload column, subscription endpoint implementation or migration is introduced by these documents.

