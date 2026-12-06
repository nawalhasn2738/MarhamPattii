# Real separate-session acceptance test plan

Original plan: 4 December 2026. A live harness now exists at supabase/tests/concurrency; see integration-verification.md for 6 December results. The following original status describes the pre-integration baseline: No harness, database provisioning, SQL execution, migration or live test has been performed. The [pgTAP draft](../../supabase/tests/target_schema.test.sql) checks sequential duplicate acceptance; it cannot prove ten-connection contention.

## Preconditions

1. Explicitly designated separate Supabase test project, never production. Reviewed [amendments](spec-amendments.md) and target migrations applied only under a separate future authorization. Do not depend on any legacy ownership migration/test file.
2. Real Postgres/Supabase Auth, PostGIS/vector, fixed function owners, ACL/RLS and actual auth sessions verified. Use ten independently authenticated responder identities plus a separate requester; no passed-in actor IDs or a shared service identity.
3. All responders have staff-approved responder role and identity flag, opt-in=true, available=true, current consented point within 1500m of the approximate incident point, fresh last_seen_at, no mutual blocks. No medical training certificate or physical-location verification is implied.
4. Verified/synthetic test-only sector config is explicit, not a fake production area dataset. Create one fresh target request under the normal three/hour quota; use additional authorized test creators for repeated runs rather than disabling quotas.
5. State initially open/unassigned, radius 1500m, creation comfortably less than fifteen minutes old. Avoid baseline runs crossing the five-minute heartbeat boundary. Deadline-edge cases are separate runs.
6. Keep credentials/JWTs/server keys out of commands, logs, screenshots and source files. Log only opaque test IDs, SQL backend PID, status/error, row counts and timestamps; suppress exact coordinates and free notes.

## Phase A: SQL contention, ten actual connections

- Open ten distinct database connections, one per responder, READ COMMITTED isolation. Verify distinct pg_backend_pid values. A pool of size one, ten coroutines on one connection, nested savepoints, a single outer transaction or ten sequential calls are not valid evidence.
- On each connection set the corresponding authenticated test user's validated context and ordinary authenticated SQL role. Privileged SQL fixture setup may set test claims, but that does not verify HTTP JWT signatures; retain the distinction in the report.
- Begin one transaction per connection. Barrier all ten participants before issuing accept_help_request(request_id, eta_minutes); choose distinct nonnegative ETA values to identify the actual winner without logging private output.
- Release the barrier once. Let the winning UPDATE hold its transaction open briefly while competing calls wait on the same request. Then commit the winner; complete and commit each remaining connection.
- Required SQL result: exactly one call returns one winning row, nine return zero rows; exactly one responder_id/accepted_at/ETA persists; exactly one accepted event exists with actor_id equal to that winner.
- Do not count serialization errors, deadlocks, ignored exceptions, timeouts or cancelled calls as successful losers. Record them as failures to investigate. Baseline does not silently retry calls.
- Fresh connection after all commits reads through authorized RPCs: requester sees current assignment; winner sees necessary active private detail; each loser has no exact point/private note. Raw table SELECT/DML remains denied even to the winner's authenticated role. Staff can inspect only permitted audit metadata.
- repeat with fresh request IDs under normal quota, varying start order/winner and introducing bounded network delay. Never reopen a completed request or reset existing test/project data to make results pass.

The wall-clock eligibility check occurs after profile/request lock waits. The final conditional update also enforces creation+15min. These are source-review expectations, not a passed contention test.

## Phase B: target HTTP acceptance contract

This phase is blocked until the additive /api/v2/requests/{id}/accept handler exists. Do not test the existing legacy handler as a substitute.

- Use ten real user bearer sessions and ten independent concurrent HTTP clients against the same fresh target request. No service key in a browser/client and no caller ID in the body.
- Handler maps one SQL row -> HTTP 200 and zero rows -> HTTP 409. Direct /rest/v1/rpc/accept_help_request normally returns HTTP 200 with [] for a loser, so that is not the application's required 409 proof.
- Required outcome: exactly one 200, nine 409, no 500/timeouts, one persisted owner/accept event, losing responses without private details.
- Through a new authenticated read after refresh/session renewal, verify winner/creator scope and ETA/timestamps. Lose access after resolved/cancelled; test with the same still-valid bearer session to prove current database authorization rather than only JWT expiry.
- Show standard-user HTTP 403 on every staff/admin handler and no exact point in URLs, error bodies, logs or subscriptions. HTTP adapter tests must normalize SQLSTATE PT409/PT422 and 42501 correctly.

## Additional races and fault drills

| Scenario | Required result |
| --- | --- |
| Duplicate same responder vs different responders | One committed assignment, repeats zero rows; no extra acceptance event or ETA overwrite |
| Deadline while waiting for lock | Call resumed at/after fifteen minutes cannot win even if cron has not persisted expired yet |
| Stale heartbeat/out-of-radius/unverified/off-duty | No successful assignment; no private location returned |
| Block or role revocation | Ineligible matching/acceptance denied; existing assignee private reads/progress cut off; actual owner may still abort |
| Accept vs cron expiry | Row lock yields either valid timely acceptance or expiry; no expired request later accepts, no accepted request auto-expires |
| Cancel vs resolve from on_the_way | Exactly one terminal winner; second authorized stale expected_status -> PT409, or illegal current edge -> PT422 without an expectation. Exact point erased once |
| Cancel vs on_the_way | Serialize against current state; both may legally succeed in order because on-the-way abort is now permitted. Do not demand an impossible single-event result |
| Audit insert fails | Acceptance/status mutation rolls back; no owner/time/event success survives. Separate pgTAP failure-injection draft covers this in one session |
| Browser/Realtime disconnect | Fresh reads/polling recover actual persisted state, without another create/accept; no false delivery/success badge |
| Coordinate retention | Normal terminal transaction clears exact point; purge backstop handles due pre-existing terminal rows, retains only coarse cell |
| Worker publication failure | No outbox/exactly-once claim. Record possible lost/duplicate hints; current scoped polling/read and eligibility checks remain authoritative |

## Evidence and release decision

Record test-project public reference, migration/source commit and amendment revision, database/extension versions, distinct session count/PIDs, connection isolation, barrier timing, each SQL row count or HTTP status, persisted owner/ETA/timestamp/audit counts and failures. No keys or raw locations.

Report SQL pgTAP, real database concurrency, real HTTP JWT/adapter tests, browser refresh and transport-latency measurements separately. Acceptance concurrency alone does not prove <2s notification p95, source safety, bilingual speech, legal review or the other release gates. The current task produced only this plan and unexecuted test SQL.


## Executable harness clarifications

Fixture heartbeats are refreshed through update_my_profile before each round. An expiry worker that SKIP LOCKEDs the concurrent accept-held row may defer its terminal write to the next sweep; the expired deadline must still deny acceptance immediately, and the explicit next sweep must persist expired. SQL errors never count as acceptance losers.
