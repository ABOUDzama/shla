#!/usr/bin/env python3
"""Pose a cut bird and render it at the rig's framing.

The parts come from tool/bird_parts.py, which measures the joints off the art.
This assembles them: each part is rotated about its own measured pivot and drawn
in z-order body -> wings -> head. No repainting, no warp, no scaling per part:
every pixel in every frame is the artist's own, moved rigidly.

The zero pose is checked against the artist's own image, so a bad pivot or a
part drawn in the wrong order shows up as a pixel difference rather than as a
frame that merely looks odd.

    python3 tool/bird_frame.py --id pigeon --pose idle
    python3 tool/bird_frame.py --id pigeon --pose wingsup --sizes 384,152,48
"""
from __future__ import annotations
import argparse, json, os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIRDS = os.path.join(ROOT, "assets/mascot_birds")
RIG_BASE = os.path.join(ROOT, "assets/mascot_rig/frames/base.webp")
CANVAS = 384
ORDER = ["body", "wingL", "wingR", "head"]

# Poses are angles in degrees about each part's measured pivot, plus a
# translation in art pixels. Positive angle = clockwise on screen.
POSES = {
    "idle": {},
    "wingsup": {"wingL": {"angle": -30}, "wingR": {"angle": 30}},
    "wingsmid": {"wingL": {"angle": -17}, "wingR": {"angle": 17}},
    "wingsdown": {"wingL": {"angle": 16}, "wingR": {"angle": -16}},
    "headtilt": {"head": {"angle": 7}},
    "headtilt_l": {"head": {"angle": -7}},
    "bob": {"head": {"dy": -8}, "global": {"dy": 5}},
    "fly": {"wingL": {"angle": -30}, "wingR": {"angle": 30}, "head": {"angle": 5},
            "global": {"angle": -7}},
    "glide": {"wingL": {"angle": -18}, "wingR": {"angle": 18}, "global": {"angle": -4, "dy": 3}},
}


def rig_target():
    a = np.array(Image.open(RIG_BASE).convert("RGBA"))
    al = a[..., 3] > 60
    ys, xs = np.where(al)
    return dict(w=int(xs.max() - xs.min() + 1), h=int(ys.max() - ys.min() + 1),
                cx=(xs.min() + xs.max()) / 2.0, bottom=int(ys.max()))


def place(im_art, size, target):
    """Scale the art so the bird is as tall as the rig's bird, and put its feet
    on the rig's feet line, centred."""
    s = target["h"] / size[1]
    w = int(round(size[0] * s))
    h = int(round(size[1] * s))
    im = im_art.resize((w, h), Image.LANCZOS)
    canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    x = int(round(target["cx"] - w / 2.0))
    y = int(round(target["bottom"] - h))
    canvas.alpha_composite(im, (x, y))
    return canvas


def compose(bird_id, pose, target=None):
    d = os.path.join(BIRDS, bird_id)
    man = json.load(open(os.path.join(d, "manifest.json")))
    pivots = {"wingL": man["wingL"]["pivot"], "wingR": man["wingR"]["pivot"],
              "head": man["neck"]["pivot"], "body": (man["size"][0] / 2, man["size"][1])}
    W, H = man["size"]
    acc = np.zeros((H, W, 4), np.uint8)
    for name in ORDER:
        part = Image.open(os.path.join(d, "parts", name + ".png")).convert("RGBA")
        p = pose.get(name, {})
        ang = p.get("angle", 0.0)
        dx = p.get("dx", 0.0)
        dy = p.get("dy", 0.0)
        if ang or dx or dy:
            px, py = pivots[name]
            th = np.deg2rad(ang)
            c, s = np.cos(th), np.sin(th)
            # affine: rotate about (px,py), then translate
            a = c; b = s; dd = -s; e = c
            tx = px - (c * px + s * py) + dx
            ty = py - (-s * px + c * py) + dy
            part = part.transform((W, H), Image.AFFINE, (a, b, tx, dd, e, ty),
                                  resample=Image.BICUBIC)
        pa = np.array(part)
        sel = pa[:, :, 3] > 0
        acc[sel] = pa[sel]
    out = Image.fromarray(acc, "RGBA")
    g = pose.get("global")
    if g:
        # a whole-bird move: every part rides it, so it cannot open a seam
        ang = g.get("angle", 0.0); dx = g.get("dx", 0.0); dy = g.get("dy", 0.0)
        px, py = g.get("pivot", (W / 2.0, H))
        th = np.deg2rad(ang); c, s_ = np.cos(th), np.sin(th)
        tx = px - (c * px + s_ * py) + dx
        ty = py - (-s_ * px + c * py) + dy
        out = out.transform((W, H), Image.AFFINE, (c, s_, tx, -s_, c, ty),
                            resample=Image.BICUBIC)
    return out, man


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--id", required=True)
    ap.add_argument("--pose", default="idle")
    ap.add_argument("--sizes", default="384")
    ap.add_argument("--out", default="/downloads")
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    pose = POSES.get(a.pose, {})
    if a.pose not in POSES:
        pose = json.loads(a.pose)
    art, man = compose(a.id, pose)
    if a.check:
        ref = Image.open(os.path.join(BIRDS, a.id, "art.png")).convert("RGBA")
        A = np.array(art).astype(int)
        R = np.array(ref).astype(int)
        m = (A[..., 3] > 0) | (R[..., 3] > 0)
        d = np.abs(A - R)
        print("zero pose vs the artist's own image: rgb max %d, alpha max %d, differing px %d of %d"
              % (int(d[..., :3][m].max()), int(d[..., 3][m].max()), int((d.max(-1)[m] > 0).sum()), int(m.sum())))
    tgt = rig_target()
    os.makedirs(a.out, exist_ok=True)
    for s in [int(x) for x in a.sizes.split(",")]:
        im = place(art, man["size"], tgt)
        im = im.resize((s, s), Image.LANCZOS)
        fn = os.path.join(a.out, "bird_%s_%s_%d.png" % (a.id, a.pose, s))
        im.save(fn)
        print(fn)


if __name__ == "__main__":
    main()
