#!/usr/bin/env python3
"""Read catalog media references and package only referenced lesson assets.

Read-only SQL queries use Windows Authentication. No user uploads, credentials,
provider data or deleted catalog files are copied. External URLs are inventoried,
not silently downloaded or claimed to work offline.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import subprocess
import tempfile
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[2]


def query(server: str, database: str, statement: str):
    with tempfile.TemporaryDirectory(prefix='tnenglish-media-inventory-') as temp:
        source, output = Path(temp) / 'query.sql', Path(temp) / 'result.json'
        source.write_text('SET NOCOUNT ON;\n' + statement, encoding='utf-8-sig')
        result = subprocess.run(
            ['sqlcmd', '-S', server, '-E', '-d', database, '-C', '-b', '-l', '10',
             '-t', '60', '-u', '-y', '0', '-i', str(source), '-o', str(output)],
            capture_output=True,
        )
        if result.returncode:
            raise RuntimeError('Read-only media inventory failed: ' + database)
        try:
            return json.loads(''.join(output.read_text(encoding='utf-16').splitlines()) or '[]')
        except (OSError, UnicodeError, ValueError) as error:
            raise RuntimeError('Cannot read media inventory for ' + database) from error


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--server', default='localhost,1433')
    parser.add_argument('--snapshot', default='bootstrap_20261213_v9')
    args = parser.parse_args()
    if not re.fullmatch(r'bootstrap_20\d{6}_v\d+', args.snapshot):
        raise RuntimeError('Invalid immutable snapshot directory')
    snapshot = ROOT / 'dbchangelog' / args.snapshot
    manifest_path = snapshot / 'manifest.json'
    try:
        manifest = json.loads(manifest_path.read_text(encoding='utf-8-sig'))
    except (OSError, UnicodeError, ValueError) as error:
        raise RuntimeError('Cannot read snapshot manifest') from error
    media_path = snapshot / 'media-manifest.json'
    if media_path.exists():
        raise RuntimeError('Media manifest exists; create a new snapshot instead of overwriting')
    assets = {}
    external = set()

    def add(url, owner):
        if not isinstance(url, str) or not url.strip() or url.strip() == 'null':
            return
        url = url.strip()
        parsed = urlparse(url)
        if parsed.scheme in ('http', 'https'):
            if parsed.username or parsed.password or parsed.query or parsed.fragment:
                raise RuntimeError('External media URL has credentials/query/fragment; review before packaging')
            external.add(url)
            return
        if parsed.scheme or parsed.netloc or '\\' in url or '..' in Path(url).parts:
            raise RuntimeError('Unsafe catalog media reference')
        relative = url.lstrip('/')
        if relative.startswith('shadowing/catalog-media/'):
            deploy = 'uploads/shadowing/catalog/' + relative.removeprefix('shadowing/catalog-media/')
        elif relative.startswith(('dictation/', 'speaking/', 'wordlist-images/')):
            deploy = 'uploads/' + relative
        elif relative.startswith(('uploads/', 'private-media/practice-content/')):
            deploy = relative
        else:
            raise RuntimeError('Unknown local catalog media path: ' + relative)
        path = (ROOT / deploy).resolve()
        if not path.is_relative_to(ROOT) or not path.is_file():
            raise RuntimeError('Referenced catalog media missing: ' + deploy)
        entry = assets.setdefault(deploy, {
            'deploy_path': deploy, 'sha256': digest(path), 'bytes': path.stat().st_size,
            'references': [],
        })
        entry['references'].append(owner)

    lessons = query(args.server, 'tnenglish_listening', """
SELECT N'dictation' AS module,id,audio_url,thumbnail_url FROM dictation.dictation_lessons
UNION ALL SELECT N'shadowing',id,audio_url,thumbnail_url FROM shadowing.shadowing_lessons
FOR JSON PATH,INCLUDE_NULL_VALUES;
""")
    for row in lessons:
        for field in ('audio_url', 'thumbnail_url'):
            add(row.get(field), {'module': row['module'], 'lesson_id': row['id'], 'field': field})

    # Shared catalog versions refer to a separately stored immutable audio object.
    shared = query(args.server, 'tnenglish_listening', """
SELECT id,content_id,audio_sha256 FROM dictation.practice_content_versions
FOR JSON PATH,INCLUDE_NULL_VALUES;
""")
    for row in shared:
        content_id, checksum = str(row['content_id']), str(row['audio_sha256'])
        if not re.fullmatch(r'[0-9a-fA-F-]{36}', content_id) or not re.fullmatch(r'[0-9a-fA-F]{64}', checksum):
            raise RuntimeError('Unexpected shared catalog storage key')
        version_id = str(row['id'])
        if not re.fullmatch(r'[0-9a-fA-F-]{36}', version_id):
            raise RuntimeError('Unexpected shared catalog version ID')
        path = ROOT / 'private-media/practice-content' / version_id / 'full.mp3'
        if not path.is_file() or digest(path).lower() != checksum.lower():
            raise RuntimeError('Shared catalog audio is absent or has a different hash: ' + version_id)
        add(path.relative_to(ROOT).as_posix(), {'module': 'shared-practice', 'version_id': version_id})
        # JDBC/SQL UUID text and UUID.toString() can differ in case. Windows
        # hides this; Linux does not. Preserve both immutable lookup spellings.
        original = path.relative_to(ROOT).as_posix()
        alias = 'private-media/practice-content/' + version_id.lower() + '/full.mp3'
        if alias != original:
            assets[alias] = {**assets[original], 'deploy_path': alias,
                             'references': [{'module': 'shared-practice', 'version_id': version_id,
                                             'purpose': 'lowercase UUID filesystem compatibility'}]}

    vocab = query(args.server, 'tnenglish_vocabulary', """
SELECT DISTINCT url FROM (
 SELECT thumbnail_url AS url FROM dbo.vocabulary_sets
 UNION SELECT image_url FROM dbo.vocabularies
 UNION SELECT audio_url FROM dbo.vocabularies
 UNION SELECT audio_us_url FROM dbo.vocabularies
 UNION SELECT audio_uk_url FROM dbo.vocabularies
 UNION SELECT example_audio_url FROM dbo.vocabularies
) assets WHERE url IS NOT NULL FOR JSON PATH;
""")
    for row in vocab:
        add(row['url'], {'module': 'vocabulary'})

    storage = ROOT / 'dbchangelog/media/sha256'
    storage.mkdir(parents=True, exist_ok=True)
    for entry in assets.values():
        destination = storage / entry['sha256']
        if destination.exists() and digest(destination) != entry['sha256']:
            raise RuntimeError('Existing media blob has a different hash')
        if not destination.exists():
            shutil.copyfile(ROOT / entry['deploy_path'], destination)
        entry['file'] = destination.relative_to(ROOT).as_posix()
    result = {
        'package_id': manifest['package_id'],
        'policy': 'Only referenced catalog assets; no learner recordings or personal media. External media needs network access.',
        'permission': {
            'basis': 'Owner-authorized TNEnglish lesson use and private developer distribution; prior 2026-12-10 assertion retained.',
            'proof_document': 'Not supplied; no independent license verification or broader redistribution claim.',
        },
        'assets': sorted(assets.values(), key=lambda a: a['deploy_path']),
        'external_urls': sorted(external),
    }
    media_path.write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    manifest['media_manifest'] = media_path.relative_to(ROOT).as_posix()
    manifest['media_manifest_sha256'] = digest(media_path)
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f"Packaged {len(assets)} catalog destinations / {len({a['sha256'] for a in assets.values()})} unique files; {len(external)} external URLs inventoried.")
    print('No source database was modified. External URLs were not downloaded or verified.')


if __name__ == '__main__':
    main()
