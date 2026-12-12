#!/usr/bin/env python3
"""فرعون as a wardrobe item: the nemes crown, fitted to the bird's eye line.

The paid pharaoh form already composites a crown onto every frame in
theme_pharaoh.py. This reuses that same keyed crown (crown_cut) so the wardrobe
piece and the character cannot drift apart, and places it on the 384 wardrobe
canvas by the same rule: the brow band's lower edge sits BAND_CLEAR head-widths
above the eye line, and the crown is CROWN_W head-widths wide.

    python3 tool/pharaoh_outfit.py
"""
from __future__ import annotations
import os, sys, json
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import theme_pharaoh as P
import theme_skin as T

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(ROOT, "assets/mascot_rig/frames/base.webp")
OUTDIR = os.path.join(ROOT, "assets/mascot_skins/outfits/pharaoh")
CANVAS = 384
EYE = (193, 121)          # measured landmark on the 384 canvas
FILL = 0.90               # tile: item fills this much of the 512 icon


def main():
    crown = P.crown_cut()
    bf = P.band_frac(crown)
    im = Image.open(BASE).convert("RGBA")
    a = np.array(im, dtype=np.float32)
    rgb = a[..., :3] / 255.0
    alpha = a[..., 3]
    h, s, _v = T.rgb_to_hsv(rgb)
    ea = P.eye_anchor(a, alpha, h, s)
    if ea is None:
        raise SystemExit("could not read the eye line on the base frame")
    head_w = ea["run_w"] if ea["run_w"] else 134.0
    width = P.CROWN_W * head_w
    height = width * crown.height / crown.width
    band_bottom = ea["eye_top"] - P.BAND_CLEAR * head_w
    top = band_bottom - bf * height
    left = ea["cx"] - width / 2.0
    sc = crown.resize((round(width), round(height)), Image.LANCZOS)
    canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    canvas.alpha_composite(sc, (round(left), round(top)))
    bb = canvas.getbbox()
    os.makedirs(OUTDIR, exist_ok=True)
    canvas.save(os.path.join(OUTDIR, "layer.png"))

    # tile: the crown on its own, product-shot framing, no form under it
    crop = canvas.crop(bb)
    side = int(max(crop.size) / FILL)
    icon = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    icon.alpha_composite(crop, ((side - crop.width) // 2, (side - crop.height) // 2))
    icon.resize((512, 512), Image.LANCZOS).save(os.path.join(OUTDIR, "icon.png"))

    # the rule anchor_place.py must reproduce, derived from where it landed
    cx = (bb[0] + bb[2]) / 2.0
    cy = (bb[1] + bb[3]) / 2.0
    rule = dict(anchor="eye", ref="centre",
                dx=round(cx - EYE[0], 1), dy=round(cy - EYE[1], 1),
                width=bb[2] - bb[0])
    print("head_w", head_w, "eye_top", ea["eye_top"], "band_frac", round(bf, 3))
    print("placed bbox", bb, "w", bb[2] - bb[0], "h", bb[3] - bb[1])
    print("rule", json.dumps(rule))
    return rule


if __name__ == "__main__":
    main()
