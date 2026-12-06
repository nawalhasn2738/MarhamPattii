-- WRITE ONLY / NOT RUN. pgTAP for an isolated Supabase test database only.
-- Requires the target migrations and pgTAP available; all fixtures roll back.
-- SET ROLE + synthetic claims exercise database authorization, not JWT signature verification.
-- Sequential duplicate acceptance below is NOT the separate-session concurrency gate.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public,extensions;
grant usage on schema extensions to anon,authenticated,service_role;
select no_plan();
select set_config('request.jwt.claim.sub','',true);
select set_config('request.jwt.claim.role','',true);
create temporary table target_ids(label text primary key,id uuid not null);
grant select,insert,update,delete on table target_ids to anon,authenticated,service_role;

-- Auth fixtures are synthetic identities, never credentials or clinical content.
insert into auth.users(id,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at) values
('30000000-0000-4000-8000-000000000001','target-a@example.invalid','{}','{"role":"admin"}',now(),now()),
('30000000-0000-4000-8000-000000000002','target-b@example.invalid','{}','{}',now(),now()),
('30000000-0000-4000-8000-000000000003','target-c@example.invalid','{}','{}',now(),now()),
('30000000-0000-4000-8000-000000000004','target-d@example.invalid','{}','{}',now(),now()),
('30000000-0000-4000-8000-000000000005','target-mod@example.invalid','{}','{}',now(),now()),
('30000000-0000-4000-8000-000000000006','target-admin@example.invalid','{}','{}',now(),now()),
('30000000-0000-4000-8000-000000000007','target-fresh@example.invalid','{}','{}',now(),now());

reset role;
select set_config('request.jwt.claims','{"role":"service_role"}',true);
set local role service_role;
insert into public.profiles(id,full_name,role,is_responder_opted_in,is_responder_available,is_verified_responder,last_location,last_seen_at) values
('30000000-0000-4000-8000-000000000001','Fixture requester','user',false,false,false,public.st_setsrid(public.st_makepoint(73.0502,33.6002),4326)::public.geography,clock_timestamp()),
('30000000-0000-4000-8000-000000000002','Fixture responder B','responder',true,true,true,public.st_setsrid(public.st_makepoint(73.0502,33.6002),4326)::public.geography,clock_timestamp()),
('30000000-0000-4000-8000-000000000003','Fixture responder C','responder',true,true,true,public.st_setsrid(public.st_makepoint(73.0502,33.6002),4326)::public.geography,clock_timestamp()),
('30000000-0000-4000-8000-000000000004','Fixture unrelated','user',false,false,false,public.st_setsrid(public.st_makepoint(73.0502,33.6002),4326)::public.geography,clock_timestamp()),
('30000000-0000-4000-8000-000000000005','Fixture moderator','moderator',false,false,false,public.st_setsrid(public.st_makepoint(73.0502,33.6002),4326)::public.geography,clock_timestamp()),
('30000000-0000-4000-8000-000000000006','Fixture administrator','admin',false,false,false,public.st_setsrid(public.st_makepoint(73.0502,33.6002),4326)::public.geography,clock_timestamp());

reset role;
select set_config('app.settings.pilot_areas','{"test_sector":{"lat":33.6,"lng":73.05}}',true);
select ok((select bool_and(relrowsecurity) from pg_class where oid in (
  'public.profiles'::regclass,'public.sop_chunks'::regclass,'public.help_requests'::regclass,
  'public.help_request_events'::regclass,'public.user_blocks'::regclass,
  'public.blog_posts'::regclass,'public.safety_reports'::regclass,'public.hospital_cache'::regclass
)), 'RLS enabled on all eight target tables');
select ok(not has_any_column_privilege('authenticated','public.help_requests','SELECT'),
  'authenticated has no request column SELECT privilege');
select ok(not has_any_column_privilege('anon','public.help_requests','SELECT'),
  'anon has no request column SELECT privilege');
select ok(not has_function_privilege('anon','public.accept_help_request(uuid,integer)','EXECUTE'),
  'anon cannot execute acceptance');
select ok(not has_function_privilege('authenticated','public.escalate_open_requests()','EXECUTE'),
  'user cannot execute service escalation');
select ok(not has_function_privilege('authenticated','public.purge_terminal_locations()','EXECUTE'),
  'user cannot execute service purge');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
set local role authenticated;

select is(public.is_staff(),false,'forged user_metadata role is not staff');
select is((select count(*) from public.profiles where role = 'admin'),0::bigint,
  'ordinary user cannot enumerate admin profiles through base-table RLS');
select throws_ok($q$update public.profiles set role='admin' where id=auth.uid()$q$,
  '42501',null,'direct forged role update rejected');
select throws_ok($q$update public.profiles set is_verified_responder=true where id=auth.uid()$q$,
  '42501',null,'direct forged verification update rejected');
select throws_ok($q$select last_location from public.profiles where id=auth.uid()$q$,
  '42501',null,'even own raw profile location is not an unrestricted table read');
select throws_ok($q$select * from public.help_requests$q$,'42501',null,'base request SELECT denied');
select throws_ok($q$insert into public.help_requests(requester_id) values(auth.uid())$q$,
  '42501',null,'base request INSERT denied before actor forgery');
select throws_ok($q$update public.help_requests set status='resolved'$q$,
  '42501',null,'base request UPDATE denied');
select throws_ok($q$delete from public.help_requests$q$,'42501',null,'base request DELETE denied');
select throws_ok($q$select * from public.help_request_events$q$,'42501',null,'raw event audit denied');
select throws_ok($q$select * from public.help_dispatch_candidates$q$,
  '42501',null,'browser cannot query service-only dispatch view');
select throws_ok($q$select public._can_accept_target_request(gen_random_uuid())$q$,
  '42501',null,'private eligibility predicate not a callable browser RPC');
select is((select count(*) from public.list_my_help_requests()),0::bigint,'empty own list is genuinely empty');
select is((select count(*) from public.get_help_request_for_user(gen_random_uuid())),0::bigint,
  'unknown scoped request returns no private row');

-- Probe the BEFORE trigger with elevated table privilege but ordinary caller identity.
reset role;
select throws_ok($q$update public.profiles set role='admin'
  where id='30000000-0000-4000-8000-000000000001'$q$,
  '42501',null,'actual BEFORE UPDATE trigger blocks role escalation even with table privileges');
select throws_ok($q$update public.profiles set is_verified_responder=true
  where id='30000000-0000-4000-8000-000000000001'$q$,
  '42501',null,'actual BEFORE UPDATE trigger blocks verification escalation');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000007","role":"authenticated"}',true);
set local role authenticated;

select lives_ok($q$select public.ensure_my_profile('Fixture fresh account')$q$,'own profile bootstrap works');
select is((select role from public.get_my_profile()),'user','bootstrap grants no privilege');
select lives_ok($q$select public.ensure_my_profile('Ignored duplicate name')$q$,'duplicate bootstrap is harmless');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.get_nearby_open_requests()),0::bigint,'empty nearby set stays empty');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
set local role authenticated;

select throws_ok($q$select public.create_help_request('',null,'gps_exact','test_sector',33.6,73.05)$q$,
  'PT422',null,'missing incident type rejected');
select throws_ok($q$select public.create_help_request('fixture',null,'gps_exact','test_sector',90,200)$q$,
  'PT422',null,'invalid GPS rejected');
select throws_ok($q$select public.create_help_request('fixture',null,'area_manual','test_sector',33.6,73.05)$q$,
  'PT422',null,'manual mode cannot smuggle exact coordinates');
select throws_ok($q$select public.create_help_request('fixture',null,'area_manual','unknown_sector')$q$,
  'PT503',null,'unconfigured real-area catalogue fails honestly, not with fake data');
insert into pg_temp.target_ids values ('main',public.create_help_request(
  'fixture','DO_NOT_BROADCAST_PRIVATE_NOTE','gps_exact','test_sector',33.60013,73.05017));
insert into pg_temp.target_ids values ('manual',public.create_help_request(
  'fixture',null,'area_manual','test_sector'));
insert into pg_temp.target_ids values ('abort',public.create_help_request(
  'fixture','private abort fixture','gps_exact','test_sector',33.60013,73.05017));
select throws_ok($q$select public.create_help_request('fourth',null,'area_manual','test_sector')$q$,
  'PT429',null,'fourth request in rolling hour rejected in SQL');
select ok((select exact_lat is not null and exact_lng is not null
  from public.get_help_request_for_user((select id from pg_temp.target_ids where label='main'))),
  'creator can inspect own active GPS point');
select ok((select exact_lat is null and exact_lng is null
  from public.get_help_request_for_user((select id from pg_temp.target_ids where label='manual'))),
  'manual-area creator has no fabricated exact point');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.get_nearby_open_requests()),3::bigint,
  'eligible available responder finds the three nearby requests');
select ok((select exact_lat is null and exact_lng is null and note is null
  from public.get_help_request_for_user((select id from pg_temp.target_ids where label='main'))),
  'non-assigned eligible responder sees no exact coordinates or private note');
select ok((select bool_and(distance_m % 500 = 0) from public.get_nearby_open_requests()),
  'nearby distance is rounded to coarse 500m bands');
select ok((select bool_and(not(to_jsonb(n) ? 'exact_location')
  and not(to_jsonb(n) ? 'exact_lat') and not(to_jsonb(n) ? 'exact_lng')
  and not(to_jsonb(n) ? 'note')) from public.get_nearby_open_requests() n),
  'every nearby result omits exact/private fields');
select throws_ok($q$select st_astext(exact_location) from public.help_requests$q$,
  '42501',null,'geometry encoders cannot bypass base-table revoke');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.get_help_request_for_user(
  (select id from pg_temp.target_ids where label='main'))),0::bigint,
  'unrelated ordinary user receives no request row');
select throws_ok($q$select * from public.accept_help_request(
  (select id from pg_temp.target_ids where label='main'),3)$q$,
  '42501',null,'ordinary requester cannot accept as responder');

reset role;
select set_config('request.jwt.claims','{"role":"anon"}',true);
set local role anon;

select throws_ok($q$select * from public.help_requests$q$,'42501',null,'anon base request SELECT denied');
select throws_ok($q$select * from public.accept_help_request(
  (select id from pg_temp.target_ids where label='main'),3)$q$,
  '42501',null,'unauthenticated acceptance denied');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='main'),3)),1::bigint,'first eligible accept wins');
select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='main'),3)),0::bigint,
  'sequential duplicate accept returns zero rows; HTTP adapter must map to 409');
select ok((select exact_lat is not null and exact_lng is not null and eta_minutes=3
  from public.get_help_request_for_user((select id from pg_temp.target_ids where label='main'))),
  'winner gets fresh active private projection and persisted ETA');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='main'),7)),0::bigint,
  'another responder cannot take an already assigned request');
select is((select count(*) from public.get_help_request_for_user(
  (select id from pg_temp.target_ids where label='main'))),0::bigint,
  'loser cannot read the accepted private request');
select throws_ok($q$select * from public.transition_help_request(
  (select id from pg_temp.target_ids where label='main'),'on_the_way')$q$,
  '42501',null,'another responder cannot progress the winner request');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
set local role authenticated;

select throws_ok($q$select * from public.transition_help_request(
  (select id from pg_temp.target_ids where label='main'),'on_the_way')$q$,
  '42501',null,'requester cannot perform responder-only on-the-way action');
select throws_ok($q$select * from public.transition_help_request(
  (select id from pg_temp.target_ids where label='main'),'resolved')$q$,
  'PT422',null,'accepted-to-resolved jump rejected');
select throws_ok($q$select * from public.transition_help_request(
  (select id from pg_temp.target_ids where label='main'),'cancelled','open')$q$,
  'PT409',null,'stale expected state has distinct conflict SQLSTATE');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.transition_help_request(
  (select id from pg_temp.target_ids where label='main'),'on_the_way','accepted')),1::bigint,
  'assigned responder marks on-the-way');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.transition_help_request(
  (select id from pg_temp.target_ids where label='main'),'resolved','on_the_way')),1::bigint,
  'requester may resolve from on-the-way under amended target policy');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select ok((select exact_lat is null and exact_lng is null and note is null
  from public.get_help_request_for_user((select id from pg_temp.target_ids where label='main'))),
  'resolved state revokes assignee coordinates and private note before physical purge');
select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='main'),3)),0::bigint,
  'completion prevents later acceptance');
select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='abort'),3)),1::bigint,'accept separate abort case');
select is((select count(*) from public.transition_help_request(
  (select id from pg_temp.target_ids where label='abort'),'on_the_way')),1::bigint,
  'abort case reaches on-the-way');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.transition_help_request(
  (select id from pg_temp.target_ids where label='abort'),'cancelled')),1::bigint,
  'requester can abort on-the-way under G03 amendment');
select is((select count(*) from public.transition_help_request(
  (select id from pg_temp.target_ids where label='manual'),'cancelled')),1::bigint,
  'requester can cancel own open manual-area case');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select ok((select exact_lat is null and exact_lng is null and note is null
  from public.get_help_request_for_user((select id from pg_temp.target_ids where label='abort'))),
  'cancelled state immediately revokes assignee private projection');
select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='abort'),3)),0::bigint,'cancelled request cannot be accepted');
select throws_ok($q$select * from public.transition_help_request(
  (select id from pg_temp.target_ids where label='abort'),'resolved')$q$,
  'PT422',null,'cancelled cannot be completed');

reset role;
select is((select count(*) from public.help_request_events where request_id =
  (select id from pg_temp.target_ids where label='main')),4::bigint,
  'creation, acceptance, on-the-way and resolution are persisted once each');
select is((select actor_id from public.help_request_events where request_id =
  (select id from pg_temp.target_ids where label='main') and to_status='accepted'),
  '30000000-0000-4000-8000-000000000002'::uuid,'acceptance event actor is derived from auth.uid');
select is((select actor_id from public.help_request_events where request_id =
  (select id from pg_temp.target_ids where label='main') and to_status='resolved'),
  '30000000-0000-4000-8000-000000000001'::uuid,'resolution audit records real requester actor');
select ok((select accepted_at is not null and on_the_way_at >= accepted_at
  and resolved_at >= on_the_way_at from public.help_requests where id =
  (select id from pg_temp.target_ids where label='main')),'state timestamps survive fresh database read');
select ok((select exact_location is null from public.help_requests where id=
  (select id from pg_temp.target_ids where label='main')),
  'normal resolution clears physical exact point in the terminal transaction');

-- Independent fixtures for every invalid transition: test real RPC errors, not enum rendering.
create temporary table target_invalid_edges(
  from_status text,next_status text,request_id uuid,primary key(from_status,next_status)
);
grant select on table target_invalid_edges to authenticated;
insert into target_invalid_edges
select old_state,new_state,gen_random_uuid()
from unnest(array['open','accepted','on_the_way','resolved','cancelled','expired']) old_state
cross join unnest(array['open','accepted','on_the_way','resolved','cancelled','expired','clarification_requested','garbage']) new_state
where (old_state,new_state) not in (
  ('open','cancelled'),('accepted','on_the_way'),('accepted','cancelled'),
  ('on_the_way','resolved'),('on_the_way','cancelled')
);
select set_config('request.jwt.claims','{"role":"service_role"}',true);
insert into public.help_requests(id,requester_id,responder_id,incident_type,note,location_mode,
  exact_location,approx_location,area_label,status,created_at,accepted_at,on_the_way_at,
  resolved_at,cancelled_at,expired_at)
select e.request_id,'30000000-0000-4000-8000-000000000001',
  case when e.from_status in ('accepted','on_the_way','resolved','cancelled')
    then '30000000-0000-4000-8000-000000000002'::uuid else null end,
  'fixture',null,'gps_exact',
  public.st_setsrid(public.st_makepoint(73.05017,33.60013),4326)::public.geography,
  public.snap_to_500m(public.st_setsrid(public.st_makepoint(73.05017,33.60013),4326)::public.geography),
  'test_sector',e.from_status,clock_timestamp()-interval '3 minutes',
  case when e.from_status in ('accepted','on_the_way','resolved','cancelled') then clock_timestamp()-interval '2 minutes' end,
  case when e.from_status in ('on_the_way','resolved') then clock_timestamp()-interval '1 minute' end,
  case when e.from_status='resolved' then clock_timestamp() end,
  case when e.from_status='cancelled' then clock_timestamp() end,
  case when e.from_status='expired' then clock_timestamp() end
from target_invalid_edges e;

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from pg_temp.target_invalid_edges),43::bigint,'invalid-edge matrix covers all 43 excluded edges/targets');
select throws_ok(format('select * from public.transition_help_request(%L::uuid,%L)',
  e.request_id,e.next_status),'PT422',null,
  'invalid state edge '||e.from_status||' -> '||e.next_status)
from pg_temp.target_invalid_edges e order by e.from_status,e.next_status;
select throws_ok($q$select * from public.transition_help_request(
  (select id from pg_temp.target_ids where label='main'),null)$q$,
  'PT422',null,'missing target state rejected');


reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
set local role authenticated;

insert into pg_temp.target_ids values ('eligibility',public.create_help_request(
  'fixture','private eligibility fixture','gps_exact','test_sector',33.60013,73.05017));

reset role;
select set_config('request.jwt.claims','{"role":"service_role"}',true);
set local role service_role;
update public.profiles set last_seen_at=clock_timestamp()-interval '6 minutes' where id='30000000-0000-4000-8000-000000000002';

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='eligibility'),4)),0::bigint,'stale heartbeat blocks acceptance');
select is((select count(*) from public.get_nearby_open_requests()
  where id=(select id from pg_temp.target_ids where label='eligibility')),0::bigint,
  'stale responder excluded from discovery');

reset role;
select set_config('request.jwt.claims','{"role":"service_role"}',true);
set local role service_role;
update public.profiles set last_seen_at=clock_timestamp(),last_location=public.st_setsrid(public.st_makepoint(0,0),4326)::public.geography where id='30000000-0000-4000-8000-000000000002';

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='eligibility'),4)),0::bigint,'out-of-radius responder cannot accept');

reset role;
select set_config('request.jwt.claims','{"role":"service_role"}',true);
set local role service_role;
update public.profiles set last_seen_at=clock_timestamp(),last_location=public.st_setsrid(public.st_makepoint(73.0502,33.6002),4326)::public.geography where id='30000000-0000-4000-8000-000000000002';
update public.profiles set is_verified_responder=false where id='30000000-0000-4000-8000-000000000003';

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='eligibility'),4)),0::bigint,
  'opt-in alone without staff identity verification is insufficient');

reset role;
select set_config('request.jwt.claims','{"role":"service_role"}',true);
set local role service_role;
update public.profiles set is_verified_responder=true,last_seen_at=clock_timestamp() where id='30000000-0000-4000-8000-000000000003';

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select lives_ok($q$select public.update_my_profile(p_available=>false)$q$,'responder can go unavailable');
select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='eligibility'),4)),0::bigint,'unavailable responder cannot accept');
select lives_ok($q$select public.update_my_profile(p_available=>true)$q$,'responder can return available');
reset role;
update public.help_requests set created_at=clock_timestamp()-interval '16 minutes'
  where id=(select id from pg_temp.target_ids where label='eligibility');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='eligibility'),4)),0::bigint,
  '15-minute hard deadline blocks accept before cron marks expired');
reset role;
update public.help_requests set created_at=clock_timestamp()
  where id=(select id from pg_temp.target_ids where label='eligibility');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
set local role authenticated;
select lives_ok($q$select public.block_user('30000000-0000-4000-8000-000000000002')$q$,'requester can block another account');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='eligibility'),4)),0::bigint,'requester block prevents acceptance');
select ok(not exists(select 1 from public.user_blocks),'responder cannot enumerate who blocked them');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
set local role authenticated;
select public.unblock_user('30000000-0000-4000-8000-000000000002');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='eligibility'),4)),1::bigint,'unblocked eligible responder can accept');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
set local role authenticated;
select public.block_user('30000000-0000-4000-8000-000000000002');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select ok((select exact_lat is null and exact_lng is null and note is null
  from public.get_help_request_for_user((select id from pg_temp.target_ids where label='eligibility'))),
  'block during active assistance cuts private reads immediately');
select throws_ok($q$select * from public.transition_help_request(
  (select id from pg_temp.target_ids where label='eligibility'),'on_the_way')$q$,
  '42501',null,'blocked assignee cannot progress but may still abort');
select is((select count(*) from public.transition_help_request(
  (select id from pg_temp.target_ids where label='eligibility'),'cancelled')),1::bigint,
  'assigned responder can abort even when blocked');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
set local role authenticated;
select public.unblock_user('30000000-0000-4000-8000-000000000002');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
set local role authenticated;

select ok(public.is_staff(),'legitimate moderator recognized without recursive profiles RLS');
select ok((select count(*) > 0 from public.staff_list_profiles()),'staff profile list actually returns permitted metadata');
select ok((select bool_and(not(to_jsonb(p) ? 'last_location')) from public.staff_list_profiles() p),
  'staff profile projection contains no live responder point');
select is((select count(*) from public.get_help_request_for_user(
  (select id from pg_temp.target_ids where label='main'))),0::bigint,
  'staff status does not grant private incident access');
select throws_ok($q$select exact_location from public.help_requests$q$,
  '42501',null,'even staff role has no direct private request SELECT');
select ok((select count(*)=4 from public.staff_help_request_events(
  (select id from pg_temp.target_ids where label='main'))),'staff sees minimal audit trail');
select ok((select bool_and(not(to_jsonb(e) ? 'exact_location')) from public.staff_help_request_events(
  (select id from pg_temp.target_ids where label='main')) e),'event RPC exposes no exact point');

-- Synthetic non-clinical corpus fixtures; these are NOT approved real first-aid sources.
insert into pg_temp.target_ids values ('sop_active',public.ingest_sop_chunk(
  'first_aid','fixture_topic','en','Fixture source active','Fixture publisher','test-only',
  'v1',current_date,'Fixture text, not medical instructions.',
  ('[1,'||repeat('0,',1534)||'0]')::public.vector,'Fixture reviewer',0));
insert into pg_temp.target_ids values ('sop_withdrawn',public.ingest_sop_chunk(
  'first_aid','fixture_topic','en','Fixture source withdrawn','Fixture publisher','test-only',
  'v1',current_date,'Withdrawn fixture, not medical instructions.',
  ('[1,'||repeat('0,',1534)||'0]')::public.vector,'Fixture reviewer',0));
select public.withdraw_sop_chunk((select id from pg_temp.target_ids where label='sop_withdrawn'));
insert into pg_temp.target_ids values ('sop_weak',public.ingest_sop_chunk(
  'first_aid','fixture_topic','en','Fixture weak source','Fixture publisher','test-only',
  'v1',current_date,'Orthogonal fixture, not medical instructions.',
  ('[0,1,'||repeat('0,',1533)||'0]')::public.vector,'Fixture reviewer',0));
select throws_ok($q$select public.ingest_sop_chunk(
  'first_aid','fixture_topic','en','Fixture source active','Fixture publisher','test-only',
  'v1',current_date,'Changed content must not mutate a reviewed edition.',
  ('[1,'||repeat('0,',1534)||'0]')::public.vector,'Fixture reviewer',0)$q$,
  'PT409',null,'changed same-version content conflicts');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.match_sop_chunks(
  ('[1,'||repeat('0,',1534)||'0]')::public.vector,'en')),1::bigint,
  'retrieval returns only the active fixture, not the withdrawn one');
select is((select count(*) from public.match_sop_chunks(
  ('[1,'||repeat('0,',1534)||'0]')::public.vector,'ur')),0::bigint,
  'empty language result stays empty instead of fabricating evidence');
select throws_ok($q$select * from public.match_sop_chunks(
  ('[1,'||repeat('0,',1534)||'0]')::public.vector,'en',4,0.5)$q$,
  'PT422',null,'client cannot weaken locked relevance cutoff');
select throws_ok($q$select * from public.match_sop_chunks(
  ('[1,'||repeat('0,',1534)||'0]')::public.vector,'en',5,0.72)$q$,
  'PT422',null,'retrieval result budget cannot exceed four');
select throws_ok($q$select * from public.match_sop_chunks('[1,0]'::public.vector,'en')$q$,
  'PT422',null,'wrong embedding dimensions produce a controlled validation error');
select throws_ok($q$select * from public.sop_chunks$q$,'42501',null,'raw corpus/embeddings cannot bypass active RPC filter');



reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
set local role authenticated;

-- A real database audit failure must roll back the ownership update as one transaction.
insert into pg_temp.target_ids values ('atomic_failure',public.create_help_request(
  'fixture','private transaction fixture','gps_exact','test_sector',33.60013,73.05017));
reset role;
do $$
begin
  execute format('alter table public.help_request_events add constraint target_test_event_failure
    check (not (request_id=%L::uuid and to_status=%L)) not valid',
    (select id from pg_temp.target_ids where label='atomic_failure'),'accepted');
end $$;

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select throws_ok($q$select * from public.accept_help_request(
  (select id from pg_temp.target_ids where label='atomic_failure'),2)$q$,
  '23514',null,'database event-write failure aborts acceptance');
reset role;
select ok((select status='open' and responder_id is null and accepted_at is null
  from public.help_requests where id=(select id from pg_temp.target_ids where label='atomic_failure')),
  'failed acceptance leaves no persisted owner or success timestamp');
select is((select count(*) from public.help_request_events where request_id=
  (select id from pg_temp.target_ids where label='atomic_failure')),1::bigint,
  'failed transaction leaves only the original creation event');
alter table public.help_request_events drop constraint target_test_event_failure;

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_ids where label='atomic_failure'),2)),1::bigint,
  'after failure removal legitimate acceptance still succeeds');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
set local role authenticated;

insert into pg_temp.target_ids values ('checklist',public.ingest_sop_chunk(
  'pre_work_checklist','fixture_task','en','Fixture checklist','Fixture publisher','test-only',
  'v1',current_date,'Fixture checklist text; not a real safety procedure.',
  ('[1,'||repeat('0,',1534)||'0]')::public.vector,'Fixture reviewer',0));

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
set local role authenticated;

select ok((select source_title='Fixture checklist' and review_date=current_date
  from public.get_approved_checklist('fixture_task','en')),
  'approved checklist includes actual source and review date');
select is((select count(*) from public.get_approved_checklist('unknown_task','en')),0::bigint,
  'unsupported checklist is empty, never generated procedural advice');
select is((select count(*) from public.match_sop_chunks(
  ('[1,'||repeat('0,',1534)||'0]')::public.vector,'en')),1::bigint,
  'first-aid matcher does not mix in pre-work checklist chunks');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
set local role authenticated;

select public.withdraw_sop_chunk((select id from pg_temp.target_ids where label='checklist'));

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.get_approved_checklist('fixture_task','en')),0::bigint,
  'withdrawal immediately removes checklist from public-user retrieval');

reset role;
create temporary table target_staff_paths(label text primary key,statement text);
grant select on table target_staff_paths to authenticated;
insert into target_staff_paths values
('staff profiles',$q$select * from public.staff_list_profiles()$q$),
('admin role control',$q$select public.admin_update_profile('30000000-0000-4000-8000-000000000004','admin',true)$q$),
('staff corpus',$q$select * from public.staff_list_sop_chunks(true)$q$),
('staff ingestion',$q$select public.ingest_sop_chunk(
  'first_aid','fixture','en','Fixture source','Fixture publisher','test-only','v1',current_date,
  'Fixture text.',('[1,'||repeat('0,',1534)||'0]')::public.vector,'Fixture reviewer',0)$q$),
('source withdrawal',$q$select public.withdraw_sop_chunk((select id from pg_temp.target_ids where label='sop_active'))$q$),
('staff event trail',$q$select * from public.staff_help_request_events((select id from pg_temp.target_ids where label='main'))$q$),
('moderation blog queue',$q$select * from public.staff_list_blog_submissions()$q$),
('blog decision',$q$select public.moderate_blog(gen_random_uuid(),'approved','Fixture note')$q$),
('report queue',$q$select * from public.staff_list_safety_reports()$q$),
('report decision',$q$select public.review_safety_report(gen_random_uuid(),'reviewed')$q$),
('cache writer',$q$select public.write_hospital_cache('fixture','{"items":[]}')$q$),
('cron escalation',$q$select * from public.escalate_open_requests()$q$),
('cron retention',$q$select public.purge_terminal_locations()$q$);

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from pg_temp.target_staff_paths),13::bigint,'all 13 privileged callable paths have negative cases');
select throws_ok(p.statement,'42501',null,'ordinary user denied: '||p.label)
  from pg_temp.target_staff_paths p order by p.label;
select throws_ok($q$select public.audit_help_request_change()$q$,
  '42501',null,'audit trigger cannot be called as a public RPC');
select throws_ok($q$select public.protect_profile_escalation()$q$,
  '42501',null,'profile trigger cannot be called as a public RPC');
select throws_ok($q$select public.snap_to_500m(
  public.st_setsrid(public.st_makepoint(73.05,33.6),4326)::public.geography)$q$,
  '42501',null,'internal metric helper is not publicly executable');

-- Five/day uses the caller's serialized profile row; authors cannot choose status or actor.
insert into pg_temp.target_ids
select 'blog_'||i,public.submit_blog_post('Fixture title '||i,'Fixture body, not medical advice.',
  array['fixture'],i=1) from generate_series(1,5) i;
select throws_ok($q$select public.submit_blog_post('Sixth','Fixture body.')$q$,
  'PT429',null,'sixth blog in UTC calendar day rejected in SQL');
select is((select count(*) from public.blog_posts where author_id=auth.uid()),5::bigint,
  'author can reconcile submitted records through own RLS list');
select is((select status from public.get_blog_for_user(
  (select id from pg_temp.target_ids where label='blog_1'))),'pending_review','fresh author read confirms pending');
select throws_ok($q$update public.blog_posts set status='approved' where author_id=auth.uid()$q$,
  '42501',null,'author cannot approve via direct table update');
select throws_ok($q$select public.moderate_blog(
  (select id from pg_temp.target_ids where label='blog_1'),'approved','Self approval')$q$,
  '42501',null,'ordinary author cannot call moderator endpoint');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.get_blog_for_user(
  (select id from pg_temp.target_ids where label='blog_1'))),0::bigint,'other user cannot read pending post RPC');
select is((select count(*) from public.blog_posts),0::bigint,'other user raw-table RLS hides unapproved posts');

reset role;
select set_config('request.jwt.claims','{"role":"anon"}',true);
set local role anon;

select is((select count(*) from public.approved_blog_posts),0::bigint,'anonymous public view hides all pending posts');
select throws_ok($q$select * from public.blog_posts$q$,'42501',null,'anon has no raw blog-table identity bypass');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
set local role authenticated;

insert into pg_temp.target_ids values ('mod_own_blog',public.submit_blog_post('Moderator fixture','Fixture body.'));
select throws_ok($q$select public.moderate_blog(
  (select id from pg_temp.target_ids where label='mod_own_blog'),'approved','Self approval')$q$,
  '42501',null,'staff author also cannot self-approve');
select public.moderate_blog((select id from pg_temp.target_ids where label='blog_1'),'approved','Fixture reviewed');
select public.moderate_blog((select id from pg_temp.target_ids where label='blog_2'),'approved','Fixture reviewed');
select throws_ok($q$select public.admin_update_profile(
  '30000000-0000-4000-8000-000000000004','admin',true)$q$,
  '42501',null,'moderator cannot grant administrator privileges');

reset role;
select set_config('request.jwt.claims','{"role":"anon"}',true);
set local role anon;

select is((select count(*) from public.approved_blog_posts
  where id=(select id from pg_temp.target_ids where label='blog_1')),1::bigint,'approved anonymous contribution is public');
select ok((select author_id is null and author_name is null from public.approved_blog_posts
  where id=(select id from pg_temp.target_ids where label='blog_1')),'public anonymous view strips author UUID and name');
select ok((select author_id is not null and author_name is not null from public.approved_blog_posts
  where id=(select id from pg_temp.target_ids where label='blog_2')),'named approved contribution has deliberate public attribution');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
set local role authenticated;

select ok((select author_id is null and author_name is null and moderation_note is null and moderator_id is null
  from public.get_blog_for_user((select id from pg_temp.target_ids where label='blog_1'))),
  'authenticated non-author cannot unmask anonymous post through detail RPC');
select is((select count(*) from public.blog_posts where id=
  (select id from pg_temp.target_ids where label='blog_1')),0::bigint,'raw-table RLS cannot unmask another anonymous author');
insert into pg_temp.target_ids values('report_blog',public.submit_safety_report(
  'blog_post',(select id from pg_temp.target_ids where label='blog_1'),'Fixture report reason'));
select is((select count(*) from public.safety_reports where reporter_id=auth.uid()),1::bigint,
  'reporter can reconcile only own reports through RLS');
select throws_ok($q$insert into public.safety_reports(reporter_id,target_type,target_id,reason)
  values('30000000-0000-4000-8000-000000000001','blog_post',
  (select id from pg_temp.target_ids where label='blog_1'),'Forged actor')$q$,
  '42501',null,'reporter identity cannot be forged by direct INSERT');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.safety_reports),0::bigint,'another user cannot enumerate private report queue');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
set local role authenticated;

select ok((select count(*)=1 from public.staff_list_safety_reports(
  (select id from pg_temp.target_ids where label='report_blog'))),'staff can inspect the actual submitted case');
select public.review_safety_report((select id from pg_temp.target_ids where label='report_blog'),'reviewed');
select public.moderate_blog((select id from pg_temp.target_ids where label='blog_2'),'flagged','Fixture misinformation review');
select public.write_hospital_cache('fixture_sector','{"items":[],"source":"test-only"}');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
set local role authenticated;

select ok((select reviewed_by='30000000-0000-4000-8000-000000000005'::uuid and reviewed_at is not null
  from public.safety_reports where id=(select id from pg_temp.target_ids where label='report_blog')),
  'review facts persist and are scoped to the reporter');
select is((select count(*) from public.approved_blog_posts where id=
  (select id from pg_temp.target_ids where label='blog_2')),0::bigint,'flagged post disappears from public projection');
select is((select count(*) from public.read_hospital_cache('fixture_sector')),1::bigint,'authenticated user can read fresh public facility cache');
select throws_ok($q$select * from public.hospital_cache$q$,
  '42501',null,'raw cache table cannot bypass the seven-day read bound');
select is((select is_stale from public.read_hospital_cache('fixture_sector')),false,'fresh cache correctly labeled');
reset role;
update public.hospital_cache set fetched_at=clock_timestamp()-interval '36 hours' where key='fixture_sector';

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
set local role authenticated;

select is((select is_stale from public.read_hospital_cache('fixture_sector')),true,'36-hour cache is explicitly stale');
reset role;
update public.hospital_cache set fetched_at=clock_timestamp()-interval '8 days' where key='fixture_sector';

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.read_hospital_cache('fixture_sector')),0::bigint,'cache older than seven days is not served');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000006","role":"authenticated"}',true);
set local role authenticated;

select lives_ok($q$select public.admin_update_profile(
  '30000000-0000-4000-8000-000000000007','responder',true)$q$,
  'independent administrator can actually set responder role/identity verification');
select throws_ok($q$select public.admin_update_profile(
  '30000000-0000-4000-8000-000000000006','user',false)$q$,
  '42501',null,'administrator cannot self-demote or self-verify');
select throws_ok($q$select public.write_hospital_cache('fixture','{}')$q$,
  'PT422',null,'cache missing items array rejected');


-- Terminal cleanup fixtures; maintenance runs inside this rollback-only test transaction.
reset role;
select set_config('request.jwt.claims','{"role":"service_role"}',true);
create temporary table target_terminal_cases(label text primary key,id uuid,state text);
grant select on target_terminal_cases to authenticated,service_role;
insert into target_terminal_cases values
 ('old_resolved',gen_random_uuid(),'resolved'),('old_cancelled',gen_random_uuid(),'cancelled'),
 ('old_expired',gen_random_uuid(),'expired'),('recent_cancelled',gen_random_uuid(),'cancelled'),
 ('active',gen_random_uuid(),'accepted');
insert into public.help_requests(id,requester_id,responder_id,incident_type,location_mode,
  exact_location,approx_location,area_label,status,created_at,accepted_at,on_the_way_at,
  resolved_at,cancelled_at,expired_at)
select c.id,'30000000-0000-4000-8000-000000000004',
  case when c.state in ('resolved','accepted') then '30000000-0000-4000-8000-000000000002'::uuid end,
  'fixture','gps_exact',
  public.st_setsrid(public.st_makepoint(73.05017,33.60013),4326)::public.geography,
  public.snap_to_500m(public.st_setsrid(public.st_makepoint(73.05017,33.60013),4326)::public.geography),
  'test_sector',c.state,clock_timestamp()-interval '3 hours',
  case when c.state in ('resolved','accepted') then clock_timestamp()-interval '150 minutes' end,
  case when c.state='resolved' then clock_timestamp()-interval '140 minutes' end,
  case when c.state='resolved' then clock_timestamp()-interval '2 hours' end,
  case when c.label='old_cancelled' then clock_timestamp()-interval '2 hours'
       when c.label='recent_cancelled' then clock_timestamp()-interval '10 minutes' end,
  case when c.state='expired' then clock_timestamp()-interval '2 hours' end
from target_terminal_cases c;
create temporary table target_clock_cases(label text primary key,id uuid);
grant select on target_clock_cases to authenticated,service_role;
insert into target_clock_cases values
 ('two_min',gen_random_uuid()),('four_min',gen_random_uuid()),
 ('deadline',gen_random_uuid()),('fresh',gen_random_uuid());
insert into public.help_requests(id,requester_id,incident_type,location_mode,exact_location,
  approx_location,area_label,created_at)
select c.id,'30000000-0000-4000-8000-000000000004','fixture','gps_exact',
  public.st_setsrid(public.st_makepoint(73.05017,33.60013),4326)::public.geography,
  public.snap_to_500m(public.st_setsrid(public.st_makepoint(73.05017,33.60013),4326)::public.geography),
  'test_sector',clock_timestamp()-case c.label when 'two_min' then interval '125 seconds'
    when 'four_min' then interval '245 seconds' when 'deadline' then interval '16 minutes'
    else interval '10 seconds' end
from target_clock_cases c;

reset role;
select set_config('request.jwt.claims','{"role":"service_role"}',true);
set local role service_role;

select throws_ok($q$select exact_location from public.help_requests$q$,
  '42501',null,'service key role also has no unrestricted target request table SELECT');
select lives_ok($q$select * from public.escalate_open_requests()$q$,'authenticated service worker can run escalation');
select is((select count(*) from public.help_dispatch_candidates where request_id=
  (select id from pg_temp.target_clock_cases where label='fresh')
  and responder_id::text like '30000000-0000-4000-8000-%'),2::bigint,
  'service view finds exactly the two eligible fixture responders (independent of other test sessions)');
select ok((select bool_and(not(to_jsonb(c) ? 'exact_location')
  and not(to_jsonb(c) ? 'exact_lat') and not(to_jsonb(c) ? 'note'))
  from public.help_dispatch_candidates c where c.request_id=
  (select id from pg_temp.target_clock_cases where label='fresh')),
  'delivery worker candidate metadata has no exact point or private note');
select ok(public.purge_terminal_locations() >= 3,'service purge actually processes due terminal coordinates');

reset role;
select is((select current_radius_m from public.help_requests where id=
  (select id from pg_temp.target_clock_cases where label='two_min')),3000,'two-minute escalation is 3000m');
select is((select current_radius_m from public.help_requests where id=
  (select id from pg_temp.target_clock_cases where label='four_min')),5000,'four-minute catch-up caps at 5000m');
select is((select escalation_count from public.help_requests where id=
  (select id from pg_temp.target_clock_cases where label='four_min')),2,'no more than two escalations');
select ok((select status='expired' and expired_at is not null from public.help_requests where id=
  (select id from pg_temp.target_clock_cases where label='deadline')),'deadline persists expired timestamp');
select is((select current_radius_m from public.help_requests where id=
  (select id from pg_temp.target_clock_cases where label='fresh')),1500,'fresh request is not prematurely expanded');
select is((select status from public.help_requests where id=
  (select id from pg_temp.target_terminal_cases where label='active')),'accepted','cron never expires accepted assistance');
select ok((select bool_and(r.exact_location is null and r.approx_location is not null)
  from public.help_requests r join pg_temp.target_terminal_cases c on c.id=r.id
  where c.label in ('old_resolved','old_cancelled','old_expired')),'all three terminal kinds lose exact point but retain coarse cell');
select ok((select r.exact_location is not null from public.help_requests r
  join pg_temp.target_terminal_cases c on c.id=r.id where c.label='recent_cancelled'),
  'hourly backstop leaves a directly seeded recent terminal row until due');
select ok((select r.exact_location is not null from public.help_requests r
  join pg_temp.target_terminal_cases c on c.id=r.id where c.label='active'),
  'cleanup never purges an active assignment via the OPEN deadline');
select ok((select actor_id is null from public.help_request_events where request_id=
  (select id from pg_temp.target_clock_cases where label='deadline') and to_status='expired'),
  'system expiry audit never fabricates an end-user actor');

reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
set local role authenticated;

select is((select count(*) from public.accept_help_request(
  (select id from pg_temp.target_clock_cases where label='deadline'),2)),0::bigint,
  'persisted expired state prevents later acceptance');
select ok((select exact_lat is null and exact_lng is null and note is null
  from public.get_help_request_for_user((select id from pg_temp.target_terminal_cases where label='old_resolved'))),
  'fresh assignee read after purge is still minimized');

-- A forged service claim without actual SQL role must not unlock cron EXECUTE.
reset role;
select set_config('request.jwt.claims','{"role":"service_role"}',true);
set local role authenticated;
select throws_ok($q$select * from public.escalate_open_requests()$q$,
  '42501',null,'claim alone does not confer service SQL EXECUTE grant');
reset role;
select set_config('request.jwt.claims','{"sub":"30000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
set local role service_role;
select throws_ok($q$select public.purge_terminal_locations()$q$,
  '42501',null,'service EXECUTE grant alone cannot impersonate a user-bearing worker context');

-- No separate-session contention or application HTTP adapter has been executed by this suite.
reset role;
select * from finish();
rollback;

