#!/usr/bin/env python3
"""Audit the content pools of every game: the biggest question/word/card
collection each file ships, whatever way it is declared."""
import os
import re
import sys
import json

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AR = re.compile(r'[\u0600-\u06FF]')


def skip_string(src, i):
    q = src[i]
    i += 1
    while i < len(src):
        if src[i] == '\\':
            i += 2
            continue
        if src[i] == q:
            return i + 1
        i += 1
    return i


def elements(src, start):
    """Return (count, strings) for the collection literal at `start`."""
    open_ch = src[start]
    depth = 0
    count = 0
    strings = []
    seen = False
    i = start
    while i < len(src):
        c = src[i]
        if c in '\'"':
            j = skip_string(src, i)
            if depth == 1:
                strings.append(src[i + 1:j - 1])
                seen = True
            i = j
            continue
        if c == '/' and src[i:i + 2] == '//':
            i = src.find('\n', i)
            if i < 0:
                break
            continue
        if c in '[{(':
            depth += 1
        elif c in ']})':
            depth -= 1
            if depth == 0:
                return (count if seen else 0), strings
        elif c == ',' and depth == 1:
            count += 1
        elif not c.isspace():
            seen = True
        i += 1
    return 0, []


def scan(path):
    src = open(path, encoding='utf-8').read()
    best = []
    for i, c in enumerate(src):
        if c not in '[{':
            continue
        n, strings = elements(src, i)
        if n < 3:
            continue
        arabic = sum(1 for s in strings if AR.search(s))
        if arabic < max(2, len(strings) // 2):
            continue
        line = src.count('\n', 0, i) + 1
        head = src[max(0, i - 90):i].replace('\n', ' ').strip()
        best.append({'line': line, 'size': n, 'ctx': head[-70:],
                     'sample': strings[0][:40] if strings else ''})
    best.sort(key=lambda b: -b['size'])
    # drop duplicates nested inside the same declaration
    out = []
    for b in best:
        if out and b['ctx'] == out[-1]['ctx']:
            continue
        out.append(b)
    return out[:3]


def main():
    rows = {}
    for base in ('lib/data', 'lib/games/offline', 'lib/games/online'):
        d = os.path.join(ROOT, base)
        for f in sorted(os.listdir(d)) if os.path.isdir(d) else []:
            if not f.endswith('.dart'):
                continue
            found = scan(os.path.join(d, f))
            if found:
                rows[f'{base}/{f}'] = found
    if '--json' in sys.argv:
        print(json.dumps(rows, ensure_ascii=False, indent=1))
        return
    for path, found in rows.items():
        top = found[0]
        extra = ', '.join(str(b['size']) for b in found[1:])
        print(f'{path:52s} {top["size"]:5d}  {top["sample"][:34]:36s}'
              f' {("[" + extra + "]") if extra else ""}')


if __name__ == '__main__':
    main()
