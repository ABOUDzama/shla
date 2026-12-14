#!/usr/bin/env python3
"""مراسي فريمات ردود الفعل، عشان الهدوم تتبع الوضعية.

فريمات الردود (rx_tickle/laugh/angry/sleep/eat/sad) صور كاملة للجسم في وضعية
مختلفة عن الوقوف، فمرساة الوقوف بتحط القبعة في الهوا لما الراس تتلف. الملف ده
بيقيس كل فريم لوحده بنفس قواعد tool/skin_landmarks.py (قبة الراس من تحت خرم
العرف، الرقبة أضيق صف تحت الراس، الصدر مركز الجذع، الوسط أوسع صف تحت الصدر)،
وبيكتب النتيجة في landmarks.json بتاع الجسم الأساسي تحت اسم الفريم نفسه.

    python3 tool/reaction_landmarks.py
    python3 tool/reaction_landmarks.py --check
"""
from __future__ import annotations
import argparse, glob, json, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import skin_landmarks as SL

ROOT = os.path.dirname(HERE)
REACTIONS = os.path.join(ROOT, "assets/mascot_rig/reactions")
LM = os.path.join(ROOT, "assets/mascot_rig/frames/landmarks.json")


# فريمات القياس الآلي غلط فيها، فاتقاست بالإيد على شبكة ٣٨٤ (زي ما اتعمل في
# الأجسام الموسمية): النوم عينه مقفولة والجسم ملفوف فمقدرش يلاقي الراس،
# والزعل الدموع خدته فوق للعرف. الأرقام دي متأكدة بالعين على الفريم نفسه.
MANUAL = {
    # الفريمات المرسومة اتقاست آلي وهنا التصحيحات اللي القياس الآلي غلط فيها،
    # متقريّة بالإيد على شبكة ٣٨٤: النوم عينه مقفولة والجسم ملفوف فمقدرش
    # يلاقي الراس، والزعل الدموع خدته فوق للعرف.
    "rx_sleep": {
        "eye": [172.0, 205.0],
        "skull_top": [175.0, 165.0],
        "crown": [175.0, 192.0],
        "neck": [200.0, 235.0],
        "throat": [196.0, 222.0],
        "chest": [218.0, 272.0],
        "waist": [226.0, 286.0],
        "roll": 0.0,
    },
    "rx_sad": {
        "eye": [218.0, 145.0],
        "skull_top": [212.0, 100.0],
        "crown": [212.0, 130.0],
        "neck": [215.0, 205.0],
        "throat": [215.0, 192.0],
        "chest": [215.0, 265.0],
        "waist": [215.0, 290.0],
        "roll": 0.0,
    },
}


def measure_all():
    out = {}
    for f in sorted(glob.glob(os.path.join(REACTIONS, "rx_*.webp"))):
        name = os.path.splitext(os.path.basename(f))[0]
        a = np.array(Image.open(f).convert("RGBA"))
        m = SL.measure(a)
        if name in MANUAL:
            m = dict(m or {})
            m.update(MANUAL[name])
            print(f"  {name}: hand-measured")
        if m is None:
            print(f"  {name}: NOT MEASURED")
            continue
        out[name] = m
        print(f"  {name:10s} eye={m['eye']} crown={m['crown']} neck={m['neck']} "
              f"chest={m['chest']} waist={m['waist']} roll={m['roll']}")
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    measured = measure_all()
    if a.check:
        return
    with open(LM, encoding="utf-8") as fh:
        table = json.load(fh)
    base = table["base"]
    for k, v in measured.items():
        # نفس مجموعة المراسي بتاعت فريم الوقوف، مفيش خانة ناقصة.
        table[k] = {key: v[key] for key in base if key in v}
        for key in base:
            table[k].setdefault(key, base[key])
    with open(LM, "w", encoding="utf-8") as fh:
        json.dump(table, fh, indent=0, sort_keys=True)
    print(f"wrote {len(measured)} reaction frames -> {os.path.relpath(LM, ROOT)}")


if __name__ == "__main__":
    main()
