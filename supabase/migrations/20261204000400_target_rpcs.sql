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

-- Private eligibility predicate. Its actor is always the current authenticated user.
create or replace function public._can_accept_target_request(p_request_id uuid)
returns boolean language sql volatile security definer set search_path = public
as $$
  select auth.uid() is not null and exists (
    select 1 from public.help_requests r join public.profiles p on p.id = auth.uid()
    where r.id = p_request_id and r.status = 'open' and r.responder_id is null
      and r.requester_id <> p.id and r.created_at > clock_timestamp() - interval '15 minutes'
      and p.role = 'responder' and p.is_verified_responder
      and p.is_responder_opted_in and p.is_responder_available
      and p.last_location is not null
      and p.last_seen_at >= clock_timestamp() - interval '5 minutes'
      and p.last_seen_at <= clock_timestamp()
      and __GIS__.st_dwithin(p.last_location,r.approx_location,r.current_radius_m)
      and not exists (
        select 1 from public.user_blocks b
        where (b.blocker_id = p.id and b.blocked_id = r.requester_id)
           or (b.blocker_id = r.requester_id and b.blocked_id = p.id)
      )
  );
$$;
revoke all on function public._can_accept_target_request(uuid)
  from public, anon, authenticated, service_role;

create or replace function public.create_help_request(
  p_incident_type text,p_note text,p_location_mode text,p_area_label text,
  p_lat double precision default null,p_lng double precision default null
)
returns uuid language plpgsql security definer set search_path = public
as $$
declare
  caller uuid := auth.uid();
  area_config jsonb; area_lat double precision; area_lng double precision;
  area_point __GIS__.geography; exact_point __GIS__.geography; coarse_point __GIS__.geography;
  request_id uuid;
begin
  if caller is null then
    raise exception using errcode = '42501', message = 'Authentication required';
  end if;
  -- Same actor row serializes concurrent creations; count and insert share the transaction.
  perform p.id from public.profiles p where p.id = caller for update;
  if not found then raise exception using errcode = '42501', message = 'Own profile required'; end if;
  if p_incident_type is null or char_length(btrim(p_incident_type)) not between 1 and 120
     or (p_note is not null and char_length(p_note) > 2000)
     or p_location_mode is null or p_location_mode not in ('gps_exact','area_manual')
     or p_area_label is null or char_length(btrim(p_area_label)) not between 1 and 120 then
    raise exception using errcode = 'PT422', message = 'Invalid help request';
  end if;
  if (select count(*) from public.help_requests r
      where r.requester_id = caller and r.created_at > clock_timestamp() - interval '1 hour') >= 3 then
    raise exception using errcode = 'PT429', message = 'Help request rate limit exceeded';
  end if;

  -- Operator-provisioned, verified sector labels/centroids; no fabricated production catalogue.
  -- Example shape is documented in amendments; missing config fails closed.
  begin
    area_config := nullif(current_setting('app.settings.pilot_areas',true),'')::jsonb -> p_area_label;
    area_lat := (area_config ->> 'lat')::double precision;
    area_lng := (area_config ->> 'lng')::double precision;
  exception when invalid_text_representation or invalid_parameter_value or numeric_value_out_of_range then
    raise exception using errcode = 'PT503', message = 'Pilot area catalogue invalid';
  end;
  if area_lat is null or area_lng is null
     or not (area_lat between -85 and 85 and area_lng between -180 and 180) then
    raise exception using errcode = 'PT503', message = 'Verified pilot area not configured';
  end if;
  area_point := __GIS__.st_setsrid(__GIS__.st_makepoint(area_lng,area_lat),4326)::__GIS__.geography;
  if p_location_mode = 'area_manual' then
    if p_lat is not null or p_lng is not null then
      raise exception using errcode = 'PT422', message = 'Manual area does not accept an exact point';
    end if;
    coarse_point := public.snap_to_500m(area_point);
    exact_point := null;
  else
    if p_lat is null or p_lng is null
       or not (p_lat between -85 and 85 and p_lng between -180 and 180) then
      raise exception using errcode = 'PT422', message = 'Valid GPS coordinates required';
    end if;
    exact_point := __GIS__.st_setsrid(__GIS__.st_makepoint(p_lng,p_lat),4326)::__GIS__.geography;
    if not __GIS__.st_dwithin(exact_point,area_point,5000) then
      raise exception using errcode = 'PT422', message = 'GPS point does not match selected pilot sector';
    end if;
    coarse_point := public.snap_to_500m(exact_point);
  end if;
  insert into public.help_requests(requester_id,incident_type,note,location_mode,
    exact_location,approx_location,area_label)
    values(caller,btrim(p_incident_type),p_note,p_location_mode,exact_point,coarse_point,p_area_label)
    returning public.help_requests.id into request_id;
  return request_id;
end $$;
revoke all on function public.create_help_request(text,text,text,text,double precision,double precision)
  from public, anon, authenticated, service_role;

create or replace function public.get_nearby_open_requests()
returns table (
  id uuid,incident_type text,area_label text,approx_lat double precision,
  approx_lng double precision,distance_m integer,current_radius_m integer,created_at timestamptz
) language plpgsql volatile security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null or not exists (
    select 1 from public.profiles p where p.id = caller and p.role = 'responder'
  ) then
    raise exception using errcode = '42501', message = 'Responder required';
  end if;
  return query select r.id,r.incident_type,r.area_label,
    __GIS__.st_y(r.approx_location::__GIS__.geometry),
    __GIS__.st_x(r.approx_location::__GIS__.geometry),
    (round(__GIS__.st_distance(p.last_location,r.approx_location) / 500.0) * 500)::integer,
    r.current_radius_m,r.created_at
    from public.help_requests r join public.profiles p on p.id = caller
    where public._can_accept_target_request(r.id)
    order by __GIS__.st_distance(p.last_location,r.approx_location),r.id limit 100;
end $$;
revoke all on function public.get_nearby_open_requests() from public, anon, authenticated, service_role;

create or replace function public.accept_help_request(p_request_id uuid,p_eta_minutes integer)
returns table (
  id uuid,status text,responder_id uuid,accepted_at timestamptz,eta_minutes integer,
  exact_lat double precision,exact_lng double precision
) language plpgsql security definer set search_path = public
as $$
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
      __GIS__.st_y(r.exact_location::__GIS__.geometry),__GIS__.st_x(r.exact_location::__GIS__.geometry);
end $$;
revoke all on function public.accept_help_request(uuid,integer) from public, anon, authenticated, service_role;

create or replace function public.transition_help_request(
  p_request_id uuid,p_next_status text,p_expected_status text default null
)
returns table (
  id uuid,status text,accepted_at timestamptz,on_the_way_at timestamptz,
  resolved_at timestamptz,cancelled_at timestamptz,expired_at timestamptz,eta_minutes integer
) language plpgsql security definer set search_path = public
as $$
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
end $$;
revoke all on function public.transition_help_request(uuid,text,text)
  from public, anon, authenticated, service_role;

create or replace function public.get_help_request_for_user(p_request_id uuid)
returns table (
  id uuid,incident_type text,status text,area_label text,location_mode text,
  approx_lat double precision,approx_lng double precision,
  exact_lat double precision,exact_lng double precision,note text,
  responder_id uuid,responder_name text,eta_minutes integer,current_radius_m integer,
  escalation_count integer,created_at timestamptz,accepted_at timestamptz,
  on_the_way_at timestamptz,resolved_at timestamptz,cancelled_at timestamptz,expired_at timestamptz
) language plpgsql volatile security definer set search_path = public
as $$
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
    __GIS__.st_y(r.approx_location::__GIS__.geometry),__GIS__.st_x(r.approx_location::__GIS__.geometry),
    case when private_access then __GIS__.st_y(r.exact_location::__GIS__.geometry) else null::double precision end,
    case when private_access then __GIS__.st_x(r.exact_location::__GIS__.geometry) else null::double precision end,
    case when creator or active_assignee then r.note else null::text end,
    case when creator or assigned then r.responder_id else null::uuid end,
    case when creator or active_assignee then
      (select p.full_name from public.profiles p where p.id = r.responder_id) else null::text end,
    case when creator or assigned then r.eta_minutes else null::integer end,
    r.current_radius_m,r.escalation_count,r.created_at,r.accepted_at,r.on_the_way_at,
    r.resolved_at,r.cancelled_at,r.expired_at;
end $$;
revoke all on function public.get_help_request_for_user(uuid)
  from public, anon, authenticated, service_role;

create or replace function public.list_my_help_requests()
returns table(id uuid,incident_type text,status text,area_label text,created_at timestamptz,eta_minutes integer)
language plpgsql stable security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null then raise exception using errcode = '42501', message = 'Authentication required'; end if;
  return query select r.id,r.incident_type,r.status,r.area_label,r.created_at,r.eta_minutes
    from public.help_requests r where r.requester_id = caller or r.responder_id = caller
    order by r.created_at desc,r.id limit 100;
end $$;
revoke all on function public.list_my_help_requests() from public, anon, authenticated, service_role;

create or replace function public.staff_help_request_events(p_request_id uuid)
returns table(id uuid,request_id uuid,actor_id uuid,from_status text,to_status text,created_at timestamptz)
language plpgsql stable security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null or not public.is_staff() then
    raise exception using errcode = '42501', message = 'Staff access required';
  end if;
  return query select e.id,e.request_id,e.actor_id,e.from_status,e.to_status,e.created_at
    from public.help_request_events e where e.request_id = p_request_id
    order by e.created_at,e.id limit 100;
end $$;
revoke all on function public.staff_help_request_events(uuid) from public, anon, authenticated, service_role;

create or replace function public.escalate_open_requests()
returns table(id uuid,status text,current_radius_m integer,escalation_count integer,previous_escalation_count integer)
language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid(); r public.help_requests%rowtype; step integer;
begin
  if caller is not null or auth.role() is distinct from 'service_role'
     or current_setting('role',true) is distinct from 'service_role' then
    raise exception using errcode = '42501', message = 'Service worker required';
  end if;
  for r in select h.* from public.help_requests h where h.status = 'open'
    order by h.created_at,h.id limit 500 for update skip locked loop
    if r.created_at <= clock_timestamp() - interval '15 minutes' then
      return query update public.help_requests h set status = 'expired',expired_at = clock_timestamp(),exact_location = null
        where h.id = r.id and h.status = 'open'
        returning h.id,h.status,h.current_radius_m,h.escalation_count,r.escalation_count;
    else
      step := case when r.created_at <= clock_timestamp() - interval '4 minutes' then 2
                   when r.created_at <= clock_timestamp() - interval '2 minutes' then 1 else 0 end;
      if step > r.escalation_count then
        return query update public.help_requests h set escalation_count = step,
          current_radius_m = case step when 1 then 3000 else 5000 end
          where h.id = r.id and h.status = 'open'
          returning h.id,h.status,h.current_radius_m,h.escalation_count,r.escalation_count;
      end if;
    end if;
  end loop;
end $$;
revoke all on function public.escalate_open_requests() from public, anon, authenticated, service_role;

create or replace function public.purge_terminal_locations()
returns integer language plpgsql security definer set search_path = public
as $$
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
end $$;
revoke all on function public.purge_terminal_locations() from public, anon, authenticated, service_role;

-- Trusted delivery worker needs matching metadata, not raw incident locations.
-- Query by request_id and recipient_rank; for an expansion filter radius_ring >
-- previous_escalation_count returned by escalate_open_requests(). No outbox/ack claim.
create or replace view public.help_dispatch_candidates with (security_barrier = true) as
  select r.id as request_id,p.id as responder_id,r.incident_type,r.area_label,
    (round(__GIS__.st_distance(p.last_location,r.approx_location)/500.0)*500)::integer as distance_m,
    case when __GIS__.st_distance(p.last_location,r.approx_location) <= 1500 then 0
         when __GIS__.st_distance(p.last_location,r.approx_location) <= 3000 then 1 else 2 end as radius_ring,
    (row_number() over(partition by r.id
      order by __GIS__.st_distance(p.last_location,r.approx_location),p.id))::integer as recipient_rank,
    r.current_radius_m,r.escalation_count
  from public.help_requests r join public.profiles p on
    p.role = 'responder' and p.is_verified_responder
    and p.is_responder_opted_in and p.is_responder_available
    and p.last_location is not null
    and p.last_seen_at >= clock_timestamp()-interval '5 minutes'
    and p.last_seen_at <= clock_timestamp()
    and p.id <> r.requester_id
    and __GIS__.st_dwithin(p.last_location,r.approx_location,r.current_radius_m)
  where auth.uid() is null and auth.role() = 'service_role'
    and current_setting('role',true) = 'service_role'
    and r.status = 'open' and r.responder_id is null
    and r.created_at > clock_timestamp()-interval '15 minutes'
    and not exists(select 1 from public.user_blocks b
      where (b.blocker_id=p.id and b.blocked_id=r.requester_id)
         or (b.blocker_id=r.requester_id and b.blocked_id=p.id));
comment on view public.help_dispatch_candidates is 'marhampattii.target.v1';
revoke all on public.help_dispatch_candidates from public,anon,authenticated,service_role;

-- Ownership markers permit repeat application without adopting unrelated functions.
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as identity from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname = any(array['_can_accept_target_request','create_help_request','get_nearby_open_requests','accept_help_request','transition_help_request','get_help_request_for_user','list_my_help_requests','staff_help_request_events','escalate_open_requests','purge_terminal_locations'])
  loop
    execute format('comment on function %s is %L',f.identity,'marhampattii.target.v1');
  end loop;
end $$;

$targetddl$;
 execute replace(replace(ddl,'__GIS__',gis_schema),'__VECTOR__',vector_schema);
end $namespace$;
commit;
