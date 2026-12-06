# Target-schema specification amendments

Status: proposed decisions and write-only SQL for review, 4 December 2026. Branch: feature/target-schema, based on local documentation commit 24d3354. Nothing in this file authorizes applying migrations, running tests, changing environment files or deploying. The existing scope-freeze/design documents are unchanged.

## Amendment decisions for individual approval or veto

G numbers refer to the [scope-freeze gap register](mvp-scope-freeze.md#7-conflicts-and-open-blockers). Every row is independently reviewable. The eight target tables are the five product tables plus help_request_events/user_blocks support data and hospital_cache infrastructure; this is an explicit amendment to the PDF's five-table sketch, not a hidden new product module.

| Amendment | Decision | Why / contradiction resolved | FR / release gate |
| --- | --- | --- | --- |
| G01-A | Add target tables beside the legacy request table; never rename, alter, backfill, convert or delete legacy request data | The working application's table, tokens, status vocabulary and ownership work are incompatible with the PDF target | FR-05, FR-11; RG05-RG06 |
| G01-B | Future target HTTP handlers use /api/v2/*; preserve current unversioned handlers until a separately approved cutover | The PDF's POST /api/requests collides with an existing working legacy handler. No HTTP handler is written in this task | FR-05, FR-11; RG05-RG06 |
| G02-A | Persist help_requests.eta_minutes as nullable nonnegative INT; accepting requires a nonnegative estimate | Accept input/UI ETA must survive fresh reads; it is a responder estimate, never a guaranteed arrival time | FR-05; RG05 |
| G02-B | Add hospital_cache(key,payload JSONB,fetched_at) as infrastructure | The PDF requires cache behavior but omits storage from its five entities | FR-08; RG14 |
| G02-C | Add help_request_events(id,request_id,actor_id,from_status,to_status,created_at), written by a trigger in the same domain transaction | Record actual actor/state/time; no coordinates, note, audio, fabricated history or separate event POST | FR-05; RG05-RG06 |
| G02-D | Keep blog moderator/note/review-time facts; add safety_reports.reviewed_by/reviewed_at | Report decisions need real reviewer/time evidence. No generic audit browser or new assignment entity | FR-10, FR-11; RG13 |
| G03-A | Permit on_the_way -> cancelled by requester or assigned responder, including loss of responder eligibility for the abort itself | Resolves locked-graph contradiction with active report/abort safety | FR-05, FR-07; RG05-RG06 |
| G03-B | Add user_blocks(blocker_id,blocked_id,created_at); both directions suppress matching/acceptance | Provides durable block behavior with caller-owned writes; block during assignment cuts private reads and progress, but leaves abort available | FR-04, FR-07, FR-11; RG06, RG13 |
| G03-C | No in-app chat, communication relay or contact-unmasking product in MVP | Do not imply messaging exists from accepting a request. Voluntary help, report/abort and real emergency alternatives remain | FR-05, FR-07; RG12-RG13 |
| G04-A | Accept rechecks role, verified identity, opt-in/availability, heartbeat <=5min, stored point within current_radius_m, blocks and creation+15min | Sample conditional UPDATE alone omitted required eligibility/deadline checks; actor always comes from auth.uid() | FR-04..FR-07; RG05-RG08 |
| G04-B | Add expired_at; cron only escalates/expires unaccepted open requests; no outbox in MVP | Persist actual expiry, serialize against acceptance, explicitly forego exactly-once notification delivery | FR-05, FR-06; RG05, RG08 |
| G04-C | Basic is_verified_responder means independently checked identity, not a clinical/training badge, and is required for matching/acceptance | Stronger than the sample SQL, consistent with the PDF identity safety step. Staff sets it; opting in does not grant role or verification | FR-04, FR-11; RG06, RG13 |
| G05-A | Add sop_chunks.is_active DEFAULT TRUE and withdrawn_at; active-only first-aid/checklist retrieval | Withdrawal must deny retrieval immediately, without a new knowledge platform | FR-01, FR-09; RG02, RG10-RG11 |
| G05-B | Add chunk_index and reviewed_by_name; immutable source/publisher/language/version/chunk key | Support ordered chunks and named external clinical sign-off. A name field alone is not proof of a real review | FR-01, FR-09; RG10-RG11 |
| G06-A | Locked radii are 1500 -> 3000 -> 5000 metres, at two/four minutes; expire unaccepted requests at fifteen minutes | Explicit sequence wins over contradictory '+1.5km' shorthand | FR-04, FR-06; RG05, RG08 |
| G06-B | No new raw audio is stored, including demo fallback, database blobs or browser persistent storage | Zero persistent audio wins; legacy audio is preserved and not automatically deleted | FR-03, FR-07; RG14 |
| G07-A | No direct SELECT/INSERT/UPDATE/DELETE on help_requests for anon/authenticated; target service role also has no raw request table privilege | Caller-scoped SECURITY DEFINER RPCs are the private-data boundary. Row RLS cannot mask columns by itself | FR-07, FR-11; RG06 |
| G07-E | Add a service-only coarse help_dispatch_candidates view with nearest rank and radius ring, never exact point/note | Delivery workers need actual recipients without a raw private request-table grant. This is a view, not an outbox, new entity or HTTP API | FR-04, FR-07; RG06-RG08 |
| G07-F | Explicit SQL surface: 35 functions, of which 31 have guarded caller EXECUTE grants and four are private helpers/triggers; two scoped views and own/staff RLS reads | Supersedes the freeze's two-RPC estimate. All entry points are inventoried below; no new Next.js handler is implemented. A later API-budget review must count managed RPC/view/table interfaces consistently rather than claim the earlier two-RPC total is unchanged | FR-11; RG06 |
| G07-B | is_staff() is SECURITY DEFINER with SET search_path=public and derives its subject from auth.uid() | Avoid self-querying profiles RLS recursion; revoke untrusted CREATE in public and schema-qualify relations | FR-11; RG06 |
| G07-C | Real BEFORE INSERT/UPDATE profile protection; users cannot choose role/verification; only a named admin may change another account | Column privileges plus trigger/RPC checks; no self-verification or self role mutation | FR-04, FR-11; RG06 |
| G07-D | Anonymous approved-blog reads use a security-barrier projection that nulls anonymous author identity; raw anon table reads remain denied | Normative public/anonymous publication wins over incomplete example SQL; owner/staff internal reads remain authorized | FR-10, FR-11; RG06 |
| G08-A | Use operator-verified Islamabad/Rawalpindi sector labels/centroids; missing catalogue fails closed, never fake GPS/area data | GPS denial needs a real manual area. Database setting app.settings.pilot_areas supplies the nonsecret dataset; no extra entity | FR-04, FR-08; RG08, RG14 |
| G08-B | GPS must be finite/in range and within 5km of the chosen configured sector center; the private grid uses UTM 43N at 500m | Vetoable input/geometry implementation choice to prevent arbitrary global area-label spoofing and Mercator scale error; not a new dispatch radius | FR-07, FR-08; RG06 |
| G08-C | Actual provider, cache, model, vector/GIS, scheduler and Realtime behavior must pass the existing live gates | Migration presence is not live integration evidence. Do not install/start/configure services in this task | FR-01..FR-11; RG01-RG15 |
| G09 | SQLSTATE PT409 = stale authorized status precondition; PT422 = invalid state/input; accept returns zero rows for a losing attempt | Future HTTP adapter maps zero rows to 409 and SQLSTATEs to their status, without changing legacy conventions | FR-05, FR-11; RG05-RG06 |
| G10-A | Block terminal assignee private reads immediately; normal terminal writes erase exact point immediately; purge_terminal_locations removes any older terminal points at one hour as a backstop | Explicit stronger maximum-retention interpretation: a minute cron after a one-hour cutoff alone can miss the strict <=1h gate | FR-07; RG06 |
| G10-B | No sensitive request/RPC arguments or hospital-origin query values in logs/caches; hospital cache keys identify coarse area only | Future handler/deployment redaction and cache adapters are required; SQL cannot control copied/browser/provider logs | FR-07, FR-08; RG06, RG14 |
| G11 | Unknown write outcome stays unknown; no auto-repeat create. Reconcile via own request RPC / own blog or report RLS lists | No new idempotency table, replay token or exactly-once claim. Duplicate creates may still occur if a user intentionally resubmits | FR-05, FR-10; RG05 |

## 1. Scope, implementation and operational boundaries

The approved [scope freeze](mvp-scope-freeze.md) stays intact as a historical baseline. These amendments deliberately supersede its listed G01-G11 gaps; they do not add frontend functionality. Future /api/v2 routes are additive. No SQL in this change targets or calls the legacy request table, legacy transition function, or the ownership SQL/test configuration.

There was no supabase directory or migration sequence in the repository. New filenames are ordered 20261204000100 through 20261204000600. Files are write-only and transactional; CREATE TABLE/INDEX IF NOT EXISTS, CREATE OR REPLACE FUNCTION, named policy/trigger replacement and object markers support repeat application to compatible target objects. Existing unmarked target table/view/function names fail before adoption. Never use these files as a destructive upgrade of unknown hosted tables.

PostGIS and vector are requested in public. If either is installed in another namespace, the draft fails rather than relocating it or changing an existing service. Adapt qualified references only after actual catalogue review. Fixed public search_path is the user's requirement; all stored relations are public-qualified, and public CREATE is revoked for PUBLIC/anon/authenticated. Existing extensions and current hosted schemas have not been inspected live.

SECURITY DEFINER functions must be owned by the trusted migration/table owner, not a browser role. RLS is enabled, but the owner bypass is intentional: each callable function rechecks its caller/purpose. PUBLIC execution is revoked in the creation transaction; final grants opt in specific functions. Internal/trigger functions are not RPCs.

The final grant migration also clears target column ACLs before regranting safe columns/views; revoking table privileges alone would not remove an old explicit column grant. Object markers and ownership checks refuse unrelated target-name objects rather than overwrite them.

All user subjects derive from auth.uid(). Target IDs such as request_id, profile_id, blocked_id or report_id identify a resource, never an asserted caller. Staff and admin checks read protected profiles.role, not user_metadata/app-supplied actor IDs. Cron/cache worker contexts require actual service_role SQL execution, auth.role()=service_role and auth.uid() IS NULL. The null actor in system-expiry events is truthful, not a fabricated end user.

Accept/block/unblock serialize on the same canonical actor/requester pair advisory lock. Acceptance locks the responder profile with NO KEY UPDATE before the request: it still excludes eligibility edits/deletion, while allowing block foreign-key key-share checks and avoiding a pair/profile lock cycle. A block committed first prevents acceptance; a block committed after a legitimate acceptance stops later private reads. In-flight replies/copied information cannot be recalled.

Basic identity verification is mandatory in this draft's eligibility predicate, but no training-certificate upload/clinical qualification is implied. The single-role enum is retained; staff do not implicitly become responders or receive private incident locations. Admin role changes serialize on a transaction advisory lock and recheck authority, preventing mutual concurrent demotion. Initial admin bootstrap remains a trusted operator action; no public bootstrap endpoint is added.

### G08 catalogue and provider decisions

The nonsecret database configuration app.settings.pilot_areas is an object keyed by reviewed sector label, with numeric lat/lng centroids. Only verified pilot-sector data may be provisioned by an operator; no production labels or coordinates are invented here. The SQL test supplies a synthetic test_sector locally inside a rolled-back transaction. Missing/invalid configuration returns PT503. Manual mode takes no exact coordinates, snaps only the configured centroid and stores exact_location=NULL. GPS mode requires both coordinates and a matching configured sector; raw address text is not a permitted area label.

The 5km centroid-validation bound is a separate, explicitly reviewable input check. It does not expand the locked initial search radius of 1500m. Grid snapping is nearest 500m UTM zone 43N node; proximity uses PostGIS geography metres from the stored responder point to the approximate incident point. Rounded discovery distance and approximate coordinates are intentionally coarse; GPS remains user-reported, not proof of physical presence.

Live embedding provider output must be 1536 dimensions. Staff ingestion requires licence/publisher/version/review_date/reviewed_by_name and a nonzero vector; it cannot prove an actual licence or qualified review. First-aid matching excludes checklist chunks, permits only active nonwithdrawn content, bounds k to 1..4 and similarity to >=0.72. Checklist retrieval is separate by approved topic/language and uses the same active filter. Edition changes require a new version; identical repeated ingestion is safe, modified same-version data conflicts. Staff must withdraw all affected chunks of a source/edition; there is no automated rights-review engine.

Cache is infrastructure, never a raw provider-response/credential dump. Its payload is an object with items array, bounded to 1MiB. The server adapter must allowlist sourced public facility fields and exclude origin/keys. Read helpers return fresh or labeled stale data only within seven days. SQL validates shape/age, not provider licensing, actual facility coverage or every nested payload field.

No outbox means escalation returns actual changed IDs/radii/statuses and previous_escalation_count for a later worker/transport adapter. The service-only coarse candidate view filters the same role/identity/heartbeat/radius/block conditions, ranks by true distance and returns only coarse bands/ring plus recipient IDs. Query by request_id and recipient_rank; for expansion use radius_ring > previous_escalation_count (including missed-step catch-up). It does not send Realtime/push/SMS, persist acknowledgement or guarantee exactly-once notification. At most 500 oldest unlocked open requests are considered per run; deployment capacity must validate the 60-second schedule. Acceptance checks the hard deadline even if cron is late. An accepted case does not expire under the OPEN fifteen-minute timer.

### G09 state and error contract

| Edge/action | Caller | SQL outcome |
| --- | --- | --- |
| create -> open | Authenticated own profile, valid consented mode/area | New UUID; 3 per rolling hour serialized in SQL |
| open -> accepted | Noncreator verified responder, opted in/available, fresh <=5min heartbeat, in current radius, no block, <15min | One atomic winning row; zero rows for closed/ineligible/deadline attempts; non-responder/auth failure 42501 |
| accepted -> on_the_way | Current eligible assignee, no block | Timestamp + event |
| on_the_way -> resolved | Requester or current eligible assignee | Timestamp + event; exact point cleared |
| open -> cancelled | Requester | Timestamp + event; exact point cleared |
| accepted/on_the_way -> cancelled | Requester or actual assignee, even if availability/role/block status later changed | Safe abort; timestamp + event; no reassignment |
| open -> expired | Service worker, actual deadline reached | expired_at/event, no user actor; exact point cleared |
| stale expected_status | Authorized owner only | PT409 |
| invalid edge/target or terminal regression | Authorized owner | PT422 |
| unrelated actor, standard user on privileged path | Not authorized | 42501; authenticated HTTP adapter must expose 403 |
| duplicate/competing accept | No longer open | Zero rows; future HTTP /accept adapter must convert to 409, not return 200 with empty data |

The separate HTTP adapter is not written. Direct PostgREST RPC naturally returns an empty array for the losing zero-row function result, not the release-gate HTTP 409. That distinction is explicitly tested/planned, not silently treated as a passing HTTP test.

Optional HTTP reason text is not a stored help-event field in this amendment; events contain exactly actor/from/to/time. Do not claim it is retained. Report action_taken is a trusted reviewer's attestation; actual flag/block/abort/role actions use their own authorized functions. The review RPC does not automatically perform a target action.

### G10/G11 retention, recovery and remaining work

Terminal reads return no exact point/private note to the former assignee; loss of role/verified identity/opt-in or a new block also denies private assignee reads. Existing copied/browser information cannot be remotely erased. No accepted-case maximum duration is introduced beyond the specified state machine; owners can abort. Accepted-case duration/privacy policy remains an operator review consideration, not an automatic fake resolution.

Normal terminal writes erase exact coordinates immediately, so the strict one-hour maximum does not depend on cron scheduling. The requested purge function still removes older due resolved/cancelled/expired points, including compatible pre-existing target rows, and preserves approximate cells. It never touches a legacy row or audio object. Nonlocation history and actor audit retention are not deleted by these migrations; future account erasure must respect FKs and a separately approved policy.

No new raw voice is stored. Existing recorded/demo audio is neither moved nor deleted. Chat's 30/hour quota, real voice discard/provider retention, source red-flag/LLM policy, hospital API normalization, authenticated HTTP cron-secret verification, Realtime private channels, model smoke checks, terms, clinical review and latency/usability gates remain application/operations work. Only the requested 3/hour request and 5/day blog limits are implemented in SQL here.

Blogs use five submissions per UTC calendar day, including rejected/flagged records. Request quotas use a rolling hour, including cancelled/expired records. Both serialize on the caller's existing profile row; failed transactions consume no persistent row. Unknown creates are never automatically retried. Own request status/list RPCs and existing RLS-protected own post/report rows permit reconciliation; they cannot distinguish two deliberately identical submissions with a lost response. No new G11 storage or generic replay machinery is created.

## 2. Static access self-review: every target table/view

This is a source review, not a database-tested result. Actual owner/BYPASSRLS roles and service credentials remain trusted; a compromised database owner can defeat database security.

| Object | Direct user/anon access | Mutation/read boundary | Exact-point exposure |
| --- | --- | --- | --- |
| profiles | Authenticated SELECT of explicit safe columns, own/staff RLS; anon none. service_role trusted full profile access for bootstrap/server matching | Own bootstrap/read/update RPC; independent admin role/verification RPC; no ordinary DML | last_location not granted to browsers or staff base-column reads; trusted backend/owner can read responder live point |
| sop_chunks | No raw browser table grants | Authenticated active-only retrieval; staff list/ingest/withdraw; external real review required | No incident location columns |
| help_requests | No anon/authenticated/service_role raw table DML or SELECT | Caller-scoped RPC only; no broad table changefeed, no wildcard row return | Exact only creator while active, or current eligible unblocked assigned responder while accepted/on_the_way; accept winner's authorized response |
| help_request_events | No direct browser/service table grants | Trigger-only writes in domain transaction; staff-only minimized audit RPC | No coordinates, free note or media |
| help_dispatch_candidates view | SELECT service_role only, also requires UID-null actual service context | Rechecks current open/deadline, candidate eligibility and blocks; rank and ring support nearest-first new-radius delivery | Coarse metadata/recipient IDs only, no incident or responder exact point, note or requester identity |
| user_blocks | Authenticated own-blocker SELECT only, no direct DML | Caller-derived block/unblock RPC; matching/read checks both directions | No location |
| blog_posts | Authenticated own/staff read RLS; anon raw reads denied; no direct browser DML | Submit/moderate RPC; approved projection for others; own list supports reconciliation | Free user text can contain identifying details; moderation/HTTP sanitation still necessary |
| approved_blog_posts view | SELECT anon/authenticated | Owner view with explicit status='approved', CASE-null anonymous author UUID/name; no moderation note/reviewer fields | Public blog content only; no incident join |
| safety_reports | Authenticated own/staff read RLS, no anon/raw mutation | Reporter derived from auth.uid(); staff reason/status/reviewer/time functions; independent reviewer enforced | No incident coordinate join. A user may type identifying data in reason; minimize/redact at input |
| hospital_cache | No direct browser/service table access | Authenticated read helper; staff/service write; <=7d reads; coarse key constraint | SQL cannot prove every nested payload field is public; server allowlist is required |

No view contains a whole help_requests row. The exact point remains physically readable by the trusted table owner and briefly by an authorized active recipient; those are explicit trust boundaries. The API must not log RPC results/arguments, issue broad subscription payloads, attach exact origins to cache entries or retain old private client snapshots. Postgres exceptions/statement logs and free incident/report/blog text need deployment/application redaction; these migrations do not claim to solve them by RLS alone.

## 3. Static access self-review: every function

All definer functions have SET search_path=public, derive auth.uid() internally, and immediately revoke default PUBLIC execution. The final migration grants only the following paths. A target UUID parameter never identifies the caller.

| Function | Final callable audience | Actor/resource check and returned data |
| is_staff | Authenticated | Own current protected role -> boolean, no passed subject or private data. |
| protect_profile_escalation | Internal trigger only | auth.uid()/actual service bootstrap or named admin; guards id/created_at and role/verification. |
| ensure_my_profile | Authenticated | Derive own ID; create only role=user, unverified; safe repeated bootstrap. |
| get_my_profile | Authenticated | Own safe fields, no live point. |
| update_my_profile | Authenticated | Own allowlisted edits; heartbeat server-time; no role/verification input. |
| staff_list_profiles | Authenticated, guarded staff | is_staff before read; safe names/roles/flags/times, no location. |
| admin_update_profile | Authenticated, guarded admin | Named current admin; no self change; target UUID only; role changes serialize. |
| match_sop_chunks | Authenticated | Own profile exists; active first-aid corpus only, language/cutoff/k/vector checked. |
| get_approved_checklist | Authenticated | Own profile exists; active reviewed topic/language only. |
| staff_list_sop_chunks | Authenticated, guarded staff | is_staff; necessary provenance/body, optional withdrawn inventory. |
| ingest_sop_chunk | Authenticated, guarded staff | is_staff; actual metadata required; immutable edition/chunk key. |
| withdraw_sop_chunk | Authenticated, guarded staff | is_staff; marks one target inactive, never reactivates by replay. |
| snap_to_500m | Internal invoker helper only | No database lookup; user cannot call it through public RPC grants. |
| audit_help_request_change | Internal trigger only | Actual auth.uid or NULL system actor; inserts only real status changes. |
| _can_accept_target_request | Internal definer predicate only | Own caller role/verification/point/heartbeat/radius/deadline/block checks; no caller argument. |
| create_help_request | Authenticated | Own profile lock/quota, verified area config, GPS/manual validation; UUID only. |
| get_nearby_open_requests | Authenticated responder | Own current eligibility; coarse area/point/rounded distance/type only; no note/creator/exact point. |
| accept_help_request | Authenticated responder | Lock own profile then request; all eligibility rechecked; one winner may receive exact point. |
| transition_help_request | Authenticated owners | Requester/assignee checks, full graph, stale-status conflict, actual timestamps/event, terminal erase. |
| get_help_request_for_user | Authenticated | Scoped row; nonassigned/excluded/terminal branches cannot return exact point/private note. |
| list_my_help_requests | Authenticated | Creator or assignee IDs equal caller; summary only. |
| staff_help_request_events | Authenticated, guarded staff | is_staff; selected request's actor/from/to/time only. |
| escalate_open_requests | Service role only | auth.uid NULL + actual service SQL/JWT role; locks due open rows, no private result. |
| purge_terminal_locations | Service role only | Same service checks; due terminal point nulling, returns count only. |
| submit_blog_post | Authenticated | Own derived author, serialized five/day; server pending status; returns ID. |
| get_blog_for_user | Authenticated | Own/staff private detail or public approved anonymous-safe projection. |
| staff_list_blog_submissions | Authenticated, guarded staff | is_staff; pending/current moderation review detail. |
| moderate_blog | Authenticated, guarded staff | is_staff and not author; real note/reviewer/time. |
| submit_safety_report | Authenticated | Derived reporter, visible target, bounded reason; no asserted actor. |
| staff_list_safety_reports | Authenticated, guarded staff | is_staff; queue or selected report, no incident location join. |
| review_safety_report | Authenticated, guarded staff | Independent staff, not reporter/target/author/involved requester/assignee; reviewed_by/time. |
| block_user | Authenticated | Derived blocker, known nonself target; desired-state insertion. |
| unblock_user | Authenticated | Deletes only caller's own block relation. |
| read_hospital_cache | Authenticated or service | User UID or actual UID-null service context; bounded key and seven-day age. |
| write_hospital_cache | Guarded staff or service | User staff or actual UID-null service context; JSON shape/size/coarse key checks. |

## 4. Files, test scope and repo contradictions

Six ordered [target migrations](../../supabase/migrations) contain eight tables, two explicitly scoped projection views and the functions listed above. The [pgTAP file](../../supabase/tests/target_schema.test.sql) is rollback-only, seeds synthetic identities/content, and sets SQL roles/claims to exercise real database authorization. It is not a mock production implementation, a JWT signature test, a browser test, an applied migration or proof of hosted policies.

Coverage written: actual BEFORE escalation trigger plus ACL denial; raw/private/projection paths; serial duplicate/other-responder accept; 43 invalid edges/targets; requester-only/responder-only/other-owner cases; stale expected state; heartbeat/radius/deadline/verification/block rejection; on-the-way abort; fresh read of timestamps/ETA/events; forced audit failure rolling back acceptance; request/blog SQL quotas; active/withdrawn and empty SOP retrieval; checklist source/review metadata; unapproved/anonymous blog visibility; role-protected moderation/report/cache paths; cron authorization; all terminal purge kinds and preserved coarse grid.

The [concurrency test plan](concurrency-test-plan.md) specifies ten real separate sessions and the later HTTP adapter. No harness was built. pgTAP's sequential double call is labeled accordingly.

Repository contradictions are intentional amendment points: existing unversioned handlers collide with PDF paths; legacy uses requests/pending/completed/provider metadata and assignee-only completion; the target uses help_requests/open/resolved/profiles roles and requester-or-assignee resolution. No automatic identity mapping, legacy status rewrite or change to existing requester/provider authorization is made. Current audio/session persistence remains on the legacy path; it is forbidden for new target raw voice.

The baseline documentation omission was corrected in local commit 2f44de5: database-design.md and the source PDF contain role names as documentation, not credentials. Legacy application and ownership changes remain separate and uncommitted.

Migrations fail on incompatible/unmarked pre-existing target objects. Extension namespaces are resolved from the catalog, supporting public and extensions without relocating installed extensions. This avoids silently replacing an unrelated hosted profiles/is_staff object. Actual hosted compatibility is unknown. Application grant changes on public schema are explicitly security-related; target SQL never edits legacy rows/functions.

Supabase CLI and Docker were not found on PATH or the checked common install locations, so local db lint was skipped. No CLI init/start, installation, migration, pgTAP, application test or database connection was run. Static text review cannot establish SQL compilation, extension availability, live HTTP statuses or concurrent-session correctness. Review and isolated integration testing remain required before applying.

Technical references used for the draft: [Supabase function privileges](https://supabase.com/docs/guides/database/functions), [PostgREST custom PT status errors](https://docs.postgrest.org/en/v13/references/errors.html), [pgTAP throws_ok](https://pgtap.org/documentation.html), [Supabase RLS testing](https://supabase.com/docs/guides/database/postgres/testing-row-level-security). The requested fixed public search_path is paired with schema-qualified relations and revoked untrusted schema CREATE.

On 6 December 2026 the user confirmed this test project and authorized backups, additive apply, live tests and a local schema commit. Native portable PostgreSQL backups replace the Docker-dependent dump command. See integration-verification.md for actual results and remaining limitations.


## Integration follow-up, 6 December 2026

The test project was authorized after inspection and native schema/data backups. Ten migrations now include four forward corrections after the original six: volatility/lock cleanup; conditional spatial-helper ACL hardening; disabling private location statistics; removing stale exact-location histograms with a coordinate-preservation hash check. No reset or history repair was performed.

A real privacy defect was reproduced: PostGIS SECURITY DEFINER estimated-extent functions can expose stale exact-location bounds through PUBLIC execute. Supabase owns those helpers as supabase_admin, so postgres cannot revoke their grants. Target exact_location and last_location statistics are disabled, existing exact_location statistics are invalidated by an identical-type operation, and post-ANALYZE tests require no private samples or anonymous bounds. Coarse approx_location histograms are not exact-location disclosures. Vendor helper grants remain visible in the privilege matrix; do not claim every installed extension function is private.

The extension namespace resolver supports public and extensions without changing fixed public function search paths; hosted live tests cover public only. Docker-based db dump/test commands are unavailable under the no-Docker rule. The approved native backups and native pgTAP runner replace them. Statements above describing write-only drafts are the original 4 December snapshot, superseded by integration-verification.md.
