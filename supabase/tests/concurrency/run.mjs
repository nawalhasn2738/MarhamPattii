import pg from 'pg';
import {readFileSync} from 'node:fs';
import {randomUUID} from 'node:crypto';
import assert from 'node:assert/strict';

// Real SQL sessions with synthetic JWT claims, NOT HTTP/JWT signature tests.
const url = readFileSync(new URL('../../.env.test', import.meta.url), 'utf8').trim().split('=').slice(1).join('=');
const parsed = new URL(url);
assert.equal(parsed.port, '5432');
assert.ok(parsed.hostname.endsWith('.pooler.supabase.com'));
const clients = [];
const userIds = [];
const requestIds = [];
const blogIds = [];
const responses = [];
let owner;
let baseline;
let failed = false;
async function connect() {
  const client = new pg.Client({connectionString:url, ssl:{rejectUnauthorized:true, ca:readFileSync(process.env.SUPABASE_CA_CERT ?? new URL('./supabase-ca.crt',import.meta.url),'utf8')}, connectionTimeoutMillis:20000});
  client.on('error', () => {});
  await client.connect(); clients.push(client); return client;
}
async function actor(client, id, role='authenticated') {
  await client.query('begin');
  await client.query(`set local role ${role}`);
  await client.query("select set_config('request.jwt.claims',$1,true),set_config('request.jwt.claim.sub',$2,true),set_config('request.jwt.claim.role',$3,true),set_config('app.settings.pilot_areas',$4,true)",
    [JSON.stringify({role,...(id?{sub:id}:{})}),id??'',role,JSON.stringify({test_sector:{lat:33.6,lng:73.05}})]);
}
async function call(client,id,sql,args=[],role='authenticated') {
  await actor(client,id,role);
  try { const result=await client.query(sql,args); await client.query('commit'); return result; }
  catch(error) { await client.query('rollback'); throw error; }
}
async function createUser(role='user') {
  const id=randomUUID(); userIds.push(id);
  await owner.query("insert into auth.users(id,email,raw_app_meta_data,raw_user_meta_data,created_at,updated_at) values($1,$2,'{}','{}',now(),now())",[id,`${id}@test.marhampattii.invalid`]);
  await actor(owner,null,'service_role');
  try {
    await owner.query("insert into public.profiles(id,full_name,role,is_responder_opted_in,is_responder_available,is_verified_responder,last_location,last_seen_at) values($1,'Concurrency fixture',$2,$3,$3,$3,public.st_setsrid(public.st_makepoint(73.0502,33.6002),4326)::public.geography,clock_timestamp())",[id,role,role==='responder']);
    await owner.query('commit');
  } catch(e) { await owner.query('rollback'); throw e; }
  return id;
}
async function createRequest(requester) {
  const r=await call(owner,requester,"select public.create_help_request('test incident',null,'gps_exact','test_sector',33.6002,73.0502) as id");
  requestIds.push(r.rows[0].id); return r.rows[0].id;
}
async function protectedCounts() {
  const r=await owner.query("select (select count(*) from auth.users where not(id=any($1::uuid[])))::int as users,(select count(*) from public.requests)::int as requests,(select count(*) from storage.objects)::int as objects",[userIds]);
  return r.rows[0];
}
async function race(operations) {
  // BEGIN/role/claims finish before the barrier is released; one socket per operation.
  await Promise.all(operations.map(o=>actor(o.client,o.id,o.role)));
  const result=await Promise.all(operations.map(async o=>{
    try {
      const r=await o.client.query(o.sql,o.args);
      if(r.rowCount) await new Promise(resolve=>setTimeout(resolve,40));
      await o.client.query('commit'); return {rows:r.rows};
    } catch(e) { await o.client.query('rollback'); return {error:e.code}; }
  }));
  return result;
}
try {
  owner=await connect(); baseline=await protectedCounts();
  console.log('Connection: session pooler, port 5432; READ COMMITTED, synthetic SQL auth contexts');
  const responderIds=[];
  for(let i=0;i<10;i++) responderIds.push(await createUser('responder'));
  const workers=await Promise.all(responderIds.map(()=>connect()));
  const pids=await Promise.all(workers.map(c=>c.query('select pg_backend_pid() as pid')));
  assert.equal(new Set(pids.map(r=>r.rows[0].pid)).size,10);
  for(let iteration=0;iteration<20;iteration++) {
    await Promise.all(workers.map((c,i)=>call(c,responderIds[i],"select public.update_my_profile(null,true,true,33.6002,73.0502,false)")));
    const requester=await createUser(); const id=await createRequest(requester);
    const results=await race(workers.map((client,i)=>({client,id:responderIds[i],sql:'select * from public.accept_help_request($1,$2)',args:[id,i+1]})));
    assert.ok(results.every(r=>!r.error), 'Acceptance errors are not legitimate losers');
    const wins=results.map((r,i)=>r.rows.length?i:-1).filter(i=>i>=0);
    assert.equal(wins.length,1); assert.equal(results.filter(r=>r.rows.length===0).length,9);
    const winner=wins[0];
    const fresh=await connect();
    const row=(await call(fresh,requester,'select * from public.get_help_request_for_user($1)',[id])).rows[0];
    assert.equal(row.responder_id,responderIds[winner]); assert.equal(row.status,'accepted'); assert.equal(row.eta_minutes,winner+1);
    await Promise.all(workers.map(async (c,i)=>{
      const detail=(await call(c,responderIds[i],'select * from public.get_help_request_for_user($1)',[id])).rows;
      if(i===winner) assert.ok(detail[0].exact_lat!==null);
      else assert.ok(detail.length===0 || detail.every(r=>r.exact_lat===null && r.exact_lng===null));
    }));
    const events=await owner.query("select actor_id from public.help_request_events where request_id=$1 and to_status='accepted'",[id]);
    assert.equal(events.rowCount,1); assert.equal(events.rows[0].actor_id,responderIds[winner]);
    await fresh.end(); clients.splice(clients.indexOf(fresh),1);
    responses.push({iteration:iteration+1,winners:1,losers:9});
    console.log(`Acceptance ${iteration+1}/20: 1 winner, 9 losers, fresh reads/event verified`);
  }
  const requester=await createUser();
  const cancelId=await createRequest(requester);
  const cancellation=await race([
    {client:workers[0],id:responderIds[0],sql:'select * from public.accept_help_request($1,4)',args:[cancelId]},
    {client:workers[1],id:requester,sql:"select * from public.transition_help_request($1,'cancelled','open')",args:[cancelId]}
  ]);
  assert.ok(!cancellation[0].error); assert.ok(!cancellation[1].error || cancellation[1].error==='PT409');
  const final=(await owner.query('select status,responder_id from public.help_requests where id=$1',[cancelId])).rows[0];
  assert.ok(['accepted','cancelled'].includes(final.status));
  if(final.status==='cancelled') assert.equal(cancellation[0].rows.length,0);
  console.log('Cancel/accept race: valid serialized outcome');
  const expireId=await createRequest(requester);
  await owner.query("update public.help_requests set created_at=clock_timestamp()-interval '16 minutes' where id=$1",[expireId]);
  const expiration=await race([
    {client:workers[0],id:responderIds[0],sql:'select * from public.accept_help_request($1,4)',args:[expireId]},
    {client:workers[1],id:null,role:'service_role',sql:'select * from public.escalate_open_requests()',args:[]}
  ]);
  assert.ok(expiration.every(r=>!r.error)); assert.equal(expiration[0].rows.length,0);
  const firstExpiryStatus=(await owner.query('select status from public.help_requests where id=$1',[expireId])).rows[0].status;
  assert.ok(['open','expired'].includes(firstExpiryStatus));
  // The worker intentionally SKIP LOCKEDs an accept-held row. Acceptance still
  // returns zero at the deadline; the next scheduled sweep must persist expiry.
  if(firstExpiryStatus==='open') {
    console.log('Expiry worker skipped accept-held row; checking next explicit sweep');
    await call(owner,null,'select * from public.escalate_open_requests()',[],'service_role');
  }
  assert.equal((await owner.query('select status from public.help_requests where id=$1',[expireId])).rows[0].status,'expired');
  console.log('Expire/accept race: acceptance denied at deadline; expiry persists after at most next sweep');
  const limited=await createUser();
  const quotas=await race(workers.map(client=>({client,id:limited,sql:"select public.create_help_request('quota',null,'area_manual','test_sector') as id",args:[]})));
  for(const r of quotas) if(!r.error) requestIds.push(r.rows[0].id);
  assert.equal(quotas.filter(r=>!r.error).length,3); assert.equal(quotas.filter(r=>r.error==='PT429').length,7);
  console.log('Concurrent request quota: 3 successes, 7 rate-limited');
  const blogs=await race(workers.map(client=>({client,id:limited,sql:"select public.submit_blog_post('quota title','quota body','{}',false) as id",args:[]})));
  for(const r of blogs) if(!r.error) blogIds.push(r.rows[0].id);
  assert.equal(blogs.filter(r=>!r.error).length,5); assert.equal(blogs.filter(r=>r.error==='PT429').length,5);
  console.log('Concurrent blog quota: 5 successes, 5 rate-limited');
} catch(error) {
  failed=true;
  // Never emit connection objects, DSNs, coordinates or unsanitized server errors.
  console.error('Harness failed:',error.code??error.name, String(error.message).replace(/postgres(?:ql)?:\/\/\S+/g,'[REDACTED_URL]').replace(parsed.password,'[REDACTED_PASSWORD]'));
} finally {
  if(owner) {
    try {
      await owner.query('rollback');
      await owner.query('begin');
      await owner.query('delete from public.help_request_events where request_id in(select id from public.help_requests where requester_id=any($1::uuid[]))',[userIds]);
      await owner.query('delete from public.help_requests where requester_id=any($1::uuid[])',[userIds]);
      await owner.query('delete from public.blog_posts where author_id=any($1::uuid[])',[userIds]);
      await owner.query('delete from public.profiles where id=any($1::uuid[])',[userIds]);
      await owner.query('delete from auth.users where id=any($1::uuid[])',[userIds]);
      await owner.query('commit');
      if(baseline) assert.deepEqual(await protectedCounts(),baseline);
      console.log('Cleanup verified; non-test auth, legacy requests and storage object counts unchanged');
    } catch(error) { failed=true; console.error('Cleanup failed:',error.code??error.name); }
  }
  await Promise.allSettled(clients.map(c=>c.end()));
}
process.exitCode=failed?1:0;
