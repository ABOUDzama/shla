#!/usr/bin/env python3
"""Find a bird's eyes, on any bird.

Every per-character anchor derives from the eye: the head anchors ride it, the
head roll is the angle between the two, and the outfit matrix places every hat
and scarf off it. So a finder that only works on the chick's face quietly poisons
everything downstream on a new bird.

The chick's own finder takes the darkest compact blobs. On the pigeon that finds
the dark primary feathers on both wings: "eyes" 205 px wide, a head roll of 13
degrees on an upright bird. The rule here is the one every bird satisfies - two
compact warm-dark blobs inside the head band, similar in size, at the same
height, mirrored about the body's centre line.

    python3 tool/eye_finder.py --art /downloads/pigeon_hi_keyed.png --name pigeon
    python3 tool/eye_finder.py --all          # every keyed bird, one strip
"""
from __future__ import annotations
import argparse, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bird_frame as BF


def hsv(rgb):
    a = rgb / 255.0
    mx = a.max(-1); mn = a.min(-1); d = mx - mn
    h = np.zeros_like(mx)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = d > 1e-6
    i = (mx == r) & m; h[i] = (60 * ((g[i] - b[i]) / d[i])) % 360
    i = (mx == g) & m; h[i] = 60 * ((b[i] - r[i]) / d[i]) + 120
    i = (mx == b) & m; h[i] = 60 * ((r[i] - g[i]) / d[i]) + 240
    return h, d / np.maximum(mx, 1e-6), mx


def find(a):
    rgb = a[..., :3].astype(float)
    al = a[..., 3] > 60
    ys, xs = np.where(al)
    y0, y1 = int(ys.min()), int(ys.max())
    x0, x1 = int(xs.min()), int(xs.max())
    H = y1 - y0; W = x1 - x0
    cx = (x0 + x1) / 2.0
    h, s, v = hsv(rgb)
    band = np.zeros_like(al)
    band[y0:int(y0 + 0.45 * H), int(cx - 0.24 * W):int(cx + 0.24 * W)] = True
    # A cartoon eye carries a specular glint: a small, very bright, almost
    # neutral blob. That is true of all five artist birds and of nothing else on
    # them (the beak and the iridescence are saturated, the feathers are not
    # bright), so it is tried first. The dark and warm-dark rules are the fallback
    # for a bird drawn without one.
    rules = [
        ("glint", (v > 0.86) & (s < 0.13)),
        ("warm-dark", (h > 8) & (h < 48) & (s > 0.30) & (v < 0.72)),
        ("dark", (v < 0.55) & (s > 0.25)),
    ]
    for name, m in rules:
        m = al & band & m
        m = ndimage.binary_closing(m, np.ones((5, 5)))
        lab, n = ndimage.label(m)
        blobs = []
        for i in range(1, n + 1):
            yy, xx = np.where(lab == i)
            if len(yy) < 8:
                continue
            w = xx.max() - xx.min() + 1; hh = yy.max() - yy.min() + 1
            if w < 4 or hh < 4 or w > 0.13 * W or hh > 0.13 * H:
                continue
            if w / hh > 3.0 or hh / w > 3.0:
                continue
            blobs.append((float(xx.mean()), float(yy.mean()), len(yy)))
        best = None
        for i in range(len(blobs)):
            for j in range(i + 1, len(blobs)):
                p, q = blobs[i], blobs[j]
                if (p[0] - cx) * (q[0] - cx) > 0:
                    continue
                if abs(p[1] - q[1]) > 0.06 * H:
                    continue
                size = abs(p[2] - q[2]) / max(p[2], q[2])
                if size > 0.5:
                    continue
                gap = abs(q[0] - p[0])
                if gap < 0.04 * W:
                    continue
                score = size + abs(p[1] - q[1]) / H + abs(abs(p[0] - cx) - abs(q[0] - cx)) / W
                if best is None or score < best[0]:
                    best = (score, p, q)
        if best is None:
            continue
        _, p, q = best
        p, q = (p, q) if p[0] < q[0] else (q, p)
        return dict(rule=name,
                    pupils=[[round(p[0], 1), round(p[1], 1)], [round(q[0], 1), round(q[1], 1)]],
                    centre=[round((p[0] + q[0]) / 2, 1), round((p[1] + q[1]) / 2, 1)],
                    roll=round(float(np.degrees(np.arctan2(q[1] - p[1], q[0] - p[0]))), 1),
                    gap=round(q[0] - p[0], 1), size=[p[2], q[2]])
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--art")
    ap.add_argument("--name", default="bird")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--out", default="/downloads/view_eyes.png")
    a = ap.parse_args()
    jobs = []
    if a.all:
        for n, f in [("plume", "/downloads/bird1_keyed.png"), ("chick", "/downloads/bird2_keyed.png"),
                     ("pigeon", "/downloads/pigeon_hi_keyed.png"), ("crane", "/downloads/bird4_keyed.png"),
                     ("hen", "/downloads/bird5_keyed.png")]:
            if os.path.exists(f):
                jobs.append((n, f))
    else:
        jobs.append((a.name, a.art))
    tiles = []
    for name, f in jobs:
        im = Image.open(f).convert("RGBA")
        arr = np.array(im)
        r = find(arr)
        if r is None:
            print("%-7s NO EYES FOUND" % name)
            tiles.append((name, im, None))
            continue
        print("%-7s rule=%-9s centre=%s roll=%s gap=%s sizes=%s"
              % (name, r["rule"], r["centre"], r["roll"], r["gap"], r["size"]))
        tiles.append((name, im, r))
    # strip: each bird at 200 px with the found eyes marked
    T = 210
    strip = Image.new("RGB", (len(tiles) * T, T + 46), (247, 243, 234))
    d = ImageDraw.Draw(strip)
    for i, (name, im, r) in enumerate(tiles):
        th = im.resize((int(im.width * 190 / im.height), 190), Image.LANCZOS)
        ox = i * T + (T - th.width) // 2
        strip.paste(th, (ox, 8), th)
        if r:
            sc = 190.0 / im.height
            for (px, py) in r["pupils"]:
                X = ox + px * sc; Y = 8 + py * sc
                d.ellipse([X - 7, Y - 7, X + 7, Y + 7], outline=(255, 0, 0), width=2)
                d.line([X - 10, Y, X + 10, Y], fill=(255, 0, 0))
                d.line([X, Y - 10, X, Y + 10], fill=(255, 0, 0))
            d.text((i * T + 6, T + 12), "%s  roll %.1f" % (name, r["roll"]), fill=(30, 30, 30))
        else:
            d.text((i * T + 6, T + 12), name + "  NO EYES", fill=(200, 0, 0))
    strip.save(a.out)
    print("strip", a.out, strip.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
