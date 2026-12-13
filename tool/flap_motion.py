#!/usr/bin/env python3
"""Give a flat character a wing beat — or, if it cannot fly, its own action.

The delivered characters are one drawing each. tool/body_motion.py built their
flight frames by rotating the whole body, so nothing on the bird ever moved: the
wings stayed exactly where the artist drew them and the "flight" read as the
picture sliding about. This moves the parts that should move.

What it does, per frame: every column of the drawing outside the torso band is
lifted or dropped by an amount that ramps from zero at the torso edge to full at
the silhouette edge, above the waist. The torso and the feet never move, so there
is no seam and no detached limb; the arms/wings swing about the shoulder the way
a rig would swing them, without cutting the drawing into parts.

A character that is not a bird gets the same mechanism with a ground beat: arms
low, body pitched forward and bobbing, which reads as digging or grazing.

    python3 tool/flap_motion.py --all
    python3 tool/flap_motion.py --id penguin
"""
from __future__ import annotations
import argparse, glob, json, os
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKINS = os.path.join(ROOT, "assets", "mascot_skins")
CANVAS = 384

# Which characters have wings. The six seasonal skins and the default chick keep
# the artist's own flight art, so they are never rebuilt here.
BIRDS = {
    "penguin", "duck", "owl", "parrot", "rooster", "peacock", "flamingo",
    "hoopoe", "toucan", "hummingbird", "pelican",
}
GROUND = {
    "goat", "donkey", "crocodile", "chameleon", "jerboa", "hedgehog",
    "fennec", "pharaoh",
}

# What a ground character actually does. Pawing at the soil suits a jerboa or a
# hedgehog; a goat and a donkey put their heads down and graze; a crocodile and a
# chameleon stay flat and crawl. Each family gets its own beat, drop, lean and
# whether it digs a hole at all.
# Digging is the default: the user asked for a hole, flying dirt and a real paw
# strike on every ground character. The two that lie flat and crawl keep that.
FAMILY = {
    "jerboa": "dig", "hedgehog": "dig", "fennec": "dig", "pharaoh": "dig",
    "goat": "dig", "donkey": "dig",
    "crocodile": "crawl", "chameleon": "crawl",
}
# family: drop px at the deepest point, forward lean degrees, paw travel px,
#         digs a hole, throws dirt, side sway degrees
FAMILY_MOTION = {
    "dig":   dict(drop=36, lean=13.0, paw=58.0, hole=True,  dirt=True,  sway=0.0),
    "graze": dict(drop=22, lean=27.0, paw=16.0, hole=False, dirt=False, sway=3.0),
    "crawl": dict(drop=26, lean=4.0,  paw=30.0, hole=False, dirt=False, sway=9.0),
}

# A beat: fraction of full travel, per flight frame name, in play order.
BEAT = {
    "fl_up": -1.00, "fl_up45": -0.72, "fl_mid": -0.18, "fl_dn45": 0.52,
    "fl_down": 0.92, "fl_dnback": 0.70, "fl_recback": 0.44, "fl_reclow": 0.18,
    "fl_rec45": -0.10, "fl_rechi": -0.46, "fl_bank": -0.78, "fl_glide": -0.52,
}
# A dig: arms stay low, the body rocks forward and back.
# A dig: the body drops and leans forward, and the two front limbs alternate, so
# it reads as pawing at the ground rather than standing and swaying.
GROUND_BEAT = {
    "fl_up": 0.55, "fl_up45": 0.20, "fl_mid": -0.25, "fl_dn45": -0.70,
    "fl_down": -0.95, "fl_dnback": -0.60, "fl_recback": -0.10, "fl_reclow": 0.35,
    "fl_rec45": 0.60, "fl_rechi": 0.30, "fl_bank": -0.05, "fl_glide": -0.45,
}
# The striking limb. One paw lifts high and comes down hard while the other
# stays planted, so the beat reads as a stroke and not as two arms swaying.
GROUND_STRIKE = {
    "fl_up": 1.00, "fl_up45": 0.62, "fl_mid": 0.05, "fl_dn45": -0.95,
    "fl_down": -1.20, "fl_dnback": -0.45, "fl_recback": 0.25, "fl_reclow": 0.75,
    "fl_rec45": 0.95, "fl_rechi": 0.55, "fl_bank": 0.00, "fl_glide": -0.65,
}
# How far the two sides differ on each frame: a pawing alternation.
GROUND_PAW = {
    "fl_up": 0.45, "fl_up45": 0.10, "fl_mid": -0.30, "fl_dn45": -0.75,
    "fl_down": -1.00, "fl_dnback": -0.35, "fl_recback": 0.25, "fl_reclow": 0.65,
    "fl_rec45": 0.55, "fl_rechi": 0.05, "fl_bank": -0.40, "fl_glide": -0.85,
}


def torso_band(a):
    al = a[..., 3] > 60
    ys, xs = np.where(al)
    y0, y1 = int(ys.min()), int(ys.max())
    sub = al[int(y0 + 0.35 * (y1 - y0)):y1]
    colh = sub.sum(0)
    if colh.max() <= 0:
        return 0, a.shape[1] - 1, y0, y1
    ok = colh >= 0.55 * colh.max()
    c = int(np.argmax(colh))
    x0 = c
    while x0 > 0 and ok[x0 - 1]:
        x0 -= 1
    x1 = c
    while x1 < len(ok) - 1 and ok[x1 + 1]:
        x1 += 1
    return x0, x1, y0, y1


def swing(a, amount, band, waist, amount_right=None):
    """Move the outer columns by `amount` px (negative is up), torso still.

    The two sides take separate amounts so a dig can paw one side while the other
    is planted; a wing beat passes the same number twice.
    """
    out = a.copy()
    h, w = a.shape[:2]
    x0, x1 = band
    for x in range(w):
        side = amount
        if x < x0:
            t = (x0 - x) / max(1, x0)
        elif x > x1:
            t = (x - x1) / max(1, w - 1 - x1)
            if amount_right is not None:
                side = amount_right
        else:
            continue
        s = min(1.0, t / 0.55) ** 1.6
        dy = int(round(side * s))
        if dy == 0:
            continue
        col = a[:waist, x, :].copy()
        out[:waist, x, :] = 0
        if dy < 0:
            out[:waist + dy, x, :] = col[-dy:]
        else:
            out[dy:waist, x, :] = col[:waist - dy]
    return out


SOIL = (120, 84, 52)
SOIL_DARK = (86, 58, 34)


def dig_ground(a, depth, seed, ground_y=None):
    """A hole under the feet and dirt thrown out of it.

    depth runs 0 (nothing yet) to 1 (deepest dig) with the beat. The hole is a
    flattened ellipse sunk under the feet; the dirt is a fan of grains whose
    spread and height follow the same depth, so the spray peaks as the paws come
    down and the grains fall back as the body rises.
    """
    if depth <= 0.02:
        return a
    al = a[..., 3] > 60
    ys, xs = np.where(al)
    if len(ys) == 0:
        return a
    y1 = int(ys.max()) if ground_y is None else int(ground_y)
    cx = int((xs.min() + xs.max()) / 2)
    half = int((xs.max() - xs.min()) * 0.34)
    im = Image.fromarray(a).convert("RGBA")
    dr = ImageDraw.Draw(im)
    hole_w = max(10, int(half * (0.8 + 0.9 * depth)))
    hole_h = max(6, int(14 + 16 * depth))
    top = y1 - int(hole_h * 0.55)
    dr.ellipse([cx - hole_w, top, cx + hole_w, top + hole_h], fill=SOIL_DARK + (255,))
    dr.ellipse([cx - int(hole_w * 0.7), top + 2, cx + int(hole_w * 0.7), top + int(hole_h * 0.7)],
               fill=SOIL + (255,))
    rnd = np.random.default_rng(seed)
    n = int(7 + 16 * depth)
    for i in range(n):
        side = -1 if i % 2 else 1
        t = float(rnd.uniform(0.15, 1.0))
        px = cx + side * int(hole_w * (0.3 + 1.5 * t) * rnd.uniform(0.6, 1.15))
        py = top - int((10 + 46 * depth) * t * rnd.uniform(0.55, 1.05))
        r = int(2 + 4 * rnd.uniform(0.4, 1.0))
        dr.ellipse([px - r, py - r, px + r, py + r], fill=SOIL + (255,))
    return np.array(im)


def squeeze(a, fx, anchor_bottom=True):
    """Widen or clamp the drawing horizontally about its own centre.

    A caught bird pulls its wings in tight; a bird breaking free throws them out.
    Scaling the whole drawing keeps the silhouette closed, so the wings read as
    held rather than cut off.
    """
    im = Image.fromarray(a)
    w, h = im.size
    nw = max(8, int(w * fx))
    small = im.resize((nw, h), Image.LANCZOS)
    canvas = Image.new("RGBA", im.size, (0, 0, 0, 0))
    canvas.paste(small, ((w - nw) // 2, 0), small)
    return np.array(canvas)


def legs_shift(a, dx):
    """Shift the bottom quarter sideways: a bird kicking its legs out."""
    out = a.copy()
    h = a.shape[0]
    y0 = int(h * 0.76)
    band = out[y0:].copy()
    out[y0:] = 0
    for y in range(y0, h):
        src = band[y - y0]
        if dx >= 0:
            out[y, dx:] = src[: a.shape[1] - dx]
        else:
            out[y, : a.shape[1] + dx] = src[-dx:]
    return out


def fear_frames(a, band, waist):
    """The six frames of being caught.

    Grounded in how a handled bird actually behaves: it clamps its wings, then
    flaps them hard and unevenly, twists, kicks its legs free, can freeze for a
    beat (tonic immobility), and explodes away the moment the hand opens.
    """
    out = {}
    out["fe_tuck"] = squeeze(a, 0.88)
    out["fe_flapL"] = bob(
        swing(squeeze(a, 0.96), 58, band[:2], waist, amount_right=-4), -14, 13.0, waist
    )
    out["fe_flapR"] = bob(
        swing(squeeze(a, 0.96), -4, band[:2], waist, amount_right=58), 12, -13.0, waist
    )
    out["fe_kick"] = legs_shift(squeeze(a, 0.90), 18)
    out["fe_freeze"] = squeeze(a, 0.86)
    out["fe_burst"] = bob(swing(squeeze(a, 1.08), -34, band[:2], waist), -10, -8.0, waist)
    return out


def bob(a, dy, pitch, waist):
    """Whole-body lift and a small pitch, feet included: a bird in the air."""
    out = a
    if pitch:
        im = Image.fromarray(out)
        rot = im.rotate(pitch, resample=Image.BICUBIC, center=(CANVAS / 2, waist))
        out = np.array(rot)
    if dy:
        moved = np.zeros_like(out)
        if dy < 0:
            moved[:dy] = out[-dy:]
        else:
            moved[dy:] = out[:-dy]
        out = moved
    return out


def build(skin):
    d = os.path.join(SKINS, skin, "rig", "frames")
    base_p = os.path.join(d, "base.webp")
    if not os.path.exists(base_p):
        return None
    a = np.array(Image.open(base_p).convert("RGBA"))
    if skin not in BIRDS:
        # Leave ground room: a dig drops the body far lower than a wing beat, and
        # at full size its feet would fall off the bottom of the frame. Shrinking
        # to 88% around the bottom centre keeps the whole character inside while
        # the hole gets a strip of floor to sit in.
        im = Image.fromarray(a).convert("RGBA")
        w = int(im.width * 0.88)
        h = int(im.height * 0.88)
        small = im.resize((w, h), Image.LANCZOS)
        canvas = Image.new("RGBA", im.size, (0, 0, 0, 0))
        canvas.paste(small, ((im.width - w) // 2, im.height - h), small)
        a = np.array(canvas)
    band = torso_band(a)
    waist = int(round(0.72 * a.shape[0]))
    lm_p = os.path.join(d, "landmarks.json")
    if os.path.exists(lm_p):
        lm = json.load(open(lm_p, encoding="utf-8"))
        base_lm = lm.get("base") or {}
        if "waist" in base_lm:
            waist = int(round(base_lm["waist"][1] * (0.88 if skin not in BIRDS else 1.0)))
    bird = skin in BIRDS
    fam = FAMILY.get(skin, "dig")
    fm = FAMILY_MOTION[fam]
    # The floor is fixed for the whole beat: the hole is dug at the spot where the
    # character stands, so when the body drops it visibly closes on the ground
    # instead of carrying the hole down with it.
    _al = a[..., 3] > 60
    ground_y = int(np.where(_al)[0].max())
    curve = BEAT if bird else GROUND_BEAT
    amp = 40.0 if bird else 30.0
    written = 0
    for name, k in curve.items():
        if bird:
            frame = swing(a, amp * k, band[:2], waist)
            # a beat also lifts and drops the whole bird a little
            frame = bob(frame, int(round(-9 * k)), 1.5 * k, waist)
        else:
            paw = GROUND_STRIKE[name] if fm["hole"] else GROUND_PAW[name]
            # a dig, not a sway: the paws travel further, the body drops much
            # closer to the ground, and it leans into the hole
            frame = swing(a, fm["paw"] * k, band[:2], waist,
                          amount_right=fm["paw"] * paw)
            if fm["sway"]:
                im = Image.fromarray(frame)
                frame = np.array(im.rotate(fm["sway"] * k,
                                           resample=Image.BICUBIC,
                                           center=(CANVAS / 2, waist)))
            frame = bob(frame, int(round(-fm["drop"] * k)), fm["lean"] * k, waist)
            if fm["hole"]:
                depth = max(0.0, min(1.0, (-k + 0.55) / 1.5))
                frame = dig_ground(frame, depth, hash((skin, name)) & 0xFFFF,
                                   ground_y=ground_y)
        Image.fromarray(frame).save(os.path.join(d, name + ".webp"), "WEBP",
                                    quality=90, method=4, alpha_quality=100)
        written += 1
    for name, frame in fear_frames(a, band, waist).items():
        Image.fromarray(frame).save(os.path.join(d, name + ".webp"), "WEBP",
                                    quality=90, method=4, alpha_quality=100)
        written += 1
    return written


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--id")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--fear-only", action="store_true",
                    help="only write the six fear frames, for skins whose "
                         "flight art is the artist's own (never overwritten)")
    a = ap.parse_args()
    if a.fear_only:
        ids = []
        for root in (SKINS, os.path.join(ROOT, "assets", "mascot_rig")):
            pass
        folders = []
        base = os.path.join(SKINS)
        for name in sorted(os.listdir(base)):
            if os.path.isdir(os.path.join(base, name)):
                folders.append((name, os.path.join(base, name, "rig", "frames")))
        folders.append(("", os.path.join(ROOT, "assets", "mascot_rig", "frames")))
        written = 0
        for skin, d in folders:
            base_p = os.path.join(d, "base.webp")
            if not os.path.exists(base_p):
                continue
            a_img = np.array(Image.open(base_p).convert("RGBA"))
            band = torso_band(a_img)
            waist = int(round(0.72 * a_img.shape[0]))
            for name, frame in fear_frames(a_img, band, waist).items():
                Image.fromarray(frame).save(os.path.join(d, name + ".webp"),
                                            "WEBP", quality=90, method=4,
                                            alpha_quality=100)
                written += 1
        print(f"fear-only: wrote {written} frames across {len(folders)} folders")
        return
    ids = sorted(BIRDS | GROUND)
    if a.id:
        ids = [a.id]
    elif not a.all:
        ap.error("pass --all or --id")
    for s in ids:
        n = build(s)
        print(f"{s}: {'rebuilt ' + str(n) + ' frames' if n else 'no base frame'}")


if __name__ == "__main__":
    main()
