#!/usr/bin/env python3
"""The identity gate: fails (exit 1) when NextBrain's identity is still in the Alfaheem tree.

  1. text: NextBrain / نكست برين / nextbrain.site / com.doubley.nextbrain / nextbrain-2y / "مركز الفهيم" outside
     the allow-list (sync/check_allow.txt: `path-regex<TAB>line-regex<TAB>reason`);
  2. NextBrain's certificate pin and App Links fingerprint (they must never ship), and any Firebase id of NextBrain's
     nextbrain-2y or the old elfaheem project (A-006); the kept Firebase files must name FIREBASE_PROJECT_ID;
  3. images: every tracked image outside test/ and docs/ must be in sync/keep_paths.txt or sync/brand_assets.txt,
     and none of those may still be byte-identical to NextBrain's file at the same path (remote `nextbrain`);
  4. Alfaheem's hooks in shared files (sync/hooks.py; none in use since A-007 became NextBrain's D-949) are all in
     place, and the landing has no fixed upstream colour left (every one is a variable the live theme sets);
  5. the redesign kit palette (A-008): none of upstream's brand-role colours (tool/redesign/kit_palette.py) is left in
     the palette files, and the Alfaheem palette (sync/kit_palette_alfaheem.py) has no pair under its floor.

Usage: py -3.12 sync/check_identity.py [--ref nextbrain/production] [--verbose]
"""
from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hooks import landing_leftovers, missing_hooks  # noqa: E402  (sync/hooks.py)

ROOT = Path(__file__).resolve().parent.parent
VERBOSE = '--verbose' in sys.argv
REF = sys.argv[sys.argv.index('--ref') + 1] if '--ref' in sys.argv else 'nextbrain/production'

PATTERN = re.compile(r'NextBrain|نكست برين|(?i:nextbrain\.site)|com\.doubley\.nextbrain|nextbrain-2y|nextbrain\.2y@|مركز الفهيم')
FORBIDDEN = {
    '5sI/tocMhHnqTPDXhhj4nfWavN+crxuYvDX13koLqDM=': "NextBrain's SPKI pin (nextbrain.site)",
    '93d682e09f1a3f195d50f3ed70e80c4c45206e527f332d7bd36ea03045141402': "NextBrain's legacy certificate pin",
    '74:2C:D5:76:FF:D6:47:DC:57:A1:2D:6A:5F:EC:65:9F:43:2E:4F:08:97:EF:7B:C1:36:31:25:C5:04:11:48:A2':
        "NextBrain's Android signing fingerprint",
}
# Firebase ids that must never ship (A-006): NextBrain's nextbrain-2y (project number 647242717565) and the old
# elfaheem project (520907928286), plus NextBrain's web-push key. Matched outside test/ and docs/ (except docs/guides).
FIREBASE_FORBIDDEN = [
    (re.compile(r'\b(647242717565|520907928286)\b'), "a Firebase id of nextbrain-2y / the old elfaheem project"),
    (re.compile(r'elfaheem\.(firebaseapp\.com|firebasestorage\.app|appspot\.com|firebaseio\.com)'),
     'the old elfaheem Firebase project'),
    (re.compile(r"""(project_?[Ii][Dd]|"default")["']?\s*:\s*["']elfaheem["']|<string>elfaheem</string>"""),
     'the old elfaheem Firebase project'),
    (re.compile(r'BMbmlTUe7ISZTKD-qlNpxHGOZiS4TQ4_OAUi4_pAIjtHB2iQCIICTh0j6vVdZylU3mTbgYPMKdElK55jACSqAR0'),
     "NextBrain's web-push (VAPID) key"),
]
# The kept Firebase files (sync/keep_paths.txt) must belong to Alfaheem's project.
FIREBASE_FILES = ['.firebaserc', 'android/app/google-services.json', 'ios/Runner/GoogleService-Info.plist',
                  'macos/Runner/GoogleService-Info.plist', 'lib/firebase_options.dart', 'web/firebase-messaging-sw.js',
                  'firebase.json']
IMAGE = re.compile(r'\.(png|jpe?g|webp|ico|gif|svg)$', re.I)
SKIP = re.compile(r'^(sync/|landing/node_modules/|build/)')


def git(*args: str) -> str:
    return subprocess.run(['git', *args], cwd=ROOT, capture_output=True, check=True).stdout.decode('utf-8', 'replace')


def files() -> list[str]:
    out = git('ls-files', '-z', '--cached', '--others', '--exclude-standard')
    return sorted({f for f in out.split('\0') if f and not SKIP.search(f) and (ROOT / f).is_file()})


def allow_rules() -> list[tuple[re.Pattern, re.Pattern, str]]:
    rules = []
    for line in (ROOT / 'sync/check_allow.txt').read_text(encoding='utf-8').splitlines():
        if not line.strip() or line.startswith('#'):
            continue
        parts = line.split('\t')
        if len(parts) < 3:
            raise SystemExit(f'check_allow.txt: need path-regex<TAB>line-regex<TAB>reason: {line!r}')
        rules.append((re.compile(parts[0]), re.compile(parts[1]), parts[2]))
    return rules


def listed(name: str) -> set[str]:
    out = set()
    for line in (ROOT / 'sync' / name).read_text(encoding='utf-8').splitlines():
        line = line.strip()
        if line and not line.startswith('#'):
            out.add(line)
    return out


def identity_env() -> dict[str, str]:
    out = {}
    for line in (ROOT / 'sync/identity.env').read_text(encoding='utf-8').splitlines():
        line = line.strip()
        if line and not line.startswith('#') and '=' in line:
            k, v = line.split('=', 1)
            out[k.strip()] = v.strip()
    return out


def firebase_files(bad: list[str]) -> None:
    env = identity_env()
    project = env.get('FIREBASE_PROJECT_ID', '')
    if not project:
        bad.append('sync/identity.env: FIREBASE_PROJECT_ID is missing')
        return
    for rel in FIREBASE_FILES:
        p = ROOT / rel
        if not p.is_file():
            bad.append(f'{rel}: missing (a Firebase file of {project})')
        elif project not in p.read_text(encoding='utf-8'):
            bad.append(f'{rel}: does not name the Firebase project {project}')
    vapid = env.get('FIREBASE_WEB_VAPID_KEY', '')
    svc = (ROOT / 'lib/features/messaging/notification/notification_service.dart').read_text(encoding='utf-8')
    if not re.search(r"static const webPushVapidKey =\s*'" + re.escape(vapid) + "'", svc):
        bad.append('notification_service.dart: webPushVapidKey is not FIREBASE_WEB_VAPID_KEY (run sync/apply_identity.py)')
    elif not vapid and 'webPushVapidKey.isEmpty' not in svc:
        bad.append('notification_service.dart: no guard for an empty VAPID key (run sync/apply_identity.py)')


def _read_lf(rel: str) -> str | None:
    p = ROOT / rel
    return p.read_bytes().decode('utf-8').replace(chr(13) + chr(10), chr(10)) if p.exists() else None


KIT_FILES = ['tool/redesign/kit_palette.json', 'lib/config/theme/kit_palette_defaults.dart',
             'lib/config/theme/app_theme.dart']


def kit_leftovers(bad: list[str]) -> None:
    """Upstream's brand roles (its logo palette) must not survive in the palette files (A-008)."""
    from kit_palette_alfaheem import U, build, under  # noqa: PLC0415
    ours = build()
    shared = {v for grp in ('accents', 'subjects', 'status') for v in _leaves(ours[grp])}
    up = U.build()['brand']
    # a brand role both products give the same design value (v11: the wood shelf) is shared, not a leftover
    shared |= {v for k, v in ours['brand'].items() if v and (up.get(k) or '').upper() == v.upper()}
    theirs = {v.lstrip('#').upper() for v in up.values() if v} - {v.lstrip('#').upper() for v in shared}
    theirs -= {'FFFFFF'}
    for rel in KIT_FILES:
        text = _read_lf(rel) or ''
        for n, line in enumerate(text.split(chr(10)), 1):
            for h in re.findall(r'(?:#|0x[0-9A-Fa-f]{2})([0-9A-Fa-f]{6})', line):
                if h.upper() in theirs:
                    bad.append(f'{rel}:{n}: an upstream brand colour #{h.upper()} (run sync/apply_identity.py, A-008)')
    for row in under(ours):
        bad.append('sync/kit_palette_alfaheem.py: %s: %s on %s = %.2f (< %s)' % row)


def _leaves(node) -> list[str]:
    if isinstance(node, dict):
        return [x for v in node.values() for x in _leaves(v)]
    return [node] if isinstance(node, str) and node.startswith('#') else []


def translation_override_keys(bad: list[str]) -> None:
    """A string override whose key no longer exists upstream is dead weight (or a typo)."""
    src = ROOT / 'sync' / 'translation_alfaheem.json'
    if not src.exists():
        return
    import json
    have = json.loads((ROOT / 'assets' / 'translation.json').read_text(encoding='utf-8'))
    for key, o in json.loads(src.read_text(encoding='utf-8')).items():
        if key not in have:
            bad.append(f'sync/translation_alfaheem.json: {key}: no such key in assets/translation.json')
        elif o.get('ar') and have[key].get('ar') != o['ar']:
            bad.append(f'assets/translation.json: {key}: the Saudi override is not applied (run sync/apply_identity.py)')


def inline_override_entries(bad: list[str]) -> None:
    """A-012: every inline Saudi override must be applied, and one whose NextBrain literal is gone is dead."""
    import json
    src = ROOT / 'sync' / 'inline_strings_alfaheem.json'
    if not src.exists():
        return
    for rel, pairs in json.loads(src.read_text(encoding='utf-8')).items():
        if rel.startswith('_'):
            continue
        p = ROOT / rel
        text = p.read_text(encoding='utf-8') if p.exists() else ''
        for nb, alf in pairs.items():
            if "'" + nb + "'" in text:
                bad.append(f'{rel}: the Saudi override for {nb!r} is not applied (run sync/apply_identity.py)')
            elif "'" + alf + "'" not in text:
                bad.append(f'sync/inline_strings_alfaheem.json: {rel}: {nb!r}: NextBrain no longer has this text')


def landing_tokens(bad: list[str]) -> None:
    """A-013: landing/src/styles/brand.css is Alfaheem's (keep-list), so a colour token NextBrain's landing starts using
    never arrives by sync. Every `var(--x)` the landing reads must be defined in its CSS or by theme-runtime.js;
    an undefined one silently falls back (dark text on the navy hero, see-through course cards)."""
    src = ROOT / 'landing' / 'src'
    if not src.is_dir():
        return
    used: dict[str, str] = {}
    defined: set[str] = set()
    for f in sorted(src.rglob('*')):
        if f.suffix not in ('.css', '.astro', '.js', '.ts') or not f.is_file():
            continue
        t = f.read_text(encoding='utf-8')
        for m in re.finditer(r'var\((--[a-z0-9-]+)\s*([,)])', t):
            if m.group(2) == ')':           # a var() with its own fallback is not a gap
                used.setdefault(m.group(1), f.relative_to(ROOT).as_posix())
        defined |= set(re.findall(r'(--[a-z0-9-]+)\s*:', t))
        defined |= set(re.findall(r"['\"](--[a-z0-9-]+)['\"]", t))
    for k, where in sorted(used.items()):
        if k not in defined:
            bad.append(f'{where}: the landing reads {k}, which no landing CSS defines (add it to landing/src/styles/brand.css, A-013)')


def main() -> int:
    rules = allow_rules()
    used = [0] * len(rules)
    bad: list[str] = []
    allowed = 0
    all_files = files()
    for rel in all_files:
        if IMAGE.search(rel) and not rel.endswith('.svg'):
            continue
        try:
            text = (ROOT / rel).read_bytes().decode('utf-8')
        except UnicodeDecodeError:
            continue
        for n, line in enumerate(text.splitlines(), 1):
            for needle, why in FORBIDDEN.items():
                if needle in line and not re.match(r'^(test/|docs/(?!guides/))', rel):  # test data, history
                    bad.append(f'{rel}:{n}: {why}')
            for rx, why in FIREBASE_FORBIDDEN:
                if rx.search(line) and not re.match(r'^(test/|docs/(?!guides/))', rel):
                    bad.append(f'{rel}:{n}: {why}')
            if not PATTERN.search(line):
                continue
            hit = next((i for i, (p, l, _) in enumerate(rules) if p.search(rel) and l.search(line)), None)
            if hit is None:
                bad.append(f'{rel}:{n}: {line.strip()[:160]}')
            else:
                used[hit] += 1
                allowed += 1

    firebase_files(bad)
    kit_leftovers(bad)
    translation_override_keys(bad)
    inline_override_entries(bad)
    bad.extend(missing_hooks(_read_lf))
    bad.extend(landing_leftovers(_read_lf, all_files))
    landing_tokens(bad)
    keep, brand = listed('keep_paths.txt'), listed('brand_assets.txt')
    images = [f for f in all_files if IMAGE.search(f) and not re.match(r'^(test|docs)/', f)]
    try:
        theirs = dict(line.split('\t', 1)[::-1] for line in git('ls-tree', '-r', REF).splitlines() if '\t' in line)
        theirs = {path: meta.split()[2] for path, meta in theirs.items()}
    except subprocess.CalledProcessError:
        theirs = {}
        print(f'(no {REF}: the byte-identical image check is skipped)')
    for f in images:
        if f not in keep and f not in brand:
            bad.append(f'{f}: an image in neither sync/keep_paths.txt nor sync/brand_assets.txt (a new NextBrain brand '
                       f'image? generate it from the Alfaheem logo, then list it)')
        elif f in theirs and git('hash-object', f).strip() == theirs[f]:
            bad.append(f"{f}: still NextBrain's image (byte-identical to {REF})")

    if VERBOSE:
        for (p, l, why), n in zip(rules, used):
            print(f'{n:5d}  {p.pattern}  {l.pattern}  ({why})')
    for (p, l, why), n in zip(rules, used):
        if n == 0:
            print(f'note: allow rule no longer needed: {p.pattern}\t{l.pattern}')
    for b in bad:
        print('FAIL', b)
    print(f'{len(bad)} problem(s); {allowed} allowed line(s); {len(images)} image(s) checked')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
