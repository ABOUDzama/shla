#!/usr/bin/env python3
"""Make drawn reaction frames opaque inside the bird and clean at the edge.

The reaction renders came back with the background removed by a soft colour
key: the body kept a noisy 190-250 alpha instead of 255 and the silhouette
kept a beige fringe. Over the beige room that reads as beige blotches all
over the bird. This script keeps the silhouette, forces the interior opaque
and takes the edge colour from the nearest solid pixel, so no background
colour survives on the bird.

    python3 tool/reaction_alpha_fix.py            # report only
    python3 tool/reaction_alpha_fix.py --write    # rewrite the webp files
"""
from __future__ import annotations

import argparse
import glob
import os

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

PATTERNS = [
    "assets/mascot_rig/reactions/*.webp",
    "assets/mascot_rig/reactions_nocrest/*.webp",
    "assets/mascot_skins/*/reactions/*.webp",
    "assets/mascot_skins/*/reactions_nocrest/*.webp",
]


def fix(path: str, write: bool) -> dict:
    im = Image.open(path).convert("RGBA")
    arr = np.array(im)
    a = arr[..., 3]
    mask = a >= 100
    filled = ndimage.binary_fill_holes(mask)
    lbl, n = ndimage.label(filled)
    if n > 1:
        sizes = ndimage.sum(filled, lbl, range(1, n + 1))
        keep = np.zeros(n + 1, bool)
        keep[1:] = sizes >= max(200, sizes.max() * 0.02)
        filled = keep[lbl]
    solid = ndimage.binary_erosion(filled, iterations=1)
    if solid.sum() < filled.sum() * 0.5:  # thin art: keep the original core
        solid = filled

    # edge colour: nearest solid pixel, so the beige fringe cannot survive
    _, idx = ndimage.distance_transform_edt(~solid, return_indices=True)
    rgb = arr[..., :3][idx[0], idx[1]]

    alpha = np.zeros_like(a)
    alpha[filled] = a[filled]
    alpha[solid] = 255
    alpha[~filled] = 0

    # Seams: the key also left the background colour painted along the lines
    # inside the bird (belly edge, between feathers). Those pixels are opaque,
    # so alpha alone cannot remove them: repaint each one from the nearest
    # pixel that is real bird colour.
    mx = rgb.max(2).astype(int)
    mn = rgb.min(2).astype(int)
    sat = (mx - mn) / np.maximum(mx, 1)
    body = alpha > 32
    pale = body & (sat < 0.55) & (mx > 165)
    pale = ndimage.binary_dilation(pale, iterations=1) & body
    valid = (alpha > 200) & ~pale
    if valid.any():
        _, nidx = ndimage.distance_transform_edt(~valid, return_indices=True)
        near = rgb[nidx[0], nidx[1]].astype(np.float64)
        blur = ndimage.uniform_filter(near, size=(3, 3, 1))
        soft = ndimage.binary_erosion(pale, iterations=1)[..., None]
        repaint = np.where(soft, near, near * 0.5 + blur * 0.5)
        rgb = np.where(pale[..., None], repaint, rgb)

    out = np.dstack([rgb, alpha]).astype(np.uint8)
    res = Image.fromarray(out, "RGBA")
    before = {"semi": int(((a > 32) & (a < 250)).sum()), "body": int((a > 0).sum())}
    after = {
        "semi": int(((alpha > 32) & (alpha < 250)).sum()),
        "body": int((alpha > 0).sum()),
    }
    if write:
        res.save(path, format="WEBP", quality=92, alpha_quality=100, method=6, exact=True)
    return {"file": os.path.relpath(path, ROOT), **{f"before_{k}": v for k, v in before.items()},
            **{f"after_{k}": v for k, v in after.items()},
            "bytes": os.path.getsize(path)}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--write", action="store_true")
    args = ap.parse_args()
    files: list[str] = []
    for p in PATTERNS:
        files += sorted(glob.glob(os.path.join(ROOT, p)))
    worst = 0
    for f in files:
        r = fix(f, args.write)
        share = r["before_semi"] / max(r["before_body"], 1) * 100
        after_share = r["after_semi"] / max(r["after_body"], 1) * 100
        worst = max(worst, after_share)
        print(f'{r["file"]:62s} semi {share:5.1f}% -> {after_share:4.1f}%  '
              f'body {r["before_body"]:6d} -> {r["after_body"]:6d}  {r["bytes"]//1024:4d} KB')
    print(f"\n{len(files)} frames, worst semi-transparent share after: {worst:.1f}%")


if __name__ == "__main__":
    main()
