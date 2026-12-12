#!/usr/bin/env python3
"""Let the hoodie's hem follow the body instead of cutting a chord across it.

The art is a flat rectangle, so its hem is a straight line that crosses the legs.
The garment's lower half is clipped to the body's own silhouette, grown a few
pixels so the fabric still overhangs the body edge, and the straight chord goes.
Nothing above the chest is touched, and the shape is never grown.

    python3 tool/hoodie_fit.py
"""
import glob, os, shutil
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/mascot_skins/outfits/hoodie")
FRAME = os.path.join(ROOT, "assets/mascot_rig/frames/base.webp")
GROW = 6


def main():
    src = os.path.join(OUT, "layer.orig.png")
    if not os.path.exists(src):
        shutil.copy2(os.path.join(OUT, "layer.png"), src)
    hd = np.array(Image.open(src).convert("RGBA"))
    fr = np.array(Image.open(FRAME).convert("RGBA"))
    hm = hd[..., 3] > 40
    body = fr[..., 3] > 40
    # the body's own envelope per row, filled between its edges: clipping to the
    # raw mask leaves shards where the legs part, and the hem reads as torn.
    env = np.zeros_like(body)
    widths = {}
    for y in range(body.shape[0]):
        row = np.nonzero(body[y])[0]
        if len(row) < 5:
            continue
        env[y, row.min():row.max() + 1] = True
        widths[y] = row.max() - row.min() + 1
    # The feet are the widest part of this bird, so the widest row overall is not
    # the belly. Look only at the torso band, and take the last row that is still
    # close to its widest.
    torso = {y: wd for y, wd in widths.items() if 120 <= y <= 340}
    wmax = max(torso.values()) if torso else max(widths.values())
    belly_end = max(y for y, wd in torso.items() if wd >= 0.72 * wmax)
    env = ndimage.binary_dilation(env, iterations=GROW)
    ys, _ = np.nonzero(hm)
    y0, y1 = int(ys.min()), int(ys.max())
    mid = y0 + int((y1 - y0) * 0.45)      # everything below the chest follows the body
    out = hd.copy()
    cut = np.zeros_like(hm)
    cut[mid:] = True
    below = np.zeros_like(hm)
    below[belly_end:] = True
    kill = (hm & cut & ~env) | (hm & below)
    out[kill, 3] = 0
    img = Image.fromarray(out)
    img.save(os.path.join(OUT, "layer.png"))
    for p in glob.glob(os.path.join(OUT, "layer_*.png")):
        if p.endswith(".orig.png"):
            continue
        img.save(p)
    print(f"hoodie hem clipped: {int(kill.sum())} px, chest cut at y={mid}, belly ends y={belly_end}")


if __name__ == "__main__":
    main()
