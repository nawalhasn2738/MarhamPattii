-- Live database authorization tests. All fixtures and helper functions ROLLBACK.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path=public,extensions;
grant usage on schema extensions to anon,authenticated,service_role;
select no_plan();
insert into auth.users(id,email,raw_app_meta_data,raw_user_meta_data) values
('40000000-0000-4000-8000-000000000001','adv-requester@test.marhampattii.invalid','{}','{}'),
('40000000-0000-4000-8000-000000000002','adv-assignee@test.marhampattii.invalid','{}','{}'),
('40000000-0000-4000-8000-000000000003','adv-other@test.marhampattii.invalid','{}','{}'),
('40000000-0000-4000-8000-000000000004','adv-mod@test.marhampattii.invalid','{}','{}');
select set_config('request.jwt.claims','{"role":"service_role"}',true);
set local role service_role;
insert into public.profiles(id,full_name,role,is_verified_responder,is_responder_opted_in,is_responder_available,last_location,last_seen_at)
select id,'Adversarial fixture',case when id::text like '%0001' then 'user' when id::text like '%0004' then 'moderator' else 'responder' end,
 id::text like '%0002' or id::text like '%0003',id::text like '%0002' or id::text like '%0003',true,
 public.st_setsrid(public.st_makepoint(73.0502,33.6002),4326)::public.geography,clock_timestamp()
from (values ('40000000-0000-4000-8000-000000000001'::uuid),('40000000-0000-4000-8000-000000000002'::uuid),('40000000-0000-4000-8000-000000000003'::uuid),('40000000-0000-4000-8000-000000000004'::uuid)) fixtures(id);
reset role;
create temporary table adv_ids(label text primary key,id uuid);
grant all on adv_ids to authenticated,anon,service_role;
select set_config('app.settings.pilot_areas','{"test_sector":{"lat":33.6,"lng":73.05}}',true);
select set_config('request.jwt.claims','{"role":"authenticated","sub":"40000000-0000-4000-8000-000000000001"}',true);
set local role authenticated;
insert into adv_ids values('request',public.create_help_request('adversarial','private note','gps_exact','test_sector',33.6002,73.0502));
insert into adv_ids values('blog',public.submit_blog_post('pending secret','not approved','{}',true));
insert into adv_ids values('report',public.submit_safety_report('blog_post',(select id from adv_ids where label='blog'),'private report'));
select throws_ok($$select * from public.accept_help_request((select id from adv_ids where label='request'),1)$$,'42501','Responder required','requester cannot accept');
select throws_ok($$update public.profiles set role='admin'$$,'42501',null,'direct role update rejected');
select throws_ok($$update public.profiles set is_verified_responder=true$$,'42501',null,'direct verification update rejected');
select throws_ok($$update public.profiles set is_responder_opted_in=true$$,'42501',null,'direct opt-in bypass rejected; use own guarded profile RPC');
select throws_ok($$insert into public.profiles(id,full_name,role) values(auth.uid(),'forged','admin') on conflict(id) do update set role='admin'$$,'42501',null,'upsert escalation rejected');
select throws_ok($$select public.create_help_request(p_requester_id=>auth.uid())$$,'42883',null,'forged requester argument absent');
select throws_ok($$select public.accept_help_request(p_responder_id=>auth.uid())$$,'42883',null,'forged responder argument absent');
select throws_ok($$select public.transition_help_request(p_actor_id=>auth.uid())$$,'42883',null,'forged actor argument absent');
reset role;
select set_config('request.jwt.claims','{"role":"authenticated","sub":"40000000-0000-4000-8000-000000000003"}',true);
set local role authenticated;
select is((select count(*)::int from public.get_help_request_for_user((select id from adv_ids where label='request')) where exact_lat is not null or exact_lng is not null),0,'non-assigned responder gets no exact point');
select is((select count(*)::int from public.get_blog_for_user((select id from adv_ids where label='blog'))),0,'other responder cannot read pending blog RPC');
select is((select count(*)::int from public.blog_posts),0,'other responder cannot read pending blog table');
select is((select count(*)::int from public.safety_reports),0,'other responder cannot read report');
select lives_ok($$select public.block_user('40000000-0000-4000-8000-000000000001')$$,'responder blocks requester');
select is((select count(*)::int from public.get_nearby_open_requests() where id=(select id from adv_ids where label='request')),0,'block hides discovery for the blocked request');
select is((select count(*)::int from public.get_help_request_for_user((select id from adv_ids where label='request'))),0,'block hides detail');
select is((select count(*)::int from public.accept_help_request((select id from adv_ids where label='request'),1)),0,'block prevents acceptance');
select lives_ok($$select public.unblock_user('40000000-0000-4000-8000-000000000001')$$,'unblock succeeds');
reset role;
select set_config('request.jwt.claims','{"role":"authenticated","sub":"40000000-0000-4000-8000-000000000001"}',true);
set local role authenticated;
select public.block_user('40000000-0000-4000-8000-000000000003');
reset role;
select set_config('request.jwt.claims','{"role":"authenticated","sub":"40000000-0000-4000-8000-000000000003"}',true);
set local role authenticated;
select is((select count(*)::int from public.get_help_request_for_user((select id from adv_ids where label='request'))),0,'reverse block hides detail');
select is((select count(*)::int from public.accept_help_request((select id from adv_ids where label='request'),1)),0,'reverse block prevents acceptance');
reset role;
select set_config('request.jwt.claims','{"role":"authenticated","sub":"40000000-0000-4000-8000-000000000002"}',true);
set local role authenticated;
select is((select count(*)::int from public.accept_help_request((select id from adv_ids where label='request'),2)),1,'assigned responder wins');
select ok((select exact_lat is not null from public.get_help_request_for_user((select id from adv_ids where label='request'))),'assigned responder has active authorized point');
reset role;
-- Every target function's grant matrix is emitted without content or credentials.
select diag(p.proname || ' | anon=' || has_function_privilege('anon',p.oid,'execute') ||
 ' | authenticated=' || has_function_privilege('authenticated',p.oid,'execute') ||
 ' | service_role=' || has_function_privilege('service_role',p.oid,'execute'))
from pg_proc p where p.pronamespace='public'::regnamespace
and obj_description(p.oid,'pg_proc')='marhampattii.target.v1' order by p.proname;
select is((select count(*)::int from pg_proc p where obj_description(p.oid,'pg_proc')='marhampattii.target.v1'
 and p.prosecdef and (has_function_privilege('anon',p.oid,'execute') or exists(
 select 1 from aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a where a.grantee=0 and a.privilege_type='EXECUTE'))),0,'no target definer function exposed to PUBLIC or anon');
select is((select count(*)::int from pg_publication_tables where schemaname='public' and tablename in
 ('help_requests','profiles','help_request_events','safety_reports')),0,'private target tables absent from Realtime publications');
select is((select count(*)::int from information_schema.columns where table_schema='public' and table_name in
 ('approved_blog_posts','help_dispatch_candidates','help_request_events','safety_reports') and column_name in
 ('exact_location','exact_lat','exact_lng','last_location')),0,'views, audit and reports have no private coordinate columns');
-- Check direct and geometry/error paths for each browser persona, then service_role.
select set_config('request.jwt.claims','{"role": "anon"}',true);
set local role anon;
select throws_ok($$select exact_location from public.help_requests$$,'42501',null,'anon raw coordinates denied');
select throws_ok($$select public.st_astext(exact_location) from public.help_requests$$,'42501',null,'anon encoded coordinates denied');
select throws_ok($$select * from public.help_request_events$$,'42501',null,'anon raw audit denied');
select throws_ok($$select public.purge_terminal_locations()$$,'42501',null,'anon purge denied');
select throws_ok($$select public.escalate_open_requests()$$,'42501',null,'anon escalation denied');
reset role;

select set_config('request.jwt.claims','{"role": "authenticated", "sub": "40000000-0000-4000-8000-000000000001"}',true);
set local role authenticated;
select throws_ok($$select exact_location from public.help_requests$$,'42501',null,'requester raw coordinates denied');
select throws_ok($$select public.st_astext(exact_location) from public.help_requests$$,'42501',null,'requester encoded coordinates denied');
select throws_ok($$select * from public.help_request_events$$,'42501',null,'requester raw audit denied');
select throws_ok($$select public.purge_terminal_locations()$$,'42501',null,'requester purge denied');
select throws_ok($$select public.escalate_open_requests()$$,'42501',null,'requester escalation denied');
reset role;

select set_config('request.jwt.claims','{"role": "authenticated", "sub": "40000000-0000-4000-8000-000000000002"}',true);
set local role authenticated;
select throws_ok($$select exact_location from public.help_requests$$,'42501',null,'assigned raw coordinates denied');
select throws_ok($$select public.st_astext(exact_location) from public.help_requests$$,'42501',null,'assigned encoded coordinates denied');
select throws_ok($$select * from public.help_request_events$$,'42501',null,'assigned raw audit denied');
select throws_ok($$select public.purge_terminal_locations()$$,'42501',null,'assigned purge denied');
select throws_ok($$select public.escalate_open_requests()$$,'42501',null,'assigned escalation denied');
reset role;

select set_config('request.jwt.claims','{"role": "authenticated", "sub": "40000000-0000-4000-8000-000000000003"}',true);
set local role authenticated;
select throws_ok($$select exact_location from public.help_requests$$,'42501',null,'other raw coordinates denied');
select throws_ok($$select public.st_astext(exact_location) from public.help_requests$$,'42501',null,'other encoded coordinates denied');
select throws_ok($$select * from public.help_request_events$$,'42501',null,'other raw audit denied');
select throws_ok($$select public.purge_terminal_locations()$$,'42501',null,'other purge denied');
select throws_ok($$select public.escalate_open_requests()$$,'42501',null,'other escalation denied');
reset role;

select set_config('request.jwt.claims','{"role": "authenticated", "sub": "40000000-0000-4000-8000-000000000004"}',true);
set local role authenticated;
select throws_ok($$select exact_location from public.help_requests$$,'42501',null,'moderator raw coordinates denied');
select throws_ok($$select public.st_astext(exact_location) from public.help_requests$$,'42501',null,'moderator encoded coordinates denied');
select throws_ok($$select * from public.help_request_events$$,'42501',null,'moderator raw audit denied');
select throws_ok($$select public.purge_terminal_locations()$$,'42501',null,'moderator purge denied');
select throws_ok($$select public.escalate_open_requests()$$,'42501',null,'moderator escalation denied');
reset role;

select set_config('request.jwt.claims','{"role": "service_role"}',true);
set local role service_role;
select throws_ok($$select exact_location from public.help_requests$$,'42501',null,'service_role raw coordinates denied');
select throws_ok($$select public.st_astext(exact_location) from public.help_requests$$,'42501',null,'service_role encoded coordinates denied');
select throws_ok($$select * from public.help_request_events$$,'42501',null,'service_role raw audit denied');
reset role;

select set_config('request.jwt.claims','{"role":"anon"}',true);
set local role anon;
select is((select count(*)::int from public.approved_blog_posts),0,'anon cannot see pending blog');
select throws_ok($$select * from public.safety_reports$$,'42501',null,'anon cannot read reports');
reset role;
-- Error messages are also an output path: denied access must reveal no values.
create function pg_temp.capture_denied_error(command text) returns text
language plpgsql security invoker set search_path=public as $$
begin execute command; return 'UNEXPECTED SUCCESS';
exception when others then return sqlerrm; end $$;
select set_config('request.jwt.claims','{"role":"authenticated","sub":"40000000-0000-4000-8000-000000000003"}',true);
set local role authenticated;
select ok(position('33.6002' in pg_temp.capture_denied_error('select exact_location from public.help_requests'))=0,'denial message contains no exact latitude');
select ok(position('73.0502' in pg_temp.capture_denied_error('select exact_location from public.help_requests'))=0,'denial message contains no exact longitude');
select ok(position('private note' in pg_temp.capture_denied_error('select * from public.help_requests'))=0,'denial message contains no private note');
select throws_ok($$select last_location from public.profiles$$,'42501',null,'profile coordinate route denied');
reset role;
select set_config('request.jwt.claims','{"role":"authenticated","sub":"40000000-0000-4000-8000-000000000004"}',true);
set local role authenticated;
select is((select count(*)::int from public.get_help_request_for_user((select id from adv_ids where label='request'))),0,'moderator has no unrelated private detail bypass');
select throws_ok($$select last_location from public.profiles$$,'42501',null,'moderator cannot directly read responder locations');
reset role;
-- Vendor-owned estimated-extent helpers cannot sample private target geography.
analyze public.help_requests;
analyze public.profiles;
select is((select count(*)::int from pg_attribute a where
 ((a.attrelid='public.help_requests'::regclass and a.attname in ('exact_location','approx_location'))
 or (a.attrelid='public.profiles'::regclass and a.attname='last_location')) and a.attstattarget=0),3,
 'all target location columns disable statistical samples');
select is((select count(*)::int from pg_statistic s join pg_attribute a on a.attrelid=s.starelid and a.attnum=s.staattnum where
 (a.attrelid='public.help_requests'::regclass and a.attname='exact_location')
 or (a.attrelid='public.profiles'::regclass and a.attname='last_location')),0,'no private location samples remain after ANALYZE');
select set_config('request.jwt.claims','{"role":"anon"}',true);
set local role anon;
select ok(public.st_estimatedextent('public','help_requests','exact_location') is null,'anon estimated extent has no exact request bounds');
select ok(public.st_estimatedextent('public','profiles','last_location') is null,'anon estimated extent has no responder bounds');
reset role;
select * from finish();
rollback;
