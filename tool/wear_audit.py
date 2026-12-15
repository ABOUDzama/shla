#!/usr/bin/env python3
"""يقيس كل قطعة لبس على كل جسم: المسافة بين القطعة والمكان اللي المفروض تلبسه.

القطعة بتتحط في DressedMascot بحساب: المرساة (نقطة على الجسم) + إزاحة + مقياس.
السكربت بيقلّد نفس الحساب بالظبط وبيطلع صندوق القطعة الظاهر من ألفا الصورة،
وبعدها بيقيس المسافة بين الصندوق والنقطة المستهدفة (قمة الراس/العين/الرقبة/
الوسط). مسافة أكبر من الحد = القطعة مش لابسة.
"""
import json
import os
import re
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TRUNK_T = 0.45
COLLAR_T = 0.22
THRESHOLD = float(os.environ.get('GAP', '10'))


def slots():
    src = open(os.path.join(ROOT, 'lib/mascot/outfit_registry.dart')).read()
    out = {}
    for m in re.finditer(r"Outfit\('([a-z0-9_]+)',\s*'[^']*'(.*?)\)", src, re.S):
        slot = re.search(r'slot:\s*OutfitSlot\.(\w+)', m.group(2))
        out[m.group(1)] = slot.group(1) if slot else 'body'
    return out


def landmarks(skin, frame):
    p = ('assets/mascot_rig/frames/landmarks.json' if skin == ''
         else f'assets/mascot_skins/{skin}/rig/frames/landmarks.json')
    d = json.load(open(os.path.join(ROOT, p)))
    return d.get(frame) or d.get('base') or {}


def point(m, key):
    v = m.get(key)
    return (float(v[0]), float(v[1])) if isinstance(v, list) and len(v) >= 2 else None


def between(m, t):
    a, b = point(m, 'throat'), point(m, 'chest')
    if not a or not b:
        return None
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def anchor_pt(m, anchor):
    if anchor == 'beak':
        # جداول القياس مفيهاش نقطة المنقار، فبنقدرها بين العين والزور:
        # المنقار بيبتدي تحت العين على طول.
        e, t = point(m, 'eye'), point(m, 'throat')
        if not e or not t:
            return None
        return (e[0] + (t[0] - e[0]) * 0.45, e[1] + (t[1] - e[1]) * 0.45)
    if anchor == 'shoulder':
        return between(m, 0.18)
    if anchor == 'trunk':
        return between(m, TRUNK_T)
    if anchor == 'collar':
        return between(m, COLLAR_T)
    return point(m, anchor)


def alpha_box(path):
    im = Image.open(path).convert('RGBA')
    box = im.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox()
    return box


def main():
    items = json.load(open(os.path.join(
        ROOT, 'assets/mascot_skins/outfits/anchors.json')))['items']
    slot_of = slots()
    skins = ['']
    for d in sorted(os.listdir(os.path.join(ROOT, 'assets/mascot_skins'))):
        if os.path.exists(os.path.join(
                ROOT, f'assets/mascot_skins/{d}/rig/frames/landmarks.json')):
            skins.append(d)
    frame = sys.argv[1] if len(sys.argv) > 1 else 'fr_idle1'
    only = sys.argv[2] if len(sys.argv) > 2 else None
    target_for = {'head': 'skull_top', 'face': 'eye', 'neck': 'neck',
                  'body': 'trunk', 'fun': 'waist'}
    # كل قطعة ليها نقطة تلبيس مختلفة: الحزام على الوسط مش على الصدر، والشنب
    # تحت المنقار مش على العين. القيم هنا بتغطي الحالات اللي الخانة لوحدها
    # مش كفاية فيها.
    target_override = {
        'belt': ('waist', 12), 'sash': ('waist', 30),
        'moustache': ('beak', 14), 'pharaoh': ('skull_top', 14),
        'shawl': ('shoulder', 14), 'halo': ('skull_top', 30),
        'necktie': ('throat', 20),
        'medal': ('throat', 20), 'goldchain': ('throat', 20),
        'bowtie': ('throat', 20), 'bowtie2': ('throat', 20),
    }
    base = landmarks('', frame)
    rows = []
    for skin in skins:
        if only and skin != only:
            continue
        m = landmarks(skin, frame)
        for iid, rule in items.items():
            slot = slot_of.get(iid, 'body')
            layer = f'assets/mascot_skins/outfits/{iid}/layer_{skin}.webp' \
                if skin and os.path.exists(os.path.join(
                    ROOT, f'assets/mascot_skins/outfits/{iid}/layer_{skin}.webp')) \
                else f'assets/mascot_skins/outfits/{iid}/layer.webp'
            box = alpha_box(os.path.join(ROOT, layer))
            if box is None:
                continue
            anchor = rule.get('anchor', 'chest')
            if rule.get('slot') == 'body' and anchor in ('throat', 'chest'):
                anchor = 'trunk'
            a = anchor_pt(m, anchor)
            tname = target_for.get(slot, 'chest')
            tol = THRESHOLD
            if iid in target_override:
                tname, tol = target_override[iid]
            tgt = anchor_pt(m, tname)
            if not a or not tgt:
                continue
            off = rule.get('off') or [0, 0]
            obb = rule.get('off_by_body')
            if isinstance(obb, dict):
                v = obb.get(skin or 'base')
                if isinstance(v, list) and len(v) >= 2:
                    off = v
            # نفس حساب الكود: إزاحة المرساة من جسم الأساس + الإزاحة المخبوزة.
            ab = anchor_pt(base, anchor)
            dd = ((a[0] - ab[0]) if ab else 0, (a[1] - ab[1]) if ab else 0)
            d = (dd[0] + float(off[0]), dd[1] + float(off[1]))
            sc = rule.get('scale') or 1.0
            if isinstance(rule.get('scale_by_body'), dict):
                sc = rule['scale_by_body'].get(skin or 'base', sc)
            p = (a[0] + d[0], a[1] + d[1])
            corners = [(box[0], box[1]), (box[2], box[1]),
                       (box[0], box[3]), (box[2], box[3])]
            pts = [(d[0] + p[0] + sc * (x - p[0]), d[1] + p[1] + sc * (y - p[1]))
                   for x, y in corners]
            x0 = min(q[0] for q in pts); x1 = max(q[0] for q in pts)
            y0 = min(q[1] for q in pts); y1 = max(q[1] for q in pts)
            if iid == 'halo':
                # الهالة لازم تعوم فوق الراس بمسافة بسيطة، مش تلمسه ومش تطير.
                d = y0 - tgt[1] if y0 > tgt[1] else tgt[1] - y1
                bad = 0.0
                # الراس اللي واصلة لآخر الكادر (الجربوع) مينفعش الهالة تعوم
                # فوقها بره الكادر، فالمسموح من -١٢ (تلمس الراس) لـ٤٠ فوقها.
                if not (-12 <= d <= 40):
                    bad = -12 - d if d < -12 else d - 40
                if abs((x0 + x1) / 2 - tgt[0]) > 30:
                    bad = max(bad, 31.0)
                rows.append((bad, skin or 'farfoush', iid, slot, round(x0),
                             round(y0), round(x1), round(y1), round(tgt[0]),
                             round(tgt[1])))
                continue
            dx = max(x0 - tgt[0], 0, tgt[0] - x1)
            dy = max(y0 - tgt[1], 0, tgt[1] - y1)
            gap = (dx * dx + dy * dy) ** 0.5
            rows.append((gap if gap > tol else 0.0, skin or 'farfoush', iid, slot,
                         round(x0), round(y0), round(x1), round(y1),
                         round(tgt[0]), round(tgt[1])))
    rows.sort(reverse=True)
    bad = [r for r in rows if r[0] > THRESHOLD]
    print(f'frame={frame} bodies={len(set(r[1] for r in rows))} '
          f'placements={len(rows)} over_{THRESHOLD}px={len(bad)}')
    print('gap  body        item            slot   rect                 target')
    for r in rows[:40]:
        print(f'{r[0]:6.1f} {r[1]:<11} {r[2]:<15} {r[3]:<6} '
              f'({r[4]},{r[5]})-({r[6]},{r[7]})  ({r[8]},{r[9]})')
    if len(sys.argv) > 3:
        json.dump([dict(gap=r[0], body=r[1], item=r[2], slot=r[3]) for r in bad],
                  open(sys.argv[3], 'w'), ensure_ascii=False, indent=1)


if __name__ == '__main__':
    main()
