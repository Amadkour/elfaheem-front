"""Merge tool/sr_strings/*.json into assets/translation.json.

New keys are appended as one line each (the file's own style, CRLF); a key that
already exists with a different value, or one without en/ar, fails the run.
overrides.json replaces the value of existing keys in place.
Run: python tool/sr_merge_strings.py
"""
import glob, json, os, re, sys

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
target = os.path.join(root, 'assets', 'translation.json')
raw = open(target, 'rb').read().decode('utf-8')
nl = '\r\n' if '\r\n' in raw else '\n'
data = json.loads(raw)
lines = raw.split(nl)

def line_of(v):
    return json.dumps(v, ensure_ascii=False)

def check(k, v, src):
    if not isinstance(v, dict) or not v.get('en') or not v.get('ar'):
        sys.exit(f'{src}: {k} needs non-empty en and ar')

adds, overrides, errors = {}, {}, []
for path in sorted(glob.glob(os.path.join(root, 'tool', 'sr_strings', '*.json'))):
    name = os.path.basename(path)
    part = json.load(open(path, encoding='utf-8'))
    for k, v in part.items():
        check(k, v, name)
        if name == 'overrides.json':
            overrides[k] = v
        elif k in data and data[k] != v:
            errors.append(f'{name}: {k} differs from the existing value')
        elif k in adds and adds[k] != v:
            errors.append(f'{name}: {k} duplicated with another value')
        elif k not in data:
            adds[k] = v
if errors:
    sys.exit('\n'.join(errors))

# overrides: replace the key's line in place (or add when new)
for k, v in overrides.items():
    pat = re.compile(r'^  ' + re.escape(json.dumps(k)) + r': ')
    idx = [i for i, l in enumerate(lines) if pat.match(l)]
    new = f'  {json.dumps(k)}: {line_of(v)}'
    if idx:
        lines[idx[0]] = new + (',' if lines[idx[0]].endswith(',') else '')
    else:
        adds[k] = v
    data[k] = v

if adds:
    end = max(i for i, l in enumerate(lines) if l.strip() == '}')
    last = end - 1
    while not lines[last].strip():
        last -= 1
    if not lines[last].endswith(','):
        lines[last] += ','
    new = [f'  {json.dumps(k)}: {line_of(v)}' for k, v in adds.items()]
    lines[end:end] = [l + ',' for l in new[:-1]] + [new[-1]]
out = nl.join(lines)
json.loads(out)
open(target, 'wb').write(out.encode('utf-8'))
print(f'added {len(adds)}, overridden {len(overrides)}')
