#!/usr/bin/env python3
"""Measure a bird's own anchors, so garments can be sized to its body.

The chick's anchors live in tool/outfit_anchors.json and every garment layer is
baked against them. A bird with a different body cannot use them: its chest is
in another place and its body is another width. So a bird gets its own table,
measured off its own rest frame by the same rules.

The chick's eye detector does not transfer. It looks for the darkest compact
blobs, which on the pigeon finds the dark primary feathers on both wings - the
"eyes" came back at (19,39)-(224,204), 205 px wide. The rule here is the one any
bird satisfies: the eyes are the two compact blobs inside the head, similar in
size, at the same height, mirrored about the body's centre line.

    python3 tool/bird_anchors.py --id pigeon
"""
from __future__ import annotations
import argparse, glob, json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bird_frame as BF

ROOT = os.path.dirname(HERE)
BIRDS = os.path.join(ROOT, "assets/mascot_birds")
CANVAS = 384


def _hsv(rgb):
    a = rgb / 255.0
    mx = a.max(-1); mn = a.min(-1); d = mx - mn
    h = np.zeros_like(mx)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = d > 1e-6
    i = (mx == r) & m; h[i] = (60 * ((g[i] - b[i]) / d[i])) % 360
    i = (mx == g) & m; h[i] = 60 * ((b[i] - r[i]) / d[i]) + 120
    i = (mx == b) & m; h[i] = 60 * ((r[i] - g[i]) / d[i]) + 240
    return h, d / np.maximum(mx, 1e-6), mx


def eyes(a):
    """Delegate to the bird-agnostic finder.

    This file used to carry its own dark-blob detector, and on the pigeon it found
    the dark primary feathers on both wings: "eyes" 205 px apart, a head roll of
    13 degrees on an upright bird. tool/eye_finder.py holds the rule that holds on
    four of the five artist birds (glint first, then warm-dark, then dark), and
    duplicating the detection here is how two tables start disagreeing about where
    a bird's face is. One finder, one answer.
    """
    import eye_finder
    e = eye_finder.find(a)
    if e is None:
        return None
    return dict(centre=e["centre"], pupils=e["pupils"], roll=e["roll"],
                width=e["gap"], rule=e["rule"])


def _trunk_runs(al, cx):
    """Width of the alpha run that contains the centre column, per row.

    The whole-row width is not the body on a bird: the widest row is the wingspan
    and the narrowest row is between the two legs. What the anchors need is the
    trunk, so each row is measured only across the run that crosses the centre
    line, which is the body and nothing else.
    """
    H, W = al.shape
    c = int(round(cx))
    out = {}
    for y in range(H):
        row = al[y]
        if not row[c]:
            continue
        x0 = c
        while x0 > 0 and row[x0 - 1]:
            x0 -= 1
        x1 = c
        while x1 < W - 1 and row[x1 + 1]:
            x1 += 1
        out[y] = (x0, x1, x1 - x0 + 1)
    return out


def measure(a):
    al = a[..., 3] > 60
    rgb = a[..., :3].astype(float)
    h, s, v = _hsv(rgb)
    ys, xs = np.where(al)
    y0, y1 = int(ys.min()), int(ys.max())
    e = eyes(a)
    if e is None:
        return None
    eye_y = e["centre"][1]
    # skull dome: the head's own surface, not the crest. The crest is saturated,
    # the skull is not, so the top of the low-saturation head pixels is the dome.
    # The skull dome is the top of the head, not the top of the bird: the crest is
    # a narrow spike above it. So the dome's top is the first row above the eyes
    # where the silhouette is already most of a head wide - which needs no colour
    # rule at all, and the colour rule this used to have (low saturation) found the
    # cream belly on a blue bird instead of the head.
    above = al & (np.arange(a.shape[0])[:, None] < eye_y)
    widths_above = {y: int(np.ptp(np.where(above[y])[0])) for y in np.where(above.any(1))[0]}
    head_w = max(widths_above.values()) if widths_above else 0
    # A crest is a narrow spike; the skull is what it sits on. On the chick the
    # crest runs 62-82 px wide, which overlaps the half-head width, so a threshold
    # alone picks the crest. What separates them is order: the crest is above a
    # pinch, and the dome starts right under the lowest pinch. Scan up from the
    # eyes for the last row narrower than half the head and take the row below it.
    # A bird with no crest has no pinch and its ink top is already the dome.
    skull_top_y = y0
    _eye_row = np.where(al[int(round(eye_y))])[0]
    head_cx = float((_eye_row.min() + _eye_row.max()) / 2.0) if len(_eye_row) else cx
    narrow = [y for y in sorted(widths_above) if widths_above[y] < 0.5 * head_w]
    if narrow:
        cand = max(narrow) + 1
        if cand < eye_y - 4:
            skull_top_y = int(cand)
    row = np.where(above[skull_top_y])[0]
    cx = float(row.mean()) if len(row) else float(xs.mean())
    runs = _trunk_runs(al, cx)
    below = {y: r[2] for y, r in runs.items() if y > eye_y + 6}
    if not below:
        return None
    neck_win = {y: w for y, w in below.items() if y < eye_y + 0.45 * (y1 - eye_y)}
    neck_y = min(neck_win, key=neck_win.get) if neck_win else int(eye_y + 10)
    # The body is the part of the silhouette that is tall. Wings are wide but
    # short, and on the pigeon the wings' rows are the widest rows in the picture,
    # which is why every width rule that looked at rows picked the wingspan. A
    # column profile inverts that: the belly columns are 200 px tall, the wing
    # columns are 60, so the body band is the run of columns around the centre
    # line whose height is at least 60% of the tallest column's.
    trunk_rows = al[neck_y:y1 + 1]
    colh = trunk_rows.sum(0)
    c = int(round(cx))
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
        row = trunk[y]
        xx = np.where(row)[0]
        if len(xx):
            band_runs[y] = len(xx)
    # The chest is the centroid of the body's wide rows only. Running the band to
    # the feet drags the centroid 32 px low on the chick, because the legs are
    # narrow and long; a row narrower than 60% of the body is not chest.
    # The trunk ends at the leg pinch: below the belly the silhouette narrows to
    # the legs and then widens again at the feet, and including the feet drags
    # every body measure downwards. The pinch is the narrowest row in the lower
    # part of the trunk.
    # The pinch is the first row below the belly that drops under 60% of the body
    # width - the gap between the body and the feet. The last rows of the ink are
    # also narrow, so the narrowest row is not the pinch; the first one is.
    for y in sorted(band_runs):
        if y > neck_y + 0.3 * (y1 - neck_y) and band_runs[y] < 0.6 * body_width:
            band_runs = {k: w for k, w in band_runs.items() if k < y}
            break
    body_bottom = max(band_runs) if band_runs else int(y1)
    chest_y = int(round(neck_y + 0.45 * (body_bottom - neck_y)))
    row = np.where(trunk[chest_y])[0]
    chest = [round(float(row.mean()), 1), float(chest_y)] if len(row) > 20 else None
    # below the chest centroid, because the widest row of the band above it is the
    # shoulder/wing root, not the waist
    # The waist is the widest row of the trunk below the chest, and the widest row
    # is a plateau on a round body, so take its middle rather than its first row.
    low = {y: w for y, w in band_runs.items() if chest and y > chest[1]}
    if low:
        wmax = max(low.values())
        plateau = [y for y, w in low.items() if w >= 0.98 * wmax]
        waist_y = int(round(sum(plateau) / len(plateau)))
    else:
        waist_y = max(band_runs, key=band_runs.get) if band_runs else int(y1)
    throat_y = round(eye_y + 0.45 * (chest_y - eye_y), 1)
    return dict(eye=e["centre"], pupils=e["pupils"], roll=e["roll"], eye_gap=e["width"],
                eye_rule=e["rule"],
                skull_top=[round(head_cx, 1), float(skull_top_y)],
                head_top_y=skull_top_y, eye_line_y=eye_y,
                neck_y=neck_y, throat_y=round(eye_y + 0.78 * (neck_y - eye_y), 1),
                chest=chest, waist_y=waist_y, body_width=body_width,
                body_left=x0, body_right=x1, body_bottom=body_bottom,
                head_width=max((runs.get(y, (0, 0, 0))[2] for y in range(skull_top_y, int(eye_y) + 1)), default=0),
                canvas=[int(a.shape[1]), int(a.shape[0])])


KNOWN = {  # the chick's table, measured by hand off the same frame
    "eye": [193, 121], "skull_top": [183, 66], "neck_y": 190, "throat_y": 175,
    "chest": [187, 240], "waist_y": 268, "body_width": 179, "head_width": 135,
}


def check():
    """Measure the chick's own rest frame and compare with its hand-made table.

    A measurement rule that has only ever been run on the bird it was written for
    proves nothing. This runs it on the one bird whose anchors are already known
    and prints the error per field, so a rule that transfers is a number and a
    rule that does not is a number too. Any field off by more than 6 px is not
    trusted on another bird until its rule is fixed.
    """
    a = np.array(Image.open(os.path.join(ROOT, "assets/mascot_rig/frames/base.webp"))
                 .convert("RGBA"))
    m = measure(a)
    if m is None:
        print("could not measure the chick's own frame")
        return 1
    worst = 0.0
    for k, want in KNOWN.items():
        got = m.get(k)
        if isinstance(want, list):
            err = max(abs(got[0] - want[0]), abs(got[1] - want[1])) if got else 999
        else:
            err = abs(float(got) - float(want)) if got is not None else 999
        worst = max(worst, err)
        flag = "ok  " if err <= 6 else "OFF "
        print("  %s %-11s want %-12s got %-12s err %5.1f" % (flag, k, want, got, err))
    print("worst field error %.1f px" % worst)
    return 0 if worst <= 6 else 1


def check_all():
    """Measure every delivered character and fail on a structurally impossible one.

    The chick gate says the rule reproduces one known table. This says the rule has
    not produced nonsense on the other eighteen: the landmarks must run down the
    body in order, the body width must fit inside the art, and the head roll must be
    a pose rather than a sign the eyes were found on the wrong blobs.
    """
    root = os.path.join(ROOT, "assets/mascot_source")
    bad = 0
    for d in sorted(glob.glob(os.path.join(root, "*", "art.png"))):
        name = os.path.basename(os.path.dirname(d))
        a = np.array(Image.open(d).convert("RGBA"))
        m = measure(a)
        if m is None:
            print("FAIL %-12s no measurement" % name)
            bad += 1
            continue
        order = (m["skull_top"][1] < m["eye"][1] < m["neck_y"] < m["chest"][1] < m["waist_y"])
        probs = []
        if not order:
            probs.append("landmark order")
        if not (0 < m["body_width"] <= a.shape[1]):
            probs.append("body width")
        if abs(m["roll"]) > 45:
            probs.append("roll %.1f" % m["roll"])
        if probs:
            print("FAIL %-12s %s" % (name, ", ".join(probs)))
            bad += 1
        else:
            print("ok   %-12s roll %6.2f  body %4d" % (name, m["roll"], m["body_width"]))
    print("%d of %d characters measured cleanly" % (18 - bad if bad <= 18 else 0, 18))
    return 0 if bad == 0 else 1


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--id")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--check-all", action="store_true")
    a = ap.parse_args()
    if a.check:
        return check()
    if a.check_all:
        return check_all()
    if not a.id:
        ap.error("--id or --check")
    art, man = BF.compose(a.id, {})
    im = BF.place(art, man["size"], BF.rig_target())
    arr = np.array(im)
    m = measure(arr)
    if m is None:
        print("could not find the eyes on " + a.id)
        return 1
    os.makedirs(os.path.join(BIRDS, a.id), exist_ok=True)
    with open(os.path.join(BIRDS, a.id, "anchors.json"), "w") as f:
        json.dump(m, f, indent=2)
    for k, val in m.items():
        print("%-12s %s" % (k, val))
    return 0


if __name__ == "__main__":
    sys.exit(main())
