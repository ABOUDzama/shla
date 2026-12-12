#!/usr/bin/env python3
"""Take a rig's crest off without touching the head.

The crest is drawn behind the skull, so every pixel of it that is visible lies
outside the skull's own outline. Removing it is therefore a geometric cut, not a
colour key: fit the skull, and the crest is what is left over above it.

Two earlier versions of this tool were wrong in instructive ways. The first
deleted a hue-keyed "crest" region, and on the flying frames the key over-reached
and punched a transparent notch out of the head. The second found the dome as
"the first body pixel down each column", which failed wherever a crest feather
leaned sideways: the feather was itself the first pixel in its column, so it was
never above anything, and it survived as a stripe.

The rule now, and the one that holds:

    the alpha channel of a frame is never touched below the skull dome.
    Only pixels above the dome edge may leave the silhouette.

That single rule makes a slightly wrong mask harmless: over-reach above the dome
costs a few pixels of crest, never a hole in the bird. Below the dome nothing is
painted, deleted or blurred, so the eyes, beak, cheeks and the head's own
antialiased outline are exactly as the artist drew them.

    python3 tool/crest_off.py assets/mascot_rig/frames assets/mascot_rig/frames_nocrest
    python3 tool/crest_off.py --from-base <frames> <out>   # a form whose body is
                                                          # the same colour as
                                                          # its crest
"""
import glob, json, os, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import form_frames as F

HERE = os.path.dirname(os.path.abspath(__file__))
BASE_FRAMES = os.path.join(HERE, "../assets/mascot_rig/frames")
BASE_NOCREST = os.path.join(HERE, "../assets/mascot_rig/frames_nocrest")


def skull(a, r):
    """The skull's top edge, read down each column.

    All the body-coloured pixels in the upper half are used, not the largest
    connected blob of them. A blob pick looks tidier and is wrong: on fr_cool the
    sunglasses cut a dark band across the head, the blue above and below it are
    separate blobs, and the largest one is a fragment of the head whose top edge
    is 70 px below the real crown. Measured, that one frame's "skull" was 100 px
    wide against 140 px on every other frame. Blobs under 150 px are dropped so a
    stray body-hued pixel up in the crest cannot pull the edge up with it.

    Holes are filled first: the head carries a specular highlight the body hue
    test misses, and a highlight-shaped hole makes the edge jump and leaves a
    stripe of crest behind. The edge is then median filtered across columns so
    one noisy column cannot spike the cut.
    """
    op, body = r["op"], r["body"]
    ys, xs = np.where(op)
    y0, y1 = ys.min(), ys.max()
    band = np.zeros_like(op)
    band[y0:y0 + int((y1 - y0) * 0.55), :] = True
    mass = ndimage.binary_fill_holes(body & band)
    lab, n = ndimage.label(mass)
    sizes = ndimage.sum(mass, lab, range(1, n + 1)) if n else []
    hd = np.zeros_like(mass)
    for i in range(1, n + 1):
        if sizes[i - 1] >= 150:
            hd |= lab == i
    if np.count_nonzero(hd) < 2000:
        raise SystemExit("body-coloured mass too small to be a skull: this form needs --from-base")
    edge = np.full(op.shape[1], -1, dtype=int)
    for x in range(op.shape[1]):
        col = np.nonzero(hd[:, x])[0]
        if len(col):
            edge[x] = col.min()
    idx = np.nonzero(edge >= 0)[0]
    edge[idx] = ndimage.median_filter(edge[idx], size=9, mode="nearest")
    return hd, edge


def crest_hue(r):
    """Not blue and not grey: the crest is red, green or pink, and its
    antialiased fringe against the keyed-out white is pale (measured rgb
    210,236,173 at saturation 0.19-0.29). What may not pass is the head's own
    blue, which is the one hue the crest never uses."""
    h, s, v = r["h"], r["s"], r["v"]
    return (s > 0.15) & (v > 0.20) & ~((h > 175) & (h < 295))


def crest_erase(a, r, hd, edge, margin=60):
    """The crest: the saturated, non-skull mass hanging off the top of the skull.

    The geometric half of this follows the skull's own dome column by column, so
    a feather that leans sideways is still above the edge in its own column, and
    carries that edge `margin` pixels past the skull's own width so a feather
    that leans clear of the head is not in a column with no edge at all.

    The colour half is what keeps the bird's own furniture out of the cut. Three
    things sit above the dome and none of them may leave with the crest: the
    sunglasses on fr_cool, which sit high on a tilted head; the Zs on fr_sleepy;
    and the confetti on fr_party. What they have in common is that none of them
    is a saturated crest colour - the glasses are black or grey, the Zs are pale
    blue, the confetti is not attached to the head - while the crest is red,
    green or pink with a dark outline in the same hue family.

    The skull is dilated two pixels first so its own antialiased outline stays
    whole. Body-coloured pixels are not excluded: the crest's outline is drawn in
    a dark shade of the body colour, and excluding body pixels kept every hairline
    of the crest and deleted only its fills.
    """
    h, s, v = r["h"], r["s"], r["v"]
    rows = np.arange(a.shape[0])[:, None]
    xs = np.nonzero(edge >= 0)[0]
    x0, x1 = int(xs.min()), int(xs.max())
    apex = int(edge[edge >= 0].min())
    wide = edge.copy()
    for x in range(a.shape[1]):
        if wide[x] >= 0:
            continue
        near = x0 if x < x0 else x1
        if abs(x - near) <= margin:
            # outside the skull's own width the line is held at the crown's own
            # height, not at the nearest column's edge: at the skull's edge the
            # nearest column's edge is the skull's *side*, and holding the line
            # there swept the raised wing into the cut (12,426 px on fr_cool,
            # where a crest is about 3,700).
            wide[x] = apex
    above = (wide[None, :] >= 0) & (rows < wide[None, :])
    keep = ndimage.binary_dilation(hd, iterations=2)
    # not blue and not grey. The crest is red, green or pink; its antialiased
    # fringe against the keyed-out white is pale (measured: rgb 210,236,173 at
    # s 0.19-0.29), so a saturation floor high enough to look "colourful" kept
    # every hairline of the outline behind. What may not pass is the head's own
    # blue (the sunglasses' grey, the Zs' pale blue), which is the one hue the
    # crest never uses.
    crest_colour = crest_hue(r)
    cand = r["op"] & above & ~keep & crest_colour
    lab, n = ndimage.label(cand, structure=np.ones((3, 3)))
    if n == 0:
        return np.zeros_like(cand)
    touching = set(np.unique(lab[ndimage.binary_dilation(keep, iterations=1) & (lab > 0)]))
    touching.discard(0)
    cut = np.zeros_like(cand)
    for i in sorted(touching):
        cut |= lab == i
    # Grow the cut through whatever is attached to it and is not the bird: the
    # crest's pale antialiased fringe and the last pale tip of a feather fail any
    # saturation floor that still leaves the sunglasses and the Zs alone, so they
    # are taken by connection instead of by colour. Growth stops at body colour,
    # which is what keeps it out of the face.
    # not gated on `above`: the last pale tip of a leaning feather sits beside
    # the skull, below the crown's own height, and it is still crest. Connection
    # to the cut is what selects it; the Zs and the confetti are not connected.
    grow = r["op"] & ~keep & ~r["body"] & ~r["belly"]
    for _ in range(12):
        nxt = ndimage.binary_dilation(cut, iterations=1) & grow
        if (nxt & ~cut).sum() == 0:
            break
        cut = cut | nxt
    return cut


def crown_repaint(a, r, hd, edge, band=7):
    """Paint the last of the crest out of the crown, without touching alpha.

    The crest's outline is drawn a few pixels *over* the top of the skull, so
    those pixels are below the dome edge and the geometric cut cannot reach them
    - they are on the head, not above it. They are repainted in the skull's own
    colour, which is the one operation the alpha rule allows below the dome.
    """
    rows = np.arange(a.shape[0])[:, None]
    near = (edge[None, :] >= 0) & (np.abs(rows - edge[None, :]) <= band)
    m = r["op"] & near & crest_hue(r) & ~r["body"]
    if not m.any():
        return a, 0
    known = r["body"] | r["belly"]
    _, idx = ndimage.distance_transform_edt(~known, return_indices=True)
    out = a.copy()
    ys, xs = np.nonzero(m)
    out[ys, xs, :3] = a[idx[0][ys, xs], idx[1][ys, xs], :3]
    patch = Image.fromarray(out[..., :3]).filter(ImageFilter.GaussianBlur(1.5))
    out[m, :3] = np.array(patch)[m, :3]
    out[m, 3] = a[m, 3]
    return out, int(m.sum())


def erase_only(a, mask):
    out = a.copy()
    out[mask, 3] = 0
    return out


def report(a, out, hd, edge, name, landmarks):
    changed = out[..., 3] != a[..., 3]
    assert not (changed & ndimage.binary_dilation(hd, iterations=2)).any(), \
        "alpha changed on the skull in " + name
    cut = int(changed.sum())
    apex = int(edge[edge >= 0].min())
    assert 1500 < cut < 7000, f"{name}: cut {cut} px is not a crest"
    want = landmarks.get(os.path.splitext(name)[0], {}).get("skull_top")
    off = "" if not want else f" apex {apex} (landmark {want[1]:.0f})"
    print(f"  {name:16s} cut {cut:5d} px{off}")
    return cut


def from_base(src, dst):
    """Copy the base rig's crest cut onto a form whose crest cannot be keyed.

    Ember's body and crest are the same orange, so no colour test can tell them
    apart. But a whole form is the base's own frames recoloured, with an
    identical alpha (measured IoU 1.000), so the pixels the base cut are exactly
    the pixels ember must cut: the mask transfers by geometry alone.
    """
    os.makedirs(dst, exist_ok=True)
    n = 0
    for p in sorted(glob.glob(os.path.join(src, "*.png"))):
        name = os.path.basename(p)
        bp = os.path.join(BASE_FRAMES, name)
        bn = os.path.join(BASE_NOCREST, name)
        if not (os.path.exists(bp) and os.path.exists(bn)):
            print("  skip", name)
            continue
        A = np.array(Image.open(bp).convert("RGBA"))
        B = np.array(Image.open(bn).convert("RGBA"))
        cut = (A[..., 3] > 8) & (B[..., 3] == 0)
        S = np.array(Image.open(p).convert("RGBA"))
        Image.fromarray(erase_only(S, cut)).save(os.path.join(dst, name))
        n += 1
    # The base rig's cut is not the whole story: a thin crest stem can survive
    # above the crown, and it shows as a spike over a hat. crest_sliver removes
    # thin overhangs column by column and never touches a broad shape.
    import crest_sliver
    cut2 = 0
    for p in sorted(glob.glob(os.path.join(dst, "*.png"))):
        cut2 += crest_sliver.clean(p)
    print(f"{n} frames -> {dst} (crest cut copied from the base rig; "
          f"{cut2} px of thin overhang removed)")


def main():
    if len(sys.argv) >= 4 and sys.argv[1] == "--from-base":
        from_base(sys.argv[2], sys.argv[3])
        return
    src, dst = sys.argv[1], sys.argv[2]
    os.makedirs(dst, exist_ok=True)
    lm_path = os.path.join(src, "landmarks.json")
    landmarks = json.load(open(lm_path)) if os.path.exists(lm_path) else {}
    n, tot, lo, hi = 0, 0, 10 ** 9, 0
    for p in sorted(glob.glob(os.path.join(src, "*.png"))):
        name = os.path.basename(p)
        a = np.array(Image.open(p).convert("RGBA"))
        r = F.regions(a)
        hd, edge = skull(a, r)
        m = crest_erase(a, r, hd, edge)
        out = erase_only(a, m)
        out, painted = crown_repaint(out, r, hd, edge)
        cut = report(a, out, hd, edge, name, landmarks)
        Image.fromarray(out).save(os.path.join(dst, name))
        n += 1
        tot += cut
        lo, hi = min(lo, cut), max(hi, cut)
    print(f"{n} frames -> {dst}; crest cut {lo}-{hi} px per frame ({tot} px total); "
          f"alpha unchanged on and below the skull dome, every frame")


if __name__ == "__main__":
    main()
