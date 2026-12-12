#!/usr/bin/env python3
"""Hooded character: shaped-mask draft (silhouette test only, no final art).

The pharaoh is a headpiece composited over the skull. A hood is different: it
wraps the skull and changes the bird's own outline, so it cannot come from a
transform of the crown art. This draws the mask that a hood needs and nothing
else: the bird's head blob grown outward for the fabric, with a face opening cut
back out of it, painted in one flat colour so the silhouette can be judged at
48px before any texture work is spent on it.

Usage: python3 tool/theme_hood.py [outdir]
"""
from __future__ import annotations
import sys, os
import numpy as np
from PIL import Image, ImageFilter, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import theme_pharaoh as P
import theme_skin as T

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RIG = os.path.join(ROOT, "assets/mascot_rig/frames")
CLOTH = (46, 44, 92)      # indigo, placeholder flat fill
CLOTH_HI = (96, 92, 168)  # rim light


def _head_blob(alpha, m, eye_top, chin):
    """The head's own silhouette, cut at the chin, as one connected component.

    A rectangular row/column window is what produced a slab in the first draft:
    the window's straight edges become the mask's straight edges, and a hood with
    square corners is a box. Cutting only at the chin row and then taking the
    component nearest the face keeps the head's real outline, crest included.
    """
    cx = m["cx"]
    mask = (alpha > 8)
    mask[int(chin):, :] = False
    comps = T._components(mask, min_size=200)
    if not comps:
        return mask
    # The component that owns the face: the one holding the pixel at the face's
    # own column on the eye row. Confetti on the party frame is a separate blob
    # and must not be picked up.
    probe_y = int(eye_top + 0.10 * (chin - eye_top))
    probe_x = int(round(cx))
    keep = None
    for c in comps:
        pts = set(c)
        if (probe_y, probe_x) in pts:
            keep = c
            break
    if keep is None:
        comps.sort(key=lambda c: -len(c))
        keep = comps[0]
    out = np.zeros_like(mask)
    ys = np.array([p[0] for p in keep]); xs = np.array([p[1] for p in keep])
    out[ys, xs] = True
    return out


def build(src, dst, grow=0.15, opening=(0.44, 0.44), eye_top=None):
    im = Image.open(src).convert("RGBA")
    a = np.array(im, dtype=np.float32)
    alpha = a[..., 3]
    h, w = alpha.shape
    m = P.measure(src)
    cx, head_w, box = m["cx"], m["head_w"], m["box"]
    if eye_top is None:
        eye_top = m.get("eye_top")
    if eye_top is None:
        eye_top = m["skull_top"] + 0.62 * head_w
    y_chin = int(eye_top + 0.78 * head_w)
    blob = _head_blob(alpha, m, eye_top, y_chin).astype(np.uint8) * 255
    r = max(3, int(round(grow * head_w)))
    grown = Image.fromarray(blob).filter(ImageFilter.MaxFilter(r * 2 + 1))
    gm = np.array(grown) > 8
    # face opening: an ellipse over the eyes and beak, so the face is never
    # covered. Sized from the head width, not the blob, so it cannot drift.
    fo = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(fo)
    ecx = cx
    ecy = eye_top + 0.34 * head_w
    d.ellipse([ecx - opening[0] * head_w, ecy - opening[1] * head_w,
               ecx + opening[0] * head_w, ecy + opening[1] * head_w], fill=255)
    face = np.array(fo) > 8
    hood = gm & ~face
    # chin row: the hood stops at the neck so it cannot read as a body cloth
    y_chin = int(eye_top + 0.78 * head_w)
    hood[y_chin:, :] = False
    # Smooth the edge: the mask inherits the crest's lobes and the dilation's
    # steps, and a stepped fabric edge reads as clip art at 48px.
    sm = Image.fromarray((hood * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(max(1.0, 0.012 * head_w)))
    hood = np.array(sm) > 128
    ys, xs = np.nonzero(hood)
    if not len(ys):
        return None
    # rim light on the outer edge only, so the silhouette reads at 48px
    inner = np.array(Image.fromarray((hood * 255).astype(np.uint8))
                     .filter(ImageFilter.MinFilter(r * 2 + 1))) > 8
    rim = hood & ~inner
    # inner shadow: the fabric falls into shadow where it meets the face opening
    opening_near = np.array(Image.fromarray((face * 255).astype(np.uint8))
                            .filter(ImageFilter.MaxFilter(max(3, r // 2 * 2 + 1)))) > 8
    shadow = hood & opening_near
    layer = np.zeros((h, w, 4), dtype=np.float32)
    yy = np.arange(h)[:, None]
    shade = np.clip(1.15 - (yy - ys.min()) / max(1.0, (y_chin - ys.min())) * 0.55, 0.55, 1.15)
    top_hi = hood & (yy < ys.min() + max(3, int(0.18 * head_w)))
    for c in range(3):
        layer[..., c] = np.where(hood, CLOTH[c] * shade, 0)
        layer[..., c] = np.where(shadow, CLOTH[c] * 0.55, layer[..., c])
        layer[..., c] = np.where(top_hi, CLOTH[c] * 1.35, layer[..., c])
        layer[..., c] = np.where(rim, CLOTH_HI[c], layer[..., c])
    layer[..., 3] = np.where(hood, 255.0, 0.0)
    hoodimg = Image.fromarray(np.clip(layer, 0, 255).astype(np.uint8), "RGBA")
    # fabric that sits above the brow goes OVER the frame (it covers the crest);
    # the rest wraps behind the head so the face stays intact.
    front = np.array(hoodimg).copy()
    front[int(eye_top):, :, 3] = 0
    back = np.array(hoodimg).copy()
    back[:int(eye_top), :, 3] = 0
    out = Image.alpha_composite(
        Image.fromarray(back, "RGBA"), im)
    out = Image.alpha_composite(out, Image.fromarray(front, "RGBA"))
    out.save(dst)
    return dict(eye_top=int(eye_top), head_w=round(head_w, 1), grow_px=r,
                hood_px=int(hood.sum()), chin=y_chin)


def main():
    outdir = sys.argv[1] if len(sys.argv) > 1 else "/tmp/hood_draft"
    os.makedirs(outdir, exist_ok=True)
    # The rig is one static camera: every expression shares the group's eye
    # line. Per-frame it is not reliable (the laugh pose has no sclera and
    # reports a belly highlight as the eye), which is the same thing that made
    # the crown's band land on the closed eyes.
    eyes = []
    for f in sorted(os.listdir(RIG)):
        if not f.endswith(".png"):
            continue
        m = P.measure(os.path.join(RIG, f))
        if not m or m.get("eye_top") is None:
            continue
        # No window against skull_top: head_anchor's skull_top sits below the
        # real eye line on several poses, so a window built from it rejects the
        # good frames. The rig is one camera, so the median is the eye line and
        # the odd belly highlight (laugh) is an outlier the median drops.
        eyes.append(m["eye_top"])
    group_eye = float(np.median(eyes)) if eyes else None
    print("group eye line", group_eye, "from", len(eyes), "frames")
    for name in ("base", "fr_laugh", "fr_party"):
        src = os.path.join(RIG, name + ".png")
        dst = os.path.join(outdir, name + ".png")
        m = P.measure(src)
        r = build(src, dst, eye_top=m["skull_top"] + (group_eye - m["skull_top"])
                  if group_eye else None)
        print(name, r)


if __name__ == "__main__":
    main()
