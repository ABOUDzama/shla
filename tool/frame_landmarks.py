#!/usr/bin/env python3
"""Per-frame landmarks, so a worn item follows the body instead of a still pose.

An outfit layer is baked once per form against `base.png`. That is fine only if
the body does not move. It moves: 31 frames per form, and the flying frames tilt
the whole trunk. A scarf drawn at the base pose then floats off the chest.

So the placement is anchored to the frame, not to the pose: for every frame we
measure two things and derive the rest.

- the eye centre (the head's position; the head is rigid, so every head and face
  anchor rides on it),
- the chest centre (the trunk's position; neck and throat are interpolated
  between the eye and the chest so a tilted trunk carries them with it).

Four forms times 31 frames is 124 measurements, done once, and every outfit in a
slot rides on them for free. Adding an outfit tomorrow costs nothing.

    python3 tool/frame_landmarks.py
"""
import glob, json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import form_frames as F

ROOT = F.ROOT
BASE_FRAME = os.path.join(ROOT, "assets/mascot_rig/frames/base.webp")

with open(os.path.join(ROOT, "tool/outfit_anchors.json"), encoding="utf-8") as f:
    ANCHORS = json.load(f)["anchors"]


def eye_centre(a):
    r = F.eye_rects(a)
    if len(r) < 2:
        return None
    xs = [(b[0] + b[2]) / 2.0 for b in r]
    ys = [(b[1] + b[3]) / 2.0 for b in r]
    return (sum(xs) / 2.0, sum(ys) / 2.0)


def chest_centre(a):
    """The trunk's mass centre, and nothing above the head's own line.

    The belly colour detector cannot be used here: on رمضان the belly is the
    form's own saturated green, so a near-white test finds the snowflake or the
    eye whites instead and the "chest" jumps by 150 px between frames. The trunk
    is every opaque pixel below the eye line, which is the same rule on every
    form and every frame, and the wings pull it symmetrically when they spread.
    """
    op = a[..., 3] > 40
    e = eye_centre(a)
    ys, xs = np.nonzero(op)
    if not len(ys):
        return None
    eye_y = e[1] if e else (ys.min() + (ys.max() - ys.min()) * 0.35)
    trunk = op & (np.arange(a.shape[0])[:, None] > eye_y + 30)
    ty, tx = np.nonzero(trunk)
    if len(ty) < 200:
        return (float(xs.mean()), float(ys.mean()))
    return (float(tx.mean()), float(ty.mean()))


def head_roll(a):
    """The head's tilt, from the line between the two eye centres.

    A translate-only placement keeps a hat upright while the head tilts, which is
    what made the halo float off the crest on the flying frames. The eye line is
    the head's own axis, so its angle is the rotation the item needs.
    """
    r = F.eye_rects(a)
    if len(r) < 2:
        return 0.0
    x0 = (r[0][0] + r[0][2]) / 2.0
    y0 = (r[0][1] + r[0][3]) / 2.0
    x1 = (r[1][0] + r[1][2]) / 2.0
    y1 = (r[1][1] + r[1][3]) / 2.0
    return float(np.degrees(np.arctan2(y1 - y0, x1 - x0)))


def anchors_for(a, base_eye, base_chest):
    """Every anchor for this frame, as the base placement plus this frame's move.

    The layer art is aligned to the base frame, so on the base frame the answer
    must be exactly the measured anchor: the deltas are zero there. On a moving
    frame the head anchors follow the eye and the trunk anchors follow the
    chest, and the throat and neck blend between the two by how far they sit
    from each on the base body.
    """
    e = eye_centre(a)
    c = chest_centre(a)
    if c is None:
        return None
    if e is None:                       # a frame where the eyes are covered
        e = (c[0] + base_eye[0] - base_chest[0], c[1] + base_eye[1] - base_chest[1])
    dh = (e[0] - base_eye[0], e[1] - base_eye[1])
    dt = (c[0] - base_chest[0], c[1] - base_chest[1])
    out = {}
    for k, (ax, ay) in ANCHORS.items():
        d_chest = ((ax - base_chest[0]) ** 2 + (ay - base_chest[1]) ** 2) ** 0.5
        d_eye = ((ax - base_eye[0]) ** 2 + (ay - base_eye[1]) ** 2) ** 0.5
        w = d_chest / (d_chest + d_eye) if (d_chest + d_eye) else 0.0
        out[k] = [round(ax + w * dh[0] + (1 - w) * dt[0], 1),
                  round(ay + w * dh[1] + (1 - w) * dt[1], 1)]
    out["eye"] = [round(e[0], 1), round(e[1], 1)]
    out["chest"] = [round(c[0], 1), round(c[1], 1)]
    out["roll"] = round(head_roll(a), 2)
    return out


def skin_frames(skin):
    if skin == "":
        d = os.path.join(ROOT, "assets/mascot_rig/frames")
    else:
        d = os.path.join(ROOT, "assets/mascot_skins", skin, "rig/frames")
    return d, sorted(glob.glob(os.path.join(d, "*.png")))


def main():
    b = np.array(Image.open(BASE_FRAME).convert("RGBA"))
    base_eye = eye_centre(b)
    base_chest = chest_centre(b)
    print("base eye", base_eye, "base chest", base_chest)
    base_out = {}
    # violet, honey and rose are whole forms: the base's own frames recoloured,
    # so their landmarks ARE the base's (see commit f8f4d8a). They are not
    # re-detected here - they are copied from the base below, because a stale
    # copy silently loses every anchor added later (the belt's waist went
    # missing for a day and the belt stopped following the body).
    for skin in ("", "ramadan", "winter", "ember"):
        d, files = skin_frames(skin)
        out = {}
        for f in files:
            a = np.array(Image.open(f).convert("RGBA"))
            an = anchors_for(a, base_eye, base_chest)
            if an is None:
                print("  skip", os.path.basename(f), "(no landmarks)")
                continue
            name = os.path.splitext(os.path.basename(f))[0]
            if skin and name in base_out:
                # A whole form is the base's own frames recoloured, so its
                # landmarks ARE the base's landmarks. Re-detecting them per skin
                # was inventing error: on winter's fr_ok the eye came out 11 px
                # left of the base's and the bandana anchored there floated off
                # the head, and on fr_love the head came out 14 px low. Detect
                # only where the shape actually differs; copy where the alpha
                # proves it does not.
                bf = os.path.join(skin_frames("")[0], name + ".png")
                if os.path.exists(bf):
                    B = np.array(Image.open(bf).convert("RGBA"))[..., 3] > 8
                    A = a[..., 3] > 8
                    iou = (A & B).sum() / max(1, (A | B).sum())
                    if iou >= 0.999:
                        out[name] = base_out[name]
                        continue
            out[name] = an
        if skin == "":
            base_out = dict(out)
        p = os.path.join(d, "landmarks.json")
        with open(p, "w") as fh:
            json.dump(out, fh, indent=0, sort_keys=True)
        print(f"{skin or 'base':8s} {len(out):3d} frames -> {os.path.relpath(p, ROOT)}")


if __name__ == "__main__":
    main()
