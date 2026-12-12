#!/usr/bin/env python3
"""Character recipe: one profile in, one character's frames out.

Two axes, deliberately separate, because the user asked for "many characters and
many varied outfits" and a catalog of twenty items that all read as the same bird
is the failure mode:

  character (this file)  changes the SILHOUETTE: the head is wrapped in a shape
                         that is not the bird's own outline, so the difference
                         survives at 48px in a grid.
  outfit (theme_skin.py) changes the BODY only: palette plus optional pattern,
                         alpha copied through untouched, so the silhouette is
                         provably unchanged.

A catalog is characters x outfits, so N masks and M palettes give N*M items.

Every character is a profile dict. The mask is not drawn by hand: the head is
cut at the chin row, taken as the connected component that owns the face's own
column, grown outward, and a face opening is cut back out. That recipe is what
makes a new character a config entry instead of a redraw.

Usage:
    python3 tool/theme_character.py --profile hood --preview
    python3 tool/theme_character.py --list
"""
from __future__ import annotations
import argparse, json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import theme_pharaoh as P
import theme_skin as T
import theme_hood as H

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RIG = os.path.join(ROOT, "assets/mascot_rig/frames")
OUT_ROOT = os.path.join(ROOT, "assets/mascot_characters")

PROFILES = {
    # Fabric over the skull: round wrap, knot at one temple, tails behind the
    # neck. Asymmetric on purpose, so it cannot read as a bonnet.
    "hood": dict(
        kind="fabric",
        grow=0.15, chin=0.78, opening=(0.44, 0.46), opening_at=0.34,
        round_edge=True,
        base=(52, 50, 104), accent=(198, 92, 62), trim=(232, 176, 96),
        ornaments=("knot", "tails"),
    ),
    # Hard shell: straight edges, a visor slot instead of a face opening, an
    # antenna, accent-lit seams. Everything is a straight line against the
    # bird's round forms.
    "shell": dict(
        kind="metal",
        grow=0.13, chin=0.64, opening=(0.50, 0.26), opening_at=0.30,
        round_edge=False,
        base=(62, 70, 86), accent=(86, 216, 244), trim=(196, 206, 220),
        ornaments=("antenna", "seams"),
    ),
}


def group_eye_line(names=None):
    """The rig is one static camera: one eye line for every expression."""
    eyes = []
    for f in sorted(os.listdir(RIG)):
        if not f.endswith(".png"):
            continue
        m = P.measure(os.path.join(RIG, f))
        if m and m.get("eye_top") is not None:
            eyes.append(m["eye_top"])
    return float(np.median(eyes)) if eyes else None


def head_mask(alpha, m, eye_top, chin, grow, round_edge):
    blob = H._head_blob(alpha, m, eye_top, chin)
    r = max(3, int(round(grow * m["head_w"])))
    grown = Image.fromarray((blob * 255).astype(np.uint8)).filter(
        ImageFilter.MaxFilter(r * 2 + 1))
    mask = np.array(grown) > 8
    if round_edge:
        mask = np.array(Image.fromarray((mask * 255).astype(np.uint8)).filter(
            ImageFilter.GaussianBlur(max(1.0, 0.012 * m["head_w"])))) > 128
    return mask, r


def face_opening(w, h, cx, eye_top, head_w, prof):
    fo = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(fo)
    rx, ry = prof["opening"][0] * head_w, prof["opening"][1] * head_w
    ecy = eye_top + prof["opening_at"] * head_w
    if prof["round_edge"]:
        d.ellipse([cx - rx, ecy - ry, cx + rx, ecy + ry], fill=255)
    else:
        rad = int(0.42 * ry)
        d.rounded_rectangle([cx - rx, ecy - ry, cx + rx, ecy + ry],
                            radius=rad, fill=255)
    return np.array(fo) > 8


def _bevel(hood):
    """A lit edge on the fabric/metal: the mask embossed so the top-left of the
    silhouette catches light and the bottom-right falls away. Without this the
    layer reads as a flat sticker, which is the thing the mascot art is not."""
    m = Image.fromarray((hood * 255).astype(np.uint8))
    e = np.array(m.filter(ImageFilter.EMBOSS)).astype(np.float32)
    return np.clip(1.0 + (e - 128.0) / 128.0 * 0.55, 0.55, 1.55)


def paint(hood, rim, shadow, prof, h, w, head_w, ys_min, yy, top_hi):
    """Base colour, depth shading, rim light, accent trim. No texture yet."""
    base = np.array(prof["base"], dtype=np.float32)
    acc = np.array(prof["accent"], dtype=np.float32)
    trim = np.array(prof["trim"], dtype=np.float32)
    span = max(1.0, (yy.max() - ys_min))
    shade = np.clip(1.18 - (yy - ys_min) / span * 0.62, 0.50, 1.18)
    layer = np.zeros((h, w, 4), dtype=np.float32)
    bev = _bevel(hood)
    for c in range(3):
        layer[..., c] = np.where(hood, base[c] * shade * bev, 0)
        layer[..., c] = np.where(shadow, base[c] * 0.52, layer[..., c])
        layer[..., c] = np.where(top_hi, base[c] * 1.42, layer[..., c])
        if prof["kind"] == "metal":
            # one specular streak across the shell, so the metal is not flat
            streak = hood & (np.abs((yy - ys_min) - 0.30 * (yy.max() - ys_min))
                             < max(2.0, 0.05 * head_w))
            layer[..., c] = np.where(streak, base[c] * 1.9 + 30, layer[..., c])
        layer[..., c] = np.where(rim, trim[c] * 0.92, layer[..., c])
    layer[..., 3] = np.where(hood, 255.0, 0.0)
    return layer


def draw_ornaments(layer, prof, cx, head_w, eye_top, ys_min, chin, w, h):
    """Knot + tails for fabric, antenna + seams for metal."""
    img = Image.fromarray(np.clip(layer, 0, 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(img)
    acc = tuple(int(v) for v in prof["accent"])
    trim = tuple(int(v) for v in prof["trim"])
    base = tuple(int(v * 0.75) for v in prof["base"])
    if "knot" in prof["ornaments"]:
        kx = int(cx - 0.86 * head_w)
        ky = int(eye_top - 0.10 * head_w)
        r = int(0.20 * head_w)
        d.ellipse([kx - r, ky - r, kx + r, ky + r], fill=acc + (255,))
        d.ellipse([kx - int(r * 0.45), ky - int(r * 0.45),
                   kx + int(r * 0.45), ky + int(r * 0.45)], fill=base + (255,))
        d.arc([kx - r, ky - r, kx + r, ky + r], 200, 340, fill=trim + (255,), width=2)
    if "tails" in prof["ornaments"]:
        kx = int(cx - 0.86 * head_w)
        ky = int(eye_top - 0.02 * head_w)
        for k, dx in enumerate((-0.10, 0.16)):
            x0 = kx + int(dx * head_w)
            x1 = x0 - int(0.30 * head_w) - k * int(0.06 * head_w)
            y1 = ky + int(0.95 * head_w)
            wid = int(0.13 * head_w)
            d.polygon([(x0, ky), (x0 + wid, ky),
                       (x1 + int(wid * 0.4), y1), (x1, y1)], fill=acc + (255,))
            d.line([(x0 + wid // 2, ky), (x1 + wid // 3, y1)],
                   fill=trim + (255,), width=2)
    if "antenna" in prof["ornaments"]:
        ax = int(cx + 0.10 * head_w)
        ay0 = int(ys_min)
        ay1 = ay0 - int(0.30 * head_w)
        d.line([(ax, ay0), (ax, ay1)], fill=trim + (255,), width=max(2, int(0.045 * head_w)))
        rr = int(0.075 * head_w)
        d.ellipse([ax - rr, ay1 - rr, ax + rr, ay1 + rr], fill=acc + (255,))
    if "seams" in prof["ornaments"]:
        y0 = int(eye_top - 0.24 * head_w)
        d.line([(int(cx - 0.62 * head_w), y0), (int(cx + 0.62 * head_w), y0)],
               fill=base + (255,), width=max(2, int(0.03 * head_w)))
        for sx in (-0.40, 0.40):
            d.line([(int(cx + sx * head_w), y0),
                    (int(cx + sx * head_w), int(eye_top - 0.02 * head_w))],
                   fill=base + (255,), width=max(2, int(0.03 * head_w)))
    return np.array(img, dtype=np.float32)


def build(src, dst, prof, eye_line=None):
    im = Image.open(src).convert("RGBA")
    a = np.array(im, dtype=np.float32)
    alpha = a[..., 3]
    h, w = alpha.shape
    m = P.measure(src)
    if m is None:
        return None
    cx, head_w = m["cx"], m["head_w"]
    eye_top = eye_line if eye_line is not None else (m.get("eye_top") or m["skull_top"])
    chin = int(eye_top + prof["chin"] * head_w)
    hood, r = head_mask(alpha, m, eye_top, chin, prof["grow"], prof["round_edge"])
    face = face_opening(w, h, cx, eye_top, head_w, prof)
    hood = hood & ~face
    hood[chin:, :] = False
    ys, _ = np.nonzero(hood)
    if not len(ys):
        return None
    inner = np.array(Image.fromarray((hood * 255).astype(np.uint8)).filter(
        ImageFilter.MinFilter(max(3, r // 2 * 2 + 1)))) > 8
    rim = hood & ~inner
    near = np.array(Image.fromarray((face * 255).astype(np.uint8)).filter(
        ImageFilter.MaxFilter(max(3, r // 2 * 2 + 1)))) > 8
    shadow = hood & near
    yy = np.arange(h)[:, None]
    top_hi = hood & (yy < ys.min() + max(3, int(0.16 * head_w)))
    layer = paint(hood, rim, shadow, prof, h, w, head_w, float(ys.min()), yy, top_hi)
    layer = draw_ornaments(layer, prof, cx, head_w, eye_top, float(ys.min()), chin, w, h)
    layer[..., 3] = np.where(layer[..., 3] > 8, 255.0, 0.0)
    front = layer.copy()
    front[int(eye_top):, :, 3] = 0
    back = layer.copy()
    back[:int(eye_top), :, 3] = 0
    out = Image.alpha_composite(Image.fromarray(np.clip(back, 0, 255).astype(np.uint8), "RGBA"), im)
    out = Image.alpha_composite(out, Image.fromarray(np.clip(front, 0, 255).astype(np.uint8), "RGBA"))
    out.save(dst)
    return dict(eye_top=int(eye_top), head_w=round(head_w, 1), chin=chin,
                px=int(hood.sum()))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--profile", default="hood")
    ap.add_argument("--frames", default="base,fr_laugh,fr_party")
    ap.add_argument("--outdir", default="")
    ap.add_argument("--list", action="store_true")
    args = ap.parse_args()
    if args.list:
        for k, v in PROFILES.items():
            print(k, v["kind"], v["ornaments"])
        return
    prof = PROFILES[args.profile]
    outdir = args.outdir or os.path.join("/tmp/char", args.profile)
    os.makedirs(outdir, exist_ok=True)
    eye = group_eye_line()
    print("group eye line", eye)
    for name in args.frames.split(","):
        src = os.path.join(RIG, name.strip() + ".png")
        if not os.path.exists(src):
            continue
        dst = os.path.join(outdir, os.path.basename(src))
        print(name.strip(), build(src, dst, prof, eye_line=eye))


if __name__ == "__main__":
    main()
