"""Credential-redacting, test-project-only command runner. Never prints the DSN.

Usage: python supabase/scripts/test_project.py backup|dry-run|push|test|lint
Portable PostgreSQL bin path is supplied through PG_PORTABLE_BIN (backup only).
"""
from pathlib import Path
import os
import re
import subprocess
import sys
from urllib.parse import urlparse, unquote

ROOT = Path(__file__).resolve().parents[2]
URL = (ROOT / 'supabase/.env.test').read_text().strip().split('=', 1)[1]
PARSED = urlparse(URL)
if PARSED.port != 5432 or not PARSED.hostname.endswith('.pooler.supabase.com'):
    raise SystemExit('Expected only the configured session pooler on port 5432')


def safe(value):
    value = value.replace(URL, '[REDACTED_URL]')
    for secret in (PARSED.password, unquote(PARSED.password or '')):
        if secret:
            value = value.replace(secret, '[REDACTED_PASSWORD]')
    return re.sub(r'postgres(?:ql)?://\S+', '[REDACTED_URL]', value)


def run(args, env=None):
    result = subprocess.run(args, cwd=ROOT, capture_output=True, text=True,
                            encoding='utf-8', errors='replace', env=env)
    print(safe(result.stdout + result.stderr))
    if result.returncode:
        raise SystemExit(result.returncode)


action = sys.argv[1]
if action == 'backup':
    destination = ROOT / 'supabase/backups'
    destination.mkdir(exist_ok=True)
    env = dict(os.environ, PGHOST=PARSED.hostname, PGPORT=str(PARSED.port),
               PGDATABASE=PARSED.path.lstrip('/'), PGUSER=unquote(PARSED.username),
               PGPASSWORD=unquote(PARSED.password), PGSSLMODE='verify-full',
               PGSSLROOTCERT=str(ROOT / 'supabase/tests/concurrency/supabase-ca.crt'),
               PGCONNECT_TIMEOUT='20', PGGSSENCMODE='disable')
    executable = str(Path(os.environ['PG_PORTABLE_BIN']) / 'pg_dump.exe')
    for name, flags in [('pre-target-schema.sql', ['--schema-only']),
                        ('pre-target-data.sql', ['--data-only'])]:
        target = destination / name
        if target.exists() and target.stat().st_size:
            raise SystemExit('Refusing to overwrite existing nonempty backup: ' + name)
        run([executable, '--no-owner', '--no-privileges', '-f', str(target)] + flags, env)
        if not target.exists() or not target.stat().st_size:
            raise SystemExit('Empty backup: ' + name)
        print(name, 'verified nonempty:', target.stat().st_size, 'bytes')
else:
    commands = {
        'dry-run': ['db', 'push', '--dry-run'],
        'push': ['db', 'push', '--yes'],
        'test': ['test', 'db'],
        'lint': ['db', 'lint', '--level', 'warning'],
    }
    run(['npx.cmd', '--yes', 'supabase@2.75.0'] + commands[action] + ['--db-url', URL])
