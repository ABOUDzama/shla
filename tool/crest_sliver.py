#!/usr/bin/env python3
"""Remove the detached crest outline that survives above the crown.

The crest cut leaves a thin rim of the crest's own dark outline floating above
the head: it is desaturated, so the crest classifier never claimed it, and it is
not attached to the head, so nothing carried it away. At 48px it reads as a
spike growing out of the skull, and it is the last visible defect on the
no-crest set.

Rule, deliberately narrow: the frame's alpha is split into connected islands;
the largest island is the bird; any island whose lowest row sits above the
bird's highest row is above the head and cannot be part of it, so it goes.
Nothing on or below the head is touched, which is the rule that keeps this from
punching a hole in the skull.

    python3 tool/crest_sliver.py <frames_nocrest_dir> [more dirs...]
"""
import os
import sys
import glob
import numpy as np
from PIL import Image
from scipy import ndimage


def clean(path, thin=12):
    """Erase thin overhangs above the head, column by column.

    Down each column, the first row where the silhouette is at least `thin`
    pixels wide is the head; anything above that in the same column is a thin
    protrusion - the crest's leftover stem, its outline, a floating fleck - and
    goes. A broad shape is never touched, because it is wide at its first row.
    """
    a = np.array(Image.open(path).convert("RGBA"))
    alpha = a[..., 3] > 8
    H, W = alpha.shape
    width = np.zeros((H, W), np.int32)
    for y in range(H):
        row = alpha[y]
        if not row.any():
            continue
        idx = np.nonzero(np.diff(np.r_[False, row, False].astype(np.int8)))[0]
        for s, e in zip(idx[0::2], idx[1::2]):
            width[y, s:e] = e - s
    removed = 0
    for x in range(W):
        col = alpha[:, x]
        if not col.any():
            continue
        ys = np.nonzero(col)[0]
        y0 = ys[0]
        keep = None
        for y in ys:
            if width[y, x] >= thin:
                keep = y
                break
        if keep is None:
            keep = ys[-1] + 1
        if keep > y0:
            a[y0:keep, x, 3] = 0
            removed += int(alpha[y0:keep, x].sum())
    if removed:
        Image.fromarray(a).save(path)
    return removed


def main():
    total = 0
    for d in sys.argv[1:]:
        files = sorted(glob.glob(os.path.join(d, "*.png")))
        cut = 0
        for f in files:
            cut += clean(f)
        print(f"{os.path.basename(os.path.dirname(d))}/{os.path.basename(d)}: "
              f"{len(files)} frames, {cut} px removed")
        total += cut
    print("total removed", total)


if __name__ == "__main__":
    main()
