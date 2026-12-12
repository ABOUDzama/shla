#!/usr/bin/env python3
"""Give the apron a wrap: the panel goes round the belly instead of floating flat.

The layer art is a flat bib narrower than the belly, so it reads as a card pinned
to the bird. This extends each row of the panel out to the body's own edge on
that row, darker as it goes round, with a fold seam where the flat panel ends.
The panel's own shape is never changed: the wrap is only added where the body is
wider than the panel.

    python3 tool/apron_wrap.py            # writes layer.png and every skin copy
"""
import glob, os, shutil
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/mascot_skins/outfits/apron")
FRAME = os.path.join(ROOT, "assets/mascot_rig/frames/base.webp")
MAX_EXT = 22      # px at 384: how far the wrap reaches round the side
EDGE_DARK = 0.58  # how much darker the fabric goes at the body's edge


def main():
    src = os.path.join(OUT, "layer.orig.png")
    if not os.path.exists(src):
        shutil.copy2(os.path.join(OUT, "layer.png"), src)
    ap = np.array(Image.open(src).convert("RGBA"))
    fr = np.array(Image.open(FRAME).convert("RGBA"))
    am = ap[..., 3] > 40
    bm = fr[..., 3] > 40
    ys, xs = np.nonzero(am)
    y0, y1 = int(ys.min()), int(ys.max())
    fabric = np.median(ap[am][:, :3], axis=0)

    out = ap.copy()
    h, w = am.shape
    for y in range(y0, y1 + 1):
        row = np.nonzero(am[y])[0]
        body = np.nonzero(bm[y])[0]
        if not len(row) or not len(body):
            continue
        x0, x1 = int(row.min()), int(row.max())
        bx0, bx1 = int(body.min()), int(body.max())
        # taper the wrap to nothing at the panel's top and bottom
        t = min(1.0, (y - y0) / 10.0, (y1 - y) / 10.0)
        ext_l = min(MAX_EXT, max(0, x0 - bx0 - 3)) * t
        ext_r = min(MAX_EXT, max(0, bx1 - x1 - 3)) * t
        for side, ext in ((-1, ext_l), (1, ext_r)):
            if ext < 1:
                continue
            for i in range(1, int(round(ext)) + 1):
                x = x0 - i if side < 0 else x1 + i
                if x < 0 or x >= w:
                    continue
                f = 1.0 - (1.0 - EDGE_DARK) * (i / max(1.0, ext))
                out[y, x, :3] = np.clip(fabric * f, 0, 255)
                out[y, x, 3] = 255
        # fold seam where the flat panel ends
        for x, side in ((x0, -1), (x1, 1)):
            xx = x - 1 if side < 0 else x + 1
            if 0 <= xx < w and out[y, xx, 3] > 40:
                out[y, xx, :3] = np.clip(out[y, xx, :3] * 0.82, 0, 255)

    img = Image.fromarray(out)
    img.save(os.path.join(OUT, "layer.png"))
    for p in glob.glob(os.path.join(OUT, "layer_*.png")):
        if p.endswith(".orig.png"):
            continue
        img.save(p)
    print("wrap written:", sorted(os.path.basename(p) for p in glob.glob(os.path.join(OUT, "layer*.png"))))


if __name__ == "__main__":
    main()
