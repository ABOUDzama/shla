#!/usr/bin/env python3
"""Standalone garment art for a wardrobe tile.

The tile shows the item on its own: no form under it, no head-shaped hole in it.
So the source is a product shot of the complete item on a flat backdrop, and this
tool turns it into the tile asset:

  * key the flat backdrop out (distance to the corner colour, edges un-mixed so
    there is no pale halo),
  * drop stray specks, fill pinholes inside the cloth,
  * crop to the item and place it on a square canvas with the item filling
    FILL of the frame, so every tile shows the item at the same weight.

Usage:
    python3 tool/tile_art.py --ref /downloads/art_earmuffs.png --name earmuffs
"""
from __future__ import annotations
import argparse, json, os, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from place_garment import cut, clean

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIZE = 512
FILL = 0.90


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ref", required=True)
    ap.add_argument("--name", required=True)
    ap.add_argument("--fill", type=float, default=FILL)
    ap.add_argument("--size", type=int, default=SIZE)
    ap.add_argument("--keep-margin", action="store_true",
                    help="keep the reference's own framing instead of cropping tight")
    args = ap.parse_args()

    fg, a, bg, _ = cut(args.ref)
    fg, a = clean(fg, a)
    im = Image.fromarray(np.clip(np.dstack([fg * 255.0, a * 255.0]), 0, 255).astype(np.uint8), "RGBA")
    bb = im.getbbox()
    if not bb:
        raise SystemExit("empty art after keying: %s" % args.ref)
    if not args.keep_margin:
        im = im.crop(bb)
    box = int(round(args.size * args.fill))
    k = min(box / im.width, box / im.height)
    im = im.resize((max(1, int(round(im.width * k))), max(1, int(round(im.height * k)))), Image.LANCZOS)
    canvas = Image.new("RGBA", (args.size, args.size), (0, 0, 0, 0))
    canvas.alpha_composite(im, ((args.size - im.width) // 2, (args.size - im.height) // 2))

    out_dir = os.path.join(ROOT, "assets/mascot_skins/outfits", args.name)
    os.makedirs(out_dir, exist_ok=True)
    canvas.save(os.path.join(out_dir, "icon.png"))
    meta_path = os.path.join(out_dir, "art.json")
    with open(meta_path, "w") as f:
        json.dump(dict(name=args.name, source=args.ref, route="tile_art.py: standalone product shot",
                       backdrop=[round(float(v), 4) for v in bg],
                       canvas=[args.size, args.size], fill=args.fill,
                       art_bbox=list(canvas.getbbox())), f, indent=2, ensure_ascii=False)
    print("%-11s art %s -> %s  bbox %s" % (args.name, im.size, os.path.basename(meta_path), canvas.getbbox()))


if __name__ == "__main__":
    main()
