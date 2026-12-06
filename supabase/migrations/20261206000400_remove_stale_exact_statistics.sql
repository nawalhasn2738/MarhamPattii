-- SET STATISTICS 0 stops new samples but does NOT delete old PostGIS histograms.
-- Reapplying the identical geography typmod invalidates the stale column stats.
begin;
do $$
declare gis text; before_hash text; after_hash text;
begin
 select quote_ident(n.nspname) into gis from pg_extension e
 join pg_namespace n on n.oid=e.extnamespace where e.extname='postgis';
 if gis is null or gis not in ('public','extensions') then
  raise exception 'Expected PostGIS in public or extensions';
 end if;
 lock table public.help_requests in access exclusive mode;
 select md5(coalesce(string_agg(id::text || coalesce(exact_location::text,'NULL'),'' order by id),''))
 into before_hash from public.help_requests;
 execute format('alter table public.help_requests alter column exact_location type %s.geography(point,4326) using exact_location',gis);
 alter table public.help_requests alter column exact_location set statistics 0;
 select md5(coalesce(string_agg(id::text || coalesce(exact_location::text,'NULL'),'' order by id),''))
 into after_hash from public.help_requests;
 if before_hash is distinct from after_hash then raise exception 'Coordinate-preservation check failed'; end if;
 if exists(select 1 from pg_statistic s join pg_attribute a on a.attrelid=s.starelid and a.attnum=s.staattnum
   where (a.attrelid='public.help_requests'::regclass and a.attname='exact_location')
     or (a.attrelid='public.profiles'::regclass and a.attname='last_location')) then
  raise exception 'Private location samples remain; privileged operator review required';
 end if;
end $$;
commit;
