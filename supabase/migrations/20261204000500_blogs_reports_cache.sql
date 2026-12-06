-- WRITE ONLY. Flat moderated content, privacy-safe public reads, reports and infrastructure cache.
begin;

create table if not exists public.blog_posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles(id),
  is_anonymous boolean not null default false,
  title text not null check (char_length(btrim(title)) between 1 and 160),
  body text not null check (char_length(btrim(body)) between 1 and 20000),
  tags text[] not null default '{}',
  status text not null default 'pending_review'
    check (status in ('pending_review','approved','rejected','flagged')),
  moderator_id uuid references public.profiles(id),
  moderation_note text,
  created_at timestamptz not null default clock_timestamp(),
  reviewed_at timestamptz,
  constraint target_blog_tags check (cardinality(tags) <= 10),
  constraint target_blog_review check (
    (status = 'pending_review' and moderator_id is null and reviewed_at is null)
    or (status <> 'pending_review' and moderator_id is not null and reviewed_at is not null
        and moderator_id <> author_id)
  )
);
comment on table public.blog_posts is 'marhampattii.target.v1';
create index if not exists target_blog_author_created on public.blog_posts(author_id,created_at);
create index if not exists target_blog_public_created on public.blog_posts(created_at desc,id)
  where status = 'approved';
create index if not exists target_blog_queue on public.blog_posts(status,created_at,id);

create table if not exists public.safety_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id),
  target_type text not null check (target_type in ('help_request','blog_post','user')),
  target_id uuid not null,
  reason text not null check (char_length(btrim(reason)) between 1 and 2000),
  status text not null default 'open' check (status in ('open','reviewed','action_taken')),
  created_at timestamptz not null default clock_timestamp(),
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  constraint target_report_review check (
    (status = 'open' and reviewed_by is null and reviewed_at is null)
    or (status <> 'open' and reviewed_by is not null and reviewed_at is not null
        and reviewed_by <> reporter_id)
  )
);
comment on table public.safety_reports is 'marhampattii.target.v1';
create index if not exists target_report_queue on public.safety_reports(status,created_at,id);
create index if not exists target_report_own on public.safety_reports(reporter_id,created_at);
create index if not exists target_report_target on public.safety_reports(target_type,target_id);

create table if not exists public.hospital_cache (
  key text primary key check (key ~ '^[A-Za-z0-9:_-]{1,160}$'),
  payload jsonb not null check (
    jsonb_typeof(payload) = 'object' and payload ? 'items'
    and jsonb_typeof(payload -> 'items') = 'array'
  ),
  fetched_at timestamptz not null default clock_timestamp()
);
comment on table public.hospital_cache is 'marhampattii.target.v1';
create index if not exists target_hospital_cache_age on public.hospital_cache(fetched_at);

-- The view owner bypasses base-table RLS, so this WHERE/projection is the privacy boundary.
-- Base table privileges remain revoked. Never add author/moderation fields to this view wholesale.
create or replace view public.approved_blog_posts with (security_barrier = true) as
  select b.id,b.title,b.body,b.tags,b.is_anonymous,
    case when b.is_anonymous then null::uuid else b.author_id end as author_id,
    case when b.is_anonymous then null::text else p.full_name end as author_name,
    b.created_at,b.reviewed_at
  from public.blog_posts b join public.profiles p on p.id = b.author_id
  where b.status = 'approved';
comment on view public.approved_blog_posts is 'marhampattii.target.v1';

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
revoke all on function public.submit_blog_post(text,text,text[],boolean)
  from public, anon, authenticated, service_role;

create or replace function public.get_blog_for_user(p_post_id uuid)
returns table (
  id uuid,title text,body text,tags text[],is_anonymous boolean,status text,
  author_id uuid,author_name text,moderation_note text,moderator_id uuid,
  created_at timestamptz,reviewed_at timestamptz
) language plpgsql stable security definer set search_path = public
as $$
declare caller uuid := auth.uid(); b public.blog_posts%rowtype; internal_access boolean;
begin
  if caller is null then raise exception using errcode = '42501', message = 'Authentication required'; end if;
  select p.* into b from public.blog_posts p where p.id = p_post_id;
  if not found then return; end if;
  internal_access := b.author_id = caller or public.is_staff();
  if b.status <> 'approved' and not internal_access then return; end if;
  return query select b.id,b.title,b.body,b.tags,b.is_anonymous,b.status,
    case when internal_access or not b.is_anonymous then b.author_id else null::uuid end,
    case when internal_access or not b.is_anonymous then
      (select p.full_name from public.profiles p where p.id = b.author_id) else null::text end,
    case when internal_access then b.moderation_note else null::text end,
    case when internal_access then b.moderator_id else null::uuid end,b.created_at,b.reviewed_at;
end $$;
revoke all on function public.get_blog_for_user(uuid) from public, anon, authenticated, service_role;

create or replace function public.staff_list_blog_submissions()
returns table(
  id uuid,author_id uuid,title text,body text,status text,created_at timestamptz,
  moderator_id uuid,reviewed_at timestamptz,moderation_note text
) language plpgsql stable security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null or not public.is_staff() then
    raise exception using errcode = '42501', message = 'Staff access required';
  end if;
  return query select b.id,b.author_id,b.title,b.body,b.status,b.created_at,
    b.moderator_id,b.reviewed_at,b.moderation_note
    from public.blog_posts b order by b.created_at,b.id limit 100;
end $$;
revoke all on function public.staff_list_blog_submissions() from public, anon, authenticated, service_role;

create or replace function public.moderate_blog(p_post_id uuid,p_decision text,p_note text)
returns void language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid(); b public.blog_posts%rowtype;
begin
  if caller is null or not public.is_staff() then
    raise exception using errcode = '42501', message = 'Staff access required';
  end if;
  if p_decision is null or p_decision not in ('approved','rejected','flagged')
     or p_note is null or char_length(btrim(p_note)) not between 1 and 2000 then
    raise exception using errcode = 'PT422', message = 'Reasoned moderation decision required';
  end if;
  select p.* into b from public.blog_posts p where p.id = p_post_id for update;
  if not found then raise exception using errcode = 'PT404', message = 'Post unavailable'; end if;
  if b.author_id = caller then
    raise exception using errcode = '42501', message = 'Independent moderator required';
  end if;
  if b.status = p_decision then return; end if;
  -- Approved misinformation may be flagged immediately; reversal requires another reasoned decision.
  update public.blog_posts p set status = p_decision,moderator_id = caller,
    reviewed_at = clock_timestamp(),moderation_note = btrim(p_note) where p.id = p_post_id;
end $$;
revoke all on function public.moderate_blog(uuid,text,text) from public, anon, authenticated, service_role;

create or replace function public.submit_safety_report(p_target_type text,p_target_id uuid,p_reason text)
returns uuid language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid(); report_id uuid;
begin
  if caller is null then raise exception using errcode = '42501', message = 'Authentication required'; end if;
  if p_target_type is null or p_target_type not in ('help_request','blog_post','user')
     or p_reason is null or char_length(btrim(p_reason)) not between 1 and 2000 then
    raise exception using errcode = 'PT422', message = 'Invalid safety report';
  end if;
  if p_target_type = 'help_request' and not exists (
    select 1 from public.help_requests r where r.id = p_target_id
      and (r.requester_id = caller or r.responder_id = caller or public._can_accept_target_request(r.id))
  ) then raise exception using errcode = 'PT404', message = 'Report target unavailable';
  elsif p_target_type = 'blog_post' and not exists (
    select 1 from public.blog_posts b where b.id = p_target_id
      and (b.status = 'approved' or b.author_id = caller or public.is_staff())
  ) then raise exception using errcode = 'PT404', message = 'Report target unavailable';
  elsif p_target_type = 'user' and not exists (
    select 1 from public.help_requests r where
      (r.requester_id = caller and r.responder_id = p_target_id)
      or (r.responder_id = caller and r.requester_id = p_target_id)
  ) then raise exception using errcode = 'PT404', message = 'Report target unavailable';
  end if;
  insert into public.safety_reports(reporter_id,target_type,target_id,reason)
    values(caller,p_target_type,p_target_id,btrim(p_reason))
    returning public.safety_reports.id into report_id;
  return report_id;
end $$;
revoke all on function public.submit_safety_report(text,uuid,text)
  from public, anon, authenticated, service_role;

create or replace function public.staff_list_safety_reports(p_report_id uuid default null)
returns table (
  id uuid,reporter_id uuid,target_type text,target_id uuid,reason text,status text,
  created_at timestamptz,reviewed_by uuid,reviewed_at timestamptz
) language plpgsql stable security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null or not public.is_staff() then
    raise exception using errcode = '42501', message = 'Staff access required';
  end if;
  return query select r.id,r.reporter_id,r.target_type,r.target_id,r.reason,r.status,
    r.created_at,r.reviewed_by,r.reviewed_at from public.safety_reports r
    where p_report_id is null or r.id = p_report_id order by r.created_at,r.id limit 100;
end $$;
revoke all on function public.staff_list_safety_reports(uuid) from public, anon, authenticated, service_role;

create or replace function public.review_safety_report(p_report_id uuid,p_status text)
returns void language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid(); r public.safety_reports%rowtype;
begin
  if caller is null or not public.is_staff() then
    raise exception using errcode = '42501', message = 'Staff access required';
  end if;
  if p_status is null or p_status not in ('reviewed','action_taken') then
    raise exception using errcode = 'PT422', message = 'Invalid report decision';
  end if;
  select s.* into r from public.safety_reports s where s.id = p_report_id for update;
  if not found then raise exception using errcode = 'PT404', message = 'Report unavailable'; end if;
  if r.reporter_id = caller or (r.target_type = 'user' and r.target_id = caller)
     or (r.target_type = 'blog_post' and exists (
       select 1 from public.blog_posts b where b.id = r.target_id and b.author_id = caller
     )) or (r.target_type = 'help_request' and exists (
       select 1 from public.help_requests h where h.id = r.target_id
         and (h.requester_id = caller or h.responder_id = caller)
     )) then
    raise exception using errcode = '42501', message = 'Independent reviewer required';
  end if;
  if r.status = p_status then return; end if;
  if r.status = 'action_taken' and p_status = 'reviewed' then
    raise exception using errcode = 'PT422', message = 'Invalid report regression';
  end if;
  -- action_taken is reviewer attestation; the actual role/blog/abort action uses its own authorized path.
  update public.safety_reports s set status = p_status,reviewed_by = caller,reviewed_at = clock_timestamp()
    where s.id = p_report_id;
end $$;
revoke all on function public.review_safety_report(uuid,text) from public, anon, authenticated, service_role;

create or replace function public.block_user(p_blocked_id uuid)
returns void language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null then raise exception using errcode = '42501', message = 'Authentication required'; end if;
  if p_blocked_id is null or p_blocked_id = caller then
    raise exception using errcode = 'PT422', message = 'Invalid block target';
  end if;
  if not exists(select 1 from public.profiles p where p.id = p_blocked_id) then
    raise exception using errcode = 'PT404', message = 'Block target unavailable';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(
    'marhampattii_target_block:' || least(caller::text,p_blocked_id::text)
      || ':' || greatest(caller::text,p_blocked_id::text),0));
  insert into public.user_blocks(blocker_id,blocked_id) values(caller,p_blocked_id)
    on conflict(blocker_id,blocked_id) do nothing;
end $$;
revoke all on function public.block_user(uuid) from public, anon, authenticated, service_role;

create or replace function public.unblock_user(p_blocked_id uuid)
returns void language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null then raise exception using errcode = '42501', message = 'Authentication required'; end if;
  if p_blocked_id is null then raise exception using errcode = 'PT422', message = 'Block target required'; end if;
  perform pg_advisory_xact_lock(hashtextextended(
    'marhampattii_target_block:' || least(caller::text,p_blocked_id::text)
      || ':' || greatest(caller::text,p_blocked_id::text),0));
  delete from public.user_blocks b where b.blocker_id = caller and b.blocked_id = p_blocked_id;
end $$;
revoke all on function public.unblock_user(uuid) from public, anon, authenticated, service_role;

create or replace function public.read_hospital_cache(p_key text)
returns table(payload jsonb,fetched_at timestamptz,is_stale boolean)
language plpgsql stable security definer set search_path = public
as $$
declare caller uuid := auth.uid(); service_call boolean;
begin
  service_call := caller is null and auth.role() = 'service_role'
    and current_setting('role',true) = 'service_role';
  if caller is null and not coalesce(service_call,false) then
    raise exception using errcode = '42501', message = 'Authentication required';
  end if;
  if p_key is null or p_key !~ '^[A-Za-z0-9:_-]{1,160}$' then
    raise exception using errcode = 'PT422', message = 'Invalid coarse cache key';
  end if;
  return query select c.payload,c.fetched_at,
    c.fetched_at < statement_timestamp() - interval '24 hours'
    from public.hospital_cache c where c.key = p_key
      and c.fetched_at <= statement_timestamp()
      and c.fetched_at >= statement_timestamp() - interval '7 days';
end $$;
revoke all on function public.read_hospital_cache(text) from public, anon, authenticated, service_role;

create or replace function public.write_hospital_cache(p_key text,p_payload jsonb)
returns void language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid(); service_call boolean;
begin
  service_call := caller is null and auth.role() = 'service_role'
    and current_setting('role',true) = 'service_role';
  if not coalesce(service_call,false) and (caller is null or not public.is_staff()) then
    raise exception using errcode = '42501', message = 'Staff or service worker required';
  end if;
  if p_key is null or p_key !~ '^[A-Za-z0-9:_-]{1,160}$'
     or p_payload is null or jsonb_typeof(p_payload) <> 'object'
     or jsonb_typeof(p_payload -> 'items') is distinct from 'array'
     or octet_length(p_payload::text) > 1048576 then
    raise exception using errcode = 'PT422', message = 'Invalid hospital cache payload';
  end if;
  -- Route adapter must allowlist public facility fields; never cache exact search origins or keys.
  insert into public.hospital_cache(key,payload,fetched_at) values(p_key,p_payload,clock_timestamp())
    on conflict(key) do update set payload = excluded.payload,fetched_at = excluded.fetched_at;
end $$;
revoke all on function public.write_hospital_cache(text,jsonb) from public, anon, authenticated, service_role;

alter table public.blog_posts enable row level security;
alter table public.safety_reports enable row level security;
alter table public.hospital_cache enable row level security;
revoke all on public.blog_posts,public.safety_reports,public.hospital_cache,public.approved_blog_posts
  from public, anon, authenticated, service_role;
-- Ownership markers permit repeat application without adopting unrelated functions.
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as identity from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname = any(array['submit_blog_post','get_blog_for_user','staff_list_blog_submissions','moderate_blog','submit_safety_report','staff_list_safety_reports','review_safety_report','block_user','unblock_user','read_hospital_cache','write_hospital_cache'])
  loop
    execute format('comment on function %s is %L',f.identity,'marhampattii.target.v1');
  end loop;
end $$;

commit;

