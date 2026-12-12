#!/usr/bin/env python3
"""Key a generated outfit reference and composite it onto every rig frame.

Outfits are the free-tier axis: the bird stays the bird and wears something. So
there is no face opening to cut and no skull to wrap. The reference is one image
edit of the idle frame; the garment is keyed by its own colour window and the
bird's own occlusion in that edit already gives the hole the head leaves, which
is why this route carries none of the risk the hood ran into.

Registration is one static similarity transform per outfit, taken from the green
crest feather (never covered by an outfit, unlike the head or the belly) and
applied unchanged to every frame, so nothing jitters pose to pose.

Usage:
    python3 tool/outfit_key.py --ref /downloads/outfit_cap.png --name cap \
        --hue 268 330 --frames base,fr_laugh,fr_party
"""
from __future__ import annotations
import argparse, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import theme_skin as T

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RIG = os.path.join(ROOT, "assets/mascot_rig/frames")


def _hsv(path):
    rgb = np.array(Image.open(path).convert("RGB"), dtype=np.float32) / 255.0
    h, s, v = T.rgb_to_hsv(rgb)
    return rgb, h, s, v


def _crest_box(path):
    """Bbox of the green crest feather: the one landmark no outfit covers."""
    _, h, s, v = _hsv(path)
    m = (h > 92) & (h < 168) & (s > 0.35) & (v > 0.55)
    comps = T._components(m, min_size=150)
    if not comps:
        return None
    comps.sort(key=len, reverse=True)
    ys = np.array([p[0] for p in comps[0]])
    xs = np.array([p[1] for p in comps[0]])
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def register(ref_path, frame_path):
    rb = _crest_box(ref_path)
    fb = _crest_box(frame_path)
    if rb is None or fb is None:
        raise SystemExit("crest registration failed: %s / %s" % (rb, fb))
    # width only: the crest's height changes when an accessory covers part of it,
    # its width does not, and the two ratios disagreed by up to 25% on the hats
    kw = (fb[2] - fb[0]) / float(max(1, rb[2] - rb[0]))
    kh = (fb[3] - fb[1]) / float(max(1, rb[3] - rb[1]))
    k = kw
    return dict(k=k, kw=round(kw, 4), kh=round(kh, 4),
                dx=fb[0] - rb[0] * k, dy=fb[1] - rb[1] * k,
                ref_box=rb, frame_box=fb)


def cut(ref_path, hue_lo, hue_hi, sat_min=0.30, val_min=0.12, sat_max=1.01,
        val_max=1.01, min_top=0.0, drop_bottom=0.0, fill_max=2500, close=1):
    """Garment layer, full reference canvas, alpha only on the garment."""
    rgb, h, s, v = _hsv(ref_path)
    m = ((h > hue_lo) & (h < hue_hi) & (s > sat_min) & (s < sat_max)
         & (v > val_min) & (v < val_max))
    comps = T._components(m, min_size=400)
    if not comps:
        raise SystemExit("nothing keyed for %s in hue %.0f-%.0f" % (ref_path, hue_lo, hue_hi))
    areas = sorted((len(c) for c in comps), reverse=True)
    floor = max(400, areas[0] * 0.02)
    keep = np.zeros_like(m)
    h_img = m.shape[0]
    for c in comps:
        if len(c) < floor:
            continue
        if min_top > 0 and min(p[0] for p in c) < min_top * h_img:
            continue  # drop anything up in the crest band (the crest has its own greens)
        if drop_bottom > 0 and max(p[0] for p in c) > (1.0 - drop_bottom) * h_img:
            continue  # drop the reference's own warm ground shadow, which keys as cream
        ys = np.array([p[0] for p in c]); xs = np.array([p[1] for p in c])
        keep[ys, xs] = True
    # fill interior holes: highlights and folds that fell outside the window are
    # inside the garment's own outline, so they take the garment's colour from the
    # nearest keyed pixel rather than punching white holes in the cloth
    from scipy import ndimage
    holes = ndimage.binary_fill_holes(keep) & ~keep
    lab, n = ndimage.label(holes)
    if n:
        areas = ndimage.sum(holes, lab, range(1, n + 1))
        # only small holes: a big enclosed region is the bird's own face showing
        # through the garment (a brim ring round the head), not a gap in the cloth
        small = np.isin(lab, [i + 1 for i, a in enumerate(areas) if a < fill_max])
        keep = keep | (holes & small)
    # close knit gaps without eating the silhouette
    mask = Image.fromarray((keep * 255).astype(np.uint8))
    # closing: fill knit gaps, then re-open so the outline is not inflated
    for _ in range(max(1, close)):
        mask = mask.filter(ImageFilter.MaxFilter(3))
    for _ in range(max(1, close)):
        mask = mask.filter(ImageFilter.MinFilter(3))
    alpha = np.array(mask.filter(ImageFilter.GaussianBlur(1.2)), dtype=np.float32)
    out = np.dstack([rgb * 255.0, alpha])
    return out, int(keep.sum())


def build(frame_path, garment, reg, dst):
    im = Image.open(frame_path).convert("RGBA")
    k = reg["k"]
    lay = Image.fromarray(np.clip(garment, 0, 255).astype(np.uint8), "RGBA")
    lay = lay.resize((max(8, int(round(lay.width * k))), max(8, int(round(lay.height * k)))),
                     Image.LANCZOS)
    px = int(round(reg["dx"])); py = int(round(reg["dy"]))
    canvas = Image.new("RGBA", im.size, (0, 0, 0, 0))
    canvas.alpha_composite(lay, (px, py))
    out = Image.alpha_composite(im, canvas)
    out.save(dst)
    return dict(px=px, py=py, size=(lay.width, lay.height))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ref", required=True)
    ap.add_argument("--name", required=True)
    ap.add_argument("--hue", nargs=2, type=float, default=[268.0, 330.0])
    ap.add_argument("--sat", type=float, default=0.30)
    ap.add_argument("--sat-max", type=float, default=1.01)
    ap.add_argument("--val-min", type=float, default=0.12)
    ap.add_argument("--val-max", type=float, default=1.01)
    ap.add_argument("--min-top", type=float, default=0.0)
    ap.add_argument("--drop-bottom", type=float, default=0.0)
    ap.add_argument("--fill-max", type=int, default=2500)
    ap.add_argument("--close", type=int, default=1)
    ap.add_argument("--frames", default="base,fr_laugh,fr_party")
    ap.add_argument("--outdir", default="")
    args = ap.parse_args()
    outdir = args.outdir or os.path.join("/tmp/outfit", args.name)
    os.makedirs(outdir, exist_ok=True)
    garment, px = cut(args.ref, args.hue[0], args.hue[1], sat_min=args.sat,
                      sat_max=args.sat_max, val_min=args.val_min,
                      val_max=args.val_max, min_top=args.min_top,
                      drop_bottom=args.drop_bottom, fill_max=args.fill_max,
                      close=args.close)
    reg = register(args.ref, os.path.join(RIG, "base.png"))
    print("keyed px", px, "reg", {k2: reg[k2] for k2 in ("k", "kw", "kh", "dx", "dy")})
    for name in args.frames.split(","):
        src = os.path.join(RIG, name.strip() + ".png")
        if os.path.exists(src):
            print(name.strip(), build(src, garment, reg, os.path.join(outdir, name.strip() + ".png")))


if __name__ == "__main__":
    main()
