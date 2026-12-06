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
