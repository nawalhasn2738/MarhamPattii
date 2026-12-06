"""Native rollback-only pgTAP runner when the CLI's Docker pg_prove is unavailable."""
from pathlib import Path
import re
import sys
import psycopg2
import sqlparse

root = Path(__file__).resolve().parents[2]
url = (root / 'supabase/.env.test').read_text().strip().split('=', 1)[1]
failed = False
paths = ([root / 'supabase/tests' / name for name in sys.argv[1:]]
         if len(sys.argv) > 1 else sorted((root / 'supabase/tests').glob('*.test.sql')))
for path in paths:
    connection = psycopg2.connect(url, sslmode='verify-full', sslrootcert=str(root / 'supabase/tests/concurrency/supabase-ca.crt'), connect_timeout=20)
    connection.autocommit = True
    passed = failures = 0
    plan = None
    print(path.name)
    try:
        with connection.cursor() as cursor:
            for index, statement in enumerate(sqlparse.split(path.read_text()), 1):
                try:
                    cursor.execute(statement)
                except psycopg2.Error as error:
                    print('SQL failure at statement', index, 'SQLSTATE', error.pgcode)
                    print('Context:', re.sub(r'\s+', ' ', statement)[:180])
                    raise
                if cursor.description:
                    for row in cursor.fetchall():
                        if len(row) != 1 or not isinstance(row[0], str):
                            continue
                        for line in row[0].splitlines():
                            if re.match(r'^ok \d+', line):
                                passed += 1
                            elif re.match(r'^not ok \d+', line):
                                failures += 1
                                print(line)
                            elif re.match(r'^1\.\.\d+', line):
                                plan = int(line[3:])
                            elif line.startswith('#'):
                                print(line)
            print('Plan:', plan, 'Passed:', passed, 'Failed:', failures)
            if failures or plan != passed + failures:
                failed = True
    except psycopg2.Error as error:
        print('Suite aborted:', error.pgcode)
        failed = True
    finally:
        with connection.cursor() as cursor:
            cursor.execute('rollback')
        connection.close()
sys.exit(1 if failed else 0)
