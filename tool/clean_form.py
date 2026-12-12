#!/usr/bin/env python3
"""Clean a whole-form rig: kill the white fringe on the alpha edge, optionally deepen tone.

The form frames were rendered on white, so every frame carries a one-pixel white
halo on its outline. Eroding the alpha by a pixel removes the halo without
touching the silhouette's shape at the sizes the app draws.

    python3 tool/clean_form.py --skin ramadan
    python3 tool/clean_form.py --skin winter --deepen
"""
import argparse, glob, os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def clean_edge(a):
    m = a > 0.45
    it = 3 if max(a.shape) >= 900 else 2
    er = ndimage.binary_erosion(m, iterations=it)
    soft = np.where(er, a, a * 0.35)
    soft[~m] = 0.0
    return soft


def deepen(rgb):
    """Push the palest ice tones down and saturate them a little, keep the hue."""
    mx = rgb.max(axis=2); mn = rgb.min(axis=2)
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    pale = (mx > 0.62) & (s < 0.62)
    out = rgb.copy()
    out[pale] = np.clip(out[pale] * 0.78, 0, 1)
    out[pale, 1] = np.clip(out[pale, 1] * 0.97, 0, 1)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--skin", required=True)
    ap.add_argument("--deepen", action="store_true")
    ap.add_argument("--out-suffix", default="")
    a = ap.parse_args()
    d = os.path.join(ROOT, "assets/mascot_skins", a.skin, "rig", "frames")
    files = sorted(glob.glob(os.path.join(d, "*.png")))
    n = 0
    for f in files:
        im = Image.open(f).convert("RGBA")
        arr = np.array(im).astype(np.float32) / 255.0
        rgb, al = arr[:, :, :3], arr[:, :, 3]
        al = clean_edge(al)
        if a.deepen:
            rgb = deepen(rgb)
        out = np.dstack([rgb * 255.0, al * 255.0]).clip(0, 255).astype(np.uint8)
        Image.fromarray(out, "RGBA").save(f)
        n += 1
    print(a.skin, "cleaned", n, "frames", "(deepened)" if a.deepen else "")


if __name__ == "__main__":
    main()
