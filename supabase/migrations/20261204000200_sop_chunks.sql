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

create table if not exists public.sop_chunks (
  id uuid primary key default gen_random_uuid(),
  doc_type text not null check (doc_type in ('first_aid','pre_work_checklist')),
  topic text not null check (char_length(btrim(topic)) between 1 and 160),
  language text not null check (language in ('en','ur')),
  source_title text not null check (char_length(btrim(source_title)) between 1 and 300),
  publisher text not null check (char_length(btrim(publisher)) between 1 and 200),
  license_type text not null check (char_length(btrim(license_type)) between 1 and 500),
  version text not null check (char_length(btrim(version)) between 1 and 80),
  review_date date not null,
  content text not null check (char_length(btrim(content)) between 1 and 20000),
  embedding __VECTOR__.vector(1536) not null,
  is_active boolean not null default true,
  withdrawn_at timestamptz,
  chunk_index integer not null default 0 check (chunk_index >= 0),
  reviewed_by_name text not null check (char_length(btrim(reviewed_by_name)) between 1 and 200),
  constraint target_sop_edition_chunk unique(source_title,publisher,language,version,chunk_index),
  constraint target_sop_withdrawal check (
    (is_active and withdrawn_at is null) or (not is_active and withdrawn_at is not null)
  )
);
comment on table public.sop_chunks is 'marhampattii.target.v1';
create index if not exists target_sop_embedding_hnsw
  on public.sop_chunks using hnsw(embedding __VECTOR__.vector_cosine_ops) where is_active;
create index if not exists target_sop_active_topic
  on public.sop_chunks(doc_type,language,topic) where is_active;

create or replace function public.match_sop_chunks(
  query_embedding __VECTOR__.vector(1536), lang text,
  k integer default 4, min_similarity double precision default 0.72
)
returns table (
  id uuid, topic text, source_title text, publisher text, license_type text,
  version text, review_date date, language text, content text, similarity double precision
) language plpgsql stable security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null or not exists(select 1 from public.profiles p where p.id = caller) then
    raise exception using errcode = '42501', message = 'Authentication required';
  end if;
  if lang is null or lang not in ('en','ur') or k is null or k not between 1 and 4
     or min_similarity is null or not (min_similarity between 0.72 and 1.0)
     or query_embedding is null or __VECTOR__.vector_dims(query_embedding) <> 1536
     or not (-(query_embedding operator(__VECTOR__.<#>) query_embedding) > 0) then
    raise exception using errcode = 'PT422', message = 'Invalid retrieval parameters';
  end if;
  return query select c.id,c.topic,c.source_title,c.publisher,c.license_type,c.version,
    c.review_date,c.language,c.content,1.0-(c.embedding operator(__VECTOR__.<=>) query_embedding)
    from public.sop_chunks c
    where c.is_active and c.withdrawn_at is null and c.language = lang
      and c.doc_type = 'first_aid'
      and c.review_date <= current_date
      and 1.0-(c.embedding operator(__VECTOR__.<=>) query_embedding) >= min_similarity
    order by c.embedding operator(__VECTOR__.<=>) query_embedding,c.id limit k;
end $$;
revoke all on function public.match_sop_chunks(__VECTOR__.vector,text,integer,double precision)
  from public, anon, authenticated, service_role;

create or replace function public.get_approved_checklist(p_topic text,p_lang text)
returns table (
  id uuid, topic text, source_title text, publisher text, license_type text,
  version text, review_date date, content text, chunk_index integer
) language plpgsql stable security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null or not exists(select 1 from public.profiles p where p.id = caller) then
    raise exception using errcode = '42501', message = 'Authentication required';
  end if;
  if p_topic is null or char_length(btrim(p_topic)) not between 1 and 160
     or p_lang is null or p_lang not in ('en','ur') then
    raise exception using errcode = 'PT422', message = 'Invalid checklist selector';
  end if;
  return query select c.id,c.topic,c.source_title,c.publisher,c.license_type,c.version,
    c.review_date,c.content,c.chunk_index from public.sop_chunks c
    where c.topic = p_topic and c.language = p_lang and c.doc_type = 'pre_work_checklist'
      and c.is_active and c.withdrawn_at is null and c.review_date <= current_date
    order by c.source_title,c.publisher,c.version,c.chunk_index,c.id limit 100;
end $$;
revoke all on function public.get_approved_checklist(text,text) from public, anon, authenticated, service_role;

create or replace function public.staff_list_sop_chunks(p_include_withdrawn boolean default false)
returns table (
  id uuid, doc_type text, topic text, language text, source_title text, publisher text,
  license_type text, version text, review_date date, content text, is_active boolean,
  withdrawn_at timestamptz, chunk_index integer, reviewed_by_name text
) language plpgsql stable security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null or not public.is_staff() then
    raise exception using errcode = '42501', message = 'Staff access required';
  end if;
  return query select c.id,c.doc_type,c.topic,c.language,c.source_title,c.publisher,
    c.license_type,c.version,c.review_date,c.content,c.is_active,c.withdrawn_at,
    c.chunk_index,c.reviewed_by_name from public.sop_chunks c
    where p_include_withdrawn or c.is_active
    order by c.source_title,c.version,c.chunk_index,c.id limit 100;
end $$;
revoke all on function public.staff_list_sop_chunks(boolean) from public, anon, authenticated, service_role;

create or replace function public.ingest_sop_chunk(
  p_doc_type text,p_topic text,p_language text,p_source_title text,p_publisher text,
  p_license_type text,p_version text,p_review_date date,p_content text,
  p_embedding __VECTOR__.vector(1536),p_reviewed_by_name text,p_chunk_index integer default 0
)
returns uuid language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid(); chunk_id uuid; existing public.sop_chunks%rowtype;
begin
  if caller is null or not public.is_staff() then
    raise exception using errcode = '42501', message = 'Staff access required';
  end if;
  if p_doc_type is null or p_doc_type not in ('first_aid','pre_work_checklist')
     or p_language is null or p_language not in ('en','ur')
     or p_review_date is null or p_review_date > current_date
     or p_chunk_index is null or p_chunk_index < 0
     or p_topic is null or char_length(btrim(p_topic)) not between 1 and 160
     or p_source_title is null or char_length(btrim(p_source_title)) not between 1 and 300
     or p_publisher is null or char_length(btrim(p_publisher)) not between 1 and 200
     or p_license_type is null or char_length(btrim(p_license_type)) not between 1 and 500
     or p_version is null or char_length(btrim(p_version)) not between 1 and 80
     or p_content is null or char_length(btrim(p_content)) not between 1 and 20000
     or p_reviewed_by_name is null or char_length(btrim(p_reviewed_by_name)) not between 1 and 200
     or p_embedding is null or __VECTOR__.vector_dims(p_embedding) <> 1536
     or not (-(p_embedding operator(__VECTOR__.<#>) p_embedding) > 0) then
    raise exception using errcode = 'PT422', message = 'Actual reviewed source metadata and valid embedding required';
  end if;
  -- Immutable version/chunk key; duplicate identical intake is safe, changed intake conflicts.
  insert into public.sop_chunks(doc_type,topic,language,source_title,publisher,license_type,
    version,review_date,content,embedding,reviewed_by_name,chunk_index)
    values(p_doc_type,p_topic,p_language,p_source_title,p_publisher,p_license_type,
      p_version,p_review_date,p_content,p_embedding,p_reviewed_by_name,p_chunk_index)
    on conflict(source_title,publisher,language,version,chunk_index) do nothing
    returning public.sop_chunks.id into chunk_id;
  if chunk_id is not null then return chunk_id; end if;
  select c.* into existing from public.sop_chunks c
    where c.source_title = p_source_title and c.publisher = p_publisher
      and c.language = p_language and c.version = p_version and c.chunk_index = p_chunk_index
    for update;
  if existing.doc_type is distinct from p_doc_type or existing.topic is distinct from p_topic
     or existing.license_type is distinct from p_license_type
     or existing.review_date is distinct from p_review_date
     or existing.content is distinct from p_content
     or existing.embedding::text is distinct from p_embedding::text
     or existing.reviewed_by_name is distinct from p_reviewed_by_name then
    raise exception using errcode = 'PT409', message = 'Edition is immutable; create a new version';
  end if;
  return existing.id;
end $$;
revoke all on function public.ingest_sop_chunk(text,text,text,text,text,text,text,date,text,__VECTOR__.vector,text,integer)
  from public, anon, authenticated, service_role;

create or replace function public.withdraw_sop_chunk(p_chunk_id uuid)
returns void language plpgsql security definer set search_path = public
as $$
declare caller uuid := auth.uid();
begin
  if caller is null or not public.is_staff() then
    raise exception using errcode = '42501', message = 'Staff access required';
  end if;
  update public.sop_chunks c set is_active = false,
    withdrawn_at = coalesce(c.withdrawn_at,clock_timestamp()) where c.id = p_chunk_id;
  if not found then raise exception using errcode = 'PT404', message = 'Chunk not found'; end if;
end $$;
revoke all on function public.withdraw_sop_chunk(uuid) from public, anon, authenticated, service_role;

alter table public.sop_chunks enable row level security;
revoke all on public.sop_chunks from public, anon, authenticated, service_role;
-- Ownership markers permit repeat application without adopting unrelated functions.
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as identity from pg_proc p
    where p.pronamespace = 'public'::regnamespace
      and p.proname = any(array['match_sop_chunks','get_approved_checklist','staff_list_sop_chunks','ingest_sop_chunk','withdraw_sop_chunk'])
  loop
    execute format('comment on function %s is %L',f.identity,'marhampattii.target.v1');
  end loop;
end $$;

$targetddl$;
 execute replace(replace(ddl,'__GIS__',gis_schema),'__VECTOR__',vector_schema);
end $namespace$;
commit;
