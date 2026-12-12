#!/usr/bin/env python3
"""Recolour the فرفوش mascot into a full character skin.

One reusable step. A theme is a palette plus an optional belly pattern; this
script paints that theme over every master frame in place-copy form. The master
art is never modified: output goes to assets/mascot_skins/<theme>/.

How it works
------------
Every master pixel is classified into a region by hue (body blue, belly yellow,
beak orange, crest red/green/pink, eye white/black). Each region takes the
theme's target colour: hue is replaced, saturation and value are rescaled
against the region's own median so highlights, shading and the light source
stay exactly where the artist put them. Alpha is copied through untouched,
which is what makes the silhouette provably identical.

The pattern (Ramadan: crescent + star) is drawn into the belly mask only, at a
size chosen to survive 96px, so it can never leak outside the body.

Usage
-----
    python3 tool/theme_skin.py --theme ramadan            # full pass
    python3 tool/theme_skin.py --theme ramadan --preview  # 4 sample frames
    python3 tool/theme_skin.py --list

Output
------
    assets/mascot_skins/<theme>/mascot/<file>.webp        (sprite sheets)
    assets/mascot_skins/<theme>/rig/<file>.png            (expressions)
    assets/mascot_skins/<theme>/rig/frames/<file>.png     (flying set)
    assets/mascot_skins/<theme>/manifest.json             (what was written)

Every run prints the wall-clock time it took, so the cost of the next theme is
a measurement rather than an estimate.
"""
from __future__ import annotations

import argparse
import json
import shutil
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
MASCOT = ROOT / "assets" / "mascot"
RIG = ROOT / "assets" / "mascot_rig"
OUT_ROOT = ROOT / "assets" / "mascot_skins"

# A region is matched by hue window (degrees) on saturated pixels.
# Order matters: the first window that claims a pixel owns it.
REGIONS = {
    "body":   [(190, 260)],   # blue plumage
    "belly":  [(38, 68)],     # warm yellow chest
    "beak":   [(18, 38)],     # orange beak and feet
    "crest_red":   [(345, 18)],
    "crest_green": [(80, 176)],
    "crest_pink":  [(280, 345)],
}

# Themes: target colour per region, plus an optional belly pattern.
THEMES = {
    "ramadan": {
        "label": "رمضان",
        "colors": {
            "body":   (16, 172, 108),   # bright emerald, nowhere near blue
            "belly":  (34, 198, 126),   # same emerald family: the yellow oval is gone
            "beak":   (232, 170, 40),   # saturated gold beak
            "crest_red":   (176, 26, 40),   # lacquer red crest
            "crest_green": (222, 176, 48),  # gold crest
            "crest_pink":  (196, 48, 72),   # rose crest
        },
        "pattern": {"kind": "ornament", "scale": 1.0},
        "embroidery": {"strength": 0.11, "pitch": 5.5, "angle": 38.0},
        "rim": {"color": (255, 236, 176), "strength": 0.55},
    },
    # No belly pattern. The coal seam and its two gold buckles were removed at
    # his request on 11 Dec ("شيل الخط"): the line read as a defect, and buckles
    # on a bare belly would be worse. Nothing is drawn in its place.
    "ember": {
        "label": "جمر",
        "colors": {
            "body":   (156, 26, 42),    # garnet plumage
            "belly":  (255, 198, 112),  # pale molten chest
            "beak":   (186, 86, 14),    # amber beak
            "crest_red":   (238, 84, 28),   # flame crest
            "crest_green": (250, 164, 40),  # amber crest
            "crest_pink":  (128, 20, 40),   # maroon crest
        },
        "pattern": {"kind": "none"},
        "crest_gradient": {"stops": [(0.0, (214, 54, 26)),
                                     (0.55, (255, 140, 40)),
                                     (1.0, (255, 216, 124))]},
        "wing_glow": {"color": (255, 140, 40), "strength": 0.55},
        "kill_blue": True,
        "protect_iris": True,
        "rim": {"color": (255, 208, 148), "strength": 0.45},
    },
    # Structural move: the belly becomes a frosted chest patch with a snowflake
    # at its centre (ember buckled it, Ramadan merged it into the body). Colour
    # family is glacier cyan and snow white, which is as far from the blue
    # default and from ember's red as the palettes get.
    "winter": {
        "label": "شتا",
        "colors": {
            "body":   (74, 168, 202),   # glacier cyan plumage
            "belly":  (236, 248, 255),  # snow chest
            "beak":   (172, 196, 214),  # silver beak
            "crest_red":   (120, 196, 232),  # ice blue crest
            "crest_green": (226, 242, 252),  # snow crest
            "crest_pink":  (150, 210, 240),  # pale ice crest
        },
        "pattern": {"kind": "snowflake", "scale": 0.40},
        "crest_gradient": {"stops": [(0.0, (86, 172, 214)),
                                     (0.55, (168, 220, 246)),
                                     (1.0, (244, 252, 255))]},
        "wing_glow": {"color": (198, 232, 250), "strength": 0.45},
        "kill_blue": True,
        "protect_iris": True,
        "rim": {"color": (226, 244, 255), "strength": 0.50},
    },
    # Sixth form. Deliberately not a red or a cyan: the palette sits at violet,
    # the one hue family none of the other five use, so a violet bird cannot be
    # mistaken for a recoloured blue one at 48px.
    "violet": {
        "label": "\u0644\u064a\u0644",
        "colors": {
            "body":   (108, 70, 196),   # deep violet plumage
            "belly":  (246, 226, 255),  # pale lilac chest
            "beak":   (238, 176, 52),   # gold beak, kept warm so it separates
            "crest_red":   (212, 60, 176),  # magenta crest
            "crest_green": (236, 194, 255), # lilac crest
            "crest_pink":  (86, 40, 150),   # night crest
        },
        "pattern": {"kind": "none"},
        "crest_gradient": {"stops": [(0.0, (150, 60, 200)),
                                     (0.55, (214, 120, 236)),
                                     (1.0, (246, 214, 255))]},
        "wing_glow": {"color": (206, 150, 246), "strength": 0.50},
        "kill_blue": True,
        "protect_iris": True,
        "rim": {"color": (236, 214, 255), "strength": 0.45},
    },
    # Empty hue ground: honey. Judged at 48 against the other forms and dropped
    # if it cannot be told apart there.
    "honey": {
        "label": "عسلي",
        "colors": {
            "body":   (198, 130, 28),
            "belly":  (255, 246, 214),
            "beak":   (122, 66, 18),
            "crest_red":   (232, 96, 24),
            "crest_green": (250, 196, 72),
            "crest_pink":  (150, 84, 20),
        },
        "pattern": {"kind": "none"},
        "crest_gradient": {"stops": [(0.0, (184, 104, 16)),
                                     (0.55, (238, 168, 48)),
                                     (1.0, (255, 232, 168))]},
        "wing_glow": {"color": (238, 168, 48), "strength": 0.45},
        "kill_blue": True,
        "protect_iris": True,
        "rim": {"color": (252, 222, 160), "strength": 0.45},
    },
    # Empty hue ground: magenta-pink, far enough from ember's red to hold at 48.
    "rose": {
        "label": "ورد",
        "colors": {
            "body":   (222, 58, 138),
            "belly":  (255, 232, 242),
            "beak":   (232, 168, 60),
            "crest_red":   (200, 32, 96),
            "crest_green": (255, 196, 220),
            "crest_pink":  (140, 20, 80),
        },
        "pattern": {"kind": "none"},
        "crest_gradient": {"stops": [(0.0, (186, 28, 104)),
                                     (0.55, (238, 110, 168)),
                                     (1.0, (255, 214, 232))]},
        "wing_glow": {"color": (238, 110, 168), "strength": 0.45},
        "kill_blue": True,
        "protect_iris": True,
        "rim": {"color": (255, 206, 232), "strength": 0.45},
    },
    # Empty hue ground: dark. Charcoal carries a slight indigo so the plumage
    # still has a hue to grade and is not a flat black shape at 48.
    "smoke": {
        "label": "دخان",
        "colors": {
            "body":   (62, 60, 78),
            "belly":  (206, 204, 214),
            "beak":   (196, 140, 60),
            "crest_red":   (150, 28, 48),
            "crest_green": (120, 118, 140),
            "crest_pink":  (74, 70, 96),
        },
        "pattern": {"kind": "none"},
        "crest_gradient": {"stops": [(0.0, (44, 42, 58)),
                                     (0.55, (104, 100, 122)),
                                     (1.0, (198, 196, 208))]},
        "wing_glow": {"color": (150, 148, 166), "strength": 0.40},
        "kill_blue": True,
        "protect_iris": True,
        "rim": {"color": (176, 174, 196), "strength": 0.40},
    },
}


# ---------------------------------------------------------------- colour math
def rgb_to_hsv(arr: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """arr: (...,3) float in 0..1 -> h(0..360), s, v"""
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
    mx = arr.max(-1)
    mn = arr.min(-1)
    d = mx - mn
    h = np.zeros_like(mx)
    nz = d > 1e-6
    # sector selection
    idx = nz & (mx == r)
    h[idx] = ((g[idx] - b[idx]) / d[idx]) % 6
    idx = nz & (mx == g)
    h[idx] = ((b[idx] - r[idx]) / d[idx]) + 2
    idx = nz & (mx == b)
    h[idx] = ((r[idx] - g[idx]) / d[idx]) + 4
    h *= 60.0
    s = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0.0)
    return h, s, mx


def hsv_to_rgb(h: np.ndarray, s: np.ndarray, v: np.ndarray) -> np.ndarray:
    h = (h % 360.0) / 60.0
    i = np.floor(h).astype(int) % 6
    f = h - np.floor(h)
    p = v * (1 - s)
    q = v * (1 - s * f)
    t = v * (1 - s * (1 - f))
    out = np.zeros(h.shape + (3,), dtype=np.float32)
    conds = [i == 0, i == 1, i == 2, i == 3, i == 4, i == 5]
    vals = [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]
    for c, (a, b, cc) in zip(conds, vals):
        out[c] = np.stack([a[c], b[c], cc[c]], axis=-1)
    return out


def hue_window(h: np.ndarray, windows) -> np.ndarray:
    m = np.zeros(h.shape, dtype=bool)
    for lo, hi in windows:
        m |= (h >= lo) & (h < hi) if lo <= hi else (h >= lo) | (h < hi)
    return m


def target_hsv(rgb) -> tuple[float, float, float]:
    h, s, v = rgb_to_hsv(np.array(rgb, dtype=float)[None, None, :] / 255.0)
    return float(h[0, 0]), float(s[0, 0]), float(v[0, 0])


# ------------------------------------------------------------------- pattern
def pattern_geometry(mask: np.ndarray, pattern: dict):
    """Where the mark sits, computed once per animation.

    Per-frame placement jitters: the belly mask shifts by up to 150px between
    frames as the wings cross the chest, which would make the crescent dance.
    One geometry per animation keeps it painted on the chest like a marking.
    """
    # Edge pixels pick up neighbouring hues and sit all over the silhouette.
    # Erode first, so the bbox is the real chest and not the outline.
    er = np.array(Image.fromarray((mask * 255).astype(np.uint8), "L")
                  .filter(ImageFilter.MinFilter(7))) > 127
    if er.sum() >= 40:
        mask = er
    ys, xs = np.nonzero(mask)
    if len(xs) < 40:
        return None
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    bw, bh = x1 - x0, y1 - y0
    cx = (x0 + x1) / 2
    cy = y0 + bh * 0.64
    r = min(bw, bh) * 0.34 * pattern.get("scale", 1.0)
    return {"cx": float(cx), "cy": float(cy), "r": float(r),
            "x0": float(x0), "y0": float(y0),
            "bw": float(bw), "bh": float(bh)}


def stamp(geom, shape, pattern: dict) -> np.ndarray:
    """Alpha map of the mark, sized to the frame."""
    if geom is None:
        return np.zeros(shape)
    cx, cy, r = geom["cx"], geom["cy"], geom["r"]
    canvas = Image.new("L", (shape[1], shape[0]), 0)
    d = ImageDraw.Draw(canvas)
    if pattern["kind"] == "crescent":
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
        off = r * 0.52
        d.ellipse([cx - r * 0.85 + off, cy - r * 0.85,
                   cx + r * 0.85 + off, cy + r * 0.85], fill=0)
    elif pattern["kind"] == "snowflake":
        import math as _m
        w = max(3, int(round(r * 0.16)))
        for k in range(6):
            a = _m.radians(60.0 * k)
            ex, ey = cx + _m.cos(a) * r, cy + _m.sin(a) * r
            d.line([cx, cy, ex, ey], fill=255, width=w)
            # two branches per arm, at 60% and 82% out
            for t, bl in ((0.60, 0.42), (0.82, 0.30)):
                bx, by = cx + _m.cos(a) * r * t, cy + _m.sin(a) * r * t
                for sgn in (-1, 1):
                    a2 = a + sgn * _m.radians(52)
                    d.line([bx, by, bx + _m.cos(a2) * r * bl,
                            by + _m.sin(a2) * r * bl], fill=255, width=w)
        # rounded caps so the arms do not read as flat clip-art strokes
        d.ellipse([cx - w, cy - w, cx + w, cy + w], fill=255)
    return np.array(canvas, dtype=np.float32) / 255.0


def _components(mask, min_size=20):
    """8-connected blobs, largest first. Small images, so a plain flood fill is
    cheaper than pulling in scipy."""
    seen = np.zeros_like(mask, dtype=bool)
    comps = []
    hgt, wid = mask.shape
    ys, xs = np.nonzero(mask)
    for y0, x0 in zip(ys, xs):
        if seen[y0, x0]:
            continue
        stack = [(y0, x0)]
        seen[y0, x0] = True
        pix = []
        while stack:
            y, x = stack.pop()
            pix.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = y + dy, x + dx
                    if (0 <= ny < hgt and 0 <= nx < wid and mask[ny, nx]
                            and not seen[ny, nx]):
                        seen[ny, nx] = True
                        stack.append((ny, nx))
        if len(pix) >= min_size:
            comps.append(pix)
    comps.sort(key=len, reverse=True)
    return comps


def eye_zone_mask(alpha, v):
    """The two eyes, found as the two largest dark blobs in the head, then
    grown to cover sclera and iris. A brightness test alone also caught crest
    highlights, which is how a blue brow survived the first attempts."""
    ys, _ = np.nonzero(alpha > 8)
    if not len(ys):
        return np.zeros(alpha.shape, dtype=bool)
    top = ys.min()
    head_bottom = top + (ys.max() - ys.min()) * 0.52
    yy = np.arange(alpha.shape[0])[:, None]
    dark = (v < 0.34) & (alpha > 8) & (yy < head_bottom) & (yy > top + 8)
    comps = _components(dark, min_size=25)
    zone = np.zeros(alpha.shape, dtype=np.uint8)
    for pix in comps[:2]:
        pys = [q[0] for q in pix]
        pxs = [q[1] for q in pix]
        y0, y1 = min(pys), max(pys)
        x0, x1 = min(pxs), max(pxs)
        cy, cx = (y0 + y1) / 2, (x0 + x1) / 2
        ry = max(6.0, (y1 - y0) * 1.5)
        rx = max(6.0, (x1 - x0) * 1.5)
        canvas = Image.new("L", (alpha.shape[1], alpha.shape[0]), 0)
        ImageDraw.Draw(canvas).ellipse([cx - rx, cy - ry, cx + rx, cy + ry],
                                       fill=255)
        zone = np.maximum(zone, np.array(canvas, dtype=np.uint8))
    return (zone > 127) & (alpha > 8)


# ------------------------------------------------------------------ recolour
def recolour(img: Image.Image, theme: dict, stats: dict,
             geom=None) -> Image.Image:
    rgba = np.array(img.convert("RGBA"), dtype=np.float32)
    rgb = rgba[..., :3] / 255.0
    alpha = rgba[..., 3]
    h, s, v = rgb_to_hsv(rgb)

    out = rgb.copy()
    sat_enough = s > 0.18
    claimed = np.zeros(h.shape, dtype=bool)

    # The eye is the one place a palette pass always ruins: the iris sits in the
    # beak's hue window and the sclera in nothing, so it comes out speckled.
    # Find it up front by its sclera and keep every region out of it.
    # Two passes over the head: the geometric ellipse finds the eyes, then only
    # the pixels that are actually eye (near-white sclera or dark pupil) are
    # protected. Protecting the whole ellipse left a blue brow on a green head.
    _zone = eye_zone_mask(alpha, v)
    eye_zone = _zone & (((v > 0.72) & (s < 0.25)) | (v < 0.45))
    if eye_zone.any():
        eye_zone = _dilate(eye_zone, 1) & (alpha > 8)
    # The pixels that are actually the artist's eye, as opposed to the socket
    # around it. kill_blue must be free to recolour the socket: excluding the
    # whole dilated zone from it left a blue ring around both eyes on every
    # non-blue form (visible on ember and winter, 1 px to 3 px wide).
    # Measured on the master's eye zone: the sclera is s <= 0.30 in every
    # shade of it (white rgb 245,232,224 at s 0.05 and its grey shadow
    # rgb 193,194,195 at s 0.22), while the first thing above it that is not
    # sclera is the eyelid, rgb 156,184,227 at s 0.37 - blue, and it must not
    # be kept, or a red bird wears a blue eyebrow.
    eye_pixels = (_zone & (alpha > 8)
                  & (((v > 0.55) & (s < 0.30)) | (v < 0.45)))
    ys0, _ = np.nonzero(alpha > 8)
    head_bottom = (ys0.min() + (ys0.max() - ys0.min()) * 0.52) if len(ys0) else 0

    for name, windows in REGIONS.items():
        if name not in theme["colors"]:
            continue
        mask = (hue_window(h, windows) & sat_enough & ~claimed
                & (alpha > 8) & ~eye_zone)
        if name == "beak" and theme.get("protect_iris"):
            # the iris shares the beak's hue and is the only dark thing in the
            # head: leave it exactly as the artist drew it
            yy6 = np.arange(alpha.shape[0])[:, None]
            mask &= ~((yy6 < head_bottom) & (v < 0.58))
        if not mask.any():
            continue
        claimed |= mask
        th, ts, tv = target_hsv(theme["colors"][name])
        med_s = stats[name]["s"]
        med_v = stats[name]["v"]
        # Cap the value ratio: an unbounded ratio blew the highlights out to
        # cream (the beak read as pale plastic instead of amber).
        ns = np.clip(ts * np.clip(s[mask] / med_s, 0.35, 1.35), 0, 1)
        nv = np.clip(tv * np.clip(v[mask] / med_v, 0.45, 1.20), 0, 1)
        out[mask] = hsv_to_rgb(np.full(mask.sum(), th), ns, nv)

    ys, xs = np.nonzero(alpha > 8)
    # 1. The eye keeps the artist's pixels exactly.
    if eye_zone.any():
        out[eye_zone] = rgb[eye_zone]
    if len(ys):
        # 1b. Nothing blue may survive on a non-blue theme: antialiased edge
        # pixels sit below the saturation threshold, are never claimed by a
        # region, and leave a cyan rim around the head.
        if theme.get("kill_blue"):
            blue = (hue_window(h, [(140, 310)]) & (alpha > 8) & ~eye_pixels)
            if blue.any():
                bh_, _, _ = target_hsv(theme["colors"]["body"])
                out[blue] = hsv_to_rgb(np.full(int(blue.sum()), bh_),
                                       np.clip(s[blue] * 1.6, 0, 0.95),
                                       np.clip(v[blue], 0, 1))

    # 2. Embroidered wings and body: a real stitch weave, luminance-only so the
    # artist's shading stays underneath.
    emb = theme.get("embroidery")
    if emb and len(ys):
        yy2 = np.arange(alpha.shape[0])[:, None]
        face = yy2 < (ys.min() + (ys.max() - ys.min()) * 0.40)
        target = (hue_window(h, REGIONS["body"]) & sat_enough & (alpha > 8)
                  & ~face)
        target = target | (hue_window(h, REGIONS["crest_red"]) & sat_enough
                           & (alpha > 8) & ~face)
        mod = embroidery_mod(alpha.shape, emb["pitch"], emb["angle"])
        gain = 1.0 + emb["strength"] * (mod - 0.5) * 2.0
        out[target] = np.clip(out[target] * gain[target][:, None], 0, 1)

    # 2b. Crest gradient: one crest becomes a flame, maroon at the root to
    # gold at the tips. Painted inside the crest pixels the artist drew, so the
    # silhouette cannot move.
    cg = theme.get("crest_gradient")
    if cg and len(ys):
        crest = np.zeros(alpha.shape, dtype=bool)
        for name in ("crest_red", "crest_green", "crest_pink"):
            crest |= hue_window(h, REGIONS[name]) & sat_enough & (alpha > 8)
        if crest.any():
            yy3 = np.nonzero(crest)[0]
            cy0, cy1 = float(yy3.min()), float(yy3.max())
            Hh = alpha.shape[0]
            t = np.clip((np.arange(Hh, dtype=np.float32) - cy0)
                        / max(1.0, cy1 - cy0), 0, 1)
            rows = np.zeros((Hh, 3), dtype=np.float32)
            stops = cg["stops"]
            for i in range(len(stops) - 1):
                t0, c0 = stops[i]
                t1, c1 = stops[i + 1]
                seg = (t >= t0) & (t <= t1)
                f = np.clip((t[seg] - t0) / max(1e-6, t1 - t0), 0, 1)
                a0 = np.array(c0, dtype=np.float32) / 255.0
                a1 = np.array(c1, dtype=np.float32) / 255.0
                rows[seg] = a0[None, :] * (1 - f[:, None]) + a1[None, :] * f[:, None]
            grad = np.broadcast_to(rows[:, None, :], alpha.shape + (3,))
            m = crest[..., None].astype(np.float32)
            shade = np.clip(v / max(1e-3, float(np.median(v[crest]))), 0.90, 1.15)
            out = out * (1 - m) + np.clip(grad * shade[..., None], 0, 1) * m

    # 2c. Wing glow: the lower edge of the plumage goes hot, inside the
    # silhouette, so the character reads warm from a metre away.
    wg = theme.get("wing_glow")
    if wg and len(ys):
        body_m = alpha > 8
        lower = body_m & ~_shift(body_m, -9, 0)
        lower = _blur(lower.astype(np.float32), 3.0) * body_m
        wing = hue_window(h, REGIONS["body"]) & sat_enough & body_m
        a2 = (lower * wing.astype(np.float32) * wg["strength"])[..., None]
        col = np.array(wg["color"], dtype=np.float32) / 255.0
        out = out * (1 - a2) + col * a2

    # 3. The ornament, on the silhouette rather than inside the belly.
    pattern = theme.get("pattern")
    if pattern:
        belly = hue_window(h, REGIONS["belly"]) & sat_enough & (alpha > 8)
        # The chest only: the beak and face highlights live in the same hue
        # window, and letting them into the geometry is what put the ornament
        # on the cheek in the first ember attempt.
        if len(ys):
            head_cut = ys.min() + (ys.max() - ys.min()) * 0.46
            yy5 = np.arange(alpha.shape[0])[:, None]
            belly &= yy5 > head_cut
        if geom is None:
            geom = pattern_geometry(belly, pattern)
        if pattern["kind"] == "snowflake":
            out = paint_flake(out, alpha, geom, pattern)
        elif pattern["kind"] == "ornament":
            out = paint_ornament(out, alpha, geom, pattern)
        elif pattern["kind"] == "none":
            pass                    # seam removed at his request, 11 Dec: nothing is drawn
        else:
            pm = stamp(geom, alpha.shape, pattern) * belly.astype(np.float32)
            if pm.any():
                pc = np.array(pattern["color"], dtype=np.float32) / 255.0
                a = (pm * 0.92)[..., None]
                out = out * (1 - a) + pc * a

    # 4. Rim light.
    rim = theme.get("rim")
    if rim:
        # Thin features (the beak, the crest tips) are edge all the way through,
        # so a blanket rim light paints them cream. Keep it off them.
        thin = np.zeros(alpha.shape, dtype=bool)
        for nm in ("beak", "crest_red", "crest_green", "crest_pink"):
            thin |= hue_window(h, REGIONS[nm]) & sat_enough & (alpha > 8)
        thin = _dilate(thin, 2)
        out = paint_rim(out, alpha, rim, exclude=thin)

    # 5. The eye is the artist's, last word.
    #
    # Step 1 protects the eye before the palette pass, and that is not enough:
    # the sclera's own shading runs from white through grey, so a mask built on
    # "near-white and unsaturated" leaves its shadowed pixels unprotected, the
    # palette pass recolours them, and the sclera comes out salt-and-pepper.
    # Measured on fr_idle1: ember and winter both came out with 365 dark eye
    # pixels against the master's 842, which is the speckle, not a smaller pupil.
    # So the eye is restored once more at the very end, after the pattern and the
    # rim, from the master's own pixels. The saturation ceiling is what keeps the
    # brow out: a brow is saturated plumage, a sclera is not.
    if eye_pixels.any():
        out[eye_pixels] = rgb[eye_pixels]

    res = np.concatenate([np.clip(out, 0, 1) * 255.0, alpha[..., None]], axis=-1)
    return Image.fromarray(res.astype(np.uint8), "RGBA")


def recolour_sheet(img: Image.Image, theme: dict, stats: dict,
                   cell: tuple[int, int]) -> Image.Image:
    cw, ch = cell
    pattern = theme.get("pattern")
    geom = None
    if pattern:
        # One geometry for the whole sheet, from the union of every frame's
        # belly, so the mark does not jump between frames.
        union = np.zeros((ch, cw), dtype=bool)
        for y in range(0, img.height, ch):
            for x in range(0, img.width, cw):
                tile = np.array(img.crop((x, y, x + cw, y + ch)).convert("RGBA"),
                                dtype=np.float32)
                hh, ss, _ = rgb_to_hsv(tile[..., :3] / 255.0)
                union |= (hue_window(hh, REGIONS["belly"]) & (ss > 0.18)
                          & (tile[..., 3] > 8))
        geom = pattern_geometry(union, pattern)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    for y in range(0, img.height, ch):
        for x in range(0, img.width, cw):
            tile = img.crop((x, y, x + cw, y + ch))
            out.paste(recolour(tile, theme, stats, geom=geom), (x, y))
    return out


# ------------------------------------------------------------ paint helpers
def _dilate(mask, r):
    im = Image.fromarray((mask * 255).astype(np.uint8), "L")
    return np.array(im.filter(ImageFilter.MaxFilter(2 * r + 1))) > 127


def _shift(mask, dy, dx):
    """Shift a mask, filling with zeros."""
    out = np.zeros_like(mask)
    h, w = mask.shape[:2]
    ys, ye = max(0, dy), min(h, h + dy)
    xs, xe = max(0, dx), min(w, w + dx)
    out[ys:ye, xs:xe] = mask[max(0, -dy):min(h, h - dy),
                              max(0, -dx):min(w, w - dx)]
    return out


def _blur(mask, r):
    im = Image.fromarray((np.clip(mask, 0, 1) * 255).astype(np.uint8), "L")
    return np.array(im.filter(ImageFilter.GaussianBlur(r)), dtype=np.float32) / 255.0


def embroidery_mod(shape, pitch, angle):
    """Diagonal stitch weave. Applied as a luminance modulation so the
    artist's shading survives underneath it."""
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]].astype(np.float32)
    t = np.cos(np.radians(angle)) * xx + np.sin(np.radians(angle)) * yy
    stitch = 0.5 + 0.5 * np.cos(2 * np.pi * t / pitch)
    weave = 0.5 + 0.5 * np.cos(2 * np.pi * (xx * 0.6 + yy * 1.4) / (pitch * 0.8))
    return stitch * 0.72 + weave * 0.28


def crescent_alpha(shape, cx, cy, r, off_ratio=0.52):
    canvas = Image.new("L", (shape[1], shape[0]), 0)
    d = ImageDraw.Draw(canvas)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    off = r * off_ratio
    d.ellipse([cx - r * 0.82 + off, cy - r * 0.9,
               cx + r * 0.82 + off, cy + r * 0.9], fill=0)
    return np.array(canvas, dtype=np.float32) / 255.0


def paint_flake(out, alpha, geom, pattern):
    """A snowflake with a bevel, a highlight and a contact shadow, clipped to
    the silhouette so it breaks the chest edge instead of sitting inside it."""
    if geom is None:
        return out
    fl = stamp(geom, alpha.shape, pattern)
    if not fl.any():
        return out
    sh = _blur(_shift(fl, 4, 5), 4.0) * 0.55
    out = out * (1 - (sh * (alpha > 8))[..., None] * 0.60)
    body = (alpha > 8).astype(np.float32)
    fl = fl * body
    base = np.array([214, 238, 252], dtype=np.float32) / 255.0
    hi = np.array([255, 255, 255], dtype=np.float32) / 255.0
    dk = np.array([120, 170, 200], dtype=np.float32) / 255.0
    m = fl[..., None]
    out = out * (1 - m) + base * m
    lit = fl * (1 - _shift(fl, 3, 3)) * _shift(body, 3, 3)
    dark = fl * (1 - _shift(fl, -3, -3))
    out = out * (1 - (lit * 0.90)[..., None]) + hi * (lit * 0.90)[..., None]
    out = out * (1 - (dark * 0.45)[..., None]) + dk * (dark * 0.45)[..., None]
    return out


def paint_ornament(out, alpha, geom, pattern):
    """A gold crescent with a bevel, a highlight and a contact shadow, drawn on
    top of the bird and clipped to its silhouette, so it breaks the belly edge
    instead of being printed inside it."""
    if geom is None:
        return out
    cx, cy, r = geom["cx"], geom["cy"], geom["r"]
    r2 = r * 0.88 * pattern.get("scale", 1.0)
    cres = crescent_alpha(alpha.shape, cx - r2 * 0.78, cy + r2 * 0.02, r2,
                          off_ratio=0.80)

    sh = _blur(_shift(cres, 5, 6), 4.0) * 0.55
    out = out * (1 - (sh * (alpha > 8))[..., None] * 0.65)

    body = (alpha > 8).astype(np.float32)
    cres = cres * body

    base = np.array([226, 176, 62], dtype=np.float32) / 255.0
    hi = np.array([255, 246, 208], dtype=np.float32) / 255.0
    dk = np.array([150, 96, 22], dtype=np.float32) / 255.0

    m = cres[..., None]
    out = out * (1 - m) + base * m
    lit = cres * (1 - _shift(cres, 4, 4)) * _shift(body, 4, 4)
    dark = cres * (1 - _shift(cres, -4, -4))
    out = out * (1 - (lit * 0.85)[..., None]) + hi * (lit * 0.85)[..., None]
    out = out * (1 - (dark * 0.55)[..., None]) + dk * (dark * 0.55)[..., None]
    return out


def paint_rim(out, alpha, rim, exclude=None):
    """Rim light on the upper-left edge: the cheapest way to stop the character
    reading flat."""
    body = alpha > 8
    edge = body & ~_shift(body, 4, 4)
    edge = _dilate(edge, 1) & body
    if exclude is not None:
        edge = edge & ~exclude
    strength = rim.get("strength", 0.5)
    col = np.array(rim["color"], dtype=np.float32) / 255.0
    a = (edge.astype(np.float32) * strength)[..., None]
    return out * (1 - a) + col * a



def region_stats() -> dict:
    """Median saturation/value per region over the master art, so shading is
    preserved rather than flattened. Measured once per run."""
    acc = {k: {"s": [], "v": []} for k in REGIONS}
    for f in sorted(MASCOT.glob("*.webp")):
        img = np.array(Image.open(f).convert("RGBA"), dtype=np.float32)
        rgb = img[..., :3] / 255.0
        alpha = img[..., 3]
        h, s, v = rgb_to_hsv(rgb)
        ok = (s > 0.18) & (alpha > 8)
        for name, windows in REGIONS.items():
            m = hue_window(h, windows) & ok
            if m.any():
                acc[name]["s"].append(float(np.median(s[m])))
                acc[name]["v"].append(float(np.median(v[m])))
    return {
        k: {
            "s": float(np.median(vals["s"])) if vals["s"] else 0.5,
            "v": float(np.median(vals["v"])) if vals["v"] else 0.5,
        }
        for k, vals in acc.items()
    }


def raw_geometry(path) -> dict | None:
    """Chest geometry for one frame, from its own pixels."""
    img = Image.open(path)
    arr = np.array(img.convert("RGBA"), dtype=np.float32)
    alpha = arr[..., 3]
    h, s, _ = rgb_to_hsv(arr[..., :3] / 255.0)
    ys, _ = np.nonzero(alpha > 8)
    if not len(ys):
        return None
    belly = hue_window(h, REGIONS["belly"]) & (s > 0.18) & (alpha > 8)
    belly &= np.arange(alpha.shape[0])[:, None] > (
        ys.min() + (ys.max() - ys.min()) * 0.46)
    return pattern_geometry(belly, {"scale": 1.0})


def smooth_geoms(geoms):
    """The chest mask flips as wings cross it, so a raw per-frame anchor jumps
    up to 29px between frames. A circular moving average keeps the seam glued
    to a body that really is moving, without the per-frame snap."""
    valid = [g for g in geoms if g]
    if not valid:
        return geoms
    med_bw = float(np.median([g["bw"] for g in valid]))
    med_bh = float(np.median([g["bh"] for g in valid]))
    cx = np.array([g["cx"] if g else np.nan for g in geoms], dtype=float)
    cy = np.array([g["cy"] if g else np.nan for g in geoms], dtype=float)
    idx = np.arange(len(geoms))
    for arr in (cx, cy):
        good = ~np.isnan(arr)
        arr[~good] = np.interp(idx[~good], idx[good], arr[good])
        k = 5
        padded = np.concatenate([arr[-k:], arr, arr[:k]])
        arr[:] = np.convolve(padded, np.ones(2 * k + 1) / (2 * k + 1),
                             mode="same")[k:-k]
    out = []
    for i, g in enumerate(geoms):
        if not g:
            out.append(None)
            continue
        g = dict(g)
        g["cx"] = float(cx[i])
        g["x0"] = float(cx[i] - med_bw / 2)
        g["bw"] = med_bw
        g["bh"] = med_bh
        g["cy"] = float(cy[i])
        out.append(g)
    return out


# ---------------------------------------------------------------------- main
def collect() -> list[tuple[Path, Path]]:
    jobs = []
    for f in sorted(MASCOT.glob("*.webp")):
        jobs.append((f, Path("mascot") / f.name))
    for f in sorted(RIG.glob("*.png")):
        jobs.append((f, Path("rig") / f.name))
    for f in sorted((RIG / "frames").glob("*.png")):
        jobs.append((f, Path("rig") / "frames" / f.name))
    return jobs


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--theme", default="ramadan")
    ap.add_argument("--preview", action="store_true", help="only 4 sample files")
    ap.add_argument("--list", action="store_true")
    args = ap.parse_args()

    if args.list:
        for k, t in THEMES.items():
            print(f"{k:10s} {t['label']}")
        return 0

    # The palette is a file, not a sample.
    #
    # A form's colours are read from assets/mascot_skins/<theme>/palette.json
    # when that file exists, and THEMES is only the seed that writes it. The
    # difference matters: the first rebuild of ember sampled its palette from a
    # rendered frame it had itself produced, the frame was stale, and the rebuild
    # came out blue-bodied - a build that derives its colours from its own output
    # can never correct itself. With the palette in a file, a form cannot drift
    # from what it was approved as, and a new form starts from its own JSON.
    out_dir = OUT_ROOT / args.theme
    palette_path = out_dir / "palette.json"
    theme = dict(THEMES[args.theme])
    if palette_path.exists():
        on_disk = json.loads(palette_path.read_text(encoding="utf-8"))
        theme.update({k: v for k, v in on_disk.items() if k != "written"})
    t0 = time.time()
    stats = region_stats()
    jobs = collect()
    if args.preview:
        pick = [j for j in jobs if j[0].name in
                ("idle_1.webp", "idle.png", "base.png", "celebrate.webp")]
        jobs = pick or jobs[:4]

    # One geometry per animation, smoothed, so the chest seam cannot jitter.
    groups: dict[str, list[int]] = {}
    for i, (src, rel) in enumerate(jobs):
        groups.setdefault(str(rel.parent), []).append(i)
    geoms: list = [None] * len(jobs)
    for _, idxs in groups.items():
        raw = [raw_geometry(jobs[i][0]) for i in idxs]
        for i, g in zip(idxs, smooth_geoms(raw)):
            geoms[i] = g

    written = []
    for i, (src, rel) in enumerate(jobs):
        dst = out_dir / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        img = Image.open(src)
        if rel.parent.name == "mascot":
            # Sheet: one cell at a time. A whole sheet in memory at float
            # precision is what kills the box, and cells are independent.
            out = recolour_sheet(img, theme, stats, (356, 464))
        else:
            out = recolour(img, theme, stats, geom=geoms[i])
        if dst.suffix == ".webp":
            out.save(dst, "WEBP", lossless=True, quality=100)
        else:
            out.save(dst, "PNG")
        written.append(str(rel))

    manifest = {
        "theme": args.theme,
        "label": theme["label"],
        "colors": {k: list(v) for k, v in theme["colors"].items()},
        "pattern": theme.get("pattern"),
        "files": len(written),
        "seconds": round(time.time() - t0, 1),
        "source": "assets/mascot, assets/mascot_rig (masters untouched)",
    }
    palette_path.write_text(json.dumps(theme, ensure_ascii=False, indent=1),
                            encoding="utf-8")
    (out_dir / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8"
    )
    print(f"{args.theme}: {len(written)} files in {manifest['seconds']}s -> {out_dir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
