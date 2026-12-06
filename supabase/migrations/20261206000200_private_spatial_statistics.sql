-- PostGIS installs three SECURITY DEFINER statistics helpers with PUBLIC execute.
-- Target RPCs never need them. Revoke when owned; hosted vendor ownership is
-- handled by removing private column samples in the following migrations.
begin;
do $$
declare f record;
begin
 for f in
  select p.oid::regprocedure as signature, p.proowner from pg_proc p
  join pg_depend d on d.classid='pg_proc'::regclass and d.objid=p.oid and d.deptype='e'
  join pg_extension e on e.oid=d.refobjid
  where e.extname='postgis' and p.proname='st_estimatedextent' and p.prosecdef
 loop
  if pg_get_userbyid(f.proowner) = current_user then
   execute format('revoke execute on function %s from public,anon,authenticated,service_role',f.signature);
  else
   raise notice 'Vendor-owned statistics helper retained; private column samples disabled by next migration';
  end if;
 end loop;
end $$;
commit;
