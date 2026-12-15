#!/usr/bin/env python3
"""Key a re-rendered reaction frame off its flat white background.

The drawn reaction frames were cut out with a soft colour key that left the
background colour painted along every feather edge, so the bird showed beige
blotches over the room. Re-rendering a frame on flat white and keying it here
gives a clean matte: the white is removed, the edge is un-blended from white
so no pale fringe survives, and the frame lands at the rig's 384x384 size.

    python3 tool/reaction_rebuild.py /downloads/rxnew_tickle.png tickle
"""
from __future__ import annotations

import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIRS = ["assets/mascot_rig/reactions", "assets/mascot_rig/reactions_nocrest"]
SIZE = 384


def key(src: str) -> Image.Image:
    im = Image.open(src).convert("RGBA")
    arr = np.array(im).astype(np.float64)
    rgb, a = arr[..., :3], arr[..., 3]
    already = a < 32
    white = ((rgb.min(2) >= 246) & (a > 200)) | already
    # only white connected to the border is background: white inside the bird
    # (eye shine) stays
    lbl, n = ndimage.label(white)
    if n:
        edge_labels = set(lbl[0, :]) | set(lbl[-1, :]) | set(lbl[:, 0]) | set(lbl[:, -1])
        edge_labels.discard(0)
        bg = np.isin(lbl, list(edge_labels)) | already
    else:
        bg = white
    alpha = np.where(bg, 0.0, 1.0)
    alpha = ndimage.gaussian_filter(alpha, 0.7)
    alpha = np.clip(np.where(bg, 0.0, alpha), 0.0, 1.0)
    # un-blend from white: P = a*C + (1-a)*255  ->  C = (P-(1-a)*255)/a
    aa = np.clip(alpha, 0.02, 1.0)[..., None]
    col = np.clip((rgb - (1 - aa) * 255.0) / aa, 0, 255)
    out = np.dstack([col, alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def main() -> None:
    src, name = sys.argv[1], sys.argv[2]
    only = sys.argv[3] if len(sys.argv) > 3 else None
    im = key(src)
    # premultiply before resizing so the edge does not pick up white
    arr = np.array(im).astype(np.float64)
    a = arr[..., 3:4] / 255.0
    pm = np.dstack([arr[..., :3] * a, arr[..., 3]]).astype(np.uint8)
    small = Image.fromarray(pm, "RGBA").resize((SIZE, SIZE), Image.LANCZOS)
    arr = np.array(small).astype(np.float64)
    a = arr[..., 3:4] / 255.0
    straight = np.dstack([np.clip(arr[..., :3] / np.maximum(a, 0.004), 0, 255), arr[..., 3]])
    res = Image.fromarray(straight.astype(np.uint8), "RGBA")

    for d in DIRS:
        if only and os.path.basename(d) != only:
            continue
        p = os.path.join(ROOT, d, f"rx_{name}.webp")
        if os.path.exists(p):
            res.save(p, format="WEBP", quality=92, alpha_quality=100, method=6, exact=True)
            print("wrote", os.path.relpath(p, ROOT), os.path.getsize(p) // 1024, "KB")
    res.save(os.path.join(os.path.expanduser("~"), f"_keyed_{name}.png"))


if __name__ == "__main__":
    main()
