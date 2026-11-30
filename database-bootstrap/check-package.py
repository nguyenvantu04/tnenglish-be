#!/usr/bin/env python3
"""Read-only static inventory/hash check. Does not connect to SQL or run bootstrap/tests."""
import argparse
import hashlib
import json
from pathlib import Path
import re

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
    expected = {'tnenglish', *(f'tnenglish_{s}' for s in ('auth', 'dictation', 'shadowing', 'vocabulary', 'speaking', 'reading', 'writing'))}
    if {e['database'] for e in entries} != expected or len(entries) != 8:
        raise RuntimeError('Snapshot must contain exactly eight databases')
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
        inserts = re.findall(r'^INSERT dbo\.\[([^\]]+)\]', text, re.MULTILINE)
        counts = {name: inserts.count(name) for name in set(inserts)}
        for table in entry['tables']:
            name = table['name']
            if counts.get(name, 0) != table['rows']:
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
