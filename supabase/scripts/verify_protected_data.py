"""Compare protected rows with the private pre-migration fingerprint snapshot."""
from pathlib import Path
import json
import psycopg2

root = Path(__file__).resolve().parents[2]
url = (root / 'supabase/.env.test').read_text().strip().split('=', 1)[1]
expected = json.loads((root / 'supabase/backups/protected-baseline.json').read_text())
connection = psycopg2.connect(url, sslmode='verify-full', sslrootcert=str(root / 'supabase/tests/concurrency/supabase-ca.crt'), connect_timeout=20)
connection.set_session(readonly=True, autocommit=True)
with connection.cursor() as cursor:
    for name, count, fingerprint in expected:
        cursor.execute('select count(*),md5(coalesce(string_agg(row_to_json(t)::text,\'\' order by row_to_json(t)::text),\'\')) from ' + name + ' t')
        actual = cursor.fetchone()
        assert actual == (count, fingerprint), 'Protected data changed: ' + name
        print(name, count, 'rows, content fingerprint unchanged')
    for name in ['profiles', 'help_requests', 'help_request_events', 'user_blocks',
                 'blog_posts', 'safety_reports', 'sop_chunks', 'hospital_cache']:
        cursor.execute('select count(*) from public.' + name)
        count = cursor.fetchone()[0]
        assert count == 0, 'Unexpected test residue in ' + name
        print(name, 'empty: no test residue')
connection.close()
