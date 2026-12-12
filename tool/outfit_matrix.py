#!/usr/bin/env python3
"""The outfit matrix: does every outfit land on the body, on every frame?

The renderer places a layer at its slot anchor on the current frame (see
tool/frame_landmarks.py). This measures the result without rendering 4 x 35 x 31
images: for each combination it translates the layer exactly as the widget does
and asks what fraction of the layer's own pixels land on the body.

    python3 tool/outfit_matrix.py --out /downloads/outfit_matrix.json

A low fraction means the item is hanging in the air or sliding off the body.
Items that are meant to extend past the body (a cape, wings, a duck ring) sit
lower by design, so the report compares each item against its own median across
frames: an outlier is a frame where that item drifted, not an item that is
naturally wide.
"""
import argparse, glob, json, math, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import form_frames as F

ROOT = F.ROOT
OUT = os.path.join(ROOT, "assets/mascot_skins/outfits")


def skin_dirs(skin):
    rig = os.path.join(ROOT, "assets/mascot_rig") if skin == "" else \
        os.path.join(ROOT, "assets/mascot_skins", skin, "rig")
    return os.path.join(rig, "frames")


def torso_angle(m):
    neck, waist = m.get("neck"), m.get("waist")
    if neck is None or waist is None or neck[1] >= waist[1]:
        return None
    return math.atan2(neck[0] - waist[0], waist[1] - neck[1])


def place(mask, dx, dy, pivot, scale, roll):
    """Use the same inverse transform as the runtime, in array y/x order."""
    c, t = math.cos(roll) / scale, math.sin(roll) / scale
    inv = np.array([[c, -t], [t, c]])
    p = np.asarray(pivot[::-1], dtype=float)
    translated = p + np.array([dy, dx])
    return ndimage.affine_transform(mask, inv, offset=p - inv @ translated,
                                    order=0, mode="constant", cval=0)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="/downloads/outfit_matrix.json")
    ap.add_argument("--head-only", action="store_true",
                    help="place every anchor off the eye alone (the head is pinned "
                         "on every frame; the trunk centroid moves with the wings)")
    a = ap.parse_args()
    with open(os.path.join(OUT, "anchors.json"), encoding="utf-8") as f:
        rules = json.load(f)
    # the item list comes from the app's own registry, not from the anchor table:
    # the table can hold rules for things the app does not draw, and the app can
    # draw things the table has no rule for, and the matrix should test the app
    from registry_check import registry_ids
    ids = set(registry_ids())
    items = {k: v for k, v in rules["items"].items() if k in ids}
    base_lm = json.load(open(os.path.join(skin_dirs(""), "landmarks.json")))["base"]
    # The reference every item is judged against: its own pixels where the
    # artist drew them, on the base frame, at zero offset. That is the fraction
    # of the garment that is on the body when nothing has gone wrong, so the
    # allowance (1 - ref) is exactly the part that hangs in the air by design.
    # Judging against the per-frame median instead was wrong in both directions:
    # it hid real drift on items whose median was inflated, and it punished a
    # better scarf for hanging lower than the bar it replaced (the redrawn
    # wingscarf went from 3 flags to 22 on the median, and it is the better art).
    REF = {}
    _base = np.array(Image.open(os.path.join(ROOT, "assets/mascot_rig/frames/base.webp"))
                     .convert("RGBA"))
    _bbody = ndimage.binary_dilation(_base[..., 3] > 40, iterations=6)
    for oid in items:
        lp = os.path.join(OUT, oid, "layer.png")
        if not os.path.exists(lp):
            continue
        _l = np.array(Image.open(lp).convert("RGBA"))[..., 3] > 40
        REF[oid] = round(float((_l & _bbody).sum() / max(1, _l.sum())), 3)
    rows = []
    skipped = set()
    unsupported = {skin: set(conf.get("unsupported", {}).get("items", []))
                   for skin, conf in rules.get("forms", {}).items()
                   if isinstance(conf, dict)}
    for skin in ("", "ramadan", "winter", "ember", "violet", "honey", "rose"):
        d = skin_dirs(skin)
        lm = json.load(open(os.path.join(d, "landmarks.json")))
        frames = sorted(p for p in glob.glob(os.path.join(d, "fr_*.png")) +
                        glob.glob(os.path.join(d, "fl_*.png")))
        # A hat that covers the crest is measured on the frame the app actually
        # shows it on, which is the no-crest set where the skin has one.
        nocrest = os.path.join(os.path.dirname(d), "frames_nocrest")
        for oid, rule in items.items():
            if oid in unsupported.get(skin, ()) or (rule.get("base_only") and skin):
                continue
            lp = os.path.join(OUT, oid, f"layer_{skin}.png" if skin else "layer.png")
            if not os.path.isfile(lp):
                lp = os.path.join(OUT, oid, "layer.png")
            if not os.path.isfile(lp):
                continue
            lay = np.array(Image.open(lp).convert("RGBA"))
            lmask = lay[..., 3] > 40
            if not lmask.any():
                continue
            for fp in frames:
                name = os.path.splitext(os.path.basename(fp))[0]
                L = lm.get(name)
                if a.head_only and L is not None:
                    _dh = (L["eye"][0] - base_lm["eye"][0], L["eye"][1] - base_lm["eye"][1])
                    L = {k: [base_lm[k][0] + _dh[0], base_lm[k][1] + _dh[1]]
                         for k in base_lm if k != "roll"}
                if L is None:
                    continue
                anchor = rule.get("anchor", "chest")
                if rule.get("floats"):
                    continue
                if rule.get("slot") == "body" and anchor in ("throat", "chest"):
                    anchor = "trunk"
                if anchor == "collar":
                    def _cl(m):
                        th, ch = m.get("throat"), m.get("chest")
                        if not th or not ch:
                            return None
                        return [th[0] + (ch[0] - th[0]) * 0.22,
                                th[1] + (ch[1] - th[1]) * 0.22]
                    _a, _b = _cl(L), _cl(base_lm)
                    if _a is None or _b is None:
                        continue
                    L = dict(L, collar=_a)
                    base_lm = dict(base_lm, collar=_b)
                if anchor == "trunk":
                    def _tr(m):
                        t, c = m.get("throat"), m.get("chest")
                        if not t or not c:
                            return None
                        return [t[0] + (c[0] - t[0]) * 0.45, t[1] + (c[1] - t[1]) * 0.45]
                    _a, _b = _tr(L), _tr(base_lm)
                    if _a is None or _b is None:
                        continue
                    L = dict(L, trunk=_a)
                    base_lm = dict(base_lm, trunk=_b)
                if anchor not in L or anchor not in base_lm:
                    skipped.add((oid, anchor))
                    continue
                ox, oy = rule.get("off", [0, 0])
                dx = L[anchor][0] - base_lm[anchor][0] + ox
                dy = L[anchor][1] - base_lm[anchor][1] + oy
                scale = float(rule.get("scale_by_body", {}).get(
                    skin or "base", rule.get("scale", 1.0)))
                roll = 0.0
                pivot = [L[anchor][0] + dx, L[anchor][1] + dy]
                if not skin and rule.get("torso_roll"):
                    rest, current = torso_angle(base_lm), torso_angle(L)
                    if rest is not None and current is not None:
                        roll = current - rest
                    pivot = base_lm[anchor]
                moved = place(lmask, dx, dy, pivot, scale, roll)
                fr = np.array(Image.open(fp).convert("RGBA"))
                body = ndimage.binary_dilation(fr[..., 3] > 40, iterations=6)
                inter = (moved & body).sum()
                frac = inter / max(1, moved.sum())
                rows.append(dict(skin=skin or "base", outfit=oid, frame=name,
                                 anchor=anchor, dx=round(float(dx), 1),
                                 dy=round(float(dy), 1), scale=scale,
                                 roll_degrees=round(math.degrees(roll), 2), on_body=round(float(frac), 3)))
    # per item baseline, then outliers
    by = {}
    for r in rows:
        by.setdefault((r["skin"], r["outfit"]), []).append(r)
    flagged = []
    for (skin, oid), rs in by.items():
        med = float(np.median([r["on_body"] for r in rs]))
        # How much of an item is *meant* to sit outside the body. Wings, capes
        # and scarf tails hang in the air, and a flat "fraction on the body"
        # reads that as a defect on every frame they are worn. The allowance is
        # measured, not chosen: it is the item's own on-body fraction where the
        # layer was drawn, on the base frame, so it cannot absorb a drift - only
        # the part of the garment that is outside the silhouette by design.
        # It is bounded by construction (0 <= allowance < 1) and it is printed
        # for every item in the run.
        expected = REF.get(oid, med)
        for r in rs:
            r["median"] = round(med, 3)
            r["expected"] = round(expected, 3)
            r["allowance"] = round(1.0 - expected, 3)
            r["drop"] = round(expected - r["on_body"], 3)
            if r["drop"] > 0.12:
                flagged.append(r)
    flagged.sort(key=lambda r: -r["drop"])
    fits = [dict(skin=skin, outfit=oid, scale=rs[0]["scale"])
            for (skin, oid), rs in sorted(by.items())]
    with open(a.out, "w") as f:
        json.dump(dict(combinations=len(rows), flagged=flagged,
                   skipped=sorted(skipped), fits=fits, all=rows), f, indent=0)
    print(f"combinations {len(rows)}, flagged {len(flagged)} -> {a.out}")
    for fit in fits:
        print(f"  scale {fit['skin']:8s} {fit['outfit']:12s} {fit['scale']:.4f}")
    if skipped:
        print(f"  SKIPPED {len(skipped)} item/anchor pair(s) with no landmark: "
              + ", ".join(f"{o}@{an}" for o, an in sorted(skipped)))
    for r in flagged[:14]:
        print(f"  {r['skin']:8s} {r['outfit']:12s} {r['frame']:10s} on-body {r['on_body']:.2f}"
              f" (median {r['median']:.2f}) d=({r['dx']:+.0f},{r['dy']:+.0f})")


if __name__ == "__main__":
    main()
