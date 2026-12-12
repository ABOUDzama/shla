"""Clean a garment layer's edge.

The layers come from a hue key of the reference art, so the boundary carries a
dilated halo: a dark rim where the keyed edge blended with the bird's blue, plus
stray pixels in the crest's colours. This trims the faint halo, drops specks that
are not part of the garment, and repaints the outer ring with the garment's own
colour taken a few pixels inside. The shape is never grown.
"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage


def clean(path, out=None, ring=2.0, depth=3.0, lo=0.12, hi=0.80, min_frac=0.02, soften=0.4):
    a = np.array(Image.open(path).convert('RGBA')).astype(np.float32)
    al = a[:, :, 3] / 255.0
    mask = al > 0.02
    lab, n = ndimage.label(mask)
    if n > 1:
        areas = ndimage.sum(mask, lab, range(1, n + 1))
        keep = np.zeros_like(mask)
        for i, ar in enumerate(areas, 1):
            if ar >= min_frac * areas.max():
                keep |= lab == i
        mask = keep
    din = ndimage.distance_transform_edt(mask)
    outer = mask & (din <= ring)
    src = mask & (din >= depth)
    rgb = a[:, :, :3].copy()
    if src.any():
        _, (iy, ix) = ndimage.distance_transform_edt(~src, return_indices=True)
        rgb[outer] = a[:, :, :3][iy, ix][outer]
    al = np.where(mask, np.clip((al - lo) / (hi - lo), 0, 1), 0)
    al = ndimage.gaussian_filter(al, soften)
    al = np.where(mask, np.clip((al - 0.06) / 0.94, 0, 1), 0)
    # kill isolated colour outliers the key left inside the garment
    for _ in range(2):
        med = ndimage.median_filter(rgb, size=(3, 3, 1))
        diff = np.abs(rgb - med).sum(axis=2)
        bad = mask & (diff > 55)
        rgb[bad] = med[bad]
    res = np.dstack([rgb, al * 255]).round().clip(0, 255).astype(np.uint8)
    res[al <= 0] = 0
    Image.fromarray(res, 'RGBA').save(out or path)
    print(path, 'px', int((al > 0).sum()), 'ring px', int(outer.sum()))


if __name__ == '__main__':
    for p in sys.argv[1:]:
        clean(p)
