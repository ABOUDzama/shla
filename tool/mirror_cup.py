"""Complete a head-worn garment whose far side was hidden behind the bird's head
in the reference art: mirror the visible cup across the axis between the two cup
centres, drop the leftover sliver, and write the result as tile.png.

layer.png stays untouched because it is also composited on the bird, where the
far cup really is hidden.
"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage


def run(name, axis, cup_right, sliver=None, out='tile.png', min_alpha=60):
    a = np.array(Image.open(f'assets/mascot_skins/outfits/{name}/layer.png').convert('RGBA'))
    m = a[:, :, 3] > min_alpha
    cup = m.copy()
    cup[:, cup_right:] = False
    cup_rgba = a.copy()
    cup_rgba[~cup] = 0
    # mirror the visible cup about the axis
    shift = int(round(2 * axis - (a.shape[1] - 1)))
    mir = np.roll(np.fliplr(cup_rgba), shift, axis=1)
    keep = m.copy()
    if sliver:
        x0, y0 = sliver
        keep &= ~((np.arange(a.shape[1])[None, :] >= x0) & (np.arange(a.shape[0])[:, None] >= y0))
    out_img = a.copy()
    out_img[~keep] = 0
    # mirrored cup first, the original band and near cup on top so the seam hides under the band
    base = Image.fromarray(mir, 'RGBA')
    base.alpha_composite(Image.fromarray(out_img, 'RGBA'))
    base.save(f'assets/mascot_skins/outfits/{name}/{out}')
    print(name, 'axis', axis, 'cup_right', cup_right, 'sliver', sliver, '->', out)


if __name__ == '__main__':
    run('earmuffs', axis=190, cup_right=152, sliver=(248, 100))
