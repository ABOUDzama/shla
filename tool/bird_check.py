#!/usr/bin/env python3
"""The gate every bird has to pass before a single pose is generated.

Composing a bird's parts with no rotation must reproduce the artist's own image
pixel for pixel. Anything else means a mask is wrong, a part is drawn in the
wrong order, or an alpha was punched out, and none of those show up as an
obvious defect in a frame - they show up as a bird that looks subtly wrong and
nobody can say why. This is the only check in the bird pipeline that catches
them before a human eye has to.

    python3 tool/bird_check.py
"""
from __future__ import annotations
import glob, json, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bird_frame as BF

ROOT = os.path.dirname(HERE)
BIRDS = os.path.join(ROOT, "assets/mascot_birds")


def check(bid):
    d = os.path.join(BIRDS, bid)
    ref = os.path.join(d, "art.png")
    if not os.path.exists(ref):
        return False, "no art.png"
    for p in ("body", "head", "wingL", "wingR"):
        if not os.path.exists(os.path.join(d, "parts", p + ".png")):
            return False, "missing part " + p
    art, _ = BF.compose(bid, {})
    A = np.array(art).astype(int)
    R = np.array(Image.open(ref).convert("RGBA")).astype(int)
    m = (A[..., 3] > 0) | (R[..., 3] > 0)
    dd = np.abs(A - R)
    bad = int((dd.max(-1)[m] > 0).sum())
    if bad:
        return False, "%d px differ (rgb max %d, alpha max %d)" % (
            bad, int(dd[..., :3][m].max()), int(dd[..., 3][m].max()))
    return True, "0 differing px of %d" % int(m.sum())


def main():
    ids = sorted(os.path.basename(p) for p in glob.glob(os.path.join(BIRDS, "*"))
                 if os.path.isdir(p))
    if not ids:
        print("no birds to check")
        return 0
    fail = 0
    for bid in ids:
        ok, msg = check(bid)
        print(("  ok   " if ok else "  FAIL ") + bid + ": " + msg)
        if not ok:
            fail += 1
    if fail:
        print("BIRD CHECK FAILED - the rest pose does not match the artist's art")
        return 1
    print("bird check passed (%d)" % len(ids))
    return 0


if __name__ == "__main__":
    sys.exit(main())
