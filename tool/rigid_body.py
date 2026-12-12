#!/usr/bin/env python3
"""Move the torso landmarks with the body's own rigid motion.

The chest and throat landmarks under-track the body on the flying frames: on
fl_glide the body rises 63 px and the chest rises 20, so a body garment slides
off the torso. The head is pinned on every frame already, so this only touches
the torso points, and it takes the motion from the lower band of the silhouette
with the wings excluded - the band that is the belly and nothing else.

    python3 tool/rigid_body.py --apply      # rewrite landmarks.json in place
    python3 tool/rigid_body.py --dry-run
"""
from __future__ import annotations
import argparse, glob, json, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
RIG = os.path.join(ROOT, "assets/mascot_rig/frames")
TORSO = ("chest", "throat", "neck")


def band_centre(path):
    a = np.array(Image.open(path).convert("RGBA"))[..., 3] > 40
    ys, xs = np.where(a)
    if not len(ys):
        return None
    y0, y1 = ys.min(), ys.max()
    lo, hi = int(y0 + 0.55 * (y1 - y0)), int(y0 + 0.92 * (y1 - y0))
    x0, x1 = xs.min(), xs.max()
    cx0, cx1 = int(x0 + 0.20 * (x1 - x0)), int(x0 + 0.80 * (x1 - x0))
    sub = a[lo:hi, cx0:cx1]
    ys2, xs2 = np.where(sub)
    if not len(ys2):
        return None
    return float(xs2.mean() + cx0), float(ys2.mean() + lo)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()
    lm_path = os.path.join(RIG, "landmarks.json")
    lm = json.load(open(lm_path))
    base = band_centre(os.path.join(RIG, "base.png"))
    print(f"base band centre {base[0]:.1f},{base[1]:.1f}")
    moved = 0
    for name, L in lm.items():
        if name == "base" or not isinstance(L, dict):
            continue
        fp = os.path.join(RIG, name + ".png")
        if not os.path.exists(fp):
            continue
        c = band_centre(fp)
        if c is None:
            continue
        dx, dy = c[0] - base[0], c[1] - base[1]
        for key in TORSO:
            if key in L:
                L[key] = [round(L[key][0] + dx, 1), round(L[key][1] + dy, 1)]
        moved += 1
        if a.dry_run:
            print(f"  {name:12s} d=({dx:+.1f},{dy:+.1f})")
    print(f"frames moved {moved}")
    if a.apply:
        json.dump(lm, open(lm_path, "w"), indent=1)
        print("wrote", lm_path)


if __name__ == "__main__":
    main()
