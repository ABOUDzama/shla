#!/usr/bin/env python3
"""Whole-body motion for a character that has only one standing pose.

The 18 delivered characters have one drawing each. Cutting them into head and
wing parts is the better rig, but it does not exist yet, so a character would sit
still in a party game. This builds the rig's own 30 frame names out of whole-body
transforms of the character's own pixels: bob, tilt, squash and hop. Nothing is
repainted and nothing is cut, so what moves is the artist's drawing.

The bird is placed on the 384 canvas the same way tool/bird_frame.py places one:
scaled to the base bird's silhouette height, centred on its centre line, feet on
its feet line. Every frame is that same drawing, rotated about the body, moved,
and squashed against the feet.

    python3 tool/body_motion.py --id duck
    python3 tool/body_motion.py --all
"""
from __future__ import annotations
import argparse, glob, json, os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets/mascot_source")
OUT = os.path.join(ROOT, "assets/mascot_skins")
BASE = os.path.join(ROOT, "assets/mascot_rig/frames/base.webp")
CANVAS = 384

# name: (rotate about the body in degrees, dy px, squash on the vertical)
# Positive angle is clockwise on screen. dy negative is up.
FRAMES = {
    "base": (0, 0, 1.0),
    "fr_idle1": (0, 0, 1.0),
    "fr_idle2": (0, -3, 1.005),
    "fr_idle3": (0, -5, 1.01),
    "fr_idle4": (0, -3, 1.005),
    "fr_idle5": (0, -1, 1.0),
    "fr_blink": (0, 0, 0.985),
    "fr_angry": (3, 2, 1.03),
    "fr_laugh": (0, -6, 1.0),
    "fr_love": (-3, -2, 1.0),
    "fr_nope": (-6, 0, 1.0),
    "fr_ok": (4, -2, 1.0),
    "fr_party": (5, -9, 1.0),
    "fr_sad": (-2, 4, 0.97),
    "fr_sleepy": (-4, 6, 0.96),
    "fr_think": (6, 0, 1.0),
    "fr_wow": (0, -8, 1.02),
    "fr_cool": (-5, -1, 1.0),
    "fr_hi": (3, -7, 1.0),
    "fl_mid": (-4, -3, 1.0),
    "fl_up": (-8, -7, 1.0),
    "fl_up45": (-6, -5, 1.0),
    "fl_dn45": (6, 4, 1.0),
    "fl_down": (9, 7, 0.98),
    "fl_glide": (-2, -2, 1.0),
    "fl_bank": (-10, -4, 1.0),
    "fl_dnback": (7, 5, 0.98),
    "fl_rec45": (4, 2, 1.0),
    "fl_recback": (2, 1, 1.0),
    "fl_rechi": (-7, -6, 1.0),
    "fl_reclow": (-3, -1, 1.0),
}


def target():
    a = np.array(Image.open(BASE).convert("RGBA"))
    al = a[..., 3] > 60
    ys, xs = np.where(al)
    return dict(h=int(ys.max() - ys.min() + 1), cx=(xs.min() + xs.max()) / 2.0,
                bottom=int(ys.max()))


def place(art, t):
    bb = art.getchannel("A").getbbox()
    crop = art.crop(bb)
    s = t["h"] / crop.height
    w, h = max(1, round(crop.width * s)), max(1, round(crop.height * s))
    im = crop.resize((w, h), Image.LANCZOS)
    canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    canvas.alpha_composite(im, (int(round(t["cx"] - w / 2.0)), int(t["bottom"] - h)))
    return canvas


def frame_of(rest, angle, dy, squash):
    """Rotate about the body's middle, squash against the feet line, then move."""
    bb = rest.getchannel("A").getbbox()
    if bb is None:
        return rest
    pivot = ((bb[0] + bb[2]) / 2.0, bb[3] - (bb[3] - bb[1]) * 0.45)
    im = rest
    if angle:
        im = im.rotate(angle, resample=Image.BICUBIC, center=pivot)
    if squash != 1.0:
        h = im.height
        im = im.resize((im.width, max(1, int(round(h * squash)))), Image.LANCZOS)
        # keep the feet where they were: the squash grows or shrinks upwards
        im = im.crop((0, im.height - h, im.width, im.height)) if im.height >= h else im
        if im.height != h:
            pad = Image.new("RGBA", (im.width, h), (0, 0, 0, 0))
            pad.alpha_composite(im, (0, h - im.height))
            im = pad
    if dy:
        moved = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
        moved.alpha_composite(im, (0, int(round(dy))))
        im = moved
    return im


def build(bid):
    src = os.path.join(SRC, bid, "art.png")
    if not os.path.exists(src):
        raise SystemExit(f"{bid}: no art at {src}")
    rest = place(Image.open(src).convert("RGBA"), target())
    out = os.path.join(OUT, bid, "rig", "frames")
    os.makedirs(out, exist_ok=True)
    for name, (angle, dy, squash) in FRAMES.items():
        frame_of(rest, angle, dy, squash).save(os.path.join(out, name + ".png"), optimize=True)
    return out, len(FRAMES)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--id")
    ap.add_argument("--all", action="store_true")
    a = ap.parse_args()
    if a.all:
        ids = sorted(os.path.basename(os.path.dirname(p))
                     for p in glob.glob(os.path.join(SRC, "*", "art.png")))
    elif a.id:
        ids = [a.id]
    else:
        ap.error("--id or --all")
    for bid in ids:
        out, n = build(bid)
        print("%-12s %d frames -> %s" % (bid, n, os.path.relpath(out, ROOT)))


if __name__ == "__main__":
    main()
