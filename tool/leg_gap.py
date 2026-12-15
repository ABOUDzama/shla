#!/usr/bin/env python3
"""يفصل رجلي فرفوش: بيمسح البقعة الفاتحة اللي بين الرجلين (واللي كانت
بتقرأ كأن الرجلين ملزوقين) ويسيب فراغ نضيف بينهم.

الطريقة: ماسك مرسوم بالإيد (قوس) لكل وضعية واقفة. الماسك واحد لكل السكينات
لأن هندسة الفريمات واحدة، وبيتطبق بس على الفريمات الواقفة (اللي أرضيتها
تحت)، ففريمات الطيران ما بتتلمسش. الظل الأرضي تحت الرجلين بيتساب زي ما هو.

    python3 tool/leg_gap.py --dry
    python3 tool/leg_gap.py
"""
from __future__ import annotations

import glob
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

CX = 192.0        # نص الفريم الأفقي
X0, X1 = 172, 212  # حدود الفراغ بين الرجلين
Y_BOT = 349        # آخر صف بيتشال (فوق الظل مباشرة)
Y_TOP_C = 307      # أعلى نقطة في نص الفراغ، تحت البطن
CURVE = 0.05       # انحناء الحد العلوي: بيتبع تقويس البطن
FEATHER = 3        # تلاشي عشان مايبقاش خط قاطع
STANDING_FLOOR = 350  # الفريم الواقف أرضيته تحت كده


def gap(im):
    im = im.copy()
    px = im.load()
    box = im.getchannel("A").getbbox()
    if box is None or box[3] < STANDING_FLOOR:
        return im, 0
    n = 0
    for x in range(X0, X1 + 1):
        ytop = int(Y_TOP_C + CURVE * (x - CX) ** 2)
        for y in range(ytop, Y_BOT + 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            d = y - ytop
            f = 0.0 if d >= FEATHER else 1.0 - d / float(FEATHER)
            px[x, y] = (r, g, b, int(a * f))
            n += 1
    return im, n


def main():
    dry = "--dry" in sys.argv
    files = sorted(glob.glob(os.path.join(ROOT, "assets", "mascot_rig", "frames", "*.webp"))) + sorted(
        glob.glob(os.path.join(ROOT, "assets", "mascot_skins", "*", "rig", "frames", "*.webp"))
    )
    touched = 0
    skipped = 0
    for path in files:
        try:
            im = Image.open(path).convert("RGBA")
        except Exception as e:
            print("unreadable:", os.path.relpath(path, ROOT), e)
            continue
        out, n = gap(im)
        if n == 0:
            skipped += 1
            continue
        touched += 1
        if not dry:
            out.save(path, "WEBP", quality=92, method=4)
    print(f"{len(files)} frames: {touched} had the gap cleared, {skipped} untouched (flight / no legs)")


if __name__ == "__main__":
    main()
