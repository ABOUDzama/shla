#!/usr/bin/env python3
"""Key a generated bird: cut the picture at the bird's own outline.

The artist delivers each bird on a bright saturated gradient, and the earlier
route here classified pixels as backdrop when they were smooth, bright and
saturated and connected to the image border. That route is gone, because on the
chick it took 76% of the frame: the cream belly is smooth, bright and saturated
too, and it reaches the border through the gap between the legs. Seeding the
backdrop with the belly is what left a salmon smear across the wing and a hole
where the belly should be - not the colour model, the decision.

The decision is now geometric. Strong edges are barriers, and the bird's outline
is the strongest ridge in the picture, so the backdrop cannot flow into the belly
across it. Seeds are the smooth regions that reach the border without crossing an
edge, which is what "backdrop" means. A tight threshold on the distance to the
nearest seed colour then classifies, and connectivity repairs what a threshold
always gets wrong on a pale bird: the largest component that touches neither the
border nor a corner, holes filled, narrow necks closed at quarter scale.

    python3 tool/key_bird.py IN.png OUT.png
    python3 tool/key_bird.py --all /downloads/out_dir
"""
from __future__ import annotations
import argparse
import os

import cv2
import numpy as np
from scipy import ndimage

SOURCES = [
    ("bird1", "/downloads/shla_bird_1_plumage.png"),
    ("bird2", "/downloads/shla_bird_2_icon.png"),
    ("bird3", "/downloads/shla_bird_3_pigeon.png"),
    ("bird4", "/downloads/shla_bird_4_tall.png"),
    ("bird5", "/downloads/shla_bird_5_bigbody.png"),
]


def _disk(r):
    yy, xx = np.mgrid[-r:r + 1, -r:r + 1]
    return (xx * xx + yy * yy) <= r * r


def edge_barrier(rgb, e=45.0, grow=2):
    g = rgb.astype(np.float32)
    mag = np.zeros(rgb.shape[:2], np.float32)
    for c in range(3):
        gx = cv2.Sobel(g[..., c], cv2.CV_32F, 1, 0, ksize=3)
        gy = cv2.Sobel(g[..., c], cv2.CV_32F, 0, 1, ksize=3)
        mag = np.maximum(mag, np.hypot(gx, gy))
    strong = mag > e
    return ndimage.binary_dilation(strong, np.ones((grow * 2 + 1,) * 2))


def backdrop_seeds(rgb, e=45.0):
    """Smooth bright regions that reach the border without crossing an edge."""
    h, w, _ = rgb.shape
    f = rgb.astype(np.float64)
    v = f.max(-1) / 255.0
    d = np.zeros((h, w))
    for dy, dx in ((1, 0), (0, 1)):
        a = f[:-dy or None, :-dx or None]
        b = f[dy:, dx:]
        d[:-dy or None, :-dx or None] = np.maximum(
            d[:-dy or None, :-dx or None], np.abs(a - b).max(-1))
    barrier = edge_barrier(rgb, e)
    smooth = (v > 0.55) & (d < 14) & ~barrier
    lab, n = ndimage.label(smooth)
    if n == 0:
        return smooth
    border = set(lab[0, :]) | set(lab[-1, :]) | set(lab[:, 0]) | set(lab[:, -1])
    border.discard(0)
    sizes = ndimage.sum(smooth, lab, range(1, n + 1))
    keep = [c for c in border if sizes[c - 1] > 0.002 * smooth.size]
    return np.isin(lab, keep)


def _largest_clear(fg):
    lab, n = ndimage.label(fg)
    if n == 0:
        return None
    border = set(lab[0, :]) | set(lab[-1, :]) | set(lab[:, 0]) | set(lab[:, -1])
    corners = {lab[0, 0], lab[0, -1], lab[-1, 0], lab[-1, -1]}
    sizes = ndimage.sum(fg, lab, range(1, n + 1))
    for i in np.argsort(sizes)[::-1]:
        cid = int(i) + 1
        if cid in border or cid in corners:
            continue
        if sizes[i] < 0.05 * fg.size:
            return None
        return lab == cid
    return None


def _repair_necks(m, frac=0.25, r=3):
    """Close passages narrower than the coarse scale, fill, and grow back.

    A feature that survives the round trip (the gap between the legs) was wide;
    one that fills (the belly, when colour failed) was a narrow-necked region
    that belongs to the bird.
    """
    h, w = m.shape
    small = cv2.resize(m.astype(np.uint8), (int(w * frac), int(h * frac)),
                       interpolation=cv2.INTER_AREA) > 0.5
    small = ndimage.binary_fill_holes(ndimage.binary_closing(small, _disk(r)))
    return cv2.resize(small.astype(np.uint8), (w, h),
                      interpolation=cv2.INTER_NEAREST) > 0.5


def key(path, out, t=16.0, iters=6):
    rgb = np.array(cv2.cvtColor(cv2.imread(path), cv2.COLOR_BGR2RGB))
    h, w, _ = rgb.shape
    f = rgb.astype(np.float64)
    sd = backdrop_seeds(rgb)
    _, idx = ndimage.distance_transform_edt(~sd, return_indices=True)
    model = f[idx[0], idx[1]]
    res = np.abs(f - model).max(-1)

    core = _largest_clear(~(res < t))
    if core is None:
        raise SystemExit("no core for " + path)
    core = ndimage.binary_fill_holes(core)
    er = max(4, int(0.012 * min(h, w)))
    fgd = ndimage.binary_erosion(core, _disk(er))
    bgd = ndimage.binary_erosion(sd, _disk(3))
    gc = np.full((h, w), cv2.GC_PR_FGD, np.uint8)
    gc[bgd] = cv2.GC_BGD
    gc[fgd] = cv2.GC_FGD
    gc[~(bgd | fgd)] = cv2.GC_PR_BGD
    bgm = np.zeros((1, 65), np.float64)
    fgm = np.zeros((1, 65), np.float64)
    cv2.grabCut(cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR), gc, None, bgm, fgm,
                iters, cv2.GC_INIT_WITH_MASK)
    m = (gc == cv2.GC_FGD) | (gc == cv2.GC_PR_FGD)
    m = ndimage.binary_opening(m, np.ones((3, 3)))

    # Decide each enclosed region on its own colour, before any morphology runs.
    # Closing and neck repair bridge two different things: a hole in a belly, which
    # belongs to the bird, and a gap between two primary feathers, which is
    # backdrop showing through. Once bridged they look identical, so the decision
    # has to come first. The test is the colour of the nearest pixel that is
    # certainly outside the mask: at the mouth of a feather gap that is the
    # backdrop a few units away, while the belly's nearest outside pixel is the
    # blue leg across its outline, sixty units away.
    filled = ndimage.binary_fill_holes(m)
    holes = filled & ~m
    if holes.any():
        lab, n = ndimage.label(holes)
        _, nidx = ndimage.distance_transform_edt(m, return_indices=True)
        near = f[nidx[0], nidx[1]]
        for i in range(1, n + 1):
            sel = lab == i
            if sel.sum() < 8:
                continue
            gap = float(np.median(np.abs(f[sel] - near[sel]).max(-1)))
            if gap > 22.0:
                m |= sel
    m = ndimage.binary_closing(m, _disk(2))
    m = ndimage.binary_fill_holes(m)
    c = _largest_clear(m)
    if c is not None:
        m = c

    # The backdrop model, where it can be trusted: the nearest seed's own colour.
    # It is only meaningful near a seed, so a pixel whose nearest seed is far away
    # keeps whatever the mask says.
    dist = ndimage.distance_transform_edt(~sd)
    m &= ~((res < 12.0) & (dist < 40.0))
    m = ndimage.binary_fill_holes(m)
    c = _largest_clear(m)
    if c is not None:
        m = c

    inner = ndimage.binary_erosion(m, np.ones((3, 3)))
    a = np.where(m, 1.0, 0.0)
    a = ndimage.gaussian_filter(a, 0.6)
    a = np.where(inner, np.maximum(a, 0.98), a)
    a = np.where(m | (a > 0.5), a, 0.0)

    # Un-mix the boundary. A pixel that is half bird and half backdrop keeps the
    # backdrop's colour if the edge is only faded, and the backdrop here is a
    # saturated magenta-to-orange gradient, so a half-transparent feather tip
    # reads as a magenta speck at small sizes. Solving C = a*F + (1-a)*B for F
    # against the local backdrop colour B puts the bird's own colour back.
    col = f.copy()
    edge = (a > 0.02) & (a < 0.995)
    if edge.any():
        aa = a[edge][:, None]
        col[edge] = np.clip((f[edge] - (1.0 - aa) * model[edge]) / np.maximum(aa, 0.02), 0, 255)
    rgba = np.dstack([col, a * 255]).astype(np.uint8)
    ys, xs = np.where(a > 0.5)
    box = (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)
    im = cv2.cvtColor(rgba, cv2.COLOR_RGBA2BGRA)[box[1]:box[3], box[0]:box[2]]
    cv2.imwrite(out, im)
    smear = float((m & (res < t)).sum()) / max(float(m.sum()), 1.0)
    return im.shape[1], im.shape[0], dict(
        seed=round(float(sd.mean()), 3), smear=round(smear, 4), box=box)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src", nargs="?")
    ap.add_argument("dst", nargs="?")
    ap.add_argument("--all", metavar="OUTDIR")
    a = ap.parse_args()
    if a.all:
        os.makedirs(a.all, exist_ok=True)
        for name, src in SOURCES:
            out = os.path.join(a.all, name + "_keyed.png")
            w, h, st = key(src, out)
            print("%-8s %-28s %4dx%-4d %s" % (
                name, os.path.basename(src), w, h, st))
        return
    if not (a.src and a.dst):
        ap.error("give IN.png OUT.png, or --all OUTDIR")
    w, h, st = key(a.src, a.dst)
    print("keyed %dx%d %s" % (w, h, st))


if __name__ == "__main__":
    main()
