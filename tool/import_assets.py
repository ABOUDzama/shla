#!/usr/bin/env python3
"""Bring delivered character and garment art into the repo at the size the rig uses.

The deliveries are 1254x1254 RGBA (two characters are taller than wide) with a
real transparent background. The rig does not use that: `bird_frame.rig_target()`
normalises every character to the base frame's ink height, 360 px on a 384 canvas,
and the app's own frame art is 384. So a 1254 px delivery is 3.5x the working size
and roughly three times the bytes for nothing a phone can show.

Storage size: 2x the rig target.

  - a character is stored cropped to its ink and scaled so its ink is 720 px tall
    (2 x 360). That covers a device pixel ratio of 2 at the largest size the app
    draws a character, and it is the size the rig will resample to anyway.
  - a garment is stored on the 384 canvas at the size it will be worn, because its
    position on that canvas *is* the placement. Rendering it larger would mean
    changing the placement arithmetic in the app for no gain: the store tile is
    48 logical px and the card is 170.

Nothing is cropped that the artist did not already crop: a character taller than
wide is padded with transparency to a square canvas, never cut.

    python3 tool/import_assets.py --characters
    python3 tool/import_assets.py --garments
    python3 tool/import_assets.py --dry-run --characters
"""
from __future__ import annotations
import argparse
import glob
import json
import os
import re

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIRDS = os.path.join(ROOT, "assets/mascot_source")
OUTFITS = os.path.join(ROOT, "assets/mascot_skins/outfits")
CANVAS = 384
CHAR_H = 720          # 2 x the rig target of 360
GARMENT_W = 384       # the placement canvas

# every delivered file, by the name in its filename
CHARACTERS = ["owl", "rooster", "peacock", "penguin", "duck", "parrot", "flamingo",
              "hoopoe", "toucan", "hummingbird", "fennec", "jerboa", "donkey",
              "pelican", "hedgehog", "crocodile", "chameleon", "goat"]
# already in the app under the same name; the delivered copy is not adopted
EXISTING = {"cape", "jersey", "apron", "labcoat", "hoodie", "tuxedo"}


def find(prefixes, name):
    for p in prefixes:
        hits = glob.glob(os.path.join("/downloads", p))
        for h in hits:
            base = os.path.basename(h)
            if re.search(r"(^|[_-])" + re.escape(name) + r"([-_.]|$)", base):
                return h
    return None


def ink(im):
    a = np.array(im.convert("RGBA"))
    al = a[..., 3] > 8
    ys, xs = np.where(al)
    return a, (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)


def import_character(name, dry=False):
    src = find(["b*_*.png", "new_*_*.png"], name)
    if src is None:
        return {"id": name, "error": "not found"}
    im = Image.open(src).convert("RGBA")
    a, bb = ink(im)
    crop = im.crop(bb)
    s = CHAR_H / crop.height
    w = max(1, round(crop.width * s))
    art = crop.resize((w, CHAR_H), Image.LANCZOS)
    # square canvas, transparent padding, never a crop
    side = max(w, CHAR_H)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.alpha_composite(art, ((side - w) // 2, 0))
    dst_dir = os.path.join(BIRDS, name)
    dst = os.path.join(dst_dir, "art.png")
    if not dry:
        os.makedirs(dst_dir, exist_ok=True)
        canvas.save(dst, optimize=True)
        with open(os.path.join(dst_dir, "meta.json"), "w", encoding="utf-8") as f:
            json.dump(dict(id=name, source=os.path.basename(src),
                           source_size=list(im.size), ink_bbox=list(bb),
                           stored=list(canvas.size), ink_height=CHAR_H,
                           rig_target_height=360, scale_from_source=round(s, 4),
                           padded=(side != w)), f, indent=1)
    return {"id": name, "source": os.path.basename(src), "ink": bb,
            "stored": canvas.size, "bytes": os.path.getsize(dst) if not dry else 0}


def garment_rule(a, bb):
    """Neck point and shoulder width, measured off the garment's own alpha.

    A garment is delivered neck-up, so the top row of its ink is its neck opening
    and the centre of that row is the point that has to land on the wearer's
    collar. Its shoulder width is the ink width a fifth of the way down, which is
    where a coat, a cape and a poncho all carry the widest part of their top.
    """
    al = a[..., 3] > 8
    x0, y0, x1, y1 = bb
    h = y1 - y0
    top = np.where(al[y0])[0]
    neck_x = (top.min() + top.max()) / 2.0
    rows = {}
    for y in range(y0, y1):
        xx = np.where(al[y])[0]
        if len(xx):
            rows[y] = (int(xx.min()), int(xx.max()))
    sh_y = y0 + int(round(0.18 * h))
    sh = rows.get(sh_y, rows[y0])
    return dict(neck=[round(float(neck_x), 1), float(y0)],
                shoulder_y=sh_y, shoulder_w=sh[1] - sh[0] + 1,
                height=h, width=x1 - x0)


def import_garment(name, dry=False):
    src = find(["wear_*.png"], name)
    if src is None:
        return {"id": name, "error": "not found"}
    im = Image.open(src).convert("RGBA")
    a, bb = ink(im)
    rule = garment_rule(a, bb)
    return {"id": name, "source": os.path.basename(src), "ink": bb, **rule}


REVIEWED = ("longcoat", "poncho", "bomber", "trench", "parka", "raincoat", "puffer", "duffel",
            "abaya", "overalls", "shawl",
            "bathrobe", "gown", "galabeya", "wizardrobe", "kimono", "haori", "lonetunic", "cardigan", "quilt")


def place_garment(name, dry=False):
    """Bake only reviewed fits. Unknown pieces must not enter the wardrobe."""
    if name not in REVIEWED:
        raise ValueError(f"{name}: no reviewed fit")
    src = find(["wear_*.png"], name)
    if src is None:
        raise ValueError(f"{name}: source missing")
    im = Image.open(src).convert("RGBA")
    pixels, bbox = ink(im)
    rule = garment_rule(pixels, bbox)
    crop = im.crop(bbox)
    with open(os.path.join(ROOT, "tool/outfit_anchors.json"), encoding="utf-8") as f:
        fit = json.load(f)
    anchor = fit["anchors"]["collar"]
    # Garments are adapted to the measured belly span and collar-to-waist
    # drop. A drape covers the shoulders; a jacket ends below the waist.
    config = fit["items"][name]
    w, h = config["width"], config["height"]
    art = crop.resize((w, h), Image.LANCZOS)
    # Some neckline edges have one isolated tassel or shoulder pixel first.
    # Use the midpoint over the upper neckline rather than that first pixel.
    if name == "poncho":
        a = np.asarray(crop.getchannel('A'))
        rows = a[round(.04*crop.height):round(.14*crop.height)] > 128
        _ys, xs = np.nonzero(rows)
        rel_neck = (xs.min() + xs.max() + 1) / (2 * crop.width)
    else:
        rel_neck = (rule["neck"][0] - bbox[0]) / crop.width
    left, top = round(anchor[0] - w * rel_neck), round(anchor[1])
    if not (0 <= left < left + w <= CANVAS and 0 <= top < top + h <= CANVAS):
        raise ValueError(f"{name}: layer would be clipped")
    canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    canvas.alpha_composite(art, (left, top))
    meta = dict(name=name, anchor="collar", anchor_xy=anchor, ref="top",
                placed=dict(width=w, height=h, left=left, top=top),
                bbox=list(canvas.getbbox()), source=os.path.basename(src))
    if not dry:
        d = os.path.join(OUTFITS, name)
        os.makedirs(d, exist_ok=True)
        canvas.save(os.path.join(d, "layer.png"), optimize=True)
        crop.thumbnail((96, 96), Image.LANCZOS)
        icon = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        icon.alpha_composite(crop, ((96-crop.width)//2, (96-crop.height)//2))
        icon.save(os.path.join(d, "icon.png"), optimize=True)
        with open(os.path.join(d, "meta.json"), "w", encoding="utf-8") as f:
            json.dump(meta, f, indent=2)
    return meta


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--characters", action="store_true")
    ap.add_argument("--garments", action="store_true")
    ap.add_argument("--place", choices=REVIEWED,
                    help="bake a reviewed fit onto the placement canvas")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--out", default="/downloads/import_report.json")
    a = ap.parse_args()
    rep = {}
    if a.characters:
        rows = []
        for n in CHARACTERS:
            r = import_character(n, a.dry_run)
            rows.append(r)
            print("%-12s %-34s ink %-26s stored %-12s %6.0f KB" % (
                r["id"], r.get("source", "?"), str(r.get("ink")),
                str(r.get("stored")), r.get("bytes", 0) / 1024))
        rep["characters"] = rows
    if a.garments:
        names = []
        for p in sorted(glob.glob("/downloads/wear_*.png")):
            m = re.search(r"wear_\d+_([a-z]+)-", os.path.basename(p))
            if m and m.group(1) not in names:
                names.append(m.group(1))
        rows = []
        for n in names:
            r = import_garment(n, a.dry_run)
            if n in EXISTING:
                r["skipped"] = "already in the app under this id"
            rows.append(r)
            print("%-14s %-34s neck %-16s shoulder %s" % (
                r["id"], r.get("source", "?"), str(r.get("neck")),
                r.get("shoulder_w")))
        rep["garments"] = rows
    if a.place:
        rep["placed"] = [place_garment(a.place, a.dry_run)]
        print(rep["placed"][0])
    with open(a.out, "w", encoding="utf-8") as f:
        json.dump(rep, f, indent=1)
    print("wrote", a.out)


if __name__ == "__main__":
    main()
