#!/usr/bin/env python3
"""Probe: can the base rig's own paint be deformed into another bird's silhouette?

Result: not with this method. A per-row span warp (each output row takes the
base row at the same relative height, and stretches that row to the target's
row width) produces horizontal smearing, because a pigeon's wide wing row pulls
in a narrow chick row and stretches it across 200px. The output reads as a
smeared chick, not a pigeon, so the probe stops here rather than being scaled to
31 frames.

What would have a chance: a deformation with real correspondences - eye centres,
beak tip, feet, wing tips - driving a thin-plate spline or a free-form lattice,
so the head is pinned and only the trunk is stretched. That is a different tool
from this one, and it starts by detecting those five points on both birds.

    python3 tool/warp_probe.py <base_frame.png> <keyed_art.png> <out.png>
"""
import sys
import numpy as np
from PIL import Image


def spans(mask):
    out = {}
    for y in range(mask.shape[0]):
        xs = np.nonzero(mask[y])[0]
        if len(xs) > 1:
            out[y] = (xs.min(), xs.max())
    return out


def main():
    base, art, out = sys.argv[1], sys.argv[2], sys.argv[3]
    b = np.asarray(Image.open(base).convert("RGBA")).astype(np.float32)
    p = np.asarray(Image.open(art).convert("RGBA")).astype(np.float32)
    H, W, _ = b.shape
    bs, ps = spans(b[..., 3] > 16), spans(p[..., 3] > 16)
    by0, by1 = min(bs), max(bs)
    py0, py1 = min(ps), max(ps)
    res = np.zeros_like(b)
    for y2 in range(py0, py1 + 1):
        y1 = int(round(by0 + (y2 - py0) * (by1 - by0) / max(1, py1 - py0)))
        if y1 not in bs or y2 not in ps:
            continue
        bx0, bx1 = bs[y1]
        px0, px1 = ps[y2]
        if bx1 <= bx0 or px1 <= px0:
            continue
        xs2 = np.arange(px0, px1 + 1)
        xs1 = bx0 + (xs2 - px0) * (bx1 - bx0) / (px1 - px0)
        for c in range(4):
            res[y2, xs2, c] = np.interp(xs1, np.arange(W), b[y1, :, c])
    Image.fromarray(np.clip(res, 0, 255).astype(np.uint8)).save(out)
    print("wrote", out, "(per-row span warp; smears - see the header)")


if __name__ == "__main__":
    main()
