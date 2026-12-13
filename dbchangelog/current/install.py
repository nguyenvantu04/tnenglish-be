#!/usr/bin/env python3
"""One entry point for the current TNEnglish database and catalog media package.

Default: provision an isolated Docker SQL Server, install only into absent/empty
DBs, copy verified catalog assets. Never migrates, drops or resets an existing DB.
No .env file, pip packages or locally installed SQL Server tools are required for
the Docker route. --existing uses Microsoft sqlcmd and config.json instead.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import uuid
from pathlib import Path

HERE = Path(__file__).resolve().parent
# Repository installation deploys media into the backend. A copy of current/
# alone uses its own runtime/ directory; no sibling files are needed.
ROOT = HERE.parents[1] if HERE.parent.name == 'dbchangelog' else HERE / 'runtime'
DATABASES = {'tnenglish', 'tnenglish_auth', 'tnenglish_listening',
             'tnenglish_vocabulary', 'tnenglish_speaking', 'tnenglish_literacy'}


def read_json(path: Path):
    try:
        return json.loads(path.read_text(encoding='utf-8-sig'))
    except (OSError, UnicodeError, ValueError) as error:
        raise RuntimeError('Cannot read JSON package file: ' + str(path)) from error


def inside(root: Path, relative: str) -> Path:
    path = (root / relative).resolve()
    if not path.is_relative_to(root.resolve()) or path == root.resolve():
        raise RuntimeError('Unsafe package path: ' + relative)
    return path


def digest(path: Path) -> str:
    checksum = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            checksum.update(block)
    return checksum.hexdigest()


def checked(command, **kwargs):
    result = subprocess.run(command, **kwargs)
    if result.returncode:
        raise RuntimeError('Command failed: ' + str(command[0]) + '; no reset or retry against another database was attempted.')
    return result


def package_inventory(config):
    manifest_path = inside(HERE, config['package_manifest'])
    manifest = read_json(manifest_path)
    entries = manifest['databases']
    if {entry['database'] for entry in entries} != DATABASES or len(entries) != 6:
        raise RuntimeError('Package must contain exactly the six current service databases')
    for entry in entries:
        path = inside(HERE, entry['sql'])
        if path.suffix != '.sql' or digest(path) != entry['sha256']:
            raise RuntimeError('SQL file/hash mismatch: ' + entry['database'])
    media_path = inside(HERE, manifest['media_manifest'])
    if digest(media_path) != manifest['media_manifest_sha256']:
        raise RuntimeError('Media manifest hash mismatch')
    media = read_json(media_path)
    if media['package_id'] != manifest['package_id']:
        raise RuntimeError('Media and SQL package IDs differ')
    destinations = {}
    for asset in media['assets']:
        source = inside(HERE, asset['file'])
        target = inside(ROOT, asset['deploy_path'])
        allowed = target.is_relative_to(ROOT / 'uploads') or target.is_relative_to(ROOT / 'private-media/practice-content')
        if not allowed:
            raise RuntimeError('Invalid catalog media destination')
        if target in destinations and destinations[target] != asset['sha256']:
            raise RuntimeError('Colliding media paths have different hashes')
        destinations[target] = asset['sha256']
        if source.stat().st_size != asset['bytes'] or digest(source) != asset['sha256']:
            raise RuntimeError('Catalog media file/hash mismatch: ' + asset['deploy_path'])
        if target.exists() and (not target.is_file() or digest(target) != asset['sha256']):
            raise RuntimeError('Existing media differs; refusing to overwrite: ' + asset['deploy_path'])
    print(f"Package {manifest['package_id']}: 6 databases, {len(media['assets'])} verified catalog media destinations.")
    print(f"External media references: {len(media.get('external_urls', []))}; internet access required, not an offline availability guarantee.")
    return manifest, media


class Database:
    def __init__(self, config, docker):
        self.config = config
        self.docker = docker
        self.container = config['docker_container']
        self.base = ['sqlcmd', '-S', config['server'], '-U', config['database_user'], '-C', '-b', '-l', '15', '-x']
        self.environment = os.environ.copy()
        # sqlcmd consumes the literal password from the checked-in config; callers
        # never have to configure an environment variable or pass a password argv.
        self.environment['SQLCMDPASSWORD'] = config['database_password']

    def run_file(self, path: Path, database='master', query=False):
        remote = '/var/opt/mssql/tnenglish-package-' + uuid.uuid4().hex
        with tempfile.TemporaryDirectory(prefix='tnenglish-sql-output-') as temp:
            output = Path(temp) / 'result.json'
            try:
                if self.docker:
                    checked(['docker', 'cp', str(path), self.container + ':' + remote + '.sql'], capture_output=True)
                    command = ['docker', 'exec', self.container, 'bash', '-c',
                               'export SQLCMDPASSWORD="$MSSQL_SA_PASSWORD"; exec /opt/mssql-tools18/bin/sqlcmd "$@"',
                               'sqlcmd', '-S', 'localhost', '-U', self.config['database_user'],
                               '-C', '-b', '-l', '15', '-x', '-d', database, '-i', remote + '.sql']
                else:
                    command = self.base + ['-d', database, '-i', str(path)]
                if query:
                    command += ['-u', '-y', '0', '-o', remote + '.json' if self.docker else str(output)]
                else:
                    command += ['-f', '65001']
                result = checked(command, env=self.environment, capture_output=True)
                if not query:
                    return result
                if self.docker:
                    checked(['docker', 'cp', self.container + ':' + remote + '.json', str(output)], capture_output=True)
                try:
                    raw = output.read_text(encoding='utf-16').lstrip('\ufeff')
                    return json.loads(''.join(raw.splitlines()) or '[]')
                except (OSError, UnicodeError, ValueError) as error:
                    raise RuntimeError('Cannot decode read-only database inventory') from error
            finally:
                if self.docker:
                    subprocess.run(['docker', 'exec', self.container, 'rm', '-f', remote + '.sql', remote + '.json'], capture_output=True)

    def read_records(self, statement: str, database='master'):
        with tempfile.TemporaryDirectory(prefix='tnenglish-install-read-') as temp:
            read_records = Path(temp) / 'query.sql'
            read_records.write_text('SET NOCOUNT ON;\n' + statement, encoding='utf-8-sig')
            return self.run_file(read_records, database, query=True)


def literal(value: str) -> str:
    return "N'" + value.replace("'", "''") + "'"


def preflight(sql: Database, manifest):
    state = {}
    dbs = {row['name']: row for row in sql.read_records('SELECT name,state_desc FROM sys.databases FOR JSON PATH;')}
    if any(name in dbs for name in ('tnenglish_dictation', 'tnenglish_shadowing', 'tnenglish_reading', 'tnenglish_writing')):
        raise RuntimeError('Legacy skill databases found. Use a new instance or an approved migration; clean install is not a migration.')
    for entry in manifest['databases']:
        name = entry['database']
        if name not in dbs:
            state[name] = 'NEW'
            continue
        if dbs[name]['state_desc'] != 'ONLINE':
            raise RuntimeError('Target is not ONLINE: ' + name)
        objects = sql.read_records("SELECT COUNT_BIG(*) AS n FROM sys.objects WHERE is_ms_shipped=0 AND type NOT IN ('S','IT') FOR JSON PATH;", name)[0]['n']
        if objects == 0:
            state[name] = 'EMPTY'
            continue
        marker = sql.read_records("SELECT COUNT_BIG(*) AS n FROM sys.tables WHERE schema_id=SCHEMA_ID(N'dbo') AND name=N'bootstrap_installation' FOR JSON PATH;", name)[0]['n']
        if marker:
            ready = sql.read_records('SELECT package_id,status FROM dbo.bootstrap_installation FOR JSON PATH;', name)
            if len(ready) == 1 and ready[0]['package_id'] == manifest['package_id'] and ready[0]['status'] == 'READY':
                state[name] = 'READY'
                continue
        raise RuntimeError('Target already contains data/schema or another package: ' + name + '. Nothing will be overwritten.')
    return state


def verify_new(sql: Database, entry, package_id):
    name = entry['database']
    ready = sql.read_records('SELECT package_id,status FROM dbo.bootstrap_installation FOR JSON PATH;', name)
    if ready != [{'package_id': package_id, 'status': 'READY'}]:
        raise RuntimeError('Installation marker mismatch: ' + name)
    actual = sql.read_records("SELECT SCHEMA_NAME(schema_id) AS [schema],name FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation' FOR JSON PATH;", name)
    expected = {(table['schema'], table['name']) for table in entry['tables']}
    if {(table['schema'], table['name']) for table in actual} != expected:
        raise RuntimeError('Installed table inventory mismatch: ' + name)
    for table in entry['tables']:
        schema, table_name = table['schema'], table['name']
        if not re.fullmatch(r'[a-z_][a-z_0-9]*', schema) or not re.fullmatch(r'[a-z_][a-z_0-9]*', table_name):
            raise RuntimeError('Invalid table identifier')
        # The immutable SQL snapshot already checked exact seed counts inside its
        # transaction. Recheck trusted constraints rather than reconstruct SQL
        # identifiers from a manifest or scan a DB after writers have started.
    constraints = sql.read_records("SELECT (SELECT COUNT_BIG(*) FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1)+(SELECT COUNT_BIG(*) FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1) AS n FOR JSON PATH;", name)
    if constraints[0]['n']:
        raise RuntimeError('Installed constraints are disabled/untrusted: ' + name)


def provision(config):
    if not shutil.which('docker'):
        raise RuntimeError('Docker Desktop/Engine is required. No database was changed.')
    checked(['docker', 'info', '--format', '{{.ServerVersion}}'], capture_output=True)
    container = config['docker_container']
    found = subprocess.run(['docker', 'container', 'inspect', container], capture_output=True)
    if found.returncode == 0:
        try:
            info = json.loads(found.stdout)[0]
        except (ValueError, IndexError, TypeError) as error:
            raise RuntimeError('Cannot inspect the existing package container') from error
        labels = info.get('Config', {}).get('Labels') or {}
        if labels.get('com.docker.compose.project') != config['docker_project']:
            raise RuntimeError('Container name is already used by another project; refusing to reuse it')
    else:
        with socket.socket() as sock:
            sock.settimeout(1)
            if sock.connect_ex((config['bind_address'], config['port'])) == 0:
                raise RuntimeError('Port already in use. Existing SQL Server was NOT touched. Edit config.json and compose.yml to select a free port, or explicitly choose --existing.')
    # An explicit empty env file prevents Compose from reading the repo .env.
    with tempfile.TemporaryDirectory(prefix='tnenglish-compose-') as temp:
        empty = Path(temp) / 'empty.env'
        empty.write_text('', encoding='utf-8')
        checked(['docker', 'compose', '--env-file', str(empty), '-p', config['docker_project'],
                 '-f', str(HERE / 'compose.yml'), 'up', '-d', '--wait',
                 '--wait-timeout', str(config['startup_timeout_seconds'])])


def copy_media(media):
    for asset in media['assets']:
        source, target = inside(HERE, asset['file']), inside(ROOT, asset['deploy_path'])
        if target.exists():
            continue  # all existing destinations were hash-checked before SQL writes
        target.parent.mkdir(parents=True, exist_ok=True)
        # Exclusive creation prevents accidental replacement by a concurrent run.
        try:
            with target.open('xb') as output, source.open('rb') as stream:
                shutil.copyfileobj(stream, output)
        except FileExistsError as error:
            if not target.is_file() or digest(target) != asset['sha256']:
                raise RuntimeError('Concurrent media destination differs; no overwrite') from error
        if digest(target) != asset['sha256']:
            raise RuntimeError('Copied catalog media hash mismatch: ' + asset['deploy_path'])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Check package files and hashes only; no DB/Docker connection')
    parser.add_argument('--existing', action='store_true', help='Use SQL server from config.json; still refuses any populated target')
    parser.add_argument('--media-only', action='store_true', help='Provision verified catalog assets only; no SQL connection')
    args = parser.parse_args()
    config = read_json(HERE / 'config.json')
    manifest, media = package_inventory(config)
    if args.check:
        print('STATIC INVENTORY ONLY. No SQL was executed; not installation acceptance.')
        return
    if args.media_only:
        copy_media(media)
        print('Catalog media provisioned. No database was connected or changed.')
        return
    if args.existing and not shutil.which('sqlcmd'):
        raise RuntimeError('--existing requires Microsoft sqlcmd')
    if not args.existing:
        provision(config)
    sql = Database(config, docker=not args.existing)
    states = preflight(sql, manifest)
    for entry in manifest['databases']:
        if states[entry['database']] == 'READY':
            print('SKIP READY ' + entry['database'] + ' (no reset/count check of a database already in use)')
            continue
        print('INSTALL ' + entry['database'])
        sql.run_file(inside(HERE, entry['sql']))
        verify_new(sql, entry, manifest['package_id'])
    copy_media(media)
    print('Database/catalog installation completed. Source data and existing learner files were not reset.')
    print('Connection settings: ' + str(HERE / 'config.json'))
    print('Runtime media root: ' + str(ROOT))
    print('External AI, OAuth and payment services are separate dependencies.')


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError, KeyError, TypeError) as error:
        print('STOP: ' + str(error), file=sys.stderr)
        sys.exit(1)
