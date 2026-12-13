#!/usr/bin/env python3
"""Import a generated worn-art PNG into the app's asset tree.

Generated art comes back on a flat white backdrop. On the home screen the mascot
sits on the app's own background, so a white square reads as a pasted card. This
flood-fills the backdrop to transparency from the frame edges (the character's
own whites, like eye highlights, are enclosed and survive), trims to the art,
pads to a square, and writes a 512px WebP into assets/worn/<skin>/<garment>.webp.
It also records the pair in assets/worn/index.json and drops it from the queue.

Usage:
    python3 tool/worn_import.py --skin chameleon --garment apron [--png /downloads/x.png]
    python3 tool/worn_import.py --all-pending-in /downloads   # newest match per pair
"""
from __future__ import annotations
import argparse, glob, json, os, re, sys
import numpy as np
from PIL import Image, ImageChops, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORN = os.path.join(ROOT, "assets/worn")
INDEX = os.path.join(WORN, "index.json")
QUEUE = os.path.join(ROOT, "tool/worn_queue.txt")
PUBSPEC = os.path.join(ROOT, "pubspec.yaml")


def key_backdrop(im: Image.Image, tol: float = 34.0, work_px: int = 360) -> Image.Image:
    """Key the flat backdrop out, whatever colour it is.

    Generated art comes back on white, cream or (from a dark reference) black.
    Keying only "near white" left boxes around the character, which on the home
    screen read as a pasted card. So the backdrop colour is measured from the
    frame border, and the region connected to the frame edge is grown by
    dilation inside that colour mask. The growth runs on a small copy because
    dilating 1254px masks is minutes per image; the result is scaled back up,
    intersected with the full-resolution colour mask, so the cut edge still
    follows the real silhouette.
    """
    im = im.convert("RGBA")
    a = np.array(im)
    h, w = a.shape[:2]
    rgb = a[:, :, :3].astype(np.float32)
    border = np.concatenate([rgb[0, :, :], rgb[-1, :, :], rgb[:, 0, :], rgb[:, -1, :]])
    bg = np.median(border, axis=0)
    dist = np.sqrt(((rgb - bg) ** 2).sum(axis=2))
    full = (dist < tol)

    small_im = Image.fromarray((full.astype(np.uint8) * 255), "L").resize(
        (work_px, work_px), Image.BILINEAR)
    mask = small_im.point(lambda v: 255 if v > 127 else 0)
    m = np.array(mask) > 127
    sd = np.zeros_like(m, dtype=np.uint8)
    sd[0, :] = np.where(m[0, :], 255, 0)
    sd[-1, :] = np.where(m[-1, :], 255, 0)
    sd[:, 0] = np.where(m[:, 0], 255, 0)
    sd[:, -1] = np.where(m[:, -1], 255, 0)
    cur = Image.fromarray(sd, "L")
    grow = ImageFilter.MaxFilter(5)
    for _ in range(work_px):
        nxt = ImageChops.multiply(cur.filter(grow), mask)
        if np.array_equal(np.array(nxt), np.array(cur)):
            break
        cur = nxt

    grown = np.array(cur.resize((w, h), Image.BILINEAR)) > 100
    filled = grown & full
    alpha = a[:, :, 3].copy()
    alpha[filled] = 0
    a[:, :, 3] = alpha
    out = Image.fromarray(a, "RGBA")
    out.putalpha(out.getchannel("A").filter(ImageFilter.GaussianBlur(0.6)))
    return out


def fit_square(im: Image.Image, size: int = 512, pad: float = 0.06) -> Image.Image:
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    w, h = im.size
    side = int(max(w, h) * (1 + pad * 2))
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(im, ((side - w) // 2, (side - h) // 2), im)
    return canvas.resize((size, size), Image.LANCZOS)


def newest_png(skin: str, garment: str, folder: str) -> str | None:
    pats = [os.path.join(folder, "worn_%s_%s*.png" % (skin, garment))]
    files = [f for p in pats for f in glob.glob(p)]
    files = [f for f in files if re.search(r"worn_%s_%s( \(\d+\))?\.png$" % (re.escape(skin), re.escape(garment)), f)]
    if not files:
        return None
    return max(files, key=os.path.getmtime)


def add_pubspec_dir(skin: str) -> bool:
    txt = open(PUBSPEC).read()
    line = "    - assets/worn/%s/\n" % skin
    if line in txt:
        return False
    anchor = "    - assets/worn/\n"
    if anchor not in txt:
        print("WARN: pubspec has no assets/worn/ entry", file=sys.stderr)
        return False
    txt = txt.replace(anchor, anchor + line, 1)
    open(PUBSPEC, "w").write(txt)
    return True


def record(skin: str, garment: str) -> None:
    idx = json.load(open(INDEX)) if os.path.exists(INDEX) else {}
    idx.setdefault(skin, [])
    if garment not in idx[skin]:
        idx[skin].append(garment)
        idx[skin].sort()
    json.dump(idx, open(INDEX, "w"), indent=1, sort_keys=True)
    if os.path.exists(QUEUE):
        keep = [l for l in open(QUEUE) if l.strip() and l.split() != [skin, garment]]
        open(QUEUE, "w").writelines(keep)


def do_one(skin: str, garment: str, png: str | None, folder: str) -> bool:
    png = png or newest_png(skin, garment, folder)
    if not png:
        print("MISSING %s %s" % (skin, garment), file=sys.stderr)
        return False
    im = key_backdrop(Image.open(png))
    out = fit_square(im)
    d = os.path.join(WORN, skin)
    os.makedirs(d, exist_ok=True)
    dest = os.path.join(d, garment + ".webp")
    out.save(dest, "WEBP", quality=88, method=6)
    added = add_pubspec_dir(skin)
    record(skin, garment)
    print("OK %-12s %-12s %6d B  %s%s" % (skin, garment, os.path.getsize(dest), png, "  (+pubspec)" if added else ""))
    return True


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--skin")
    ap.add_argument("--garment")
    ap.add_argument("--png")
    ap.add_argument("--folder", default="/downloads")
    ap.add_argument("--all-pending", action="store_true")
    a = ap.parse_args()
    if a.all_pending:
        ok = 0
        for line in list(open(QUEUE)):
            if not line.strip():
                continue
            skin, garment = line.split()[:2]
            if newest_png(skin, garment, a.folder) and do_one(skin, garment, None, a.folder):
                ok += 1
        print("imported", ok)
        return
    if not (a.skin and a.garment):
        ap.error("--skin and --garment are required unless --all-pending")
    sys.exit(0 if do_one(a.skin, a.garment, a.png, a.folder) else 1)


if __name__ == "__main__":
    main()
