#!/usr/bin/env python3
"""بيحسب إزاحة لكل جسم للقطع اللي الأداة بتطلعها فاشلة، ويكتبها off_by_body.

الإزاحة بتتحسب على نفس معادلة DressedMascot، وبتراعي إن الإزاحة بتتضاعف
مرة في الإزاحة ومرة في المرساة (معامل 2-sc).
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wear_audit as A  # noqa: E402


def main():
    frame = 'fr_idle1'
    items = json.load(open(os.path.join(
        A.ROOT, 'assets/mascot_skins/outfits/anchors.json')))['items']
    slot_of = A.slots()
    base = A.landmarks('', frame)
    skins = ['']
    for d in sorted(os.listdir(os.path.join(A.ROOT, 'assets/mascot_skins'))):
        if os.path.exists(os.path.join(
                A.ROOT, f'assets/mascot_skins/{d}/rig/frames/landmarks.json')):
            skins.append(d)
    target_for = {'head': 'skull_top', 'face': 'eye', 'neck': 'neck',
                  'body': 'trunk', 'fun': 'waist'}
    override = {'belt': ('waist', 12), 'sash': ('waist', 30),
                'moustache': ('beak', 14), 'pharaoh': ('skull_top', 14),
                'shawl': ('shoulder', 14), 'halo': ('skull_top', 30),
                'necktie': ('throat', 20), 'medal': ('throat', 20),
                'goldchain': ('throat', 20), 'bowtie': ('throat', 20),
                'bowtie2': ('throat', 20)}
    out = {}
    for skin in skins:
        m = A.landmarks(skin, frame)
        for iid, rule in items.items():
            if rule.get('scale_by_body') is None and rule.get('off_by_body') is None:
                pass
            slot = slot_of.get(iid, 'body')
            layer = f'assets/mascot_skins/outfits/{iid}/layer_{skin}.webp' \
                if skin and os.path.exists(os.path.join(
                    A.ROOT, f'assets/mascot_skins/outfits/{iid}/layer_{skin}.webp')) \
                else f'assets/mascot_skins/outfits/{iid}/layer.webp'
            box = A.alpha_box(os.path.join(A.ROOT, layer))
            if box is None:
                continue
            anchor = rule.get('anchor', 'chest')
            if rule.get('slot') == 'body' and anchor in ('throat', 'chest'):
                anchor = 'trunk'
            a = A.anchor_pt(m, anchor)
            ab = A.anchor_pt(base, anchor)
            tname = target_for.get(slot, 'chest')
            tol = 10.0
            if iid in override:
                tname, tol = override[iid]
            tgt = A.anchor_pt(m, tname)
            if not a or not ab or not tgt:
                continue
            off = rule.get('off') or [0, 0]
            obb = rule.get('off_by_body')
            if isinstance(obb, dict):
                v = obb.get(skin or 'base')
                if isinstance(v, list) and len(v) >= 2:
                    off = v
            sc = rule.get('scale') or 1.0
            if isinstance(rule.get('scale_by_body'), dict):
                sc = rule['scale_by_body'].get(skin or 'base', sc)
            d = (a[0] - ab[0] + off[0], a[1] - ab[1] + off[1])
            p = (a[0] + d[0], a[1] + d[1])
            pts = [(d[0] + p[0] + sc * (x - p[0]), d[1] + p[1] + sc * (y - p[1]))
                   for x in (box[0], box[2]) for y in (box[1], box[3])]
            x0 = min(q[0] for q in pts); x1 = max(q[0] for q in pts)
            y0 = min(q[1] for q in pts); y1 = max(q[1] for q in pts)
            cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
            sx = sy = 0.0
            if iid == 'halo':
                # نفس شرط الأداة: مسافة ٢–٤٠ فوق الراس ومتمركزة.
                dtop = y0 - tgt[1] if y0 > tgt[1] else tgt[1] - y1
                if 2 <= dtop <= 40 and abs(cx - tgt[0]) <= 30:
                    continue
                sy = (tgt[1] - 12) - y0
                sx = tgt[0] - cx
            elif iid == 'moustache':
                dx = max(x0 - tgt[0], 0, tgt[0] - x1)
                dy = max(y0 - tgt[1], 0, tgt[1] - y1)
                if (dx * dx + dy * dy) ** 0.5 <= tol:
                    continue
                sy = tgt[1] - cy + 4
                sx = tgt[0] - cx
            else:
                dx = max(x0 - tgt[0], 0, tgt[0] - x1)
                dy = max(y0 - tgt[1], 0, tgt[1] - y1)
                if (dx * dx + dy * dy) ** 0.5 <= tol:
                    continue
                sy = (tgt[1] - cy) if abs(tgt[1] - cy) > abs(tgt[0] - cx) else 0
                sx = 0 if sy else (tgt[0] - cx)
                if sy == 0 and sx == 0:
                    sy = tgt[1] - cy
            k = 2 - sc
            out.setdefault(iid, {})[skin or 'base'] = [
                round(off[0] + sx / k, 1), round(off[1] + sy / k, 1)]
    json.dump(out, open(os.path.join(A.ROOT, 'tool/wear_zero.json'), 'w'),
              ensure_ascii=False, indent=1)
    print('items:', len(out), 'bodies fixed:',
          sum(len(v) for v in out.values()))
    for k2, v in sorted(out.items()):
        print(' ', k2, dict(list(v.items())[:5]))


if __name__ == '__main__':
    main()
