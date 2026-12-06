-- Resolve existing extension namespaces without relocating shared extensions.
-- The generated function definitions retain SET search_path = public.
begin;
create extension if not exists postgis with schema public;
create extension if not exists vector with schema public;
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

-- Fixed public search_path requires a namespace not writable by browser roles.
revoke create on schema public from public, anon, authenticated;

-- Fail rather than adopt/alter an unrelated pre-existing target-name table.
do $$
declare object_name text; object_oid regclass;
begin
  foreach object_name in array array[
    'profiles','sop_chunks','help_requests','help_request_events','user_blocks',
    'blog_posts','safety_reports','hospital_cache','approved_blog_posts','help_dispatch_candidates'
  ] loop
    object_oid := to_regclass('public.' || object_name);
    if object_oid is not null and (
       obj_description(object_oid, 'pg_class') is distinct from 'marhampattii.target.v1'
       or pg_get_userbyid((select c.relowner from pg_class c where c.oid=object_oid)) <> current_user
    ) then
      raise exception 'Unmarked target-name table public.% already exists; review its schema before applying', object_name;
    end if;
  end loop;
end $$;

-- Reserved function names must also be unclaimed or marked as this target schema.
do $$
declare f record;
begin
  for f in select p.oid,p.proname,p.proowner from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname = any(array['is_staff','protect_profile_escalation','ensure_my_profile','get_my_profile','update_my_profile','staff_list_profiles','admin_update_profile','match_sop_chunks','get_approved_checklist','staff_list_sop_chunks','ingest_sop_chunk','withdraw_sop_chunk','audit_help_request_change','snap_to_500m','_can_accept_target_request','create_help_request','get_nearby_open_requests','accept_help_request','transition_help_request','get_help_request_for_user','list_my_help_requests','staff_help_request_events','escalate_open_requests','purge_terminal_locations','submit_blog_post','get_blog_for_user','staff_list_blog_submissions','moderate_blog','submit_safety_report','staff_list_safety_reports','review_safety_report','block_user','unblock_user','read_hospital_cache','write_hospital_cache'])
  loop
    if obj_description(f.oid,'pg_proc') is distinct from 'marhampattii.target.v1'
       or pg_get_userbyid(f.proowner) <> current_user then
      raise exception 'Unmarked target function public.% already exists; review before applying', f.proname;
    end if;
  end loop;
end $$;






-- Required for fixed public search_path to exclude client-created objects.
revoke create on schema public from public, anon, authenticated;
grant usage on schema public to anon, authenticated, service_role;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null check (char_length(btrim(full_name)) between 1 and 80),
  phone_masked text,
  role text not null default 'user' check (role in ('user','responder','moderator','admin')),
  is_responder_opted_in boolean not null default false,
  is_responder_available boolean not null default false,
  is_verified_responder boolean not null default false,
  last_location __GIS__.geography(point,4326),
  last_seen_at timestamptz,
  created_at timestamptz not null default clock_timestamp()
);
comment on table public.profiles is 'marhampattii.target.v1';
create index if not exists target_profiles_responder_geo
  on public.profiles using gist(last_location)
  where role = 'responder' and is_responder_opted_in and is_responder_available;

create or replace function public.is_staff()
returns boolean language sql stable security definer set search_path = public
as $$
  select auth.uid() is not null and exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role in ('moderator','admin')
  );
$$;
revoke all on function public.is_staff() from public, anon, authenticated, service_role;

create or replace function public.protect_profile_escalation()
returns trigger language plpgsql security definer set search_path = public
as $$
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
end $$;
revoke all on function public.protect_profile_escalation() from public, anon, authenticated, service_role;
drop trigger if exists target_profile_escalation_guard on public.profiles;
create trigger target_profile_escalation_guard before insert or update on public.profiles
  for each row execute function public.protect_profile_escalation();

create or replace function public.ensure_my_profile(p_full_name text)
returns uuid language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null then
    raise exception using errcode = '42501', message = 'Authentication required';
  end if;
  if p_full_name is null or char_length(btrim(p_full_name)) not between 1 and 80 then
    raise exception using errcode = 'PT422', message = 'Invalid full name';
  end if;
  insert into public.profiles(id,full_name) values(caller,btrim(p_full_name))
    on conflict(id) do nothing;
  return caller;
end $$;
revoke all on function public.ensure_my_profile(text) from public, anon, authenticated, service_role;

create or replace function public.get_my_profile()
returns table (
  id uuid, full_name text, phone_masked text, role text,
  is_responder_opted_in boolean, is_responder_available boolean,
  is_verified_responder boolean, last_seen_at timestamptz
) language plpgsql stable security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null then
    raise exception using errcode = '42501', message = 'Authentication required';
  end if;
  return query select p.id,p.full_name,p.phone_masked,p.role,
    p.is_responder_opted_in,p.is_responder_available,p.is_verified_responder,p.last_seen_at
    from public.profiles p where p.id = caller;
end $$;
revoke all on function public.get_my_profile() from public, anon, authenticated, service_role;

create or replace function public.update_my_profile(
  p_full_name text default null,
  p_opted_in boolean default null,
  p_available boolean default null,
  p_lat double precision default null,
  p_lng double precision default null,
  p_withdraw_location boolean default false
)
returns void language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null then
    raise exception using errcode = '42501', message = 'Authentication required';
  end if;
  if p_full_name is not null and char_length(btrim(p_full_name)) not between 1 and 80 then
    raise exception using errcode = 'PT422', message = 'Invalid full name';
  end if;
  if (p_lat is null) <> (p_lng is null)
     or (p_lat is not null and not (p_lat between -90 and 90 and p_lng between -180 and 180))
     or (p_withdraw_location and p_lat is not null) then
    raise exception using errcode = 'PT422', message = 'Invalid location update';
  end if;
  update public.profiles p set
    full_name = coalesce(btrim(p_full_name),p.full_name),
    is_responder_opted_in = coalesce(p_opted_in,p.is_responder_opted_in),
    is_responder_available = case when p_withdraw_location then false
      else coalesce(p_available,p.is_responder_available) end,
    last_location = case when p_withdraw_location then null
      when p_lat is not null then __GIS__.st_setsrid(__GIS__.st_makepoint(p_lng,p_lat),4326)::__GIS__.geography
      else p.last_location end,
    last_seen_at = clock_timestamp()
    where p.id = caller;
  if not found then
    raise exception using errcode = 'PT404', message = 'Own profile not initialized';
  end if;
end $$;
revoke all on function public.update_my_profile(text,boolean,boolean,double precision,double precision,boolean)
  from public, anon, authenticated, service_role;

create or replace function public.staff_list_profiles()
returns table (
  id uuid, full_name text, role text, is_responder_opted_in boolean,
  is_responder_available boolean, is_verified_responder boolean, last_seen_at timestamptz
) language plpgsql stable security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null or not public.is_staff() then
    raise exception using errcode = '42501', message = 'Staff access required';
  end if;
  return query select p.id,p.full_name,p.role,p.is_responder_opted_in,
    p.is_responder_available,p.is_verified_responder,p.last_seen_at
    from public.profiles p order by p.created_at,p.id limit 100;
end $$;
revoke all on function public.staff_list_profiles() from public, anon, authenticated, service_role;

create or replace function public.admin_update_profile(
  p_profile_id uuid, p_role text default null, p_verified boolean default null
)
returns void language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid(); existing_target_role text; target_role text;
begin
  if caller is null then
    raise exception using errcode = '42501', message = 'Administrator required';
  end if;
  -- Serialize role changes, then re-read caller authority to prevent mutual concurrent demotion.
  perform pg_advisory_xact_lock(hashtextextended('marhampattii_target_admin_roles',0));
  if not exists (
    select 1 from public.profiles p where p.id = caller and p.role = 'admin'
  ) then
    raise exception using errcode = '42501', message = 'Administrator required';
  end if;
  if p_profile_id = caller then
    raise exception using errcode = '42501', message = 'Self role or verification change denied';
  end if;
  if p_role is not null and p_role not in ('user','responder','moderator','admin') then
    raise exception using errcode = 'PT422', message = 'Invalid role';
  end if;
  select p.role into existing_target_role from public.profiles p where p.id = p_profile_id for update;
  if not found then
    raise exception using errcode = 'PT404', message = 'Target profile not found';
  end if;
  target_role := coalesce(p_role,existing_target_role);
  update public.profiles p set
    role = target_role,
    is_verified_responder = coalesce(p_verified,p.is_verified_responder),
    is_responder_available = case when target_role <> 'responder'
      or p_verified = false then false else p.is_responder_available end
    where p.id = p_profile_id;
end $$;
revoke all on function public.admin_update_profile(uuid,text,boolean)
  from public, anon, authenticated, service_role;

alter table public.profiles enable row level security;
revoke all on public.profiles from public, anon, authenticated;
grant all on public.profiles to service_role;

-- Ownership markers permit repeat application without adopting unrelated functions.
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as identity from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname = any(array['is_staff','protect_profile_escalation','ensure_my_profile','get_my_profile','update_my_profile','staff_list_profiles','admin_update_profile'])
  loop
    execute format('comment on function %s is %L',f.identity,'marhampattii.target.v1');
  end loop;
end $$;

$targetddl$;
 execute replace(replace(ddl,'__GIS__',gis_schema),'__VECTOR__',vector_schema);
end $namespace$;
commit;
