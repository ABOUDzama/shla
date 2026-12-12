#!/usr/bin/env python3
"""Put a form's frames in the frame properly, and give them the artist's eye.

Two rules, both scripts:

1. A body fits the frame; it does not match another body's height. Every frame is
   scaled by the largest factor that keeps its aspect inside the canvas less an
   margin, then bottom-aligned on the base rig's floor and centred on its centre.
   A rounder body stays rounder at 48 px and a taller crest stays taller.

2. The eye is the artist's. It is cut once by tool/make_eye_sprite.py and placed
   here at each frame's own eye coordinates, scaled nearest from the master's eye
   box to this frame's, lid untouched.

    python3 tool/fit_form.py --skin winter
"""
import argparse, glob, os, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import form_frames as F


def fit_frame(im, base_bbox):
    a = np.array(im.convert("RGBA"))
    op = a[..., 3] > 40
    ys, xs = np.nonzero(op)
    if not len(ys):
        return im
    x0, y0, x1, y1 = xs.min(), ys.min(), xs.max(), ys.max()
    w, h = x1 - x0 + 1, y1 - y0 + 1
    s = min((F.CANVAS - 2 * 8) / w, (F.CANVAS - 2 * 8) / h)
    crop = im.convert("RGBA").crop((x0, y0, x1 + 1, y1 + 1))
    crop = crop.resize((max(1, round(w * s)), max(1, round(h * s))), Image.NEAREST)
    out = Image.new("RGBA", (F.CANVAS, F.CANVAS), (0, 0, 0, 0))
    cx = (base_bbox[0] + base_bbox[2]) // 2
    out.alpha_composite(crop, (cx - crop.width // 2, base_bbox[3] - crop.height + 1))
    return out


def place_eyes(im):
    a = np.array(im.convert("RGBA"))
    for name, rect in zip(("eye_l", "eye_r"), F.eye_rects(a)):
        sp, anc = F.eye_sprite(name)
        if sp is None or not anc:
            continue
        br_, im_ = anc["rect"], anc["img"]
        sx = (rect[2] - rect[0]) / float(br_[2] - br_[0])
        sy = (rect[3] - rect[1]) / float(br_[3] - br_[1])
        w = max(1, int(round((im_[2] - im_[0]) * sx)))
        h = max(1, int(round((im_[3] - im_[1]) * sy)))
        x = int(round(rect[0] + (im_[0] - br_[0]) * sx))
        y = int(round(rect[1] + (im_[1] - br_[1]) * sy))
        im.alpha_composite(sp.resize((w, h), Image.NEAREST), (x, y))
    return im


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--skin", required=True)
    ap.add_argument("--out", default=None)
    ap.add_argument("--only", default=None)
    ap.add_argument("--no-fit", action="store_true",
                    help="eyes only: keep the frame's own placement")
    a = ap.parse_args()
    root = os.path.join(F.ROOT, "assets/mascot_skins", a.skin, "rig")
    out_dir = a.out or os.path.join(root, "frames")
    base = np.array(Image.open(os.path.join(F.SRC, "base.png")).convert("RGBA"))
    bop = base[..., 3] > 40
    bys, bxs = np.nonzero(bop)
    base_bbox = (bxs.min(), bys.min(), bxs.max(), bys.max())
    src_dir = os.path.join(root, "frames")
    files = []
    if a.only:
        files.append(os.path.join(src_dir, a.only + ".png"))
    else:
        for p in ("fr_*", "fl_*"):
            files += sorted(glob.glob(os.path.join(src_dir, p + ".png")))
    if not a.only:
        for extra in ("idle_nocrest.png",):
            f = os.path.join(root, extra)
            if os.path.exists(f):
                files.append(f)
    print("frames", len(files))
    for f in files:
        im = Image.open(f).convert("RGBA")
        before = im.size
        if not a.no_fit:
            im = fit_frame(im, base_bbox)
        im = place_eyes(im)
        dst = os.path.join(out_dir, os.path.basename(f))
        im.save(dst)
        arr = np.array(im)
        ys, xs = np.nonzero(arr[..., 3] > 40)
        print(" ", os.path.basename(f), "->", xs.max() - xs.min() + 1, "x", ys.max() - ys.min() + 1)


if __name__ == "__main__":
    main()
