#!/usr/bin/env python3
"""Draw the leather belt: a band that wraps the belly, a gold buckle, and a
loose end that hangs below the body.

Nothing here comes from a reference image, so every edge is built to fit the
rig. The band's path is read off the rig's own silhouette column by column, and
its ends taper away at the body's edge so it reads as going behind the wings
instead of lying across them like a plank. The loose end clears the body's
bottom edge, which is what makes it read as hanging at 48 px.

Everything is drawn at 3x and downsampled once. Every overlay is composited
with Image.alpha_composite: ImageDraw writes the RGBA value it is given instead
of blending it, so a "50% shade" drawn straight onto the canvas punches a hole
in the layer rather than darkening it.

    python3 tool/belt_art.py --dry-run
    python3 tool/belt_art.py
"""
from __future__ import annotations
import argparse, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CANVAS = 384
SS = 3

BAND_CY = 266.0
BAND_H = 26.0
X_L, X_R = 106, 272          # the body's own edge at this height
CX = 187.0

LEATHER = (104, 62, 34)
LEATHER_LIT = (158, 102, 58)
LEATHER_DARK = (44, 24, 12)
STITCH = (216, 188, 142)
GOLD = (238, 184, 68)
GOLD_DARK = (138, 92, 20)


def t_of(xs):
    return (np.asarray(xs, dtype=float) - CX) / ((X_R - X_L) / 2.0)


def cy_of(xs):
    return BAND_CY + 11.0 * t_of(xs) ** 2


def hh_of(xs):
    t = np.abs(t_of(xs))
    return BAND_H / 2.0 * np.clip(1.0 - t ** 6.0, 0.0, 1.0) ** 0.55


def edge(xs, frac, sign=-1.0):
    c, h = cy_of(xs), hh_of(xs)
    return [(float(x) * SS, float(c[i] + sign * h[i] * frac) * SS) for i, x in enumerate(xs)]


def band_poly(xs, f0, f1):
    return edge(xs, f0, -1.0) + edge(xs, f1, -1.0)[::-1]


def over(base, draw_fn, blur=0.0):
    lay = Image.new("RGBA", base.size, (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(lay))
    if blur:
        lay = lay.filter(ImageFilter.GaussianBlur(blur))
    return Image.alpha_composite(base, lay)


def draw():
    W = CANVAS * SS
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    xs = np.arange(X_L, X_R + 1)

    # 1. the shadow the band drops on the belly
    img = over(img, lambda d: d.polygon(band_poly(xs, 0.45, 1.55), fill=(28, 16, 8, 110)),
               blur=4.0 * SS)

    # 2. leather base
    img = over(img, lambda d: d.polygon(band_poly(xs, -1.0, 1.0), fill=LEATHER + (255,)))
    # 3. shading: dark rim top and bottom, lit strip in the upper third
    img = over(img, lambda d: d.polygon(band_poly(xs, -1.0, -0.55), fill=LEATHER_DARK + (255,)))
    img = over(img, lambda d: d.polygon(band_poly(xs, 0.62, 1.0), fill=LEATHER_DARK + (255,)))
    img = over(img, lambda d: d.polygon(band_poly(xs, -0.46, -0.14), fill=LEATHER_LIT + (120,)))
    img = over(img, lambda d: d.polygon(band_poly(xs, -0.06, 0.10), fill=LEATHER_LIT + (60,)))

    # 4. stitching just inside each edge, in short dashes
    def stitches(d):
        for frac in (-0.74, 0.74):
            pts = edge(xs, frac, -1.0)
            for i in range(0, len(pts) - 2, 3):
                d.line([pts[i], pts[i + 1]], fill=STITCH + (205,), width=max(1, int(0.9 * SS)))
    img = over(img, stitches)

    # 5. loose end hanging from the buckle, past the body's bottom edge
    n = 64
    s = np.linspace(0.0, 1.0, n)
    ex = CX + 44 + 10 * np.sin(s * 1.7) + 6 * s
    ey = BAND_CY + 12 + s * 44
    wid = 20.0 * (1.0 - 0.18 * s)

    def strap(d):
        left = [(ex[i] - wid[i] / 2, ey[i]) for i in range(n)]
        right = [(ex[i] + wid[i] / 2, ey[i]) for i in range(n)]
        body = [(p[0] * SS, p[1] * SS) for p in left] + \
               [(p[0] * SS, p[1] * SS) for p in right[::-1]]
        d.polygon(body, fill=LEATHER + (255,))
    img = over(img, strap)
    img = over(img, lambda d: d.polygon(
        [(left_[0] * SS, left_[1] * SS) for left_ in [(ex[i] - wid[i] / 2, ey[i]) for i in range(n)]] +
        [(ex[i] - wid[i] * 0.18) * SS / 1 * 1 if False else ((ex[i] - wid[i] * 0.18) * SS, ey[i] * SS) for i in range(n)][::-1],
        fill=LEATHER_LIT + (150,)))
    img = over(img, lambda d: d.polygon(
        [((ex[i] + wid[i] * 0.22) * SS, ey[i] * SS) for i in range(n)] +
        [((ex[i] + wid[i] / 2) * SS, ey[i] * SS) for i in range(n)][::-1],
        fill=LEATHER_DARK + (190,)))
    img = over(img, lambda d: [d.line([(ex[i] * SS, ey[i] * SS), (ex[i + 1] * SS, ey[i + 1] * SS)],
                                      fill=STITCH + (185,), width=max(1, int(0.8 * SS)))
                               for i in range(2, n - 3, 3)])
    img = over(img, lambda d: d.ellipse(
        [(ex[-1] - wid[-1] / 2) * SS, (ey[-1] - wid[-1] / 2) * SS,
         (ex[-1] + wid[-1] / 2) * SS, (ey[-1] + wid[-1] / 2) * SS], fill=LEATHER + (255,)))

    # 6. buckle: gold plate, dark slot, prong
    bx, by, bw, bh = CX - 4, BAND_CY - 1, 31.0, 23.0

    def buckle(d):
        d.rounded_rectangle([(bx - bw / 2) * SS, (by - bh / 2) * SS,
                             (bx + bw / 2) * SS, (by + bh / 2) * SS],
                            radius=4 * SS, fill=GOLD + (255,), outline=GOLD_DARK + (255,),
                            width=int(1.3 * SS))
        d.rounded_rectangle([(bx - bw / 2 + 4) * SS, (by - bh / 2 + 4) * SS,
                             (bx + bw / 2 - 4) * SS, (by + bh / 2 - 4) * SS],
                            radius=2 * SS, fill=(64, 38, 18, 235))
        d.line([(bx * SS, (by - bh / 2 + 5) * SS), (bx * SS, (by + bh / 2 - 5) * SS)],
               fill=GOLD + (255,), width=int(2.4 * SS))
    img = over(img, buckle)
    return img


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--out", default=os.path.join(ROOT, "assets/mascot_skins/outfits/belt/layer.webp"))
    a = ap.parse_args()
    img = draw().resize((CANVAS, CANVAS), Image.LANCZOS)
    bb = img.getbbox()
    crop = img.crop(bb)
    print("bbox", bb, "size", crop.size, "band_cy", BAND_CY)
    if not a.dry_run:
        os.makedirs(os.path.dirname(a.out), exist_ok=True)
        crop.save(a.out)
        print("wrote", a.out)


if __name__ == "__main__":
    main()
