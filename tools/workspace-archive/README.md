# Archived workspace tools

This folder preserves the six scripts previously stored in `C:\tnenglish\tools` when the local graduation-project workspace was retired. The scripts were copied without changing their contents; they were not executed during archival.

## Contents

- `gen_seed_sql.js`: generates vocabulary seed SQL from a supplied harvest JSON file.
- `select_balanced_vocab.js`: selects a balanced number of words from a supplied dataset.
- `sila_export.py`: exports JSON endpoints accessible to the operator's own S English account.
- `sila_vocab_harvest.js`: historical account-authorized vocabulary export using an external client WASM module.
- `vocab_open/build_open_dataset.py`: combines separately obtained dictionary, word-list and pronunciation data.
- `vocab_open/fill_images.py`: looks up image metadata on Wikimedia Commons for a supplied dataset.

## Archival limitations

These are historical source files, not a supported installation or bootstrap command. Some paths still assume the former workspace layout, including a sibling `be-tnenglish` directory, or refer to the original machine's temporary directory. Review and override paths before use. Do not execute scripts merely to verify this archive: some perform network requests or write output files.

No access tokens, credentials, harvested vocabulary JSON, downloaded WASM, dictionaries, cached responses, images or raw third-party archives are included. Inputs must be obtained separately with the necessary permissions. A script's presence does not grant rights to collect or redistribute third-party content; follow the source service's terms and each dataset's license and attribution requirements.

Any generated database SQL belongs in the backend `dbchangelog/` workflow and must not overwrite an existing migration. This archive did not modify a database or the Docker bootstrap.
