# Target-schema integration verification - 6 December 2026

## Approved target, backups and inspection

Only TEST_DATABASE_URL in the ignored supabase/.env.test was used. The user confirmed this as the test project after the initial protected-data inspection. Connection mode: **session pooler, port 5432**. PostgreSQL **17.6** (aarch64). Before apply: public contained only requests; postgis/vector/pgtap were not installed; auth.users=2, requests=19; the public audio-recordings bucket contained 19 objects. No target relation/function collisions or migration history existed. The CLI dry-run listed the six initial migrations only.

Native portable PostgreSQL 17.6 backups completed before schema writes: pre-target-schema.sql **237192 bytes**, pre-target-data.sql **46913 bytes**, both with completion markers. They contain database schema/data and storage metadata, not downloaded audio object bodies. No storage objects were modified. Backups, credential file and CLI cache are git-ignored. Docker was never started. Supabase db dump and test db could not run because their CLI implementations require Docker; native tools were used under explicit authorization. CLI version pinned through npx: 2.75.0 (latest downloaded 3.5.0 changed URL flags).

Ten forward migrations were applied; no reset, migration repair, legacy-data rewrite or cutover occurred. The last four correct lint, attempt ownership-aware statistics helper ACL hardening, disable location samples and invalidate a stale exact-location histogram without changing values. All target definitions resolve existing PostGIS/vector namespaces in public or extensions; only the public installation has been exercised live.

Current extension schemas (pgTAP is installed in extensions inside each rolled-back test transaction):

- postgis: public
- vector: public
- pgtap: not persistently installed; transaction-local test installation

## Actual live results

| Suite | Plan | Passed | Failed |
|---|---:|---:|---:|
| target_schema.test.sql | 215 | 215 | 0 |
| adversarial.test.sql | 64 | 64 | 0 |
| Total pgTAP | 279 | 279 | 0 |

The native pgTAP runner executes the actual SQL against hosted Supabase with authenticated/anon/service SQL roles and synthetic claims, checks TAP plan counts and rolls back on success or error. These are real database tests, not mocked persistence or JWT validation tests.

Concurrency final run: **PASS**. Twenty independent ten-session rounds each produced exactly one winner and nine zero-row losers (20 winners, 180 losers). Fresh committed reads and one accepted audit event per request passed. Cancel/accept and expiry/accept races passed; the final measured expiry race completed without requiring the extra sweep. Concurrent request quota: 3 successes / 7 PT429. Concurrent blog quota: 5 successes / 5 PT429. No unexpected SQL errors or deadlocks occurred in the successful final run.

Cleanup/fingerprint verification: **PASS**. Original requests=19, auth.users=2, storage.objects=19 and storage.buckets=1 retain identical pre-migration row-content fingerprints. All eight target tables are empty. The harness removed its synthetic auth users; pgTAP transactions rolled back. Earlier failed harness runs also completed cleanup.

Failures encountered and fixed, rather than suppressed:

- The first adversarial fixture SELECTed auth.users as service_role, which lacks that grant. Explicit synthetic ID VALUES replace the SELECT; production grants were not widened.
- An unavailable pgTAP helper was replaced with an equivalent explicit string-exclusion assertion.
- Two count assertions assumed no other live fixtures. They now check the specific request/fixture identities, preserving exclusion checks while allowing legitimate unrelated responders.
- The first concurrency run's fixture heartbeats aged past five minutes after sixteen rounds. The harness now refreshes consented fixture heartbeat through update_my_profile before every round; the production cutoff remains unchanged.
- A later run passed twenty acceptance rounds but incorrectly required the SKIP LOCKED expiry worker to update an accept-locked row immediately. The corrected test still requires zero acceptance rows at the deadline, and persisted expired after at most the explicit next worker sweep. SQL errors never count as acceptance losers.
- Node did not trust Supabase's self-signed root chain. A public Supabase CA downloaded over HTTPS is bundled; certificate and hostname verification stay enabled. No verification-disable workaround is used.

## Leak found and fixed

PostGIS installs three PUBLIC-executable SECURITY DEFINER st_estimatedextent overloads, owned by supabase_admin. Our postgres role cannot revoke those vendor grants (the initial attempted revokes emitted warnings). After ANALYZE, a stale PostGIS histogram exposed bounds for help_requests.exact_location through this helper. Merely SET STATISTICS 0 did not erase the old histogram: the privacy regression failed and was retained.

The final correction reapplies the identical geography(Point,4326) type on the target exact_location column to invalidate old samples, verifies an in-transaction ordered coordinate hash is unchanged, and retains sampling=0. profiles.last_location sampling is also disabled, with no retained samples. After ANALYZE the regression requires zero private-coordinate samples and no anonymous exact/responder estimated extents. Coarse approx_location statistics are not exact-coordinate disclosures. The three vendor functions remain publicly executable; this is disclosed, not misreported as a successful grant revocation. No target SECURITY DEFINER function is executable by PUBLIC or anon.

Exact coordinates are otherwise limited to the requester while active and the assigned, still eligible, unblocked responder while accepted/on_the_way. Terminal transitions erase exact coordinates immediately. Raw target requests/events have no browser or service table grants; staff gets minimal audit metadata, not a point. Realtime membership, views, reports, profile columns, geometry encoders and denial messages are covered. Database owner and trusted service profile access remain privileged trust boundaries; previously authorized client copies/in-flight responses cannot be recalled.

## Lint findings and disposition

Remote db lint --level warning ran successfully. Four initial target findings were fixed: unused profile-lock variables in create_help_request/submit_blog_post and STABLE declarations calling volatile eligibility/clock checks in two readers. Re-lint reports **zero target function findings**.

Sixteen remaining finding records concern bundled PostGIS functions. No vendor implementation was changed:

- `public.st_findextent`: warning: cannot determinate a result of dynamic SQL; error: record "myrec" is not assigned yet.
- `public.st_findextent`: warning: cannot determinate a result of dynamic SQL; error: record "myrec" is not assigned yet.
- `public.updategeometrysrid`: warning extra: unreachable code; warning extra: unreachable code; warning extra: unused parameter "catalogn_name".
- `public.populate_geometry_columns`: warning: unused variable "gc"; warning: unused variable "gsrid"; warning: unused variable "gndims"; warning: unused variable "gtype"; warning: unused variable "query"; warning: unused variable "gc_is_valid"; warning extra: never read variable "stale".
- `public.populate_geometry_columns`: warning: cannot determinate a result of dynamic SQL; error: record "gc" is not assigned yet.
- `public.addgeometrycolumn`: warning extra: unreachable code; warning extra: unreachable code; warning extra: unreachable code; warning extra: unreachable code; warning extra: unreachable code; warning extra: unreachable code; warning: unused variable "rec"; warning extra: never read variable "sr"; warning extra: unused parameter "catalog_name".
- `public.addgeometrycolumn`: warning: routine is marked as STABLE, but expression is VOLATILE.
- `public.dropgeometrycolumn`: warning extra: unreachable code; warning extra: never read variable "myrec"; warning extra: unused parameter "catalog_name".
- `public.dropgeometrytable`: warning extra: unused parameter "catalog_name".
- `public.get_proj4_from_srid`: warning: routine is marked as IMMUTABLE, but expression is STABLE; warning extra: expression is not pure expression.
- `public.postgis_full_version`: warning: routine is marked as IMMUTABLE, but expression is STABLE; error: function public.postgis_gdal_version() does not exist.
- `public.lockrow`: error: relation "authorization_table" does not exist.
- `public.addauth`: error: relation "temp_lock_have_table" does not exist.
- `public.enablelongtransactions`: warning extra: never read variable "rec".
- `public.longtransactionsenabled`: warning: target type is different type than source type; warning: target type is different type than source type; warning extra: never read variable "rec".
- `public.st_letters`: warning: target type is different type than source type.

These concern dynamic SQL/records, optional raster/long-transaction objects, volatility annotations, unused code/parameters and casts in vendor helpers. They do not establish a clean whole-database lint result. Optional vendor functionality remains unverified; target RPCs do not call those optional paths.

## Function privilege matrix

An execute grant does not bypass each RPC's caller/role/ownership checks. Staff RPCs are executable by authenticated but reject ordinary users server-side. The [complete inventory](function-privileges.csv) enumerates all 980 functions in public, extensions, auth and storage, including extension dependencies, PUBLIC ACLs and SECURITY DEFINER flags. System/internal schemas outside those four are not inventoried.

| Target function | anon | authenticated | service_role |
|---|---|---|---|
| _can_accept_target_request | False | False | False |
| accept_help_request | False | True | False |
| admin_update_profile | False | True | False |
| audit_help_request_change | False | False | False |
| block_user | False | True | False |
| create_help_request | False | True | False |
| ensure_my_profile | False | True | False |
| escalate_open_requests | False | False | True |
| get_approved_checklist | False | True | False |
| get_blog_for_user | False | True | False |
| get_help_request_for_user | False | True | False |
| get_my_profile | False | True | False |
| get_nearby_open_requests | False | True | False |
| ingest_sop_chunk | False | True | False |
| is_staff | False | True | False |
| list_my_help_requests | False | True | False |
| match_sop_chunks | False | True | False |
| moderate_blog | False | True | False |
| protect_profile_escalation | False | False | False |
| purge_terminal_locations | False | False | True |
| read_hospital_cache | False | True | True |
| review_safety_report | False | True | False |
| snap_to_500m | False | False | False |
| staff_help_request_events | False | True | False |
| staff_list_blog_submissions | False | True | False |
| staff_list_profiles | False | True | False |
| staff_list_safety_reports | False | True | False |
| staff_list_sop_chunks | False | True | False |
| submit_blog_post | False | True | False |
| submit_safety_report | False | True | False |
| transition_help_request | False | True | False |
| unblock_user | False | True | False |
| update_my_profile | False | True | False |
| withdraw_sop_chunk | False | True | False |
| write_hospital_cache | False | True | True |

## Remaining limits and manual follow-up

- SQL roles/claims are synthetic test contexts; real HTTP bearer JWT verification, HTTP conflict translation and browser workflows have not been exercised.
- Target APIs/UI cutover is outside this task. Existing frontend/legacy ownership work remains separate and uncommitted.
- Extension namespace support is catalog-resolved but has only been live-tested with public extensions, not a second installed-extensions project.
- No real clinical corpus, AI, notification delivery, hospital provider, audio or browser integration was tested here.
- Ten-session tests establish the measured workloads, not unbounded load/deadlock freedom. Abrupt termination or a failed cleanup connection still requires operator residue checks.
- UI follow-up when target handlers exist: create a GPS request as requester; accept from two authenticated responder browsers; verify one conflict; reload both; check winner-only exact location; move on_the_way; cancel/resolve using permitted actors; reload and confirm no terminal exact point; inspect an unrelated and blocked account for private-data absence. Test network interruption followed by own-list reconciliation.

## Full deployed function definitions

### protect_profile_escalation

```sql
CREATE OR REPLACE FUNCTION public.protect_profile_escalation()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$

declare

  caller uuid := auth.uid();

  privileged boolean;

begin

  privileged := (

    caller is null and auth.role() = 'service_role'

    and current_setting('role', true) = 'service_role'

  ) or exists (select 1 from public.profiles p where p.id = caller and p.role = 'admin');



  if tg_op = 'INSERT' then

    if not privileged and (

      caller is null or new.id <> caller or new.role <> 'user'

      or new.is_verified_responder

    ) then

      raise exception using errcode = '42501', message = 'Profile privilege escalation denied';

    end if;

  else

    if new.id is distinct from old.id

       or new.created_at is distinct from old.created_at then

      raise exception using errcode = '42501', message = 'Profile identity is immutable';

    end if;

    if (new.role is distinct from old.role

        or new.is_verified_responder is distinct from old.is_verified_responder)

       and not privileged then

      raise exception using errcode = '42501', message = 'Profile privilege escalation denied';

    end if;

  end if;

  return new;

end $function$
```

### accept_help_request

```sql
CREATE OR REPLACE FUNCTION public.accept_help_request(p_request_id uuid, p_eta_minutes integer)
 RETURNS TABLE(id uuid, status text, responder_id uuid, accepted_at timestamp with time zone, eta_minutes integer, exact_lat double precision, exact_lng double precision)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$

declare caller uuid := auth.uid(); responder_role text; locked_request public.help_requests%rowtype;

begin

  if caller is null then

    raise exception using errcode = '42501', message = 'Authentication required';

  end if;

  select p.role into responder_role from public.profiles p where p.id = caller for no key update;

  if responder_role is distinct from 'responder' then

    raise exception using errcode = '42501', message = 'Responder required';

  end if;

  if p_eta_minutes is null or p_eta_minutes < 0 then

    raise exception using errcode = 'PT422', message = 'Nonnegative ETA required';

  end if;

  -- Lock order: caller profile, then request; same lock serializes all competing accepts.

  select r.* into locked_request from public.help_requests r where r.id = p_request_id for update;

  if not found then return; end if;

  -- Serialize block/unblock with the eligibility decision. NO KEY UPDATE above

  -- allows block FK key-share checks, avoiding a profile/pair-lock deadlock.

  perform pg_advisory_xact_lock(hashtextextended(

    'marhampattii_target_block:' || least(caller::text,locked_request.requester_id::text)

      || ':' || greatest(caller::text,locked_request.requester_id::text),0));

  if not public._can_accept_target_request(p_request_id) then return; end if;

  return query update public.help_requests r set

    status = 'accepted',responder_id = caller,accepted_at = clock_timestamp(),eta_minutes = p_eta_minutes

    where r.id = p_request_id and r.status = 'open' and r.responder_id is null

      and r.created_at > clock_timestamp() - interval '15 minutes'

    returning r.id,r.status,r.responder_id,r.accepted_at,r.eta_minutes,

      public.st_y(r.exact_location::public.geometry),public.st_x(r.exact_location::public.geometry);

end $function$
```

### get_help_request_for_user

```sql
CREATE OR REPLACE FUNCTION public.get_help_request_for_user(p_request_id uuid)
 RETURNS TABLE(id uuid, incident_type text, status text, area_label text, location_mode text, approx_lat double precision, approx_lng double precision, exact_lat double precision, exact_lng double precision, note text, responder_id uuid, responder_name text, eta_minutes integer, current_radius_m integer, escalation_count integer, created_at timestamp with time zone, accepted_at timestamp with time zone, on_the_way_at timestamp with time zone, resolved_at timestamp with time zone, cancelled_at timestamp with time zone, expired_at timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$

declare

  caller uuid := auth.uid(); r public.help_requests%rowtype;

  creator boolean; assigned boolean; active_assignee boolean; private_access boolean;

begin

  if caller is null then raise exception using errcode = '42501', message = 'Authentication required'; end if;

  select h.* into r from public.help_requests h where h.id = p_request_id;

  if not found then return; end if;

  creator := caller = r.requester_id;

  assigned := coalesce(caller = r.responder_id,false);

  active_assignee := assigned and r.status in ('accepted','on_the_way') and exists (

    select 1 from public.profiles p where p.id = caller and p.role = 'responder'

      and p.is_verified_responder and p.is_responder_opted_in

  ) and not exists (

    select 1 from public.user_blocks b

    where (b.blocker_id = caller and b.blocked_id = r.requester_id)

       or (b.blocker_id = r.requester_id and b.blocked_id = caller)

  );

  if not creator and not assigned and not public._can_accept_target_request(r.id) then return; end if;

  private_access := (creator and r.status in ('open','accepted','on_the_way')) or active_assignee;

  return query select r.id,r.incident_type,r.status,r.area_label,r.location_mode,

    public.st_y(r.approx_location::public.geometry),public.st_x(r.approx_location::public.geometry),

    case when private_access then public.st_y(r.exact_location::public.geometry) else null::double precision end,

    case when private_access then public.st_x(r.exact_location::public.geometry) else null::double precision end,

    case when creator or active_assignee then r.note else null::text end,

    case when creator or assigned then r.responder_id else null::uuid end,

    case when creator or active_assignee then

      (select p.full_name from public.profiles p where p.id = r.responder_id) else null::text end,

    case when creator or assigned then r.eta_minutes else null::integer end,

    r.current_radius_m,r.escalation_count,r.created_at,r.accepted_at,r.on_the_way_at,

    r.resolved_at,r.cancelled_at,r.expired_at;

end $function$
```

### transition_help_request

```sql
CREATE OR REPLACE FUNCTION public.transition_help_request(p_request_id uuid, p_next_status text, p_expected_status text DEFAULT NULL::text)
 RETURNS TABLE(id uuid, status text, accepted_at timestamp with time zone, on_the_way_at timestamp with time zone, resolved_at timestamp with time zone, cancelled_at timestamp with time zone, expired_at timestamp with time zone, eta_minutes integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$

declare caller uuid := auth.uid(); r public.help_requests%rowtype; is_assignee boolean;

begin

  if caller is null then raise exception using errcode = '42501', message = 'Authentication required'; end if;

  select h.* into r from public.help_requests h where h.id = p_request_id for update;

  if not found then raise exception using errcode = 'PT404', message = 'Request unavailable'; end if;

  if caller <> r.requester_id and caller is distinct from r.responder_id then

    raise exception using errcode = '42501', message = 'Request ownership required';

  end if;

  if p_expected_status is not null and p_expected_status is distinct from r.status then

    raise exception using errcode = 'PT409', message = 'Request state changed; refresh';

  end if;

  if p_next_status is null or p_next_status not in ('on_the_way','resolved','cancelled') then

    raise exception using errcode = 'PT422', message = 'Invalid state transition';

  end if;

  is_assignee := caller = r.responder_id and exists (

    select 1 from public.profiles p where p.id = caller and p.role = 'responder'

      and p.is_verified_responder and p.is_responder_opted_in

  ) and not exists (

    select 1 from public.user_blocks b

    where (b.blocker_id = caller and b.blocked_id = r.requester_id)

       or (b.blocker_id = r.requester_id and b.blocked_id = caller)

  );

  if p_next_status = 'cancelled' then

    if r.status not in ('open','accepted','on_the_way')

       or (r.status = 'open' and caller <> r.requester_id) then

      raise exception using errcode = 'PT422', message = 'Invalid state transition';

    end if;

    -- Either current owner may abort even if responder eligibility has since been revoked.

  elsif p_next_status = 'on_the_way' then

    if r.status <> 'accepted' then

      raise exception using errcode = 'PT422', message = 'Invalid state transition';

    end if;

    if not coalesce(is_assignee,false) then

      raise exception using errcode = '42501', message = 'Assigned responder required';

    end if;

  elsif p_next_status = 'resolved' then

    if r.status <> 'on_the_way' then

      raise exception using errcode = 'PT422', message = 'Invalid state transition';

    end if;

    if caller <> r.requester_id and not coalesce(is_assignee,false) then

      raise exception using errcode = '42501', message = 'Assigned responder required';

    end if;

  end if;

  return query update public.help_requests h set

    status = p_next_status,

    -- One hour is a maximum, not a minimum; purge in the terminal transaction.

    exact_location = case when p_next_status in ('resolved','cancelled') then null else h.exact_location end,

    on_the_way_at = case when p_next_status = 'on_the_way' then clock_timestamp() else h.on_the_way_at end,

    resolved_at = case when p_next_status = 'resolved' then clock_timestamp() else h.resolved_at end,

    cancelled_at = case when p_next_status = 'cancelled' then clock_timestamp() else h.cancelled_at end

    where h.id = p_request_id

    returning h.id,h.status,h.accepted_at,h.on_the_way_at,h.resolved_at,h.cancelled_at,h.expired_at,h.eta_minutes;

end $function$
```

### purge_terminal_locations

```sql
CREATE OR REPLACE FUNCTION public.purge_terminal_locations()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$

declare caller uuid := auth.uid(); changed integer;

begin

  if caller is not null or auth.role() is distinct from 'service_role'

     or current_setting('role',true) is distinct from 'service_role' then

    raise exception using errcode = '42501', message = 'Service worker required';

  end if;

  update public.help_requests r set exact_location = null

    where r.exact_location is not null

      and case r.status when 'resolved' then r.resolved_at

                        when 'cancelled' then r.cancelled_at

                        when 'expired' then r.expired_at end

          <= clock_timestamp() - interval '1 hour';

  get diagnostics changed = row_count;

  return changed;

end $function$
```

## Full rls_policies_and_grants migration

The file includes catalog-resolved namespace substitution; stored function grants use the actual installed vector/geography schemas.

```sql
-- Resolve existing extension namespaces without relocating shared extensions.
-- The generated function definitions retain SET search_path = public.
begin;
do $namespace$
declare gis_schema text; vector_schema text; ddl text;
begin
 select quote_ident(n.nspname) into gis_schema from pg_extension e
 join pg_namespace n on n.oid=e.extnamespace where e.extname='postgis';
 select quote_ident(n.nspname) into vector_schema from pg_extension e
 join pg_namespace n on n.oid=e.extnamespace where e.extname='vector';
 if gis_schema not in ('public','extensions') or vector_schema not in ('public','extensions')
    or gis_schema is null or vector_schema is null then
   raise exception 'Expected PostGIS/vector in public or extensions';
 end if;
 ddl := $targetddl$

alter table public.profiles enable row level security;
alter table public.sop_chunks enable row level security;
alter table public.help_requests enable row level security;
alter table public.help_request_events enable row level security;
alter table public.user_blocks enable row level security;
alter table public.blog_posts enable row level security;
alter table public.safety_reports enable row level security;
alter table public.hospital_cache enable row level security;

drop policy if exists target_profiles_read on public.profiles;
create policy target_profiles_read on public.profiles for select to authenticated
  using (id = (select auth.uid()) or (select public.is_staff()));
drop policy if exists target_profiles_insert on public.profiles;
create policy target_profiles_insert on public.profiles for insert to authenticated
  with check (id = (select auth.uid()) and role = 'user' and not is_verified_responder);
drop policy if exists target_profiles_update on public.profiles;
create policy target_profiles_update on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

drop policy if exists target_sop_staff_read on public.sop_chunks;
create policy target_sop_staff_read on public.sop_chunks for select to authenticated
  using ((select public.is_staff()));
drop policy if exists target_blocks_read on public.user_blocks;
create policy target_blocks_read on public.user_blocks for select to authenticated
  using (blocker_id = (select auth.uid()));
drop policy if exists target_blog_private_read on public.blog_posts;
create policy target_blog_private_read on public.blog_posts for select to authenticated
  using (author_id = (select auth.uid()) or (select public.is_staff()));
drop policy if exists target_reports_read on public.safety_reports;
create policy target_reports_read on public.safety_reports for select to authenticated
  using (reporter_id = (select auth.uid()) or (select public.is_staff()));

-- Requests, events and cache intentionally have no browser policies: deny by default.
-- All new target data mutations run through explicitly granted, identity-checking RPCs.
revoke all on public.profiles,public.sop_chunks,public.help_requests,public.help_request_events,
  public.user_blocks,public.blog_posts,public.safety_reports,public.hospital_cache
  from public, anon, authenticated, service_role;
revoke all on public.approved_blog_posts,public.help_dispatch_candidates
  from public,anon,authenticated,service_role;
-- Table-level REVOKE does not erase old column ACLs; scrub target columns too.
do $$
declare r record;
begin
  for r in select c.relname,string_agg(quote_ident(a.attname),',' order by a.attnum) as cols
    from pg_class c join pg_attribute a on a.attrelid=c.oid and a.attnum>0 and not a.attisdropped
    where c.oid = any(array[
      'public.profiles'::regclass,'public.sop_chunks'::regclass,'public.help_requests'::regclass,
      'public.help_request_events'::regclass,'public.user_blocks'::regclass,
      'public.blog_posts'::regclass,'public.safety_reports'::regclass,'public.hospital_cache'::regclass,
      'public.approved_blog_posts'::regclass,'public.help_dispatch_candidates'::regclass
    ]) group by c.oid,c.relname
  loop
    execute format('revoke all (%s) on table public.%I from public,anon,authenticated,service_role',
      r.cols,r.relname);
  end loop;
end $$;
grant select(id,full_name,phone_masked,role,is_responder_opted_in,is_responder_available,
  is_verified_responder,last_seen_at,created_at) on public.profiles to authenticated;
grant select on public.user_blocks,public.blog_posts,public.safety_reports to authenticated;
grant select on public.approved_blog_posts to anon, authenticated;
grant select on public.help_dispatch_candidates to service_role;
-- Trusted server profile lookup/bootstrap only; never disclose these credentials to a browser.
grant all on public.profiles to service_role;

grant execute on function public.is_staff() to authenticated;
grant execute on function public.ensure_my_profile(text) to authenticated;
grant execute on function public.get_my_profile() to authenticated;
grant execute on function public.update_my_profile(text,boolean,boolean,double precision,double precision,boolean)
  to authenticated;
grant execute on function public.staff_list_profiles() to authenticated;
grant execute on function public.admin_update_profile(uuid,text,boolean) to authenticated;
grant execute on function public.match_sop_chunks(__VECTOR__.vector,text,integer,double precision) to authenticated;
grant execute on function public.get_approved_checklist(text,text) to authenticated;
grant execute on function public.staff_list_sop_chunks(boolean) to authenticated;
grant execute on function public.ingest_sop_chunk(text,text,text,text,text,text,text,date,text,__VECTOR__.vector,text,integer)
  to authenticated;
grant execute on function public.withdraw_sop_chunk(uuid) to authenticated;
grant execute on function public.create_help_request(text,text,text,text,double precision,double precision)
  to authenticated;
grant execute on function public.get_nearby_open_requests() to authenticated;
grant execute on function public.accept_help_request(uuid,integer) to authenticated;
grant execute on function public.transition_help_request(uuid,text,text) to authenticated;
grant execute on function public.get_help_request_for_user(uuid) to authenticated;
grant execute on function public.list_my_help_requests() to authenticated;
grant execute on function public.staff_help_request_events(uuid) to authenticated;
grant execute on function public.escalate_open_requests() to service_role;
grant execute on function public.purge_terminal_locations() to service_role;
grant execute on function public.submit_blog_post(text,text,text[],boolean) to authenticated;
grant execute on function public.get_blog_for_user(uuid) to authenticated;
grant execute on function public.staff_list_blog_submissions() to authenticated;
grant execute on function public.moderate_blog(uuid,text,text) to authenticated;
grant execute on function public.submit_safety_report(text,uuid,text) to authenticated;
grant execute on function public.staff_list_safety_reports(uuid) to authenticated;
grant execute on function public.review_safety_report(uuid,text) to authenticated;
grant execute on function public.block_user(uuid) to authenticated;
grant execute on function public.unblock_user(uuid) to authenticated;
grant execute on function public.read_hospital_cache(text) to authenticated, service_role;
grant execute on function public.write_hospital_cache(text,jsonb) to authenticated, service_role;

-- Trigger/internal predicate/metric helpers are never client RPCs.
revoke all on function public.protect_profile_escalation(),public.audit_help_request_change(),
  public._can_accept_target_request(uuid),public.snap_to_500m(__GIS__.geography)
  from public, anon, authenticated, service_role;

$targetddl$;
 execute replace(replace(ddl,'__GIS__',gis_schema),'__VECTOR__',vector_schema);
end $namespace$;
commit;
```

## Files for the schema commit

| File | Lines |
|---|---:|
| `.gitignore` | 27 |
| `supabase/migrations/20261204000100_extensions_and_profiles.sql` | 277 |
| `supabase/migrations/20261204000200_sop_chunks.sql` | 202 |
| `supabase/migrations/20261204000300_help_requests.sql` | 156 |
| `supabase/migrations/20261204000400_target_rpcs.sql` | 400 |
| `supabase/migrations/20261204000500_blogs_reports_cache.sql` | 343 |
| `supabase/migrations/20261204000600_rls_policies_and_grants.sql` | 124 |
| `supabase/migrations/20261206000100_lint_corrections.sql` | 177 |
| `supabase/migrations/20261206000200_private_spatial_statistics.sql` | 21 |
| `supabase/migrations/20261206000300_private_location_statistics.sql` | 12 |
| `supabase/migrations/20261206000400_remove_stale_exact_statistics.sql` | 26 |
| `supabase/scripts/run_pgtap.py` | 52 |
| `supabase/scripts/test_project.py` | 62 |
| `supabase/scripts/verify_protected_data.py` | 23 |
| `supabase/scripts/requirements.txt` | 2 |
| `supabase/tests/adversarial.test.sql` | 168 |
| `supabase/tests/target_schema.test.sql` | 868 |
| `supabase/tests/concurrency/package-lock.json` | 159 |
| `supabase/tests/concurrency/package.json` | 7 |
| `supabase/tests/concurrency/README.md` | 45 |
| `supabase/tests/concurrency/run.mjs` | 153 |
| `supabase/tests/concurrency/supabase-ca.crt` | 23 |
| `docs/architecture/spec-amendments.md` | 188 |
| `docs/architecture/concurrency-test-plan.md` | 62 |
| `docs/architecture/function-privileges.csv` | 981 |
| `docs/architecture/integration-verification.md` | 653 |
