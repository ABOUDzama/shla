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
from PIL import Image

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
    band = torso_band(a)
    waist = int(round(0.72 * a.shape[0]))
    lm_p = os.path.join(d, "landmarks.json")
    if os.path.exists(lm_p):
        lm = json.load(open(lm_p, encoding="utf-8"))
        base_lm = lm.get("base") or {}
        if "waist" in base_lm:
            waist = int(round(base_lm["waist"][1]))
    bird = skin in BIRDS
    curve = BEAT if bird else GROUND_BEAT
    amp = 40.0 if bird else 30.0
    written = 0
    for name, k in curve.items():
        if bird:
            frame = swing(a, amp * k, band[:2], waist)
            # a beat also lifts and drops the whole bird a little
            frame = bob(frame, int(round(-9 * k)), 1.5 * k, waist)
        else:
            paw = GROUND_PAW[name]
            frame = swing(a, amp * k, band[:2], waist, amount_right=amp * paw)
            frame = bob(frame, int(round(-13 * k)), 7.0 * k, waist)
        Image.fromarray(frame).save(os.path.join(d, name + ".webp"), "WEBP",
                                    quality=90, method=4, alpha_quality=100)
        written += 1
    return written


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--id")
    ap.add_argument("--all", action="store_true")
    a = ap.parse_args()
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
