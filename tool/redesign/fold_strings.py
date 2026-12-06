"""Fold the per-task string sidecars into assets/translation.json.

Usage: py -3.12 tool/redesign/fold_strings.py docs/v11-home/strings/new_tp.json [more.json ...]

A sidecar is {"key": {"en": "...", "ar": "..."}, "__edits__": {"key": {...}}}. New keys are appended before the
closing brace as one-line entries; "__edits__" replace the values of existing keys in place, so the diff shows only
the changed values. A new key that already exists is treated as an edit.
"""
import json
import sys

PATH = 'assets/translation.json'


def replace_value(src, key, lang, value):
    dec = json.JSONDecoder()
    i = src.index('"%s"' % key)
    j = src.index('"%s"' % lang, i)
    j = src.index('"', j + len(lang) + 2)
    _, end = dec.raw_decode(src, j)
    return src[:j] + json.dumps(value, ensure_ascii=False) + src[end:]


def main(files):
    src = open(PATH, encoding='utf-8').read()
    have = json.loads(src)
    added, edited = [], 0
    for f in files:
        side = json.load(open(f, encoding='utf-8'))
        edits = dict(side.pop('__edits__', {}))
        for k, v in side.items():
            if k.startswith('__'):
                continue
            if k in have:
                edits[k] = v
            else:
                added.append((k, v))
        for k, v in edits.items():
            if k not in have:
                added.append((k, v))
                continue
            for lang in ('en', 'ar'):
                if lang in v and v[lang] != have[k].get(lang):
                    src = replace_value(src, k, lang, v[lang])
                    edited += 1
    if added:
        tail = src.rstrip()
        assert tail.endswith('}')
        body = tail[:-1].rstrip()
        lines = ',\n'.join('  %s: %s' % (json.dumps(k, ensure_ascii=False),
                                         json.dumps({'en': v['en'], 'ar': v['ar']}, ensure_ascii=False))
                           for k, v in added)
        src = body + ',\n' + lines + '\n}\n'
    json.loads(src)
    open(PATH, 'w', encoding='utf-8', newline='').write(src)
    print('added %d, edited %d values' % (len(added), edited))


if __name__ == '__main__':
    main(sys.argv[1:])
