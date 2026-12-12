#!/usr/bin/env python3
"""Place a garment-only reference onto the 384 rig canvas.

The other route (tool/outfit_key.py) starts from a picture of the bird wearing
the garment and registers it off the green crest. That only works when the
reference has a bird in it. A garment-only reference has no crest to measure and
no bird to occlude anything, so this tool takes the placement as numbers instead.

Keying: these references sit on a flat backdrop (the generator is asked for a
solid colour), so the mask comes from the distance to that backdrop, not from a
hue window. A hue window dropped the velvet's white rim highlight and left a
white lace of transparent pixels along the collar; distance-to-backdrop keeps it.
Each edge pixel is then un-mixed against the backdrop colour, so a pixel that is
60% cloth and 40% backdrop gets 60% alpha and the cloth's own colour instead of
a pale halo.

Usage:
    python3 tool/place_garment.py --ref /downloads/outfit_cape_v2.png --name cape \
        --width 190 --x 186 --top 152
"""
from __future__ import annotations
import argparse, json, os, sys
import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CANVAS = 384


def backdrop(rgb: np.ndarray) -> np.ndarray:
    """Median of the four corners: the generator fills edge to edge."""
    h, w, _ = rgb.shape
    s = max(4, min(h, w) // 40)
    corners = np.concatenate([
        rgb[:s, :s].reshape(-1, 3), rgb[:s, -s:].reshape(-1, 3),
        rgb[-s:, :s].reshape(-1, 3), rgb[-s:, -s:].reshape(-1, 3)])
    return np.median(corners, axis=0)


def cut(ref_path: str, t0=0.05, t1=0.30):
    rgb = np.array(Image.open(ref_path).convert("RGB"), dtype=np.float32) / 255.0
    bg = backdrop(rgb)
    d = np.sqrt(((rgb - bg) ** 2).sum(axis=2))
    a = np.clip((d - t0) / max(1e-6, t1 - t0), 0.0, 1.0)
    # un-mix the backdrop out of the colour channel
    safe = np.maximum(a, 1e-3)[..., None]
    fg = np.clip((rgb - (1.0 - a)[..., None] * bg) / safe, 0.0, 1.0)
    return fg, a, bg, d


def clean(fg, a):
    from scipy import ndimage
    m = a > 0.35
    lab, n = ndimage.label(m)
    if n > 1:
        areas = ndimage.sum(m, lab, range(1, n + 1))
        keep = np.zeros_like(m)
        for i, v in enumerate(areas, 1):
            if v >= 0.01 * areas.max():
                keep |= lab == i
        a = a * keep
        m = keep
    # small holes inside the cloth (a highlight that read as backdrop) take the
    # nearest cloth colour; a big enclosed region is a real opening and stays
    holes = ndimage.binary_fill_holes(m) & ~m
    lab2, n2 = ndimage.label(holes)
    if n2:
        areas2 = ndimage.sum(holes, lab2, range(1, n2 + 1))
        small = np.isin(lab2, [i + 1 for i, v in enumerate(areas2) if v < 0.004 * m.sum()])
        idx = ndimage.distance_transform_edt(~m, return_distances=False, return_indices=True)
        fg[small] = fg[idx[0], idx[1]][small]
        a[small] = 1.0
    a = np.array(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.5)),
                 dtype=np.float32) / 255.0
    a[a < 0.08] = 0.0
    return fg, a


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ref", required=True)
    ap.add_argument("--name", required=True)
    ap.add_argument("--width", type=float, required=True, help="target width in the 384 canvas")
    ap.add_argument("--x", type=float, default=192.0, help="centre x in the 384 canvas")
    ap.add_argument("--top", type=float, default=None, help="top row of the art")
    ap.add_argument("--bottom", type=float, default=None, help="bottom row of the art")
    ap.add_argument("--behind", action="store_true", help="drawn under the bird/form, not over it")
    ap.add_argument("--note", default="")
    args = ap.parse_args()

    fg, a, bg, _ = cut(args.ref)
    fg, a = clean(fg, a)
    rgba = np.dstack([fg * 255.0, a * 255.0])
    im = Image.fromarray(np.clip(rgba, 0, 255).astype(np.uint8), "RGBA")
    bb = im.getbbox()
    if not bb:
        raise SystemExit("empty layer after keying")
    im = im.crop(bb)
    k = args.width / float(im.width)
    im = im.resize((max(8, int(round(im.width * k))), max(8, int(round(im.height * k)))),
                   Image.LANCZOS)
    left = int(round(args.x - im.width / 2.0))
    if args.top is not None:
        top = int(round(args.top))
    elif args.bottom is not None:
        top = int(round(args.bottom - im.height))
    else:
        raise SystemExit("give --top or --bottom")
    canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    canvas.alpha_composite(im, (left, top))

    out_dir = os.path.join(ROOT, "assets/mascot_skins/outfits", args.name)
    os.makedirs(out_dir, exist_ok=True)
    canvas.save(os.path.join(out_dir, "layer.png"))
    meta = dict(
        name=args.name,
        source=args.ref,
        route="garment-only: backdrop-distance key + placement (tool/place_garment.py)",
        backdrop=[round(float(v), 4) for v in bg],
        placed=dict(width=int(im.width), height=int(im.height), left=left, top=top,
                    centre_x=args.x),
        bbox=list(canvas.getbbox()),
        behind=bool(args.behind),
        frame_canvas=[CANVAS, CANVAS],
    )
    if args.note:
        meta["note"] = args.note
    with open(os.path.join(out_dir, "meta.json"), "w") as f:
        json.dump(meta, f, indent=2, ensure_ascii=False)
    print("art", im.size, "at", (left, top), "bbox", canvas.getbbox())


if __name__ == "__main__":
    main()
