"""Build the neutral head form used behind garment-only wardrobe tiles.

Shape = the mascot's own head from assets/mascot_rig/frames/base.webp: the skull
apex comes from the silhouette's own curve (top of the largest inscribed circle
of the upper body), the crest feathers above it are removed by hue, and the bust
is cut a fraction below the apex with rounded bottom corners. Flattened to one
tone: no face, no shading, no outline. Output keeps the 384x384 frame canvas so
it composites 1:1 with the garment layers.
"""
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

FRAME = 'assets/mascot_rig/frames/base.webp'


def hsv(a):
    rgb = a[:, :, :3].astype(np.float32) / 255.0
    mx, mn = rgb.max(2), rgb.min(2)
    d = np.maximum(mx - mn, 1e-6)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    return h, s, mx


def head_mask(a, crest_band=30):
    sil = a[:, :, 3] > 40
    ys = np.where(sil.any(axis=1))[0]
    y0, y1 = ys.min(), ys.max()
    upper = sil.copy()
    upper[y0 + int((y1 - y0) * 0.55):, :] = False
    dt = ndimage.distance_transform_edt(upper)
    cy, cx = np.unravel_index(np.argmax(dt), dt.shape)
    apex = int(round(cy - dt[cy, cx]))
    h, s, v = hsv(a)
    blue = sil & (h > 190) & (h < 245) & (s > 0.35) & (v > 0.35)
    lab, n = ndimage.label(blue)
    if n > 1:
        areas = ndimage.sum(blue, lab, range(1, n + 1))
        blue = lab == (np.argmax(areas) + 1)
    blue = ndimage.binary_fill_holes(blue)
    rest = sil & ~blue
    lab, n = ndimage.label(rest)
    keep = np.zeros_like(rest)
    for i in range(1, n + 1):
        comp = lab == i
        top = np.where(comp.any(axis=1))[0].min()
        if top >= apex + crest_band:          # beak, cheek: part of the head
            keep |= comp
    head = blue | keep
    head = ndimage.binary_fill_holes(head)
    lab, n = ndimage.label(head)
    if n > 1:
        areas = ndimage.sum(head, lab, range(1, n + 1))
        head = lab == (np.argmax(areas) + 1)
    return head, apex, y1


def build(tone=(180, 173, 161), bust=0.42, corner=16, out=None, debug=None, ss=4, mode='flat', taper=0.62):
    """mode 'head': the head's own outline, cut below the chin, bottom corners rounded.
    mode 'neck': same plus a narrow neck stub of `taper` x head width."""
    a = np.array(Image.open(FRAME).convert('RGBA'))
    head, apex, y1 = head_mask(a)
    upper = head.copy()
    upper[apex + int((y1 - apex) * 0.45):, :] = False
    dt = ndimage.distance_transform_edt(upper)
    cy, cx = np.unravel_index(np.argmax(dt), dt.shape)      # centre of the skull's circle
    cut = int(round(apex + (y1 - apex) * bust))

    m1 = head.copy()
    m1[:apex, :] = False
    m1[cut:, :] = False
    m1 = ndimage.binary_opening(m1, iterations=2)
    m1 = ndimage.binary_fill_holes(m1)

    # supersample so the drawn edges come out smooth
    m = np.array(Image.fromarray((m1 * 255).astype(np.uint8)).resize(
        (a.shape[1] * ss, a.shape[0] * ss), Image.BILINEAR)) > 127
    cutS = cut * ss
    r = corner * ss
    if mode in ('flat', 'neck'):
        rows = np.where(m.any(axis=1))[0]
        wrow = rows[np.argmax(m.sum(axis=1)[rows])]
        wide = np.where(m[wrow])[0]
        half = (wide.max() - wide.min()) / 2.0 * (taper if mode == 'neck' else 1.0)
        cfill = (wide.max() + wide.min()) / 2.0 if mode == 'flat' else cx * ss
        m[wrow:cutS, int(round(cfill - half)):int(round(cfill + half)) + 1] = True
    # rounded bottom corners, using the outline's own width at the cut
    last = np.where(m.any(axis=1))[0].max()
    bl = int(np.where(m[last])[0].min())
    br = int(np.where(m[last])[0].max())
    for y in range(max(0, cutS - r), cutS):
        dy = y - (cutS - r)
        dx = r - np.sqrt(max(0.0, r * r - dy * dy))
        m[y, :int(round(bl + dx))] = False
        m[y, int(round(br - dx)) + 1:] = False
    m[cutS:, :] = False

    alpha = np.array(Image.fromarray((m * 255).astype(np.uint8)).resize(
        (a.shape[1], a.shape[0]), Image.LANCZOS)).astype(np.float32) / 255.0
    alpha = np.clip((alpha - 0.35) / 0.30, 0, 1)
    img = np.zeros((a.shape[0], a.shape[1], 4), np.uint8)
    img[:, :, 0], img[:, :, 1], img[:, :, 2] = tone
    img[:, :, 3] = (alpha * 255).round()
    res = Image.fromarray(img, 'RGBA')
    if out:
        res.save(out)
    if debug:
        dbg = Image.new('RGBA', (a.shape[1], a.shape[0]), (255, 255, 255, 255))
        dbg.alpha_composite(res)
        dbg.crop((80, 20, 300, 220)).resize((440, 400), Image.LANCZOS).save(debug)
    print('apex', apex, 'cut', cut, 'px', int((alpha > 0).sum()), '->', out)
    return res


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else 'assets/mascot_skins/form_head.webp'
    tone = tuple(int(v) for v in sys.argv[2].split(',')) if len(sys.argv) > 2 else (180, 173, 161)
    dbg = sys.argv[3] if len(sys.argv) > 3 else None
    build(tone=tone, out=out, debug=dbg)
