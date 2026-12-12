#!/usr/bin/env python3
"""Cut the artist's eye out of the base rig once, as a sprite every body can wear.

The generated art gets the eye wrong: it dithers the iris, breaks the outline and
speckles the sclera, and no colour pass can put that back. The base rig's eye is
the artist's own pixels, so it is cut once here and placed on each body at that
body's own eye coordinates. The lid is left alone: only the eye interior is cut,
which is why the mask is "everything inside the eye box that is not lid colour",
hole-filled, rather than a rectangle.

    python3 tool/make_eye_sprite.py
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(ROOT, "assets/mascot_rig/frames/base.webp")
OUT = os.path.join(ROOT, "tool/assets")


def eye_rects(a, pad=2):
    """The two eye boxes, from the pupils and lashes, split at the widest gap."""
    alpha = a[..., 3]
    mx = a[..., :3].max(-1).astype(np.float64) / 255.0
    ys, _ = np.nonzero(alpha > 8)
    if not len(ys):
        return []
    top, bot = ys.min(), ys.max()
    yy = np.arange(alpha.shape[0])[:, None]
    dark = (mx < 0.20) & (alpha > 8) & (yy > top + 6) & (yy < top + (bot - top) * 0.55)
    lab, n = ndimage.label(dark)
    if n == 0:
        return []
    sizes = ndimage.sum(dark, lab, range(1, n + 1))
    solid = np.zeros_like(dark)
    for i in range(n):
        if sizes[i] >= 20:
            solid |= (lab == i + 1)
    pys, pxs = np.nonzero(solid)
    if not len(pxs):
        return []
    hist = np.bincount(pxs, minlength=alpha.shape[1])
    lo, hi = int(pxs.min()), int(pxs.max())
    gap, split = -1, (lo + hi) // 2
    run = 0
    for x in range(lo, hi + 1):
        if hist[x] == 0:
            run += 1
            if run > gap:
                gap, split = run, x - run // 2
        else:
            run = 0
    H, W = alpha.shape
    out = []
    for side in (pxs < split, pxs >= split):
        if not side.any():
            continue
        sy, sx = pys[side], pxs[side]
        out.append((max(0, int(sx.min()) - pad), max(0, int(sy.min()) - pad),
                    min(W, int(sx.max()) + pad + 1), min(H, int(sy.max()) + pad + 1)))
    return out


def eye_mask(a, rect, grow=9):
    """The eye interior inside a grown box: everything that is not lid colour."""
    x0, y0, x1, y1 = rect
    x0, y0 = max(0, x0 - grow), max(0, y0 - grow)
    x1, y1 = min(a.shape[1], x1 + grow), min(a.shape[0], y1 + grow)
    sub = a[y0:y1, x0:x1]
    r = sub[..., 0].astype(np.float64)
    g = sub[..., 1].astype(np.float64)
    b = sub[..., 2].astype(np.float64)
    mx, mn = sub[..., :3].max(-1).astype(np.float64), sub[..., :3].min(-1).astype(np.float64)
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1), 0)
    # lid = the saturated body blue; the eye is pale sclera plus a low-sat iris
    lid = (s > 0.55) & (b > r) & (b > 90) & (mx > 90)
    m = (~lid) & (sub[..., 3] > 8)
    m = ndimage.binary_opening(m, iterations=1)
    m = ndimage.binary_fill_holes(m)
    # one component: the eye itself. Everything else in the grown box is a bit of
    # brow, beak or lid that would land on another body as a floating speck.
    lab, n = ndimage.label(m)
    if n:
        sizes = ndimage.sum(m, lab, range(1, n + 1))
        m = (lab == (int(np.argmax(sizes)) + 1))
    m = ndimage.binary_closing(m, iterations=2)
    m = ndimage.binary_fill_holes(m)
    full = np.zeros(a.shape[:2], dtype=bool)
    full[y0:y1, x0:x1] = m
    return full


def main():
    a = np.array(Image.open(BASE).convert("RGBA"))
    rects = eye_rects(a)
    print("eye rects", rects)
    anchors = {}
    for name, rect in zip(("eye_l", "eye_r"), rects):
        m = eye_mask(a, rect)
        ys, xs = np.nonzero(m)
        x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
        sub = a[y0:y1, x0:x1].copy()
        sub[..., 3] = np.where(m[y0:y1, x0:x1], 255, 0)
        # a one-pixel soft edge so the body's lid blends into the artist's eye
        soft = ndimage.binary_erosion(m[y0:y1, x0:x1], iterations=1)
        sub[..., 3] = np.where(soft, 255, np.where(m[y0:y1, x0:x1], 140, 0))
        # lid blue inside the cut is the base's own lid showing at the eye's edge;
        # on another body it would be a blue fleck on a cyan face, so it goes.
        rgb = sub[..., :3].astype(np.int16)
        lidblue = (rgb[..., 2] > rgb[..., 0] + 40) & (rgb[..., 2] > 120) & \
                  (rgb[..., 2] - rgb[..., 1] > 25)
        sub[..., 3] = np.where(lidblue, 0, sub[..., 3])
        Image.fromarray(sub).save(os.path.join(OUT, name + ".png"))
        anchors[name] = dict(rect=[int(v) for v in rect],
                             img=[int(x0), int(y0), int(x1), int(y1)])
        print(name, "size", sub.shape[1], "x", sub.shape[0], "px", int(m.sum()),
              "anchor", anchors[name])
    import json
    with open(os.path.join(OUT, "eye_sprites.json"), "w") as f:
        json.dump(anchors, f, indent=1)


if __name__ == "__main__":
    main()
