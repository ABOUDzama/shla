#!/usr/bin/env python3
"""بيحسب الإزاحة اللي كل جسم محتاجها لكل قطعة، ويكتبها off_by_body.

بدل ما نعدّل كل قطعة بإيدنا على كل جسم، بنقيس من جداول القياس نفسها: القطعة
بتتحاذى بطرفها (ref: top/bottom/centre) على نقطة الجسم، والفرق بيتحول لإزاحة
خاصة بالجسم ده بس.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wear_audit as A  # noqa: E402


def main():
    frame = 'fr_idle1'
    tol = 10.0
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
    override = {'belt': 'waist', 'duckring': 'waist', 'sash': 'waist',
                'necktie': 'throat', 'medal': 'throat', 'goldchain': 'throat',
                'bowtie': 'throat', 'bowtie2': 'throat'}
    # المسافة اللي الهالة المفروض تفضل عايمة بيها فوق الراس.
    float_gap = {'halo': 12.0}
    out = {}
    for skin in skins:
        m = A.landmarks(skin, frame)
        for iid, rule in items.items():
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
            tgt = A.anchor_pt(m, override.get(iid, target_for.get(slot, 'chest')))
            if not a or not ab or not tgt:
                continue
            off = rule.get('off') or [0, 0]
            sc = rule.get('scale') or 1.0
            if isinstance(rule.get('scale_by_body'), dict):
                sc = rule['scale_by_body'].get(skin or 'base', sc)
            d = (a[0] - ab[0] + off[0], a[1] - ab[1] + off[1])
            p = (a[0] + d[0], a[1] + d[1])
            pts = [(d[0] + p[0] + sc * (x - p[0]), d[1] + p[1] + sc * (y - p[1]))
                   for x in (box[0], box[2]) for y in (box[1], box[3])]
            x0 = min(q[0] for q in pts); x1 = max(q[0] for q in pts)
            y0 = min(q[1] for q in pts); y1 = max(q[1] for q in pts)
            ref = rule.get('ref', 'centre')
            gap = float_gap.get(iid, 0.0)
            if ref == 'top':
                sy = (tgt[1] - gap) - y0
            elif ref == 'bottom':
                sy = (tgt[1] + gap) - y1
            else:
                sy = tgt[1] - (y0 + y1) / 2
            sx = tgt[0] - (x0 + x1) / 2
            # المطلوب كإزاحة كلية، والفرق عن الحالي هو اللي بيتكتب.
            need = (off[0] + sx, off[1] + sy)
            dx = need[0] - off[0]
            dy = need[1] - off[1]
            if abs(dx) < tol and abs(dy) < tol:
                continue
            if iid == 'duckring':
                continue
            out.setdefault(iid, {})[skin or 'base'] = [round(need[0], 1),
                                                       round(need[1], 1)]
    json.dump(out, open(os.path.join(A.ROOT, 'tool/wear_off_by_body.json'), 'w'),
              ensure_ascii=False, indent=1)
    print('items with per-body offsets:', len(out))
    for k, v in sorted(out.items()):
        print(' ', k, {b: o for b, o in list(v.items())[:6]})


if __name__ == '__main__':
    main()
