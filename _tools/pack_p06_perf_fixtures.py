"""Copy P06 performance fixtures into a portable, checksum-verified bundle.

Pass the resulting manifest.json to test_p06_vs_perf.py --fixtures. Keep the
manifest and its slots directory together when archiving or moving the bundle.
Fixture row metadata is preserved. Only the seed path becomes relative to the
new manifest. Checksums and signed snapshots are verified by the performance run.
"""
from __future__ import annotations

import argparse
from pathlib import Path
import shutil
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))

from test_p06_vs_perf import SAVE_FILES, load_fixtures, read_json, sha256, slot_hashes, write_json


def copy_slot(seed: Path, target: Path) -> dict[str, str]:
    target.mkdir(parents=True)
    if seed.is_file():
        before = {'save.json': sha256(seed)}
        shutil.copyfile(seed, target / 'save.json')
        after = {'save.json': sha256(seed)}
    else:
        before = slot_hashes(seed)
        for filename in SAVE_FILES:
            if filename in before:
                shutil.copyfile(seed / filename, target / filename)
        after = slot_hashes(seed)
    if before != after or before != slot_hashes(target):
        raise RuntimeError(f'Fixture changed while being copied: {seed}')
    return before


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--fixtures', type=Path, required=True, help='Source performance fixture manifest')
    parser.add_argument('--output', type=Path, required=True, help='New directory for the bundle')
    parser.add_argument('--include-source-paths', action='store_true',
                        help='Record original absolute seed paths as optional provenance')
    args = parser.parse_args()
    manifest = args.fixtures.resolve(strict=True)
    manifest_hash = sha256(manifest)
    fixtures = load_fixtures(manifest)
    original = read_json(manifest)
    original_rows = original['scenes'] if isinstance(original, dict) else original
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    rows = []
    files = {}
    paths = {}
    for fixture, original_row in zip(fixtures, original_rows, strict=True):
        name = fixture['id']
        location = Path('slots') / name
        seed = Path(fixture['seed'])
        files[name] = copy_slot(seed, output / location)
        rows.append({**original_row, 'seed': location.as_posix()})
        if args.include_source_paths:
            paths[name] = str(seed)
    if sha256(manifest) != manifest_hash:
        raise RuntimeError(f'Fixture manifest changed while being copied: {manifest}')
    metadata = {'version': 1, 'source_manifest_sha256': manifest_hash, 'files': files}
    if args.include_source_paths:
        metadata['source_paths'] = paths
    bundle = {**original, 'scenes': rows} if isinstance(original, dict) else {'scenes': rows}
    bundle['fixture_bundle'] = metadata
    target = output / 'manifest.json'
    write_json(target, bundle)
    print(target)


if __name__ == '__main__':
    main()
