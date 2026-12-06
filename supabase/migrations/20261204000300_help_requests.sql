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

create table if not exists public.help_requests (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles(id),
  responder_id uuid references public.profiles(id),
  incident_type text not null check (char_length(btrim(incident_type)) between 1 and 120),
  note text check (char_length(note) <= 2000),
  location_mode text not null check (location_mode in ('gps_exact','area_manual')),
  exact_location __GIS__.geography(point,4326),
  approx_location __GIS__.geography(point,4326) not null,
  area_label text not null check (char_length(btrim(area_label)) between 1 and 120),
  current_radius_m integer not null default 1500 check (current_radius_m in (1500,3000,5000)),
  escalation_count integer not null default 0 check (escalation_count between 0 and 2),
  status text not null default 'open'
    check (status in ('open','accepted','on_the_way','resolved','cancelled','expired')),
  eta_minutes integer check (eta_minutes >= 0),
  created_at timestamptz not null default clock_timestamp(),
  accepted_at timestamptz,
  on_the_way_at timestamptz,
  resolved_at timestamptz,
  cancelled_at timestamptz,
  expired_at timestamptz,
  constraint target_request_not_self_owned check (responder_id is null or responder_id <> requester_id),
  constraint target_request_assignment check (
    (status in ('open','expired') and responder_id is null)
    or (status in ('accepted','on_the_way','resolved') and responder_id is not null)
    or status = 'cancelled'
  ),
  constraint target_request_timestamps check (
    (accepted_at is null or responder_id is not null)
    and (on_the_way_at is null or accepted_at is not null)
    and (responder_id is not null or eta_minutes is null)
    and (status <> 'accepted' or accepted_at is not null)
    and (status <> 'on_the_way' or (accepted_at is not null and on_the_way_at is not null))
    and (status <> 'resolved' or (accepted_at is not null and on_the_way_at is not null and resolved_at is not null))
    and (status <> 'cancelled' or cancelled_at is not null)
    and (status <> 'expired' or expired_at is not null)
    and (accepted_at is null or accepted_at >= created_at)
    and (on_the_way_at is null or on_the_way_at >= accepted_at)
    and (resolved_at is null or resolved_at >= on_the_way_at)
    and (cancelled_at is null or cancelled_at >= created_at)
    and (expired_at is null or expired_at >= created_at)
  ),
  constraint target_request_terminal_timestamps check (
    (resolved_at is null or status = 'resolved')
    and (cancelled_at is null or status = 'cancelled')
    and (expired_at is null or status = 'expired')
  ),
  constraint target_request_location_mode check (
    (location_mode <> 'area_manual' or exact_location is null)
    and (location_mode <> 'gps_exact' or status in ('resolved','cancelled','expired') or exact_location is not null)
  ),
  constraint target_request_radius_generation check (
    (escalation_count = 0 and current_radius_m = 1500)
    or (escalation_count = 1 and current_radius_m = 3000)
    or (escalation_count = 2 and current_radius_m = 5000)
  )
);
comment on table public.help_requests is 'marhampattii.target.v1';
create index if not exists target_help_active on public.help_requests(status,created_at)
  where status in ('open','accepted','on_the_way');
create index if not exists target_help_coarse_geo on public.help_requests using gist(approx_location);
create index if not exists target_help_own_created on public.help_requests(requester_id,created_at);
create index if not exists target_help_assigned on public.help_requests(responder_id,created_at)
  where responder_id is not null;
create index if not exists target_help_cleanup on public.help_requests(status,resolved_at,cancelled_at,expired_at)
  where exact_location is not null;

create table if not exists public.help_request_events (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.help_requests(id),
  actor_id uuid references public.profiles(id) on delete set null,
  from_status text check (from_status in ('open','accepted','on_the_way','resolved','cancelled','expired')),
  to_status text not null check (to_status in ('open','accepted','on_the_way','resolved','cancelled','expired')),
  created_at timestamptz not null default clock_timestamp(),
  constraint target_event_actual_change check (from_status is null or from_status <> to_status)
);
comment on table public.help_request_events is 'marhampattii.target.v1';
create index if not exists target_events_request_time on public.help_request_events(request_id,created_at,id);

create table if not exists public.user_blocks (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default clock_timestamp(),
  primary key(blocker_id,blocked_id),
  check (blocker_id <> blocked_id)
);
comment on table public.user_blocks is 'marhampattii.target.v1';
create index if not exists target_blocks_reverse on public.user_blocks(blocked_id,blocker_id);

-- Metric 500m grid in UTM 43N (EPSG:32643), appropriate to the locked pilot.
-- This avoids Web Mercator's latitude-dependent ground scale. Never return the raw point.
create or replace function public.snap_to_500m(p_location __GIS__.geography)
returns __GIS__.geography language sql immutable strict security invoker set search_path = public
as $$
  select __GIS__.st_transform(
    __GIS__.st_snaptogrid(__GIS__.st_transform(p_location::__GIS__.geometry,32643),500.0),4326
  )::__GIS__.geography;
$$;
revoke all on function public.snap_to_500m(__GIS__.geography) from public, anon, authenticated, service_role;

create or replace function public.audit_help_request_change()
returns trigger language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if tg_op = 'INSERT' then
    insert into public.help_request_events(request_id,actor_id,from_status,to_status)
      values(new.id,caller,null,new.status);
  elsif new.status is distinct from old.status then
    insert into public.help_request_events(request_id,actor_id,from_status,to_status)
      values(new.id,caller,old.status,new.status);
  end if;
  return new;
end $$;
revoke all on function public.audit_help_request_change() from public, anon, authenticated, service_role;
drop trigger if exists target_help_audit on public.help_requests;
create trigger target_help_audit after insert or update of status on public.help_requests
  for each row execute function public.audit_help_request_change();

alter table public.help_requests enable row level security;
alter table public.help_request_events enable row level security;
alter table public.user_blocks enable row level security;
revoke all on public.help_requests,public.help_request_events,public.user_blocks
  from public, anon, authenticated, service_role;
-- Ownership markers permit repeat application without adopting unrelated functions.
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as identity from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname = any(array['audit_help_request_change','snap_to_500m'])
  loop
    execute format('comment on function %s is %L',f.identity,'marhampattii.target.v1');
  end loop;
end $$;

$targetddl$;
 execute replace(replace(ddl,'__GIS__',gis_schema),'__VECTOR__',vector_schema);
end $namespace$;
commit;
