#!/usr/bin/env python3
"""Cut a keyed bird into puppet parts, with the joints measured off the art.

A new bird arrives as one standing pose. The 31-frame chain cannot repaint the
blue chick's shapes into it (that produces the old bird wearing new colours), so
the bird's own pixels are cut into parts and driven rigidly: head, two wings,
body. Nothing is repainted and nothing is warped.

Two joints decide whether it reads as a toy or as a bird, and both are measured
here, never guessed:

- the wing's inner edge, found per row as the strongest luminance ridge in a
  narrow band beside the body. The band is seeded from the silhouette gap the
  artist left between wing and body, so the search cannot wander onto the body.
- the neck cut, placed just under the beak (the beak's bbox is the one landmark
  on a bird that no feather texture can fake).

Each moving part carries a root disc centred on its own pivot. The disc is the
part's own pixels, it rotates about its own centre, so it always covers the seam
it sits on. The body keeps a stub of the wing root and of the neck underneath,
which is what the disc slides over.

    python3 tool/bird_parts.py --art /downloads/pigeon_hi_keyed.png --id pigeon
"""
from __future__ import annotations
import argparse, json, os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/mascot_birds")
STUB = 0           # the wing is cut exactly on its measured crease
FILL = 150         # px of hidden flank painted on the body, under the wing


def _lum(rgb):
    return rgb.mean(-1)


def _ridge(mag, y, x0, x1):
    seg = mag[y, x0:x1]
    if not len(seg) or seg.max() < 4.0:
        return None
    return x0 + int(np.argmax(seg))


def _track(mag, al, seed_y, seed_x, step, min_grad=2.0, win=9, span=520):
    """Walk a near-vertical edge row by row, one row at a time, staying within
    `win` px of the previous row. The wing's inner edge is a continuous ridge;
    feather tips are not, and a per-row global max jumps onto them (that is what
    put the first attempt's edge 120 px off at the shoulder)."""
    H, W = mag.shape
    out = {seed_y: seed_x}
    x = seed_x
    y = seed_y
    while 0 <= y + step < H:
        y += step
        if y < 0 or y >= H:
            break
        xs = np.where(al[y])[0]
        if not len(xs) or xs.max() - xs.min() < 30:
            break
        x0 = max(0, x - win); x1 = min(W, x + win + 1)
        e = _ridge(mag, y, x0, x1)
        if e is None or mag[y, e] < min_grad:
            break
        x = e
        out[y] = x
        if abs(y - seed_y) > span:
            break
    return out


def _seed(mag, al, y, side):
    """Seed row: the strongest lateral ridge in the outer 45% of the silhouette
    on that side, on a row where the wing clearly overlaps the body."""
    xs = np.where(al[y])[0]
    c = int((xs.min() + xs.max()) / 2)
    half = (xs.max() - xs.min()) / 2
    if side == 'L':
        x0, x1 = int(c - 0.95 * half), int(c - 0.10 * half)
    else:
        x0, x1 = int(c + 0.10 * half), int(c + 0.95 * half)
    return _ridge(mag, y, x0, x1)


def wing_edges(al, rgb):
    """Per-row inner edge of each wing, walked from a seeded row in both
    directions so the curve cannot jump onto a feather tip."""
    H, W = al.shape
    mag = np.hypot(*np.gradient(ndimage.gaussian_filter(_lum(rgb), 3)))
    # the silhouette boundary is the strongest edge in the picture; the crease we
    # want is inside the bird, so only interior pixels may be candidates
    mag = mag * ndimage.binary_erosion(al, np.ones((13, 13)))
    ys0, ys1 = np.where(al)[0].min(), np.where(al)[0].max()
    yseed = int(ys0 + 0.58 * (ys1 - ys0))
    left, right = {}, {}
    sl = _seed(mag, al, yseed, 'L')
    sr = _seed(mag, al, yseed, 'R')
    if sl is not None:
        left.update(_track(mag, al, yseed, sl, -1))
        left.update(_track(mag, al, yseed, sl, +1))
    if sr is not None:
        right.update(_track(mag, al, yseed, sr, -1))
        right.update(_track(mag, al, yseed, sr, +1))
    return left, right


def _smooth(d, keep=0.12):
    ys = sorted(d)
    if len(ys) < 9:
        return {y: int(d[y]) for y in ys}
    xs = np.array([d[y] for y in ys], float)
    xs = ndimage.median_filter(xs, size=9)
    # drop rows that jump off the curve (feather tips, not the edge)
    med = ndimage.median_filter(xs, size=41)
    ok = np.abs(xs - med) < 40
    out = {}
    for y, x, k in zip(ys, xs, ok):
        if k:
            out[y] = int(round(x))
    return out


def beak_box(rgb, al):
    v = rgb.max(-1) / 255.0
    mn = rgb.min(-1) / 255.0
    s = (v - mn) / np.maximum(v, 1e-6)
    h, _, _ = _hsv(rgb)
    m = (h > 15) & (h < 40) & (s > 0.45) & (v > 0.45) & al
    lab, n = ndimage.label(m)
    if not n:
        return None
    H, W = al.shape
    best = None
    for i in range(1, n + 1):
        ys, xs = np.where(lab == i)
        if len(ys) < 300:
            continue
        w, h = xs.max() - xs.min(), ys.max() - ys.min()
        if w > 0.35 * W or h > 0.25 * H:
            continue
        if not (0.20 * H <= ys.min() <= 0.62 * H):
            continue
        key = ys.min()
        if best is None or key < best[0]:
            best = (key, int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max()))
    return None if best is None else best[1:]


def _hsv(rgb):
    a = rgb / 255.0
    mx = a.max(-1); mn = a.min(-1); d = mx - mn
    h = np.zeros_like(mx)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = d > 1e-6
    i = (mx == r) & m
    h[i] = (60 * ((g[i] - b[i]) / d[i])) % 360
    i = (mx == g) & m
    h[i] = 60 * ((b[i] - r[i]) / d[i]) + 120
    i = (mx == b) & m
    h[i] = 60 * ((r[i] - g[i]) / d[i]) + 240
    return h, d / np.maximum(mx, 1e-6), mx


def build(art, bid, verbose=True):
    im = Image.open(art).convert("RGBA")
    a = np.array(im).astype(float)
    rgb, al = a[..., :3], a[..., 3] > 128
    al_soft = a[..., 3] > 0
    H, W = al.shape
    ys, xs = np.where(al)
    box = (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)

    lraw, rraw = wing_edges(al, rgb)
    le, re = _smooth(lraw), _smooth(rraw)
    if not le or not re:
        raise SystemExit("wing edge not found")
    l_top, l_bot = min(le), max(le)
    r_top, r_bot = min(re), max(re)

    # the pivot sits STUB px inside the wing's inner edge, at the shoulder row
    ly = min(le, key=lambda k: abs(k - (l_top + 12)))
    ry = min(re, key=lambda k: abs(k - (r_top + 12)))
    l_pivot = (le[ly] - STUB, ly)
    r_pivot = (re[ry] + STUB, ry)

    # neck cut just under the beak, pivot below it, disc wide enough to cover it
    bb = beak_box(rgb, al)
    if bb is None:
        raise SystemExit("beak not found")
    cut_y = bb[3] + 18
    row = np.where(al[cut_y])[0]
    cx = int((row.min() + row.max()) / 2)
    half = (row.max() - row.min()) / 2.0
    neck_pivot = (cx, cut_y + 26)
    disc_r = int(half * 1.30)

    yy, xx = np.mgrid[0:H, 0:W]

    def disc(p, r):
        return (xx - p[0]) ** 2 + (yy - p[1]) ** 2 <= r * r

    lx = np.full(H, -1)
    for y, x in le.items():
        lx[y] = x
    # rows outside the measured band take the nearest measured value
    good = np.where(lx >= 0)[0]
    lx = np.interp(np.arange(H), good, lx[good])
    rx = np.full(H, -1)
    for y, x in re.items():
        rx[y] = x
    good = np.where(rx >= 0)[0]
    rx = np.interp(np.arange(H), good, rx[good])

    # no row clamp: the wing's upper feathers rise above the crease and its
    # lower tips hang below it, and both belong to the wing, not the body
    def keep_band(mask, y0, y1):
        """Keep only the components that actually span the wing's own rows: the
        same x test otherwise grabs a toe or a tail tip far below the wing."""
        lab, n = ndimage.label(mask)
        out = np.zeros_like(mask)
        for i in range(1, n + 1):
            ys_i = np.where(lab == i)[0]
            if len(ys_i) and ys_i.min() <= y1 and ys_i.max() >= y0:
                out |= lab == i
        return out

    wingL = keep_band(al & (xx < lx[:, None] - STUB), l_top, l_bot)
    wingR = keep_band(al & (xx > rx[:, None] + STUB), r_top, r_bot)
    head = al & (yy < cut_y)
    head |= al & disc(neck_pivot, disc_r)
    body = al & ~wingL & ~wingR & ~head

    # The artist painted the wings in front of the body, so the flank behind them
    # does not exist. A wing that lifts must not open a hole, so the body carries
    # a reflected strip of its own edge under each wing, FILL px wide. It is
    # hidden at rest (the wing is drawn on top) and only shows where a wing has
    # swung away from the body it was covering.
    fill_rgb = rgb.copy()
    fill_a = np.zeros((H, W), bool)
    K = 30
    for y in range(H):
        xs_b = np.where(body[y])[0]
        if not len(xs_b):
            continue
        xl, xr = int(xs_b.min()), int(xs_b.max())
        for side, x0, step in (("L", xl, -1), ("R", xr, +1)):
            for i in range(1, FILL + 1):
                x = x0 + step * i
                if x < 0 or x >= W:
                    break
                if not al[y, x] or not (wingL[y, x] or wingR[y, x]):
                    continue
                # the source must be a solid pixel: the outermost body pixel on a
                # row is often an antialiased edge carrying the backdrop's orange,
                # and reflecting that put an orange blob on the flank
                j = None
                for jj in range(0, K):
                    jj2 = jj if jj < K else 2 * K - 1 - jj
                    sx = x0 + step * jj2
                    if 0 <= sx < W and a[y, sx, 3] > 250 and al[y, sx]:
                        j = sx
                        break
                if j is None:
                    continue
                fill_rgb[y, x] = rgb[y, j]
                fill_a[y, x] = True

    parts = {"body": body, "wingL": wingL, "wingR": wingR, "head": head}
    # every pixel of the bird belongs to exactly one part
    cover = np.zeros((H, W), int)
    for m in parts.values():
        cover += m
    assert cover.max() <= 1 and (cover > 0).sum() == al.sum(), "parts overlap or miss pixels"

    # the bird's soft edge lives in alpha 1..128, which no hard mask owns; widen
    # each part by 2 px so the reassembled bird keeps its own edge pixels
    soft = {}
    for name, m in parts.items():
        soft[name] = ndimage.binary_dilation(m, np.ones((5, 5))) & al_soft

    os.makedirs(os.path.join(OUT, bid, "parts"), exist_ok=True)
    for name, m in soft.items():
        arr = a.copy()
        if name == "body":
            arr[..., :3] = fill_rgb
            arr[..., 3] = np.where(fill_a, 255.0, a[..., 3])
        else:
            arr[..., 3] = np.where(m, a[..., 3], 0)
        Image.fromarray(arr.astype(np.uint8), "RGBA").crop(box).save(
            os.path.join(OUT, bid, "parts", name + ".png"))
    im.crop(box).save(os.path.join(OUT, bid, "art.png"))

    manifest = {
        "id": bid,
        "source": os.path.basename(art),
        "box": box,
        "size": [box[2] - box[0], box[3] - box[1]],
        "stub": STUB,
        "fill": FILL,
        "wingL": {"edge_top": [le[l_top], l_top], "edge_bottom": [le[l_bot], l_bot],
                  "pivot": list(l_pivot), "disc": 70},
        "wingR": {"edge_top": [re[r_top], r_top], "edge_bottom": [re[r_bot], r_bot],
                  "pivot": list(r_pivot), "disc": 70},
        "neck": {"cut_y": cut_y, "pivot": list(neck_pivot), "disc": disc_r,
                 "beak_box": list(bb)},
        "silhouette": [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1],
    }
    with open(os.path.join(OUT, bid, "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=2)
    if verbose:
        print(json.dumps(manifest, indent=2))
    return manifest


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--art", required=True)
    ap.add_argument("--id", required=True)
    a = ap.parse_args()
    build(a.art, a.id)
