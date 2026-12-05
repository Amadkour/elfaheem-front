#!/usr/bin/env python3
"""Keep Alfaheem's Saudi wording across a NextBrain sync (sync/translation_alfaheem.json).

Usage (run in every sync BEFORE apply_identity, with the old and new NextBrain refs):
    py -3.12 sync/seed_translation_overrides.py <old-ref> <new-ref> [--write]

For every key whose `ar` changed in assets/translation.json between the two refs:
  - no override yet: the OLD value is what Alfaheem showed, so it is written to the override file (with --write)
    and listed, so a NextBrain rewrite never silently replaces Alfaheem's wording;
  - an override exists: only a warning (the override still wins; review that the new base is not better).
Keys that only differ by the 21 name keys NextBrain/Alfaheem rename are old values after renaming, so a name key is skipped.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OVR = ROOT / 'sync' / 'translation_alfaheem.json'


def load(ref: str) -> dict:
    out = subprocess.run(['git', 'show', f'{ref}:assets/translation.json'], cwd=ROOT, capture_output=True, check=True).stdout
    return json.loads(out.decode('utf-8'))


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    if len(args) != 2:
        print(__doc__)
        return 2
    old, new = load(args[0]), load(args[1])
    ovr = json.loads(OVR.read_text(encoding='utf-8')) if OVR.exists() else {}
    seeded, warned = [], []
    for k, v in new.items():
        o = old.get(k)
        if not isinstance(v, dict) or not isinstance(o, dict) or o.get('ar') == v.get('ar'):  # skips __comment_* lines
            continue
        if any(n in (o.get('ar') or '') for n in ('NextBrain', 'نكست برين')):
            continue  # a name key: the identity step renames it
        if k in ovr:
            warned.append(k)
        else:
            seeded.append(k)
            ovr[k] = {'ar': o['ar'], 'base_ar': v['ar']}
    for k in warned:
        print(f'WARN {k}: NextBrain changed its wording; the Saudi override stays ({new[k]["ar"]!r} upstream)')
    for k in seeded:
        print(f'seed {k}: kept {old[k]["ar"]!r} (upstream now {new[k]["ar"]!r})')
    if '--write' in sys.argv and seeded:
        OVR.write_text(json.dumps(ovr, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'{len(seeded)} seeded, {len(warned)} warned')
    return 0


if __name__ == '__main__':
    sys.exit(main())
