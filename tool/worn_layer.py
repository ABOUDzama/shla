#!/usr/bin/env python3
"""Cut a fitted garment layer out of a generated worn image.

The generated worn art is the character actually wearing one garment. The body
in the flight frames does not move (only the wings flap), so the garment can be
lifted out of that image and laid on the flight frames at the same place: it is
the same drawing, fitted to that character, not a generic layer stretched over
a different body.

How the cut works: the worn image and the skin's base frame are the same
character in the same standing pose, so the difference between them is the
garment. The two are aligned by their alpha bounding boxes, differenced, and the
difference becomes the layer's alpha. The result is baked into the base frame's
own 512x512 coordinate space, so the app draws it 1:1 with no landmark maths.

Usage:
    python3 tool/worn_layer.py --skin penguin --garment apron
    python3 tool/worn_layer.py --all
"""
from __future__ import annotations

import argparse
import json
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKINS = os.path.join(ROOT, "assets/mascot_skins")
WORN = os.path.join(ROOT, "assets/worn")
OUT = os.path.join(ROOT, "assets/worn_layers")
INDEX = os.path.join(WORN, "index.json")
PUBSPEC = os.path.join(ROOT, "pubspec.yaml")
SIZE = 512

# Garments with sleeves or cloth that wraps the wings. The flight frames move
# the wings, so a layer cut from a standing frame would slide off them; these
# keep their generated art in the wardrobe and stay off the flying mascot until
# they get their own flight frames.
SLEEVED = {
    "hoodie", "overalls", "galabeya", "wizardrobe", "longcoat", "raincoat",
    "parka", "bomber", "cardigan", "trench", "bathrobe", "tuxedo", "jersey",
    "quilt", "puffer", "gown", "haori", "kimono", "abaya", "lonetunic",
}


def load(path: str) -> Image.Image:
    return Image.open(path).convert("RGBA")


def bbox(im: Image.Image):
    b = im.getbbox()
    return b or (0, 0, im.width, im.height)


def align_to_base(base: Image.Image, worn: Image.Image) -> Image.Image:
    """Put the worn character into the base frame's box: same height, same feet."""
    bb = bbox(base)
    bw, bh = bb[2] - bb[0], bb[3] - bb[1]
    wb = bbox(worn)
    ww, wh = wb[2] - wb[0], wb[3] - wb[1]
    scale = bh / max(wh, 1)
    cut = worn.crop(wb)
    cut = cut.resize((max(1, int(round(ww * scale))), max(1, int(round(wh * scale)))), Image.LANCZOS)
    canvas = Image.new("RGBA", base.size, (0, 0, 0, 0))
    # bottom-centre of the base character box
    x = int(round((bb[0] + bb[2]) / 2 - cut.width / 2))
    y = int(round(bb[3] - cut.height))
    canvas.paste(cut, (x, y), cut)
    return canvas


def garment_mask(base: Image.Image, worn: Image.Image, tol: int = 26) -> Image.Image:
    b = np.array(base.convert("RGB")).astype(np.int16)
    w = np.array(worn.convert("RGB")).astype(np.int16)
    wa = np.array(worn.getchannel("A")).astype(np.int16)
    ba = np.array(base.getchannel("A")).astype(np.int16)
    diff = np.abs(b - w).max(axis=2)
    # where the worn character covers something the base frame had (or the other
    # way round), that is the garment
    changed = (diff > tol) | ((wa > 40) & (ba < 40))
    m = Image.fromarray((changed * 255).astype(np.uint8), "L")
    m = m.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))
    m = m.filter(ImageFilter.MaxFilter(3))
    return m


def do_one(skin: str, garment: str) -> bool:
    worn_p = os.path.join(WORN, skin, garment + ".webp")
    base_p = os.path.join(SKINS, skin, "rig/frames/base.webp")
    if not (os.path.exists(worn_p) and os.path.exists(base_p)):
        print("MISSING %s %s" % (skin, garment), file=sys.stderr)
        return False
    base = load(base_p)
    worn = align_to_base(base, load(worn_p))
    mask = garment_mask(base, worn)
    arr = np.array(worn)
    arr[:, :, 3] = np.minimum(arr[:, :, 3], np.array(mask))
    layer = Image.fromarray(arr, "RGBA")
    d = os.path.join(OUT, skin)
    os.makedirs(d, exist_ok=True)
    dest = os.path.join(d, garment + ".webp")
    layer.save(dest, "WEBP", quality=90, method=6)
    covered = float((np.array(mask) > 127).mean())
    print("OK %-12s %-12s %6d B  garment covers %.1f%% of the frame" % (skin, garment, os.path.getsize(dest), covered * 100))
    return True


def add_pubspec() -> None:
    txt = open(PUBSPEC).read()
    if "assets/worn_layers/" not in txt:
        txt = txt.replace("    - assets/worn/\n", "    - assets/worn/\n    - assets/worn_layers/\n", 1)
        open(PUBSPEC, "w").write(txt)
        print("pubspec: added assets/worn_layers/")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--skin")
    ap.add_argument("--garment")
    ap.add_argument("--all", action="store_true")
    a = ap.parse_args()
    add_pubspec()
    if a.all:
        idx = json.load(open(INDEX))
        n = 0
        made: dict[str, list[str]] = {}
        for skin, gs in idx.items():
            for g in gs:
                if g in SLEEVED:
                    continue
                dest = os.path.join(OUT, skin, g + ".webp")
                if os.path.exists(dest):
                    made.setdefault(skin, []).append(g)
                    continue
                if do_one(skin, g):
                    made.setdefault(skin, []).append(g)
                    n += 1
                    # write the index as we go: a 110s shell limit can stop this
                    # loop halfway, and a missing index hides layers that exist
                    out_index = os.path.join(OUT, "index.json")
                    old = json.load(open(out_index)) if os.path.exists(out_index) else {}
                    for k, v in old.items():
                        made[k] = sorted(set(made.get(k, [])) | set(v))
                    json.dump({k: sorted(set(v)) for k, v in made.items()},
                              open(out_index, "w"), indent=1, sort_keys=True)
        # merge with what earlier runs already produced
        out_index = os.path.join(OUT, "index.json")
        if os.path.exists(out_index):
            old = json.load(open(out_index))
            for k, v in old.items():
                made.setdefault(k, sorted(set(made.get(k, [])) | set(v)))
        for k in made:
            made[k] = sorted(set(made[k]))
        os.makedirs(OUT, exist_ok=True)
        json.dump(made, open(out_index, "w"), indent=1, sort_keys=True)
        print("layers:", n)
    if not (a.skin and a.garment):
        ap.error("--skin and --garment, or --all")
    sys.exit(0 if do_one(a.skin, a.garment) else 1)


if __name__ == "__main__":
    main()
