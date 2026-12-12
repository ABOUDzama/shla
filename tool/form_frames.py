#!/usr/bin/env python3
"""Build a whole-form 31-frame rig from one approved character art.

The 31 frames are 20 standing expressions and 11 flying frames at one head
scale (see tool/RIG_NOTES.md). So a form is not redrawn frame by frame: the
base rig supplies the poses, this script supplies the character.

Per frame: classify the base frame into body / belly / beak / feet / crest by
hue, repaint each region with the form's own palette while keeping the base's
shading (value is rescaled against the region's own median), erase the base
crest, then place the form's crest sprite once at that frame's own skull apex,
rotated by that frame's head roll read from the angle of the eye pair.

    python3 tool/form_frames.py --art <keyed.png> --sample
    python3 tool/form_frames.py --art <keyed.png> --out assets/mascot_skins/<id>/rig/frames
"""
from __future__ import annotations
import argparse, glob, math, os
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CANVAS = 384
SRC = os.path.join(ROOT, "assets/mascot_rig/frames")


def hsv(a):
    a = a.astype(np.float64)
    mx = a[..., :3].max(2) / 255.0
    mn = a[..., :3].min(2) / 255.0
    d = np.maximum(mx - mn, 1e-9)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    h = np.where(mx * 255 == r, ((g - b) / (d * 255)) % 6,
                 np.where(mx * 255 == g, (b - r) / (d * 255) + 2,
                          (r - g) / (d * 255) + 4)) * 60
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-9), 0.0)
    return h, s, mx


def to_rgb(h, s, v):
    hh = (h % 360) / 60.0
    c = v * s
    x = c * (1 - np.abs(hh % 2 - 1))
    m = v - c
    rr = np.zeros_like(c); gg = np.zeros_like(c); bb = np.zeros_like(c)
    for lo, hi, f in [(0, 1, lambda: (c, x, 0)), (1, 2, lambda: (x, c, 0)),
                      (2, 3, lambda: (0, c, x)), (3, 4, lambda: (0, x, c)),
                      (4, 5, lambda: (x, 0, c)), (5, 6, lambda: (c, 0, x))]:
        msk = (hh >= lo) & (hh < hi)
        r_, g_, b_ = f()
        rr = np.where(msk, r_, rr); gg = np.where(msk, g_, gg); bb = np.where(msk, b_, bb)
    return np.clip(np.dstack([(rr + m) * 255, (gg + m) * 255, (bb + m) * 255]), 0, 255)


def regions(a):
    op = a[..., 3] > 40
    h, s, v = hsv(a)
    ys, xs = np.where(op)
    y0, y1 = ys.min(), ys.max()
    rows = np.arange(a.shape[0])[:, None]
    body = op & (h > 170) & (h < 275) & (s > 0.30) & (v > 0.25)
    belly = op & (h > 25) & (h < 75) & (s > 0.35) & (v > 0.4)
    warm = op & (h >= 5) & (h <= 32) & (s > 0.45) & (v > 0.35)
    feet = warm & (rows > y0 + (y1 - y0) * 0.72)
    beak = warm & ~feet
    crest = op & ((((h > 320) | (h < 8)) & (s > 0.4)) | ((h > 80) & (h < 170) & (s > 0.35)))
    return dict(op=op, body=body, belly=belly, beak=beak, feet=feet, crest=crest, h=h, s=s, v=v)


def skull_apex(op):
    ys, xs = np.where(op)
    y0, y1 = ys.min(), ys.max()
    upper = op.copy()
    upper[y0 + int((y1 - y0) * 0.55):, :] = False
    dt = ndimage.distance_transform_edt(upper)
    cy, cx = np.unravel_index(np.argmax(dt), dt.shape)
    return int(round(cy - dt[cy, cx])), int(cx)


def head_roll(a, op):
    h, s, v = hsv(a)
    ys, xs = np.where(op)
    y0, y1 = ys.min(), ys.max()
    band = np.zeros_like(op)
    band[y0:y0 + int((y1 - y0) * 0.55), :] = True
    dark = op & band & (v < 0.25)
    mid = (xs.min() + xs.max()) // 2
    L, R = dark[:, :mid], dark[:, mid:]
    ly, lx = np.where(L); ry, rx = np.where(R)
    if not len(ly) or not len(ry):
        return 0.0
    return float(np.degrees(np.arctan2(ry.mean() - ly.mean(), (rx.mean() + mid) - lx.mean())))


def palette(art):
    """Sample the form's own colours without trusting its colour separation.

    The approved art is first put on the 384 canvas at the base silhouette
    height. Region masks then come from geometry and from the two detectors
    that are reliable on a rendered character shot (a near-white belly and a
    warm beak), not from the base's hue rules, which a frosted belly defeats.
    """
    a = np.array(Image.open(art).convert("RGBA"))
    op = a[..., 3] > 40
    ys, xs = np.where(op)
    bb = (xs.min(), ys.min(), xs.max(), ys.max())
    base = np.array(Image.open(os.path.join(SRC, "base.png")).convert("RGBA"))
    bop = base[..., 3] > 40
    bys, bxs = np.where(bop)
    bbb = (bxs.min(), bys.min(), bxs.max(), bys.max())
    # A body fits the frame; it does not match the base's height. Forcing every
    # form to the base's silhouette height is what flattened the differences the
    # bodies were drawn with: a rounder body had to get narrower to buy back the
    # height, and a taller crest was paid for out of the body. Two limits instead
    # of one number. The frame: the canvas less a margin, so a body can use the
    # room it needs. The face: the distance between the eye centres, which holds
    # every body at one scale so a big-headed one cannot grow into a giant.
    # Art that already arrives on the canvas is already placed and keeps its own
    # scale (the base rig and every form built from it). Art at another size is
    # fitted: the largest scale that keeps its aspect inside the frame, so a
    # rounder body stays rounder and a taller crest stays taller instead of being
    # squeezed to one shared height.
    MARGIN = 8
    w_ = bb[2] - bb[0] + 1
    h_ = bb[3] - bb[1] + 1
    if Image.open(art).size == (CANVAS, CANVAS):
        scale = 1.0
    else:
        scale = min((CANVAS - 2 * MARGIN) / w_, (CANVAS - 2 * MARGIN) / h_)
    crop = Image.open(art).convert("RGBA").crop((bb[0], bb[1], bb[2] + 1, bb[3] + 1))
    # NEAREST, deliberately. This is the only place in the pipeline that resizes
    # the character, and it runs on pixel art: a smoothing filter here dithers
    # every edge it touches (it is what put salt-and-pepper noise in the sclera
    # of a 384 frame built from a 320 source). If the art and the canvas ever
    # disagree in size, compose at native size and place, do not stretch.
    crop = crop.resize((max(1, round(crop.width * scale)), max(1, round(crop.height * scale))),
                       Image.NEAREST)
    master = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    master.alpha_composite(crop, ((bbb[0] + bbb[2]) // 2 - crop.width // 2, bbb[3] - crop.height + 1))
    a = np.array(master)
    op = a[..., 3] > 40
    h, s, v = hsv(a)
    rows = np.arange(a.shape[0])[:, None]
    ys, xs = np.where(op)
    y0, y1 = ys.min(), ys.max()
    base_r = regions(base)
    belly = op & (v > 0.85) & (s < 0.14)
    r_, g_, b_ = a[..., 0], a[..., 1], a[..., 2]
    warm = op & (r_ > g_ + 35) & (r_ > b_ + 35) & (r_ > 110)
    beak = warm & (rows < y0 + (y1 - y0) * 0.60)
    feet = (warm & (rows > y0 + (y1 - y0) * 0.72)) | \
           (op & (h > 170) & (h < 275) & (rows > y0 + (y1 - y0) * 0.80))
    body = op & (h > 150) & (h < 290) & (s > 0.20) & ~belly & ~feet
    if body.sum() < 500:
        body = base_r["body"] & op
    masks = dict(body=body, belly=belly, beak=beak, feet=feet)
    out = {}
    for k, m in masks.items():
        if m.sum() < 60:
            m = masks["body"]
        out[k] = (float(np.median(h[m])), float(np.median(s[m])), float(np.median(v[m])))
        out[k + "_px"] = int(m.sum())
    apex, cx = skull_apex(op)
    sprite = np.zeros_like(a)
    sprite[:apex + 2] = a[:apex + 2]
    ys2, xs2 = np.where(sprite[..., 3] > 40)
    if not len(ys2):
        raise SystemExit("no crest above the skull apex")
    out["crest"] = Image.fromarray(sprite[ys2.min():ys2.max() + 1, xs2.min():xs2.max() + 1])
    out["crest_anchor"] = (int(cx), int(apex))
    return out


def eye_keep(a, r):
    """The sclera and the pupil: the only near-white and near-black areas in the
    head. No blob hunting, no resample: just keep those pixels out of the
    palette pass so the artist's eye survives untouched."""
    alpha = a[..., 3]
    ys, _ = np.nonzero(alpha > 8)
    if not len(ys):
        return np.zeros(alpha.shape, dtype=bool)
    top = ys.min()
    yy = np.arange(alpha.shape[0])[:, None]
    head = (yy > top + 8) & (yy < top + (ys.max() - top) * 0.52)
    m = head & (((r["s"] < 0.20) & (r["v"] > 0.55)) | (r["v"] < 0.26)) & (alpha > 8)
    if m.any():
        m = ndimage.binary_dilation(m, iterations=1) & (alpha > 8)
    return m


def eye_rects(a, pad=2):
    """The two eyes as rectangles, from the master frame at its own coordinates.
    The pupils and lashes are the only near-black pixels in the head; they are
    split left from right at the widest gap in x, and each side is a box with a
    few pixels of pad. Returned as boxes because a body's own eye geometry is
    what the artist's eye sprite is fitted into."""
    alpha = a[..., 3]
    v = hsv(a)[2]
    ys, _ = np.nonzero(alpha > 8)
    if not len(ys):
        return []
    top, bot = ys.min(), ys.max()
    yy = np.arange(alpha.shape[0])[:, None]
    dark = (v < 0.20) & (alpha > 8) & (yy > top + 6) & (yy < top + (bot - top) * 0.55)
    lab, n = ndimage.label(dark)
    if n == 0:
        return []
    sizes = ndimage.sum(dark, lab, range(1, n + 1))
    solid = np.zeros_like(dark)
    for i in range(n):
        if sizes[i] >= 20:
            solid |= (lab == i + 1)
    pys, pxs = np.nonzero(solid)
    if not len(pxs):
        return []
    hist = np.bincount(pxs, minlength=alpha.shape[1])
    lo, hi = int(pxs.min()), int(pxs.max())
    gap, split = -1, (lo + hi) // 2
    run = 0
    for x in range(lo, hi + 1):
        if hist[x] == 0:
            run += 1
            if run > gap:
                gap, split = run, x - run // 2
        else:
            run = 0
    H, W = alpha.shape
    out = []
    for side in (pxs < split, pxs >= split):
        if not side.any():
            continue
        sy, sx = pys[side], pxs[side]
        out.append((max(0, int(sx.min()) - pad), max(0, int(sy.min()) - pad),
                    min(W, int(sx.max()) + pad + 1), min(H, int(sy.max()) + pad + 1)))
    return out


def eye_boxes(a, pad=2):
    """The two eyes as a boolean mask, from the master frame's own coordinates."""
    box = np.zeros(a.shape[:2], dtype=bool)
    for (x0, y0, x1, y1) in eye_rects(a, pad):
        box[y0:y1, x0:x1] = True
    return box


def _eye_sep(a):
    """Distance between the two eye centres: the unit that sets a body's scale."""
    r = eye_rects(a)
    if len(r) < 2:
        return 0.0
    return abs(((r[1][0] + r[1][2]) / 2.0) - ((r[0][0] + r[0][2]) / 2.0))


_SPRITES = {}


def eye_sprite(name):
    """The artist's eye, cut once by tool/make_eye_sprite.py, with its anchor."""
    if name in _SPRITES:
        return _SPRITES[name]
    img_p = os.path.join(ROOT, "tool/assets", name + ".png")
    anc_p = os.path.join(ROOT, "tool/assets/eye_sprites.json")
    if not (os.path.exists(img_p) and os.path.exists(anc_p)):
        _SPRITES[name] = (None, None)
        return _SPRITES[name]
    import json
    with open(anc_p) as f:
        anc = json.load(f)
    _SPRITES[name] = (Image.open(img_p).convert("RGBA"), anc.get(name))
    return _SPRITES[name]


def repaint(a, pal):
    r = regions(a)
    keep = eye_keep(a, r)
    h, s, v = r["h"].copy(), r["s"].copy(), r["v"].copy()
    for k in ("body", "belly", "beak", "feet"):
        m = r[k] & ~keep
        if not m.any():
            continue
        th, ts, tv = pal[k]
        cur = float(np.median(v[m])) or 1e-6
        h[m] = th
        s[m] = np.clip(ts * 0.85 + ts * 0.15 * (s[m] / max(float(np.median(s[m])), 1e-6)), 0, 1)
        if k == "beak":
            v[m] = np.clip(v[m] * 1.02, 0, 1)   # keep the base beak's 3D shading
        else:
            v[m] = np.clip(tv * (v[m] / cur), 0, 1)
    # The beak's own highlight is near-white, so the colour regions read it as
    # belly and leave it pale, which is what made the beak look like a borrowed
    # white blob. Fill the beak's holes and paint them with the beak colour too,
    # keeping each pixel's own value so the 3D shading survives.
    if r["beak"].sum() > 80:
        th, ts, tv = pal["beak"]
        filled = ndimage.binary_fill_holes(r["beak"]) & r["op"]
        inner = filled & (s < 0.34)
        if inner.any():
            h[inner] = th
            s[inner] = ts
            v[inner] = np.clip(v[inner] * 1.06, 0, 1)
    out = a.copy()
    out[..., :3] = to_rgb(h, s, v)
    # the beak carries the expression, so it is narrowed in place rather than
    # swapped for a sprite: squeeze each beak row toward its own centroid
    bm = r["beak"]
    if bm.sum() > 80:
        ys, xs = np.where(bm)
        cy, cx = float(ys.mean()), float(xs.mean())
        sq = 0.93
        src = out.copy()
        for y, x in zip(ys, xs):
            nx = int(round(cx + (x - cx) * sq))
            if 0 <= nx < out.shape[1]:
                out[y, nx] = src[y, x]
        vacated = bm.copy()
        for y, x in zip(ys, xs):
            nx = int(round(cx + (x - cx) * sq))
            if 0 <= nx < out.shape[1]:
                vacated[y, nx] = False
        if vacated.any():
            bodyc = np.median(out[..., :3][r["body"]], axis=0)
            out[vacated, :3] = bodyc
            out[vacated, 3] = 255
    return out


def build(src_path, pal, out_path=None, art=None):
    base = np.array(Image.open(src_path).convert("RGBA"))
    r = regions(base)
    apex, cx = skull_apex(r["op"])
    roll = max(-12.0, min(12.0, head_roll(base, r["op"])))
    painted = repaint(base, pal)
    kill = r["crest"].copy()
    hh, ss, vv = hsv(base)
    kill |= r["op"] & (((hh > 290) | (hh < 10)) & (ss > 0.06) | ((hh > 75) & (hh < 175) & (ss > 0.18)))
    above = np.zeros_like(r["op"])
    above[:apex + 2, :] = True
    kill |= r["op"] & above & ~(r["body"] | r["belly"])
    painted[kill, 3] = 0
    # the pale pink fringe of the erased crest: a hue operation, not a mask one
    hh2, ss2, vv2 = hsv(painted)
    head = np.zeros_like(r["op"])
    head[:apex + 96, :] = True
    pink = r["op"] & head & (((hh2 > 285) | (hh2 < 18)) & (ss2 > 0.02))
    if pink.any():
        bodyc = np.median(painted[..., :3][r["body"] & head], axis=0) if (r["body"] & head).any() else np.array([90, 165, 182])
        painted[pink, :3] = bodyc
    # edge-only grow: eat the antialiased fringe of the erased crest, never the face.
    # Each pass only adds pixels that touch the existing mask and are either pale
    # fringe (low alpha) or pink, so solid eyes and brows are never reachable.
    # The fringe is not only pink: a crest edge leaves washed-out pale pixels too,
    # and those are what stayed behind as an arc above a hat. So the grow takes any
    # pale pixel (low saturation), not just a pink one, and it is capped to the rows
    # above the brow so it can never creep into the eyes.
    rowcap = np.zeros_like(r["op"])
    rowcap[:apex + 44, :] = True
    for _ in range(6):
        hh3, ss3, vv3 = hsv(painted)
        pale = (ss3 < 0.16) | ((hh3 > 285) | (hh3 < 18)) | (painted[..., 3] < 235)
        edge = (ndimage.binary_dilation(kill, iterations=1) & ~kill & r["op"]
                & rowcap & pale)
        if not edge.any():
            break
        painted[edge, 3] = 0
        kill = kill | edge
    # Whatever the erase missed is a floating scrap of the old crest: a pale arc
    # with a mixed colour that no hue test catches. The bird is one connected
    # island, so any small island above the brow is residue and goes.
    # The arc left by the erased crest is body-hued but washed out, and it is
    # connected to the head, so the island test above cannot see it. Above the
    # brow, a pixel far less saturated than the body is residue, not bird.
    if r["body"].any():
        body_s = float(np.median(ss3[r["body"]])) if r["body"].sum() else 0.5
        wash = r["op"] & rowcap & (ss3 < body_s * 0.55) & (painted[..., 3] > 8)
        if wash.any():
            painted[wash, 3] = 0
    lab, n = ndimage.label(painted[..., 3] > 8)
    if n > 1:
        sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        biggest = int(np.argmax(sizes)) + 1
        for i in range(1, n + 1):
            if i == biggest or sizes[i - 1] >= 400:
                continue
            ys_i, _ = np.nonzero(lab == i)
            if ys_i.max() < apex + 60:
                painted[lab == i, 3] = 0
# 3. feet: grow the mask two pixels so they read chunky at 48, same shape
    fm = r["feet"]
    if fm.sum() > 80:
        grown = ndimage.binary_dilation(fm, iterations=2) & ~r["belly"] & ~r["body"]
        painted[grown, :3] = np.array(pal["feet"] and to_rgb(np.array(pal["feet"][0]), np.array(pal["feet"][1]), np.array(0.78))).reshape(3)
        painted[grown, 3] = 255
    img = Image.fromarray(painted)
    if pal.get("crest") is not None:            # a head-covering item suppresses it
        placed = pal["crest"].rotate(-roll, resample=Image.BICUBIC, expand=True)
        lay = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
        lay.alpha_composite(placed, (int(round(cx - placed.width / 2)),
                                     int(round(apex + 12 - placed.height))))
        img.alpha_composite(lay)
    if art:
        tex = _art_texture(art)
        flake = None if (pal.get("belly_material") or pal.get("belly_crescent")) else drawn_flake(160)
        img = finish(img, Image.open(src_path).convert("RGBA"), pal, tex, flake)
    # The eye is a drawn element, not something a body-colour pass may touch.
    # Last step in the chain, from the master frame's own pixels at the master's
    # own coordinates, so it is provably identical to the master on every body.
    # The beak is the artist's too: put the master's own beak back, then run the
    # gold shift on the restored copy so it keeps its shape and shading.
    # fill_holes: the beak's own highlight is low-saturation, so the detector
    # leaves a hole in the middle of the beak, and that hole is exactly what the
    # belly pass was painting white.
    bm = ndimage.binary_fill_holes(r["beak"]) & (base[..., 3] > 8)
    if bm.any() and pal.get("beak"):
        th, tsb, tvb = pal["beak"]
        hb, sb, vb = hsv(base)
        med_v = float(np.median(vb[bm])) or 1.0
        nv = np.clip(tvb * (vb[bm] / med_v), 0, 1)
        rgb = to_rgb(np.full(int(bm.sum()), th), np.full(int(bm.sum()), tsb), nv)
        arr = np.array(img)
        arr[bm, :3] = np.asarray(rgb).reshape(-1, 3) if np.asarray(rgb).ndim > 1 else np.asarray(rgb).reshape(1, 3)
        arr[bm, 3] = 255
        img = Image.fromarray(arr)
    # The open mouth carries the expression and it is the artist's: put the
    # master's own dark red back, after the gold shift, and leave it untinted.
    if bm.any():
        hb2, sb2, vb2 = hsv(base)
        mouth = (bm & (((hb2 < 25) | (hb2 > 335)) & (sb2 > 0.45) & (vb2 < 0.65)))
        if mouth.any():
            mouth = ndimage.binary_dilation(mouth, iterations=1) & bm
            arr = np.array(img)
            arr[mouth] = base[mouth]
            img = Image.fromarray(arr)
    # The eye is a drawn element, not something a body's generated art has to get
    # right. The artist's eye is cut once (tool/make_eye_sprite.py) and placed on
    # every body at that body's own eye coordinates, scaled nearest from the
    # master's eye box to this body's, so the lid stays the form's own colour and
    # the iris is the artist's on every form, including the next one built.
    for name, rect in zip(("eye_l", "eye_r"), eye_rects(base)):
        sp, anc = eye_sprite(name)
        if sp is None or not anc:
            continue
        br_, im_ = anc["rect"], anc["img"]
        sx = (rect[2] - rect[0]) / float(br_[2] - br_[0])
        sy = (rect[3] - rect[1]) / float(br_[3] - br_[1])
        w = max(1, int(round((im_[2] - im_[0]) * sx)))
        h = max(1, int(round((im_[3] - im_[1]) * sy)))
        x = int(round(rect[0] + (im_[0] - br_[0]) * sx))
        y = int(round(rect[1] + (im_[1] - br_[1]) * sy))
        spr = sp.resize((w, h), Image.NEAREST)
        img.alpha_composite(spr, (x, y))
    if out_path:
        img.save(out_path)
    return img, dict(apex=apex, cx=cx, roll=round(roll, 1))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--art", required=True)
    ap.add_argument("--out", default=None)
    ap.add_argument("--sample", action="store_true")
    ap.add_argument("--only", default=None)
    ap.add_argument("--finish", action="store_true")
    ap.add_argument("--crest-asset", default=None, help="drawn crest sprite to place instead of the art's own")
    ap.add_argument("--belly-material", default=None, help="texture image painted inside the belly")
    ap.add_argument("--no-crest", action="store_true",
                    help="skip the crest: a head-covering item suppresses it while worn")
    ap.add_argument("--beak-hue", type=float, default=None,
                    help="beak hue in degrees; the frame keeps its own shading")
    ap.add_argument("--beak-sat", type=float, default=None, help="beak saturation 0-1")
    ap.add_argument("--belly-green", action="store_true",
                    help="belly is the form's own lighter colour, not a panel")
    ap.add_argument("--belly-crescent", default=None,
                    help="sprite stamped into the belly at 0.42 of its width, with a dark outline")
    a = ap.parse_args()
    pal = palette(a.art)
    if a.crest_asset:
        cim = Image.open(a.crest_asset).convert("RGBA")
        bb = cim.getbbox()
        if bb:
            cim = cim.crop(bb)
        target_w = 44
        cim = cim.resize((target_w, max(8, round(cim.height * target_w / cim.width))), Image.LANCZOS)
        if cim.height > 70:                      # a tall ornament is capped by height, not width
            cim = cim.resize((max(8, round(cim.width * 70 / cim.height)), 70), Image.LANCZOS)
        pal["crest"] = cim
    if a.belly_material:
        pal["belly_material"] = a.belly_material
    if a.belly_green:
        bh, bs, bv = pal["body"]
        pal["belly"] = (bh, min(0.55, bs * 0.35), min(0.98, bv * 1.22))
        pal["feet"] = ((bh - 45) % 360, min(1.0, bs * 0.90), min(0.95, bv * 0.85))
    if a.belly_crescent:
        pal["belly_crescent"] = a.belly_crescent
    if a.beak_hue is not None:
        bh_, bs_, bv_ = pal["beak"]
        pal["beak"] = (a.beak_hue,
                       bs_ if a.beak_sat is None else a.beak_sat, bv_)
    if a.no_crest:
        pal["crest"] = None
    print("palette:", {k: tuple(round(x, 2) for x in v) + (pal.get(k + "_px"),) for k, v in pal.items()
                       if k in ("body", "belly", "beak", "feet")},
          "crest sprite", pal["crest"].size if pal.get("crest") else "suppressed")
    files = sorted(glob.glob(os.path.join(SRC, "*.png")))
    if a.only:
        files = [f for f in files if a.only in os.path.basename(f)]
    if a.sample:
        want = ["base.png", "fr_idle1.png", "fr_wow.png", "fr_laugh.png", "fl_mid.png", "fl_down.png"]
        files = [os.path.join(SRC, w) for w in want]
    if a.out:
        os.makedirs(a.out, exist_ok=True)
    imgs = []
    for p in files:
        im, info = build(p, pal, os.path.join(a.out, os.path.basename(p)) if a.out else None,
                         art=a.art if a.finish else None)
        imgs.append((os.path.basename(p), im))
        print(f"  {os.path.basename(p):16s} apex {info['apex']:3d} x {info['cx']:3d} roll {info['roll']:6.1f}")
    if a.sample:
        cols, rows = 3, (len(imgs) + 2) // 3
        sheet = Image.new("RGB", (cols * 400, rows * 400), (255, 246, 233))
        for i, (n, im) in enumerate(imgs):
            big = im.resize((384, 384), Image.LANCZOS)
            sheet.paste(big, ((i % cols) * 400 + 8, (i // cols) * 400 + 8), big)
        sheet.save("/downloads/form_frames_sample.png")
        print("sheet /downloads/form_frames_sample.png")



# ---------------------------------------------------------------- finish pass
def _blur(mask, sigma):
    return ndimage.gaussian_filter(mask.astype(np.float64), sigma)


def _art_texture(art):
    """High-pass of the approved art's body: facet lines without the picture."""
    a = np.array(Image.open(art).convert("RGBA")).astype(np.float64)
    op = a[..., 3] > 40
    lum = a[..., :3].mean(2)
    low = ndimage.gaussian_filter(lum, 3.0)
    hp = lum - low
    hp = hp * op
    # normalise to -1..1 inside the silhouette
    s = np.abs(hp[op]).max() or 1.0
    return np.clip(hp / s, -1, 1), op


def drawn_flake(size=128, colour=(104, 166, 206)):
    """A clean six-fold snowflake on transparency, drawn once.

    The approved art's belly carries scattered frost around the carved flake, so
    any crop of it inherits speckle. This has nothing to inherit.
    """
    S = 4
    n = size * S
    img = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(img)
    cx = cy = n / 2
    r = n * 0.46
    for k in range(6):
        a = math.radians(k * 60)
        x2, y2 = cx + r * math.sin(a), cy - r * math.cos(a)
        d.line([(cx, cy), (x2, y2)], fill=255, width=int(n * 0.045))
        for f, L in ((0.45, 0.30), (0.68, 0.22), (0.85, 0.14)):
            bx, by = cx + r * f * math.sin(a), cy - r * f * math.cos(a)
            for sgn in (-1, 1):
                b = a + sgn * math.radians(55)
                d.line([(bx, by), (bx + r * L * math.sin(b), by - r * L * math.cos(b))],
                       fill=255, width=int(n * 0.035))
    d.ellipse([cx - n * 0.05, cy - n * 0.05, cx + n * 0.05, cy + n * 0.05], fill=255)
    img = img.resize((size, size), Image.LANCZOS)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.putalpha(img)
    rgb = Image.new("RGB", (size, size), colour)
    out.paste(rgb, (0, 0), img)
    return out


def _snowflake(art):
    """The carved flake from the approved art's belly, as its own alpha sprite."""
    a = np.array(Image.open(art).convert("RGBA")).astype(np.float64)
    h, s, v = hsv(a)
    op = a[..., 3] > 40
    flake = op & (h > 170) & (h < 275) & (s > 0.06) & (s < 0.40) & (v > 0.55) & (v < 0.95)
    ys, xs = np.where(op)
    mid = (ys.min() + ys.max()) // 2
    flake[:mid, :] = False                       # keep the belly half only
    if flake.sum() < 200:
        return None
    ys, xs = np.where(flake)
    crop = flake[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    img = Image.fromarray((crop * 255).astype(np.uint8), "L")
    return img


def finish(img, base, pal, tex, flake):
    """Give the repainted body the approved character's finish.

    Soft-edged shaded belly with the form's own belly material inside it, a rim
    light on the lit side, and a faint facet texture carried from the approved
    art. Everything is driven by the base frame's own shading, so the form stays
    lit the same way as the rest of the app.
    """
    out = np.array(img).astype(np.float64)
    ba = np.array(base).astype(np.float64)
    br = regions(ba)
    base_lum = ba[..., :3].mean(2)
    # The sclera is the brightest near-white area in the head, so the belly
    # detector claims it, and the belly pass then repaints it with the frame's
    # own luminance ratio (clip 0.80-1.18). Across an eye that ratio flips
    # between sclera and pupil, so the eye comes out dotted: sclera 483 -> 538 px
    # and dark eye pixels 842 -> 216 px against the master. The eye is not belly.
    # One rule: the belly pass owns the torso and nothing above the shoulders.
    # Its detector is a near-white test, and the two near-white things on the
    # face are the sclera and the beak's highlight, which is how snow white ended
    # up inside the eye and through the middle of the beak.
    # One rule: the belly pass owns the torso and nothing above the shoulders.
    # The detector is a near-white test and the near-white things on the face are
    # the sclera and the beak's highlight, which is how snow white got inside the
    # eye and through the middle of the beak. The row cut also keeps the crescent
    # and the belly material anchored on the torso: removing face pixels from the
    # mask moved the belly's own centroid up and stamped the crescent on the head.
    _ys, _ = np.nonzero(ba[..., 3] > 8)
    _hb = _ys.min() + (_ys.max() - _ys.min()) * 0.52 if len(_ys) else 0
    _rows = np.arange(ba.shape[0])[:, None]
    belly = br["belly"] & (_rows > _hb)
    body = br["body"] & ~belly
    if belly.sum() < 200 or body.sum() < 200:
        return img
    med = float(np.median(base_lum[belly])) or 1.0
    shade = np.clip(base_lum / med, 0.80, 1.18)

    # 1. belly: snow white with the frame's own shading, soft edge
    snow = np.array(pal["belly"] and [238, 244, 250], dtype=np.float64)
    hb, sb, vb = pal["belly"]
    snow = np.array(to_rgb(np.array(hb), np.array(sb), np.array(1.0))).reshape(3)
    snow = np.clip(snow * 1.02, 0, 255)
    soft = np.clip(_blur(belly, 2.2), 0, 1)[..., None]
    belly_rgb = snow[None, None, :] * shade[..., None]
    out[..., :3] = out[..., :3] * (1 - soft) + belly_rgb * soft

    # 1b. a belly material image, fitted to the belly's own box
    mat = pal.get("belly_material")
    if mat:
        ys, xs = np.where(belly)
        bw, bh = xs.max() - xs.min() + 1, ys.max() - ys.min() + 1
        mi = Image.open(mat).convert("RGB").resize((max(8, bw), max(8, bh)), Image.LANCZOS)
        ma = np.array(mi).astype(np.float64)
        reg = out[ys.min():ys.max() + 1, xs.min():xs.max() + 1, :3]
        mm = soft[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        sh = shade[ys.min():ys.max() + 1, xs.min():xs.max() + 1][..., None]
        out[ys.min():ys.max() + 1, xs.min():xs.max() + 1, :3] = reg * (1 - mm) + (ma * sh) * mm
    # 1c. a crescent stamped into the belly, outlined so it reads against it
    cres_path = pal.get("belly_crescent")
    if cres_path:
        ys, xs = np.where(belly)
        bw = xs.max() - xs.min() + 1
        tw = max(10, int(bw * 0.32))
        sp = Image.open(cres_path).convert("RGBA")
        bb = sp.getbbox()
        if bb:
            sp = sp.crop(bb)
        sp = sp.resize((tw, max(8, round(sp.height * tw / sp.width))), Image.LANCZOS)
        sa = np.array(sp).astype(np.float64)
        al = sa[..., 3] / 255.0
        outl = np.clip(ndimage.grey_dilation(al, size=(5, 5)) - al, 0, 1)
        cy, cx = int(ys.mean()), int(xs.mean())
        top, left = cy - sp.height // 2, cx - sp.width // 2
        H, W = out.shape[:2]
        for yy2 in range(sp.height):
            for xx2 in range(sp.width):
                y2, x2 = top + yy2, left + xx2
                if not (0 <= y2 < H and 0 <= x2 < W):
                    continue
                if not belly[y2, x2]:
                    continue
                a2 = al[yy2, xx2]
                o2 = outl[yy2, xx2]
                if a2 > 0.05:
                    out[y2, x2, :3] = out[y2, x2, :3] * (1 - a2) + sa[yy2, xx2, :3] * a2
                elif o2 > 0.05:
                    dark = np.array([74, 52, 12.0])
                    out[y2, x2, :3] = out[y2, x2, :3] * (1 - o2 * 0.8) + dark * (o2 * 0.8)
    # 2. the flake, inside the belly, as a deeper blue multiply
    if flake is not None:
        ys, xs = np.where(belly)
        bw = xs.max() - xs.min() + 1
        target = max(14, int(bw * 0.52))
        fl = flake.resize((target, target), Image.LANCZOS)
        falpha = np.array(fl.split()[-1]).astype(np.float64) / 255.0
        cy, cx = int(ys.mean()), int(xs.mean())
        top, left = cy - target // 2, cx - target // 2
        H, W = out.shape[:2]
        y0, y1 = max(0, top), min(H, top + target)
        x0, x1 = max(0, left), min(W, left + target)
        fa = falpha[y0 - top:y1 - top, x0 - left:x1 - left]
        fmask = belly[y0:y1, x0:x1]
        w = (np.clip(fa * 1.8, 0, 1) * 0.95 * fmask)[..., None]
        deeper = np.array([104, 166, 206], dtype=np.float64)
        out[y0:y1, x0:x1, :3] = out[y0:y1, x0:x1, :3] * (1 - w) + deeper[None, None, :] * w

    # 3. rim light on the lit side (upper left of the body)
    inner = ndimage.binary_erosion(body, iterations=2)
    ring = body & ~inner
    ys, xs = np.where(body)
    cx0, cy0 = xs.mean(), ys.mean()
    yy, xx = np.mgrid[0:out.shape[0], 0:out.shape[1]]
    lit = np.clip(1.0 - (((xx - cx0) + (yy - cy0)) / (0.9 * (xs.max() - xs.min() + 1))), 0, 1)
    rim = ndimage.gaussian_filter((ring * lit).astype(np.float64), 1.0)
    rim = np.clip(rim * 2.2, 0, 1)[..., None]
    out[..., :3] = np.clip(out[..., :3] + rim * np.array([70, 96, 110])[None, None, :], 0, 255)

    # 4. faint facet texture from the approved art, inside the body only
    if tex is not None:
        thp, top_mask = tex
        small = np.array(Image.fromarray(((thp + 1) * 127.5).astype(np.uint8)).resize(
            (out.shape[1], out.shape[0]), Image.BILINEAR)).astype(np.float64) / 127.5 - 1
        m = body & ndimage.binary_erosion(regions(ba)["op"], iterations=2)
        out[..., :3] = np.clip(out[..., :3] + (small * 6.0 * m)[..., None], 0, 255)

    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))


if __name__ == "__main__":
    main()
