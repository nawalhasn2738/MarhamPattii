# Live target-schema concurrency tests

Only run against the explicitly approved separate test project in `supabase/.env.test`.
Never point this harness at production. It reads only `TEST_DATABASE_URL`, requires
the Supabase session pooler on port 5432, and never connects to a default database.

```
npm ci --prefix supabase/tests/concurrency --ignore-scripts
node supabase/tests/concurrency/run.mjs
```

Ten distinct PostgreSQL sessions use authenticated SQL roles with synthetic auth
claims. This verifies database concurrency and authorization, not JWT validation
or HTTP responses. Twenty fresh-request rounds each require one winner and nine
zero-row losers; SQL errors, timeouts and deadlocks are failures. Profile heartbeat
refreshes use the ordinary profile RPC before each round. Each requester stays
within the production quota. Separate races cover cancel/accept and expiry/accept;
ten concurrent submissions test the three/hour and five/day quotas.

The harness creates identities only at `@test.marhampattii.invalid`; its `finally`
block removes only IDs allocated by that invocation and checks pre/post non-test
auth-user, legacy-request and storage-object counts. It never modifies requests
or storage. `verify_protected_data.py` additionally checks original content hashes.
Abrupt process termination or a lost cleanup connection still requires operator
verification; do not treat a failed cleanup as a successful run.

TLS certificate and hostname checks remain enabled. The bundled **public CA** was
downloaded over verified HTTPS from:
https://supabase-downloads.s3.ap-southeast-1.amazonaws.com/prod/ssl/prod-ca-2021.crt

SHA256: `700723581420dd1ac98fd7e9ac529f0ef210eadcaf87fc868a3ad7d114c2f3b7`.
An operator may supply `SUPABASE_CA_CERT` as a local certificate file path when
Supabase rotates the CA. Never disable certificate verification to obtain a pass.

Rollback-only pgTAP fallback (Python dependencies already present in this session):

```
python supabase/scripts/run_pgtap.py
python supabase/scripts/verify_protected_data.py
```

Supabase CLI's `test db` invokes a Docker `pg_prove` container. The native runner
executes the same pgTAP SQL, checks TAP plan/pass/fail counts and always rolls back.
Run suites sequentially for a clean final tally; fixture-specific assertions do
not assume unrelated live test users are absent.
