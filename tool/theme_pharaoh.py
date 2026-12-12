#!/usr/bin/env python3
"""Pharaoh shape theme: composite the generated nemes crown onto every frame.

The crown art comes from assets/mascot_shape/ref/pharaoh_crown_reference.png,
generated once by an image edit of the idle frame. That model repaints the whole
bird, so only the crown is usable: it is keyed out here and composited onto the
shipped art, which is what keeps all 59 frames the same bird.

Placement is driven by the eye line, not by the crest box. The eye line is the
one landmark that means the same thing on every expression and survives a banked
frame; the crest box does not (it is where the old anchor went wrong). The crown
sits so its brow band lands just above the eyes, with the dome covering the
skull, which is how the nemes reads in the reference: a headdress, not a hat
balanced on top.

Anchor: the head run at the eye row, taken from the eye blob outwards. Never the
silhouette bbox: confetti in the party frame inflates it, and a raised wing
inflates a row that runs through the wings.
"""
from __future__ import annotations
import sys, glob, os, json
import numpy as np
from PIL import Image, ImageFilter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import theme_skin as T

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REF = os.path.join(ROOT, "assets/mascot_shape/ref/pharaoh_crown_reference.png")
OUT = os.path.join(ROOT, "assets/mascot_skins/pharaoh")
CACHE = "/tmp/crown_cut.png"
# Crown width as a multiple of the head width at the eye row. The reference
# nemes measures about 1.45x the face; below about 1.2 the lappets cross the
# eyes, which is the failure this number exists to avoid.
CROWN_W = 1.45
# How far above the detected eye line the band's lower edge sits, in head widths.
# The sclera blob starts a few pixels below the lash, so this is the lash
# allowance, not slack.
BAND_CLEAR = 0.10
# Hand-set nudges (dx, dy) in head widths, for poses whose face the detectors
# cannot read: the laugh pose tilts the head back far enough that the eye line
# sits high on the skull, and there is no sclera to measure. Applied on top of
# the computed anchor.
ANCHOR_NUDGE = {
    "fr_laugh": (0.0, -0.18),
    "laugh": (0.0, -0.18),
    "laugh_blink": (0.0, -0.18),
}
_FALLBACK = {}


def crown_cut():
    """Key the crown out of the reference: gold and turquoise, above the eyes,
    largest blob, holes filled."""
    if os.path.exists(CACHE):
        return Image.open(CACHE).convert("RGBA")
    im = Image.open(REF).convert("RGBA")
    a = np.array(im, dtype=np.float32)
    rgb = a[..., :3] / 255.0
    alpha = a[..., 3]
    h, s, v = T.rgb_to_hsv(rgb)
    H, W = alpha.shape
    band = np.arange(H)[:, None] < H * 0.50
    gold = (h > 30) & (h < 62) & (s > 0.35) & (v > 0.30)
    teal = (h > 155) & (h < 205) & (s > 0.20) & (v > 0.20)
    cand = (gold | teal) & band & (alpha > 200)
    comps = T._components(cand, min_size=2000)
    m = np.zeros((H, W), bool)
    for y, x in comps[0]:
        m[y, x] = True
    mm = Image.fromarray((m * 255).astype(np.uint8), "L") \
        .filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.MinFilter(9))
    m2 = np.array(mm) > 127
    cut = a.copy()
    cut[..., 3] = np.where(m2, alpha, 0)
    ys, xs = np.nonzero(m2)
    crop = Image.fromarray(cut.astype(np.uint8), "RGBA").crop(
        (xs.min() - 4, ys.min() - 4, xs.max() + 5, ys.max() + 5))
    crop.save(CACHE)
    return crop


def band_frac(crown):
    """Where the brow band ends inside the crown art, as a fraction of height.

    Below the band the middle of the nemes is hollow (only the two lappets hang
there), so the last row carrying ink across the central columns is the band's
bottom edge. Placement maps that row onto the brow instead of mapping the
crown's bbox onto the head, which is what put the band over the eyes before.
    """
    a = np.array(crown.convert("RGBA"))[..., 3]
    H, W = a.shape
    cols = slice(int(W * 0.42), int(W * 0.58))
    rows = np.nonzero((a[:, cols] > 8).max(1))[0]
    return float(rows.max()) / H if len(rows) else 0.54


def eye_anchor(a, alpha, h, s):
    """Eye line for one frame: top of the sclera and the head run through it.

    The sclera is the brightest low-saturation blob in the upper half. A blink
    frame has none, and returns None so the caller can use its group's median.
    """
    ys, _ = np.nonzero(alpha > 8)
    if not len(ys):
        return None
    top = ys.min()
    H, W = alpha.shape
    upper = np.arange(H)[:, None] < top + (ys.max() - top) * 0.55
    white = (h > 0.55) & (s < 0.20) & (alpha > 200) & upper
    white = white & (np.maximum.reduce([a[..., 0], a[..., 1], a[..., 2]]) > 200)
    comps = T._components(white, min_size=100)
    if not comps:
        return None
    comps.sort(key=len, reverse=True)
    blob = comps[0]
    by = np.array([p[0] for p in blob])
    bx = np.array([p[1] for p in blob])
    eye_top = float(by.min())
    # the head is one contiguous run at the eye row; the wings are separate
    row = int(eye_top + (by.max() - eye_top) * 0.5)
    run = _run_at(alpha, row, int(np.median(bx)))
    cx = (run[0] + run[1]) / 2.0 if run else float(np.median(bx))
    run_w = float(run[1] - run[0]) if run else 0.0
    return dict(cx=cx, eye_top=eye_top, run_w=run_w)


def _run_at(alpha, y, seed):
    if y < 0 or y >= alpha.shape[0]:
        return None
    on = alpha[y] > 8
    if not on[seed]:
        near = np.nonzero(on)[0]
        if not len(near):
            return None
        seed = int(near[np.argmin(np.abs(near - seed))])
    x0 = seed
    while x0 > 0 and on[x0 - 1]:
        x0 -= 1
    x1 = seed
    while x1 < len(on) - 1 and on[x1 + 1]:
        x1 += 1
    return x0, x1


def crest_box(alpha, h, s):
    H = alpha.shape[0]
    crest = np.zeros(alpha.shape, bool)
    for nm in ("crest_red", "crest_green", "crest_pink"):
        crest |= T.hue_window(h, T.REGIONS[nm]) & (s > 0.18) & (alpha > 8)
    ys, _ = np.nonzero(alpha > 8)
    if not len(ys) or not crest.any():
        return None
    crest &= np.arange(H)[:, None] < ys.min() + (ys.max() - ys.min()) * 0.34
    if not crest.any():
        return None
    cy, cx = np.nonzero(crest)
    return float(cx.min()), float(cx.max()), float(cy.min()), float(cy.max())


def head_anchor(alpha, box):
    """Median row-midpoint over the head band, and the skull top."""
    H, W = alpha.shape
    _, _, cy0, cy1 = box
    rows = range(int(cy1), min(H, int(cy1 + (cy1 - cy0) * 1.2)))
    mids, tops = [], []
    for y in rows:
        xs = np.nonzero(alpha[y] > 8)[0]
        if len(xs) < 10:
            continue
        mids.append((xs.min() + xs.max()) / 2.0)
        tops.append(y)
    if not mids:
        return None
    return float(np.median(mids)), float(min(tops))


def measure(src):
    """Eye line, head anchor and width for one frame."""
    a = np.array(Image.open(src).convert("RGBA"), dtype=np.float32)
    alpha = a[..., 3]
    h, s, v = T.rgb_to_hsv(a[..., :3] / 255.0)
    eye = eye_anchor(a, alpha, h, s)
    box = crest_box(alpha, h, s)
    if box is None:
        ys, _ = np.nonzero(alpha > 8)
        if not len(ys):
            return None
        top = float(ys.min())
        box = (0.0, float(alpha.shape[1]), top, top + (ys.max() - top) * 0.22)
    x0, x1, y0, y1 = box
    anchor = head_anchor(alpha, box)
    if anchor is None:
        return None
    cx, skull_top = anchor
    widths = []
    for y in range(int(skull_top) + 4,
                   min(alpha.shape[0], int(skull_top + (y1 - y0) * 2.2))):
        row = np.nonzero(alpha[y] > 8)[0]
        if len(row) > 10:
            widths.append(float(row.max() - row.min()))
    head_w = float(np.median(widths)) if widths else float(x1 - x0)
    if eye:
        cx = eye["cx"]
        # the head's own width at the eye row, not a row that may run through
        # the wings: the crown is scaled from this so it stays proportional
        if eye.get("run_w"):
            head_w = float(eye["run_w"])
    return dict(cx=cx, skull_top=skull_top, head_w=head_w, box=[x0, x1, y0, y1],
                eye_top=None if not eye else eye["eye_top"])


def build(src, dst, crown, size=None, meas=None, bfrac=0.535):
    im = Image.open(src).convert("RGBA")
    a = np.array(im, dtype=np.float32)
    alpha = a[..., 3]
    h, s, v = T.rgb_to_hsv(a[..., :3] / 255.0)
    m = meas if meas is not None else measure(src)
    if m is None:
        return None
    return _composite(im, a, alpha, h, s, crown, size, tuple(m["box"]),
                      float(m["cx"]), float(m["skull_top"]),
                      m.get("eye_top"), dst, bfrac)


def _runs(xs, min_len=3):
    out = []
    if len(xs) == 0:
        return out
    s = xs[0]; p = xs[0]
    for x in xs[1:]:
        if x != p + 1:
            if p - s + 1 >= min_len:
                out.append((int(s), int(p)))
            s = x
        p = x
    if p - s + 1 >= min_len:
        out.append((int(s), int(p)))
    return out


def _drape(lap, split, k=1.0, widen=1.30):
    """Shear each lappet fall inward so it hangs down beside the face.

    The reference headcloth's lappet is already wide where it leaves the band and
    narrow at its tip; what makes it read as a hat brim is that it travels
    outward as it descends. So instead of resizing it, each row is slid inward by
    exactly the amount the fall has drifted out, which leaves its width and its
    stripe pitch alone and turns the diagonal wedge into a vertical fall. The
    head then covers the inner edge, because the lappet layer composites behind
    the frame.
    """
    h, w = lap.shape[:2]
    start = split + 3
    if start >= h - 2:
        return lap
    ar = _runs(np.nonzero(lap[start][:, 3] > 8)[0])
    if len(ar) < 2:
        return lap
    outer_l, outer_r = ar[0][0], ar[-1][1]
    mid = (ar[0][1] + ar[-1][0]) / 2.0
    out = np.zeros_like(lap)
    span = max(1, h - 1 - start)
    for y in range(start, h):
        rr = _runs(np.nonzero(lap[y, :, 3] > 8)[0])
        # A single run at this row is the band or the dome, not a lappet fall.
        if len(rr) < 2:
            out[y] = lap[y]
            continue
        t = (y - start) / span
        for (x0, x1) in rr:
            seg = lap[y, x0:x1 + 1]
            width = x1 - x0 + 1
            tw = max(3, int(round(width * (1.0 + (widen - 1.0) * t))))
            idx = np.linspace(0, width - 1, tw)
            res = np.stack(
                [np.interp(idx, np.arange(width), seg[:, c]) for c in range(4)], 1)
            if (x0 + x1) / 2.0 < mid:
                shift = outer_l - x0          # keep the outer edge on its anchor
            else:
                shift = outer_r - x1
            a0 = int(round(x0 + shift * k))
            a1 = a0 + tw - 1
            c0 = max(0, a0); c1 = min(w - 1, a1)
            if c1 < c0:
                continue
            out[y, c0:c1 + 1] = res[c0 - a0:c1 - a0 + 1]
    # Sliding the fall opens a hairline at the band's lower edge, because the
    # row above the seam did not move. Carry the band's bottom row down over the
    # seam so the edge stays continuous.
    ref = lap[max(0, start - 1)]
    for y in range(max(0, split - 1), min(h, start + 5)):
        gap = out[y, :, 3] < 8
        out[y, gap] = ref[gap]
    return out


def _stretch_down(layer, start, v):
    """Lengthen the lappet fall so its tips reach the shoulders.

    The reference art stops at the jaw. Stretching the fall's own rows keeps the
    stripes and the shading continuous (no repeated block), at the cost of a
    longer stripe pitch. Premultiplied, so the transparent surroundings do not
    bleed into the edge.
    """
    h, w = layer.shape[:2]
    rows = np.nonzero((layer[:, :, 3] > 8).any(axis=1))[0]
    if not len(rows):
        return layer
    bottom = int(rows[-1])
    src_span = bottom - start
    if src_span < 4:
        return layer
    dst_end = min(h - 1, int(round(start + src_span * v)))
    out = layer.copy()
    out[start:dst_end + 1] = 0
    a = layer[..., 3:4] / 255.0
    prem = layer[..., :3] * a
    tall = dst_end - start + 1
    for c in range(3):
        f = Image.fromarray(prem[start:bottom + 1, :, c].astype(np.float32), "F")
        out[..., c][start:dst_end + 1] = np.array(f.resize((w, tall), Image.BILINEAR))
    fa = Image.fromarray(
        (a[start:bottom + 1, :, 0] * 255.0).astype(np.float32), "F")
    na = np.array(fa.resize((w, tall), Image.BILINEAR))
    na = np.clip(na, 0, 255)
    seg = out[start:dst_end + 1]
    for c in range(3):
        seg[..., c] = np.clip(seg[..., c] / np.maximum(na / 255.0, 1e-4), 0, 255)
    seg[..., 3] = na
    out[start:dst_end + 1] = seg
    return out


def _composite(im, a, alpha, h, s, crown, size, box, cx, skull_top, eye_top,
               dst, bfrac):
    x0, x1, y0, y1 = box
    # the crest is replaced, not covered: clear it so the crown is the silhouette
    crest = np.zeros(alpha.shape, bool)
    for nm in ("crest_red", "crest_green", "crest_pink"):
        crest |= T.hue_window(h, T.REGIONS[nm]) & (s > 0.18) & (alpha > 8)
    crest &= np.arange(alpha.shape[0])[:, None] < y1 + 4
    # Keep only the crest feathers themselves. The crest hue windows are wide
    # (the green one runs 80-176 degrees), so a plain hue mask also catches the
    # pale blue-green of the eye whites and punches holes in the eyes. The
    # feathers are the big blobs; anything small in that band is an eye.
    keep = np.zeros(alpha.shape, bool)
    for comp in T._components(crest, min_size=600):
        for yy, xx in comp:
            keep[yy, xx] = True
    if keep.any():
        crest = keep
    crest = T._dilate(crest, 3)
    # scale: head width drives it, so the crown is proportional on every frame
    hx = np.nonzero(alpha[int(skull_top) + 6] > 8)[0] if int(skull_top) + 6 < alpha.shape[0] else np.array([])
    head_w = float(hx.max() - hx.min()) if len(hx) > 10 else float(x1 - x0)
    # One crown size for the whole animation group: a size that changes per
    # frame is exactly the drift that fails the strip.
    if size is None:
        # Width from the head, not height: the nemes is wider than the face, so
        # its lappets fall outside the eyes the way they do in the reference.
        # Sized by height instead, the lappets land across the outer eye corners.
        fw = head_w * CROWN_W
        fh = fw * crown.height / crown.width
    else:
        fw, fh = size
    c = crown.resize((max(8, int(round(fw))), max(8, int(round(fh)))), Image.LANCZOS)
    # the brow band lands just above the eyes; the dome covers the skull
    nudge = ANCHOR_NUDGE.get(os.path.basename(str(dst))[:-4], (0.0, 0.0))
    cx = cx + nudge[0] * head_w
    px = int(round(cx - c.width / 2))
    if eye_top is None:
        py = int(round(skull_top - c.height * 0.62))
    else:
        py = int(round(eye_top - BAND_CLEAR * head_w - bfrac * c.height
                       + nudge[1] * head_w))
    py = max(0, py)
    canvas = Image.new("RGBA", im.size, (0, 0, 0, 0))
    canvas.alpha_composite(c, (px, py))
    ca = np.array(canvas, dtype=np.float32)
    cm = ca[..., 3:4] / 255.0
    # re-light: match the crown's mean luminance to the frame's own head shading
    head = (alpha > 8)
    yy = np.arange(alpha.shape[0])[:, None]
    head &= yy < skull_top + (alpha.shape[0] - skull_top) * 0.30
    lum = lambda x: float((0.2126 * x[..., 0] + 0.7152 * x[..., 1] + 0.0722 * x[..., 2]).mean())
    frame_lum = lum(a[..., :3][head]) if head.any() else 0.5
    crown_lum = lum(ca[..., :3][cm[..., 0] > 0.5]) if (cm[..., 0] > 0.5).any() else 0.5
    gain = np.clip(frame_lum / max(1e-3, crown_lum), 0.80, 1.25)
    # Split the crown at the band's bottom edge. Above it the dome, band and
    # uraeus sit ON the skull. Below it are the lappets, and those go BEHIND the
    # head: drawn on top they hang across the cheeks and the outer eye corners,
    # which is what made the first version look pasted on. Behind, they read as
    # the striped fall of the headdress framing the face, and the face is never
    # crossed. Same art, same size, different stacking order.
    split = int(round(py + bfrac * c.height))
    lit = np.clip(ca[..., :3] * gain, 0, 255)
    both = np.dstack([lit, ca[..., 3]])
    # The cut follows the band's own lower edge, column by column, instead of a
    # straight row: a straight cut leaves a visible horizontal seam across the
    # cheeks, because it slices through the striped surface mid-stripe. Cutting
    # on the band's edge puts the seam on a colour boundary that already exists.
    # Cut on a straight row at the band's own lower edge. A per-column cut that
    # follows the band's curve leaves each lappet's top above the cut, which puts
    # part of the lappet back on top of the face.
    rows = np.arange(ca.shape[0])[:, None]
    on_top = rows <= split
    up = np.where(on_top[..., None], both, 0.0)
    lap = np.where(on_top[..., None], 0.0, both)
    if os.environ.get("PHAR_DRAPE") == "1":
        lap = _drape(lap, split)
        lap = _stretch_down(lap, split + 3, float(os.environ.get("PHAR_V", "1.7")))
    # Erase the crest only where the crown actually covers it. Erasing it
    # everywhere leaves holes on poses where the crest rises above the dome (the
    # laugh pose showed a white gap at the brow); leaving the tips that stick out
    # above the dome reads as feathers behind the headdress, which is right.
    frame = a.copy()
    covered = (ca[..., 3] > 8)
    frame[..., 3:4] = np.where((crest & covered)[..., None], 0.0, frame[..., 3:4])
    # PIL composites the SECOND argument over the first.
    out = Image.alpha_composite(
        Image.fromarray(np.clip(lap, 0, 255).astype(np.uint8), "RGBA"),
        Image.fromarray(np.clip(frame, 0, 255).astype(np.uint8), "RGBA"))
    out = Image.alpha_composite(
        out, Image.fromarray(np.clip(up, 0, 255).astype(np.uint8), "RGBA"))
    out.save(dst)
    return dict(cx=cx, skull_top=skull_top, gain=round(float(gain), 3),
                crown=(c.width, c.height), py=py, px=px,
                band_bottom=int(round(py + bfrac * c.height)),
                eye_top=None if eye_top is None else int(eye_top),
                box=[x0, x1, y0, y1])


def main():
    crown = crown_cut()
    rig = sorted(glob.glob(os.path.join(ROOT, "assets/mascot_rig/*.png")))
    fly = sorted(glob.glob(os.path.join(ROOT, "assets/mascot_rig/frames/*.png")))
    # "crest.png" is a legacy layer holding the three crest feathers and no bird
    # at all. Nothing in lib/ loads it (the rig plays whole frames), so there is
    # no bird to put a crown on: compositing one there writes a floating crown.
    # It is left out of the set rather than faked.
    rig = [f for f in rig if os.path.basename(f) != "crest.png"]
    only = sys.argv[1:] if len(sys.argv) > 1 else None
    report = {}
    for group, files, sub in (("rig", rig, "rig"), ("fly", fly, "rig/frames")):
        files = [f for f in files if not only or os.path.basename(f)[:-4] in only]
        meas = [(f, measure(f)) for f in files]
        # A frame with no detectable eye (a blink) takes its eye line from the
        # group: the eye-to-skull distance is a property of the art, not of the
        # expression.
        good = [m for _, m in meas if m]
        gaps = [m["eye_top"] - m["skull_top"] for m in good if m.get("eye_top") is not None]
        gap = float(np.median(gaps)) if gaps else 38.0
        for _, m in meas:
            if m and m.get("eye_top") is None:
                m["eye_top"] = m["skull_top"] + gap
        eyes = [m["eye_top"] for m in good if m.get("eye_top") is not None]
        if good:
            fb = dict(cx=float(np.median([m["cx"] for m in good])),
                      skull_top=float(np.median([m["skull_top"] for m in good])),
                      head_w=float(np.median([m["head_w"] for m in good])),
                      eye_top=float(np.median(eyes)) if eyes else None,
                      box=good[0]["box"], fallback=True)
            # The rig is one static camera: every expression takes the group
            # anchor, so the crown cannot shift between expressions. The flying
            # set genuinely moves and keeps its per-frame anchor.
            if group == "rig":
                meas = [(f, fb) for f, _ in meas]
            else:
                meas = [(f, m if m else fb) for f, m in meas]
        widths = [m["head_w"] for _, m in meas if m]
        if not widths:
            continue
        head_w = float(np.median(widths))
        # Crown height from head width, so it is proportional on every frame.
        # 0.62 puts the brow band at the eye line with the dome over the skull.
        fw = head_w * CROWN_W
        fh = fw * crown.height / crown.width
        size = (fw, fh)
        bfrac = band_frac(crown)
        _FALLBACK.clear()
        if good:
            _FALLBACK.update(fb)
        print(f"{group}: {len(files)} frames, head_w median {head_w:.1f}, "
              f"crown {fw:.0f}x{fh:.0f}, band at {bfrac:.3f} of height")
        for f, m in meas:
            dst = os.path.join(OUT, sub, os.path.basename(f))
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            r = build(f, dst, crown, size=size, meas=m, bfrac=bfrac)
            if r:
                r["group"] = group
            report[os.path.basename(f)[:-4]] = r
    print("frames written:", sum(1 for v in report.values() if v))
    xs = [v["cx"] for v in report.values() if v]
    if len(xs) > 1:
        print("head anchor x: min %.1f max %.1f" % (min(xs), max(xs)))
    gaps = [v["band_bottom"] - v["eye_top"] for v in report.values()
            if v and v.get("eye_top") is not None]
    if gaps:
        print("band bottom vs eye top: min %d max %d (negative = above the eye)"
              % (min(gaps), max(gaps)))
    tops = [v["py"] for v in report.values() if v]
    if tops:
        print("crown top row: min %d" % min(tops))


if __name__ == "__main__":
    main()
