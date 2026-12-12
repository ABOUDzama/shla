#!/usr/bin/env python3
"""Key a generated character reference and composite it onto every frame.

Material cannot be painted procedurally: flat polygons next to a rendered 3D bird
read as a sticker, which is what the first two drafts were. So a character starts
as one image edit of the idle frame, and this keys the garment out of that edit
and composites it onto the shipped frames, the same route the pharaoh's crown
takes.

The edit repaints the whole bird (different pose, framing, proportions), so only
the garment is usable. It is keyed by colour (dark indigo cloth plus the
terracotta trim), the face opening is cut out of the layer by flood-filling the
region the trim ring encloses, and the layer is placed by the eye line.

Usage:
    python3 tool/character_key.py --ref /downloads/hood_ref.png --name hood
"""
from __future__ import annotations
import argparse, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import theme_pharaoh as P
import theme_skin as T

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RIG = os.path.join(ROOT, "assets/mascot_rig/frames")
VIEW = "/downloads/character_key_view.png"



def _beak(rgb):
    """Bbox of the orange beak, in pixels: (x0, y0, x1, y1). The beak is the one
    landmark no headwear covers, so it is what registers the reference bird to a
    rig frame."""
    h, s, v = T.rgb_to_hsv(rgb)
    m = (h > 18) & (h < 40) & (s > 0.55) & (v > 0.55)
    comps = T._components(m, min_size=200)
    if not comps:
        return None
    # the beak is the topmost compact orange blob; feet and belly sit far lower
    best = None
    for c in comps:
        ys = np.array([p[0] for p in c]); xs = np.array([p[1] for p in c])
        w = xs.max() - xs.min(); hh = ys.max() - ys.min()
        if w > rgb.shape[1] * 0.35 or hh > rgb.shape[0] * 0.35:
            continue
        key = ys.min()
        if best is None or key < best[0]:
            best = (key, int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max()))
    if best is None:
        return None
    return best[1], best[2], best[3], best[4]


def _belly(rgb):
    """Bbox of the yellow belly: the biggest landmark on the bird that no
    headwear or outfit sits on, and unlike the beak it does not change shape
    with expression."""
    h, s, v = T.rgb_to_hsv(rgb)
    m = (h > 38) & (h < 62) & (s > 0.35) & (v > 0.6)
    comps = T._components(m, min_size=400)
    if not comps:
        return None
    comps.sort(key=len, reverse=True)
    ys = np.array([p[0] for p in comps[0]]); xs = np.array([p[1] for p in comps[0]])
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def _silhouette(rgb):
    """Bbox of the bird itself: every pixel that is not the white backdrop."""
    v = rgb.max(-1); mn = rgb.min(-1)
    sat = (v - mn) / np.maximum(v, 1e-6)
    m = (v < 0.955) | (sat > 0.10)
    ys, xs = np.nonzero(m)
    if len(ys) < 500:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def _bbox_from(path_or_img):
    im = path_or_img if isinstance(path_or_img, Image.Image) else Image.open(path_or_img)
    if im.mode in ("RGBA", "LA"):
        m = np.array(im.split()[-1]) > 128
    else:
        a = np.array(im.convert("RGB"), dtype=np.float32) / 255.0
        v = a.max(-1); mn = a.min(-1)
        sat = (v - mn) / np.maximum(v, 1e-6)
        m = (v < 0.955) | (sat > 0.10)
    ys, xs = np.nonzero(m)
    if len(ys) < 500:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def register_silhouette(ref_rgb, frame_rgb):
    """Scale and offset that put a reference bird exactly onto a rig frame.

    The reference is an edit of the same master frame, so the two silhouettes are
    the same shape at different sizes: their width and height ratios agree to
    about 1%, which is what makes this reliable where the beak (which changes
    shape with expression) was not. The garment rides along with it, so nothing
    has to be re-fitted per outfit.
    """
    rb = _silhouette(ref_rgb) if not isinstance(ref_rgb, Image.Image) else _bbox_from(ref_rgb)
    fb = _silhouette(frame_rgb) if not isinstance(frame_rgb, Image.Image) else _bbox_from(frame_rgb)
    if rb is None or fb is None:
        return None
    kw = (fb[2] - fb[0]) / float(max(1, rb[2] - rb[0]))
    kh = (fb[3] - fb[1]) / float(max(1, rb[3] - rb[1]))
    k = 0.5 * (kw + kh)
    return dict(k=k, kw=round(kw, 4), kh=round(kh, 4),
                dx=fb[0] - rb[0] * k, dy=fb[1] - rb[1] * k,
                ref_box=rb, frame_box=fb)


def register(ref_rgb, frame_rgb):
    rb = _belly(ref_rgb); fb = _belly(frame_rgb)
    if rb is None or fb is None:
        rb = _beak(ref_rgb); fb = _beak(frame_rgb)
    if rb is None or fb is None:
        return None
    kw = (fb[2] - fb[0]) / float(max(1, rb[2] - rb[0]))
    kh = (fb[3] - fb[1]) / float(max(1, rb[3] - rb[1]))
    k = 0.5 * (kw + kh)
    rcx = (rb[0] + rb[2]) / 2.0; rcy = (rb[1] + rb[3]) / 2.0
    fcx = (fb[0] + fb[2]) / 2.0; fcy = (fb[1] + fb[3]) / 2.0
    return dict(k=k, kw=round(kw, 4), kh=round(kh, 4), dx=fcx - rcx * k, dy=fcy - rcy * k,
                ref_beak=rb, frame_beak=fb)

def cut(ref_path, brow=0.0):
    """Garment layer + its face-opening centre, from the generated reference."""
    rgb = np.array(Image.open(ref_path).convert("RGB"), dtype=np.float32) / 255.0
    h, s, v = T.rgb_to_hsv(rgb)
    deg = h  # theme_skin returns hue in degrees
    fabric = (v < 0.62) & (deg > 212) & (deg < 278) & (s > 0.28)
    trim = (deg > 4) & (deg < 32) & (s > 0.50) & (v > 0.40)
    keep = fabric | trim
    comps = T._components(keep, min_size=800)
    if not comps:
        raise SystemExit("nothing keyed")
    comps.sort(key=len, reverse=True)
    layer_mask = np.zeros_like(keep)
    ys = np.array([p[0] for p in comps[0]]); xs = np.array([p[1] for p in comps[0]])
    layer_mask[ys, xs] = True
    # fill small holes inside the garment (shading highlights that fell outside
    # both windows) without bridging to the face opening
    filled = Image.fromarray((layer_mask * 255).astype(np.uint8)).filter(
        ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
    layer_mask = np.array(filled) > 8
    # the face opening: the region the trim ring encloses. Flood fill from the
    # ring's centroid on the inverse of the trim mask.
    trim_pts = np.nonzero(trim & layer_mask)
    if len(trim_pts[0]) < 100:
        raise SystemExit("no trim ring found")
    cy, cx = float(trim_pts[0].mean()), float(trim_pts[1].mean())
    # The reference hood's fabric is a thin band round a wide opening, so on our
    # head the opening sits wider than the face and the crest shows through it.
    # The opening is cut as the ellipse the trim ring encloses. Flood-filling the
    # ring was the first attempt and it leaks wherever the trim is broken (at the
    # knot), which pasted the reference's own white background over the face.
    ry0, ry1 = trim_pts[0].min(), trim_pts[0].max()
    rx0, rx1 = trim_pts[1].min(), trim_pts[1].max()
    hole = Image.new("L", (layer_mask.shape[1], layer_mask.shape[0]), 0)
    ImageDraw.Draw(hole).ellipse([rx0, ry0, rx1, ry1], fill=255)
    interior = np.array(hole) > 8
    alpha = (layer_mask & ~interior).astype(np.float32) * 255.0
    out = np.dstack([rgb * 255.0, alpha])
    ys2, xs2 = np.nonzero(alpha > 8)
    box = (xs2.min(), ys2.min(), xs2.max() + 1, ys2.max() + 1)
    crop = out[box[1]:box[3], box[0]:box[2]]
    # opening geometry, in the crop's own coordinates
    open_cy = cy - box[1]; open_cx = cx - box[0]
    ring_pts = np.nonzero(alpha > 8)
    face_w = float(trim_pts[1].max() - trim_pts[1].min())
    # Close the top of the opening with a mirrored copy of the hood's own top
    # band (same knit texture, so it reads as the same cloth), feathered at the
    # bottom edge. The reference's fabric is a thin band round a wide opening, so
    # without this the crest shows through the hole on our head.
    if brow > 0:
        ry0c = int(trim_pts[0].min()) - box[1]; ry1c = int(trim_pts[0].max()) - box[1]
        open_h = max(8, ry1c - ry0c)
        target_h = max(4, int(open_h * brow))
        band_h = min(max(6, int(open_h * 0.35)), max(6, ry0c))
        band = crop[max(0, ry0c - band_h):ry0c][::-1]
        bh, bw = band.shape[:2]
        ys = (np.arange(target_h) * (bh / float(target_h))).astype(int).clip(0, bh - 1)
        piece = band[ys].copy()
        fade = np.clip((1.0 - np.arange(target_h) / float(target_h)) * 2.4, 0, 1)[:, None]
        a = piece[..., 3].astype(np.float32) * fade
        x = np.arange(bw)
        side = np.clip(np.minimum(x, bw - 1 - x) / 14.0, 0, 1)[None, :]
        piece[..., 3] = (a * side).astype(np.uint8)
        top = max(0, ry0c)
        seg = crop[top:top + target_h]
        piece = piece[:seg.shape[0]]
        keep = seg[..., 3] > 0
        piece[keep] = seg[keep]
        crop[top:top + seg.shape[0]] = piece
    Image.fromarray(np.clip(crop, 0, 255).astype(np.uint8), "RGBA").save(
        "/tmp/charref_layer.png")
    return dict(layer=crop, full=out, full_origin=(0, 0), ref_path=ref_path,
                open_cx=open_cx, open_cy=open_cy,
                ring_w=float(trim_pts[1].max() - trim_pts[1].min()),
                crop=crop.shape[1], face_w=face_w)


def build(frame_path, garment, dst, ring_scale=1.55, dy=0.10, anchor="crest", brow=0.0):
    im = Image.open(frame_path).convert("RGBA")
    if anchor == "beak":
        # Register against the master frame only: the rig is one static camera, so
        # one transform must serve every frame or the garment jitters per pose.
        ref_rgb = np.array(Image.open(garment["ref_path"]).convert("RGB"), dtype=np.float32) / 255.0
        base_rgb = Image.open(os.path.join(RIG, "base.png"))
        reg = register_silhouette(ref_rgb, base_rgb)
        if reg is None:
            raise SystemExit("beak registration failed")
        lay = Image.fromarray(np.clip(garment["full"], 0, 255).astype(np.uint8), "RGBA")
        k = reg["k"] * ring_scale
        lay = lay.resize((max(8, int(round(lay.width * k))), max(8, int(round(lay.height * k)))),
                         Image.LANCZOS)
        px = int(round(reg["dx"] + garment["full_origin"][0] * k))
        py = int(round(reg["dy"] + garment["full_origin"][1] * k))
        canvas = Image.new("RGBA", im.size, (0, 0, 0, 0))
        canvas.alpha_composite(lay, (px, py))
        out = Image.alpha_composite(im, canvas)
        out.save(dst)
        return dict(px=px, py=py, k=round(k, 4), size=(lay.width, lay.height),
                    ref_beak=reg["ref_beak"], frame_beak=reg["frame_beak"])
    m = P.measure(frame_path)
    if m is None:
        return None
    eye_top = P.measure(os.path.join(RIG, "base.png"))["eye_top"]
    head_w = m["head_w"]
    lay = Image.fromarray(np.clip(garment["layer"], 0, 255).astype(np.uint8), "RGBA")
    # Size the whole garment off the head width (a hood is wider than the head),
    # not off the opening: the opening is a thin band's inner edge in the
    # reference, and scaling by it shrank the hood to a headband.
    target = ring_scale * head_w
    k = target / max(1.0, garment["layer"].shape[1])
    lay = lay.resize((max(8, int(round(lay.width * k))),
                      max(8, int(round(lay.height * k)))), Image.LANCZOS)
    # Hang it from the crest's top, centred on the head: a hood covers the crest,
    # so the crest top is the landmark that decides how high it sits.
    if anchor == "crest":
        px = int(round(m["cx"] - lay.width / 2.0))
        py = int(round(m["box"][2] - 0.03 * head_w))
    else:
        px = int(round(m["cx"] - garment["open_cx"] * k))
        py = int(round(eye_top + dy * head_w - garment["open_cy"] * k))
    canvas = Image.new("RGBA", im.size, (0, 0, 0, 0))
    canvas.alpha_composite(lay, (px, py))
    out = Image.alpha_composite(im, canvas)
    out.save(dst)
    return dict(px=px, py=py, k=round(k, 3), size=(lay.width, lay.height))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ref", required=True)
    ap.add_argument("--name", required=True)
    ap.add_argument("--frames", default="base,fr_laugh,fr_party")
    ap.add_argument("--ring-scale", type=float, default=1.55)
    ap.add_argument("--dy", type=float, default=0.10)
    ap.add_argument("--anchor", default="crest")
    ap.add_argument("--brow", type=float, default=0.0)
    ap.add_argument("--outdir", default="")
    args = ap.parse_args()
    outdir = args.outdir or os.path.join("/tmp/charref", args.name)
    os.makedirs(outdir, exist_ok=True)
    g = cut(args.ref, args.brow)
    print("garment crop", g["layer"].shape[:2], "ring_w", round(g["ring_w"], 1))
    for name in args.frames.split(","):
        src = os.path.join(RIG, name.strip() + ".png")
        if os.path.exists(src):
            print(name.strip(), build(src, g, os.path.join(outdir, name.strip() + ".png"),
                                      ring_scale=args.ring_scale, dy=args.dy,
                                      anchor=args.anchor, brow=args.brow))


if __name__ == "__main__":
    main()
