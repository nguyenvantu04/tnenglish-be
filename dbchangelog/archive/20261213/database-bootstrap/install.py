#!/usr/bin/env python3
"""Install the versioned TNEnglish clean database package using Microsoft sqlcmd.

No Python dependencies. Does not export data, drop databases, apply historical
migrations, or accept passwords on the command line.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
REPO = HERE.parent


def digest(file: Path) -> str:
    h = hashlib.sha256()
    with file.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def read_json(file: Path):
    try:
        return json.loads(file.read_text(encoding='utf-8-sig'))
    except (OSError, UnicodeError, ValueError) as error:
        raise RuntimeError('Cannot read JSON: ' + str(file)) from error


def safe_path(root: Path, relative: str) -> Path:
    path = (root / relative).resolve()
    if not path.is_relative_to(root.resolve()) or path == root.resolve():
        raise RuntimeError('Unsafe package path: ' + relative)
    return path


def literal(value: str) -> str:
    return "N'" + value.replace("'", "''") + "'"


def fingerprint(rows) -> str:
    # sqlcmd/platform text I/O may turn literal LF inside multiline SQL strings
    # into CRLF. Treat only that line-ending pair as equivalent; preserve all
    # other text, spaces, values and fields exactly. File hashes remain byte-exact.
    portable = [{k: v.replace('\r\n', '\n') if isinstance(v, str) else v for k, v in row.items()} for row in rows]
    canonical = sorted(json.dumps(r, ensure_ascii=False, sort_keys=True, separators=(',', ':')) for r in portable)
    return hashlib.sha256('\n'.join(canonical).encode('utf-8')).hexdigest()


class Sql:
    def __init__(self, args):
        binary = shutil.which('sqlcmd')
        if not binary:
            raise RuntimeError('Microsoft sqlcmd is required; see README.md.')
        self.base = [binary, '-S', args.server, '-C', '-b', '-l', '15', '-r', '1', '-x']
        if args.user:
            if not os.environ.get('SQLCMDPASSWORD'):
                raise RuntimeError('SQL authentication requires SQLCMDPASSWORD in the environment (never -P).')
            self.base += ['-U', args.user]
        else:
            self.base += ['-E']

    def query(self, db: str, statement: str):
        with tempfile.TemporaryDirectory(prefix='tnenglish-bootstrap-query-') as td:
            source, out = Path(td) / 'query.sql', Path(td) / 'query.json'
            source.write_text('SET NOCOUNT ON;\n' + statement, encoding='utf-8-sig')
            result = subprocess.run(self.base + ['-d', db, '-u', '-y', '0', '-i', str(source), '-o', str(out)], capture_output=True)
            if result.returncode:
                # Avoid printing SQL statements or server-side payloads from personal/configuration tables.
                raise RuntimeError('SQL read failed for ' + db + '; check connectivity and SELECT permission.')
            try:
                raw = ''.join(out.read_text(encoding='utf-16').splitlines())
                return json.loads(raw or '[]')
            except (OSError, UnicodeError, ValueError) as error:
                raise RuntimeError('Invalid sqlcmd JSON result for ' + db) from error

    def install(self, db: str, sql_file: Path, token: str):
        text = sql_file.read_text(encoding='utf-8-sig')
        if token not in text:
            raise RuntimeError('Missing database placeholder')
        with tempfile.TemporaryDirectory(prefix='tnenglish-bootstrap-install-') as td:
            source = Path(td) / 'install.sql'
            source.write_text(text.replace(token, db), encoding='utf-8-sig')
            result = subprocess.run(self.base + ['-d', 'master', '-f', '65001', '-i', str(source)])
            if result.returncode:
                raise RuntimeError('Installation stopped at ' + db + '. No existing database was overwritten. A newly created INSTALLING database may remain; review README recovery instructions.')


def check_assets(manifest, uploads_root: Path, skip_media: bool):
    for db in manifest['databases']:
        path = safe_path(REPO, db['sql'])
        if not path.is_file() or digest(path) != db['sha256']:
            raise RuntimeError('SQL file missing or modified: ' + db['sql'])
    for asset in manifest['media']:
        src = safe_path(HERE, asset['file'])
        if not src.is_file() or src.stat().st_size != asset['bytes'] or digest(src) != asset['sha256']:
            raise RuntimeError('Packaged media missing or modified: ' + asset['file'])
        if not skip_media:
            dst = safe_path(uploads_root, asset['target'])
            if dst.exists() and (not dst.is_file() or digest(dst) != asset['sha256']):
                raise RuntimeError('Existing upload differs; refusing to overwrite: ' + str(dst))


def verify(sql: Sql, db: str, entry, package: str):
    marker = sql.query(db, 'SELECT package_id,source_database,status FROM dbo.bootstrap_installation FOR JSON PATH;')
    if marker != [{'package_id': package, 'source_database': entry['source_database'], 'status': 'READY'}]:
        raise RuntimeError('Installation marker is not READY or belongs to another package: ' + db)
    actual_tables = sql.query(db, "SELECT name FROM sys.tables WHERE is_ms_shipped=0 AND name<>N'bootstrap_installation' ORDER BY name FOR JSON PATH;")
    expected_tables = sorted(t['name'] for t in entry['tables'])
    if [t['name'] for t in actual_tables] != expected_tables:
        raise RuntimeError('Table inventory differs: ' + db)
    actual_columns = sql.query(db, "SELECT t.name AS table_name,c.name,c.column_id,ty.name AS type_name,c.max_length,c.precision,c.scale,c.is_nullable,c.is_identity,c.is_computed,dc.definition AS default_definition FROM sys.tables t JOIN sys.columns c ON c.object_id=t.object_id JOIN sys.types ty ON ty.user_type_id=c.user_type_id LEFT JOIN sys.default_constraints dc ON dc.object_id=c.default_object_id WHERE t.is_ms_shipped=0 AND t.name<>N'bootstrap_installation' ORDER BY t.name,c.column_id FOR JSON PATH,INCLUDE_NULL_VALUES;")
    expected_columns = [c for t in entry['tables'] for c in t['columns']]
    # sys.columns.column_id retains gaps after historic DROP COLUMN operations.
    # A clean CREATE TABLE has contiguous IDs; compare logical column order and
    # every definition field, not those source-database internal identifiers.
    logical_actual = [{k: v for k, v in c.items() if k != 'column_id'} for c in actual_columns]
    logical_expected = [{k: v for k, v in c.items() if k != 'column_id'} for c in expected_columns]
    if logical_actual != logical_expected:
        raise RuntimeError('Column/type/nullability/identity/default inventory differs: ' + db)
    counts = {}
    for table in entry['tables']:
        name = table['name']
        if not re.fullmatch(r'[a-zA-Z0-9_]+', name):
            raise RuntimeError('Unsafe manifest table name')
        count = sql.query(db, f'SELECT COUNT_BIG(*) AS n FROM dbo.[{name}] FOR JSON PATH;')[0]['n']
        counts[name] = count
        if count != table['rows']:
            raise RuntimeError(f'Snapshot row count differs: {db}.{name}; expected {table["rows"]}, found {count}. No data will be reset. Existing application use can legitimately change this snapshot.')
        if count:
            wrapped = sql.query(db, f"SELECT COALESCE((SELECT * FROM dbo.[{name}] FOR JSON PATH,INCLUDE_NULL_VALUES),N'[]') AS rows_json FOR JSON PATH;")
            try:
                rows = json.loads(wrapped[0]['rows_json'])
            except (IndexError, KeyError, ValueError) as error:
                raise RuntimeError('Invalid catalog JSON for ' + db + '.' + name) from error
            if fingerprint(rows) != table['seed_sha256']:
                raise RuntimeError('Catalog content differs from clean snapshot: ' + db + '.' + name + '. No content was overwritten.')
    # Detailed FK definitions/actions/column order are checked by
    # verify_schema_details, with only SQL-generated names normalized.
    invalid = sql.query(db, "SELECT name FROM sys.foreign_keys WHERE is_disabled=1 OR is_not_trusted=1 UNION ALL SELECT name FROM sys.check_constraints WHERE is_disabled=1 OR is_not_trusted=1 FOR JSON PATH;")
    if invalid:
        raise RuntimeError('Disabled/untrusted constraints found: ' + db)
    if entry['suffix'] == 'vocabulary':
        duplicates = sql.query(db, 'SELECT word_set_id,LOWER(LTRIM(RTRIM(word))) AS word_key,COUNT_BIG(*) AS n FROM dbo.vocabularies GROUP BY word_set_id,LOWER(LTRIM(RTRIM(word))) HAVING COUNT_BIG(*)>1 FOR JSON PATH;')
        if duplicates:
            raise RuntimeError('Duplicate words within a unit found')
    return counts


def verify_schema_details(sql: Sql, db: str, entry, manifest):
    collation = sql.query(db, "SELECT CONVERT(nvarchar(128),DATABASEPROPERTYEX(DB_NAME(),'Collation')) AS name FOR JSON PATH;")[0]['name']
    if collation != entry['collation']:
        raise RuntimeError('Database collation differs from package: ' + db)
    names = {t['name'] for t in entry['tables']}
    for kind, statement in manifest['schema_queries'].items():
        actual = [row for row in sql.query(db, statement) if row['table_name'] in names]
        expected = entry['schema_checks'][kind]
        # SQL Server assigns fresh names to unnamed PK/UNIQUE/FK/CHECK constraints.
        # Compare full definitions for those; keep explicitly assigned names exact.
        def portable(rows):
            return [{k: v for k, v in row.items() if not (k == 'name' and row.get('is_system_named'))} for row in rows]
        if fingerprint(portable(actual)) != fingerprint(portable(expected)):
            raise RuntimeError('Schema ' + kind + ' differs from package: ' + db)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--server', default='localhost', help='SQL Server host[,port] or instance')
    parser.add_argument('--user', help='SQL login; password only from SQLCMDPASSWORD. Default: Windows integrated authentication.')
    parser.add_argument('--prefix', default='tnenglish', help='Database prefix (default app names: tnenglish). Use a distinct prefix for a scratch installation.')
    parser.add_argument('--verify-only', action='store_true', help='Read-only comparison with the original clean snapshot; does not recreate/reset any data.')
    parser.add_argument('--uploads-root', type=Path, default=REPO / 'uploads', help='Shared app uploads directory. Scratch runs should use a separate directory.')
    parser.add_argument('--skip-media', action='store_true', help='Explicitly skip copying lesson media (app playback will need a separately configured uploads directory).')
    args = parser.parse_args()
    if not re.fullmatch(r'tnenglish(?:_[A-Za-z0-9]+)*', args.prefix) or len(args.prefix) > 95:
        raise RuntimeError('Prefix must start with tnenglish and contain only underscore-separated ASCII letters/digits; maximum 95 characters.')
    manifest = read_json(HERE / 'manifest.json')
    uploads_root = args.uploads_root.resolve()
    check_assets(manifest, uploads_root, args.skip_media)
    sql = Sql(args)
    server = sql.query('master', "SELECT CONVERT(int,SERVERPROPERTY('ProductMajorVersion')) AS major,CONVERT(int,SERVERPROPERTY('EngineEdition')) AS edition FOR JSON PATH;")[0]
    if server['major'] < manifest['minimum_sql_server_major'] or server['edition'] not in (2, 3, 4):
        raise RuntimeError('This package requires SQL Server 2022+ (Developer, Express, Standard or Enterprise), not Azure SQL Database.')
    entries = [(args.prefix + ('_' + e['suffix'] if e['suffix'] else ''), e) for e in manifest['databases']]
    # Preflight every target before any write; refuse all unrecognized pre-existing databases.
    states = {}
    results = {}
    for db, entry in entries:
        exists = sql.query('master', 'SELECT DB_ID(' + literal(db) + ') AS id FOR JSON PATH,INCLUDE_NULL_VALUES;')[0]['id'] is not None
        states[db] = exists
        if exists:
            marker_exists = sql.query(db, "SELECT CASE WHEN OBJECT_ID(N'dbo.bootstrap_installation',N'U') IS NULL THEN 0 ELSE 1 END AS n FOR JSON PATH;")[0]['n']
            if not marker_exists:
                raise RuntimeError('Refusing existing unrecognized database: ' + db + '. Use a new prefix/server; this installer is not an upgrade tool.')
            results[db] = verify(sql, db, entry, manifest['package_id'])
            verify_schema_details(sql, db, entry, manifest)
        elif args.verify_only:
            raise RuntimeError('Cannot verify missing database: ' + db)
    for db, entry in entries:
        if not args.verify_only and not states[db]:
            print('Installing ' + db, flush=True)
            sql.install(db, safe_path(REPO, entry['sql']), manifest['database_token'])
            results[db] = verify(sql, db, entry, manifest['package_id'])
            verify_schema_details(sql, db, entry, manifest)
        print('Verified snapshot: ' + db, flush=True)
    if not args.skip_media:
        for asset in manifest['media']:
            dst = safe_path(uploads_root, asset['target'])
            if args.verify_only:
                if not dst.is_file() or digest(dst) != asset['sha256']:
                    raise RuntimeError('Installed media is missing or differs: ' + str(dst))
            elif not dst.exists():
                dst.parent.mkdir(parents=True, exist_ok=True)
                # Exclusive create: never overwrite a concurrently created upload.
                with safe_path(HERE, asset['file']).open('rb') as src, dst.open('xb') as output:
                    shutil.copyfileobj(src, output)
                if digest(dst) != asset['sha256']:
                    raise RuntimeError('Copied media hash mismatch: ' + str(dst))
    print(json.dumps({'package': manifest['package_id'], 'mode': 'verify-only' if args.verify_only else 'install',
                      'databases': results, 'media_files': 0 if args.skip_media else len(manifest['media']),
                      'uploads_root': str(uploads_root)}, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError, KeyError, IndexError) as error:
        print('ERROR: ' + str(error), file=sys.stderr)
        raise SystemExit(1)
