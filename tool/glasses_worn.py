#!/usr/bin/env python3
"""Turn the folded-arms glasses into glasses worn on a face.

The master art draws the temple arms folded back across the lenses. At 384 the
lenses are 55 px across, so those arms read as two diagonal strokes inside the
glass, and the item reads as a floating frame with no arms at all.

This keeps the rims and the bridge exactly as drawn, clears the glass inside each
rim, and draws the two arms out to the sides of the head where they belong.

    python3 tool/glasses_worn.py            # writes every skin layer, keeps .orig
    python3 tool/glasses_worn.py --dry-run
"""
import argparse, os, shutil
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/mascot_skins/outfits/glasses")
SKINS = ("", "ramadan", "winter", "ember")
UP = 4  # work at 4x so the arms get clean edges before the downsample


def layer_path(skin):
    return os.path.join(OUT, f"layer_{skin}.png" if skin else "layer.png")


def build(path, dry=False):
    src = path.replace(".png", ".orig.png")
    im = Image.open(src if os.path.exists(src) else path).convert("RGBA")
    w, h = im.size
    big = im.resize((w * UP, h * UP), Image.LANCZOS)
    a = np.array(big)
    m = a[..., 3] > 40
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    xx_all, yy_all = xx, yy
    ys, xs = np.nonzero(m)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    bw, bh = x1 - x0 + 1, y1 - y0 + 1
    cy = (y0 + y1) / 2.0
    # measure each lens from its own ring, not from a fraction of the bbox: the
    # bbox is not centred on the lenses and a guessed centre eats the lower rim.
    mid = (x0 + x1) / 2.0
    centres, radii = [], []
    for sel in (xx_all < mid, xx_all >= mid):
        ys_, xs_ = np.nonzero(m & sel)
        cx_, cy_ = xs_.mean(), ys_.mean()
        rr = np.hypot(xs_ - cx_, ys_ - cy_)
        centres.append((cx_, cy_))
        radii.append(float(np.median(rr)))
    (cx1, cy1), (cx2, cy2) = centres
    cy = (cy1 + cy2) / 2.0
    r_out = float(np.mean(radii))          # the ring's own mean radius
    rim_px = max(2.0, bw * 0.03)           # rim thickness at this scale
    r_in = r_out - rim_px * 1.6            # the glass, inside the rim

    # rim colour: the most saturated pixel on the lens ring
    for cx in (cx1, cx2):
        pass
    d1 = np.hypot(xx - cx1, yy - cy1)
    ring = m & (np.abs(d1 - r_out * 0.92) < r_out * 0.12)
    pix = a[ring][:, :3].astype(int)
    if len(pix):
        sat = pix.max(1) - pix.min(1)
        rim = tuple(int(v) for v in pix[int(np.argmax(sat))])
    else:
        rim = (90, 40, 200)

    # 1. clear the glass inside each rim (this removes the folded arms)
    clear = np.zeros_like(m)
    for (cx, cyy) in ((cx1, cy1), (cx2, cy2)):
        clear |= (np.hypot(xx - cx, yy - cyy) <= r_in)
    a[clear, 3] = 0

    out = Image.fromarray(a)
    d = ImageDraw.Draw(out)
    arm = tuple(rim) + (255,)
    dark = tuple(int(v * 0.55) for v in rim) + (255,)
    for sign in (-1, 1):
        cx, cyy = (cx1, cy1) if sign < 0 else (cx2, cy2)
        x_in = cx + sign * (r_out * 0.94)
        x_out = cx + sign * (r_out + bw * 0.075)
        y_in = cyy - r_out * 0.22
        y_out = cyy - r_out * 0.30
        t_in, t_out = r_out * 0.15, r_out * 0.085
        d.polygon([(x_in, y_in - t_in), (x_in, y_in + t_in),
                   (x_out, y_out + t_out), (x_out, y_out - t_out)], fill=arm)
        # a darker underside so the arm has volume, and a highlight on top
        d.line([(x_in, y_in + t_in * 0.55), (x_out, y_out + t_out * 0.6)],
               fill=dark, width=max(1, int(t_out * 0.45)))
        hi = tuple(min(255, int(v * 1.55)) for v in rim) + (200,)
        d.line([(x_in, y_in - t_in * 0.45), (x_out, y_out - t_out * 0.45)],
               fill=hi, width=max(1, int(t_out * 0.3)))
        # the hinge where the arm meets the rim
        d.ellipse([x_in - t_in, y_in - t_in, x_in + t_in, y_in + t_in], fill=arm)
    small = out.resize((w, h), Image.LANCZOS)
    # soften only the new arms' outer edge, never the rims
    return small, dict(rim=rim, bbox=(x0 // UP, y0 // UP, x1 // UP, y1 // UP),
                       cx=(cx1 / UP, cx2 / UP), cy=cy / UP, r_out=r_out / UP)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()
    for skin in SKINS:
        p = layer_path(skin)
        if not os.path.exists(p):
            print("skip", p)
            continue
        img, info = build(p)
        print(f"{os.path.basename(p):22s} rim {info['rim']} cx {info['cx'][0]:.0f},{info['cx'][1]:.0f} cy {info['cy']:.0f} r {info['r_out']:.0f}")
        if not a.dry_run:
            bak = p.replace(".png", ".orig.png")
            if not os.path.exists(bak):
                shutil.copy2(p, bak)
            img.save(p)


if __name__ == "__main__":
    main()
