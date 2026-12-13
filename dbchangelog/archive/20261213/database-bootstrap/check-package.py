#!/usr/bin/env python3
"""Read-only static inventory/hash check. Does not connect to SQL or run bootstrap/tests."""
import argparse
import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('manifest', type=Path)
    args = parser.parse_args()
    try:
        manifest = json.loads(args.manifest.read_text(encoding='utf-8-sig'))
    except (OSError, UnicodeError, ValueError) as error:
        raise RuntimeError('Cannot read bootstrap manifest') from error
    entries = manifest['databases']
    legacy = {'tnenglish', *(f'tnenglish_{s}' for s in ('auth', 'dictation', 'shadowing', 'vocabulary', 'speaking', 'reading', 'writing'))}
    current = {'tnenglish', *(f'tnenglish_{s}' for s in ('auth', 'listening', 'vocabulary', 'speaking', 'literacy'))}
    actual = {e['database'] for e in entries}
    if actual not in (current, legacy) or len(entries) != len(actual):
        raise RuntimeError('Snapshot must contain six service-owned or eight legacy databases exactly')
    tables = rows = columns = 0
    for entry in entries:
        path = (ROOT / entry['sql']).resolve()
        if not path.is_relative_to(ROOT) or path.suffix != '.sql':
            raise RuntimeError('Unsafe SQL path')
        raw = path.read_bytes()
        if hashlib.sha256(raw).hexdigest() != entry['sha256']:
            raise RuntimeError('SQL hash differs: ' + entry['database'])
        text = raw.decode('utf-8-sig')
        if 'WITH CHECK CHECK CONSTRAINT ALL' not in text or 'BEGIN TRANSACTION' not in text or 'COMMIT TRANSACTION' not in text:
            raise RuntimeError('Missing transactional constraint verification')
        # Match only first line of INSERT, not text/SQL examples inside a lesson string.
        inserts = re.findall(r'^INSERT (?:\[([^\]]+)\]|([a-z]+))\.\[([^\]]+)\]', text, re.MULTILINE)
        counts = {}
        for bracketed, plain, name in inserts:
            key = (bracketed or plain, name)
            counts[key] = counts.get(key, 0) + 1
        seen = set()
        schemas = {'tnenglish_listening': {'dictation', 'shadowing'},
                   'tnenglish_literacy': {'reading', 'writing'}}.get(entry['database'], {'dbo'})
        for table in entry['tables']:
            name = table['name']
            schema = table.get('schema', 'dbo')
            if schema not in schemas or (schema, name) in seen:
                raise RuntimeError('Invalid schema ownership or duplicate table: ' + entry['database'])
            seen.add((schema, name))
            if counts.get((schema, name), 0) != table['rows']:
                raise RuntimeError('Manifest/INSERT count differs: ' + entry['database'] + '.' + name)
            if table['mode'] == 'EMPTY' and table['rows']:
                raise RuntimeError('Private table has seed rows: ' + name)
            if re.search(r'^(zz_|classification_migration_|level_migration_|vocab_import_|vocab_completion_)|_backup', name):
                raise RuntimeError('Historic backup schema exported: ' + name)
            tables += 1
            rows += table['rows']
            columns += len(table['columns'])
        print(f"{entry['database']}: {len(entry['tables'])} tables, {sum(t['rows'] for t in entry['tables'])} seed rows, SHA256 matches")
    print(f'STATIC ONLY: {tables} tables / {columns} columns / {rows} seed rows; SQL was NOT executed.')


if __name__ == '__main__':
    main()
