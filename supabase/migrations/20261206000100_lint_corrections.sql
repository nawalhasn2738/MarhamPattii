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

create or replace function public.submit_blog_post(
  p_title text,p_body text,p_tags text[] default '{}',p_is_anonymous boolean default false
)
returns uuid language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid(); post_id uuid; utc_day timestamptz; submitted_at timestamptz;
begin
  if caller is null then raise exception using errcode = '42501', message = 'Authentication required'; end if;
  perform p.id from public.profiles p where p.id = caller for update;
  if not found then raise exception using errcode = '42501', message = 'Own profile required'; end if;
  if p_title is null or char_length(btrim(p_title)) not between 1 and 160
     or p_body is null or char_length(btrim(p_body)) not between 1 and 20000
     or p_tags is null or cardinality(p_tags) > 10 or p_is_anonymous is null
     or exists(select 1 from unnest(p_tags) t where t is null or char_length(t) not between 1 and 40) then
    raise exception using errcode = 'PT422', message = 'Invalid blog submission';
  end if;
  submitted_at := clock_timestamp();
  utc_day := date_trunc('day',submitted_at at time zone 'UTC') at time zone 'UTC';
  if (select count(*) from public.blog_posts b where b.author_id = caller and b.created_at >= utc_day) >= 5 then
    raise exception using errcode = 'PT429', message = 'Blog daily rate limit exceeded';
  end if;
  insert into public.blog_posts(author_id,title,body,tags,is_anonymous,created_at)
    values(caller,btrim(p_title),p_body,p_tags,p_is_anonymous,submitted_at)
    returning public.blog_posts.id into post_id;
  return post_id;
end $$;
$targetddl$;
 execute replace(replace(ddl,'__GIS__',gis_schema),'__VECTOR__',vector_schema);
end $namespace$;
commit;
