#!/usr/bin/env python3
"""Measure each character's own anchors, so a garment lands on its body.

Every garment layer was drawn against the blue chick's landmarks. A skin with no
landmark table of its own therefore wore clothes placed on another bird's chest,
neck and head: a cap ended up across a goat's eyes, an apron floated flat on a
belly it never touched. The tables for the six seasonal skins were measured by
hand; the eighteen delivered characters had none at all.

This measures them from the character's own frames, using the same rules
tool/bird_anchors.py uses for an artist bird: the skull dome is the row under the
crest pinch, the neck is the narrowest row under the head, the chest is the
centroid of the body's wide rows, the waist is the widest row below the chest,
and the body is the band of tall columns around the centre line.

The eye finder does not transfer to a donkey, so when it finds nothing the eye
line is taken from the head's own geometry instead of the picture's colour.

    python3 tool/skin_landmarks.py --all
    python3 tool/skin_landmarks.py --id goat
"""
from __future__ import annotations
import argparse, glob, json, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bird_anchors as BA

ROOT = os.path.dirname(HERE)
SKINS = os.path.join(ROOT, "assets/mascot_skins")


def measure(a):
    al = a[..., 3] > 60
    ys, xs = np.where(al)
    if not len(ys):
        return None
    y0, y1 = int(ys.min()), int(ys.max())
    cx0 = float(xs.mean())

    e = None
    try:
        e = BA.eyes(a)
    except Exception:
        e = None

    # Head top: above the eye line the silhouette narrows to the crest. Scan up
    # from the eyes for the last row narrower than half the head, and the dome is
    # the row under it. Without eyes, the ink top is the dome.
    if e is not None:
        eye_y = float(e["centre"][1])
    else:
        eye_y = None
    above = al & (np.arange(a.shape[0])[:, None] < (eye_y if eye_y else y0 + 0.35 * (y1 - y0)))
    rows_above = np.where(above.any(1))[0]
    widths_above = {int(y): int(np.ptp(np.where(above[y])[0])) for y in rows_above}
    head_w = max(widths_above.values()) if widths_above else 0
    skull_top_y = y0
    narrow = [y for y in sorted(widths_above) if widths_above[y] < 0.5 * head_w]
    if narrow:
        cand = max(narrow) + 1
        if eye_y is None or cand < eye_y - 4:
            skull_top_y = int(cand)
    row = np.where(above[skull_top_y])[0]
    head_cx = float((row.min() + row.max()) / 2.0) if len(row) else cx0

    runs = BA._trunk_runs(al, head_cx)
    if eye_y is None:
        # No eyes found: the eye line sits a little under the dome on every
        # character here, because they are all drawn with the same big head.
        eye_y = float(skull_top_y) + 0.42 * max(24.0, 0.0)
        # use the first strong widening below the dome instead of a constant
        widen = [y for y in sorted(runs) if runs[y][2] > 0.6 * max((r[2] for r in runs.values()), default=0)]
        if widen:
            eye_y = float(min(widen)) - 0.18 * (min(widen) - skull_top_y)
    eye_row = np.where(al[int(round(eye_y))])[0]
    eye_cx = float((eye_row.min() + eye_row.max()) / 2.0) if len(eye_row) else head_cx

    below = {y: r[2] for y, r in runs.items() if y > eye_y + 6}
    if not below:
        return None
    neck_win = {y: w for y, w in below.items() if y < eye_y + 0.45 * (y1 - eye_y)}
    neck_y = min(neck_win, key=neck_win.get) if neck_win else int(eye_y + 10)

    trunk_rows = al[neck_y:y1 + 1]
    colh = trunk_rows.sum(0)
    c = int(round(eye_cx))
    peak = float(colh[max(0, c - 3):c + 4].max())
    if peak <= 0:
        return None
    ok = colh >= 0.35 * peak
    x0 = c
    while x0 > 0 and ok[x0 - 1]:
        x0 -= 1
    x1 = c
    while x1 < al.shape[1] - 1 and ok[x1 + 1]:
        x1 += 1
    body_width = x1 - x0 + 1
    band = np.zeros_like(al)
    band[:, x0:x1 + 1] = True
    trunk = al & band & (np.arange(al.shape[0])[:, None] > neck_y)
    band_runs = {}
    for y in range(neck_y, y1 + 1):
        xx = np.where(trunk[y])[0]
        if len(xx):
            band_runs[y] = len(xx)
    if not band_runs:
        return None
    for y in sorted(band_runs):
        if y > neck_y + 0.3 * (y1 - neck_y) and band_runs[y] < 0.6 * body_width:
            band_runs = {k: w for k, w in band_runs.items() if k < y}
            break
    body_bottom = max(band_runs) if band_runs else int(y1)
    chest_y = int(round(neck_y + 0.45 * (body_bottom - neck_y)))
    row = np.where(trunk[chest_y])[0]
    if len(row) < 12:
        return None
    chest = [round(float(row.mean()), 1), float(chest_y)]
    low = {y: w for y, w in band_runs.items() if y > chest[1]}
    if low:
        wmax = max(low.values())
        plateau = [y for y, w in low.items() if w >= 0.98 * wmax]
        waist_y = int(round(sum(plateau) / len(plateau)))
    else:
        waist_y = max(band_runs, key=band_runs.get)
    row = np.where(trunk[waist_y])[0]
    waist_cx = float(row.mean()) if len(row) else eye_cx
    neck_row = np.where(al[neck_y])[0]
    neck_cx = float(neck_row.mean()) if len(neck_row) else eye_cx
    crown_y = skull_top_y + 0.675 * (eye_y - skull_top_y)
    throat_y = round(eye_y + 0.78 * (neck_y - eye_y), 1)
    roll = float(e["roll"]) if e is not None else 0.0
    return {
        "chest": chest,
        "crown": [round(head_cx, 1), round(crown_y, 1)],
        "eye": [round(eye_cx, 1), round(eye_y, 1)],
        "neck": [round(neck_cx, 1), float(neck_y)],
        "roll": round(roll, 2),
        "skull_top": [round(head_cx, 1), float(skull_top_y)],
        "throat": [round(neck_cx, 1), throat_y],
        "waist": [round(waist_cx, 1), float(waist_y)],
    }


def build(skin):
    d = os.path.join(SKINS, skin, "rig", "frames")
    frames = sorted(glob.glob(os.path.join(d, "*.webp")))
    out, bad = {}, []
    for f in frames:
        name = os.path.splitext(os.path.basename(f))[0]
        if name.startswith("landmarks"):
            continue
        im = Image.open(f).convert("RGBA")
        a = np.array(im)
        m = measure(a)
        if m is None:
            bad.append(name)
            continue
        out[name] = m
    # A frame the measurer cannot read (a wing-up pose whose silhouette has no
    # clear neck) still needs a table: the rig asks for every frame by name, and a
    # missing one would drop the garment back onto the blue bird for that pose.
    # The body does not move between poses, so the rest frame's anchors are the
    # honest stand-in.
    if out:
        ref = out.get("base") or out[sorted(out)[0]]
        for name in list(bad):
            out[name] = dict(ref)
    if not out:
        return None, bad
    # Every frame the rig can ask for must exist, or a garment silently falls
    # back to the blue bird's body for that pose.
    for need in ["base", "fr_idle1", "fr_idle2", "fr_idle3", "fr_idle4", "fr_blink"]:
        if need not in out:
            bad.append(need)
    path = os.path.join(d, "landmarks.json")
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(out, fh, ensure_ascii=False, indent=0)
    return path, bad


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--id")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()
    skins = sorted(os.path.basename(p) for p in glob.glob(os.path.join(SKINS, "*")) if os.path.isdir(p) and p.split("/")[-1] != "outfits")
    if a.id:
        skins = [a.id]
    if a.all and not a.force:
        skins = [s for s in skins if not os.path.exists(os.path.join(SKINS, s, 'rig', 'frames', 'landmarks.json'))]
    if not a.all and not a.id:
        ap.error("pass --all or --id")
    for s in skins:
        path, bad = build(s)
        if path is None:
            print(f"{s}: NOTHING MEASURED")
            continue
        print(f"{s}: {len(json.load(open(path)))} frames -> {os.path.relpath(path, ROOT)}" + (f"  missing: {bad}" if bad else ""))


if __name__ == "__main__":
    main()
