#!/usr/bin/env python3
"""Place every outfit against a measured rig anchor instead of an eyeballed offset.

The landmarks are measured once off assets/mascot_rig/frames/base.webp and live in
tool/outfit_anchors.json with one rule per outfit: which landmark it hangs from,
which edge of its own art touches that landmark, and its width on the 384 canvas.
The arithmetic happens here, so a new piece cannot drift from the ones that
already sit right, and a re-check of the whole registry is one command.

The art itself is never re-keyed: the existing layer.png is the source, so a
re-place only moves and scales what was already approved.

    python3 tool/anchor_place.py --all
    python3 tool/anchor_place.py --name vr --name medal
    python3 tool/anchor_place.py --all --dry-run
"""
from __future__ import annotations
import argparse, json, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CANVAS = 384
TABLE = os.path.join(HERE, "outfit_anchors.json")


def load():
    with open(TABLE, encoding="utf-8") as f:
        return json.load(f)


def place(name, rule, anchors, dry=False, suffix=None, width_scale=None):
    ax, ay = anchors[rule["anchor"]]
    src = os.path.join(ROOT, "assets/mascot_skins/outfits", name, "layer.png")
    if not os.path.exists(src) and rule.get("src"):
        from place_garment import cut, clean
        fg, a, _bg, _d = cut(rule["src"])
        fg, a = clean(fg, a)
        im = Image.fromarray(np.clip(np.dstack([fg * 255.0, a * 255.0]), 0, 255)
                             .astype(np.uint8), "RGBA")
    else:
        im = Image.open(src).convert("RGBA")
    bb = im.getbbox()
    if not bb:
        raise SystemExit(f"{name}: empty layer")
    im = im.crop(bb)
    tw = float(rule["width"])
    if width_scale:
        tw *= width_scale
    th = float(rule.get("height") or round(im.height * tw / im.width))
    cap = rule.get("max_height")
    if cap and th > float(cap):
        # a uniform shrink, never a squash: a tie that is squashed stops reading
        # as a tie, and the same is true of a chain's pendant
        k = float(cap) / th
        tw, th = tw * k, float(cap)
    if abs(tw - im.width) > 0.5 or abs(th - im.height) > 0.5:
        im = im.resize((max(8, round(tw)), max(8, round(th))), Image.LANCZOS)
    cx = ax + rule.get("dx", 0)
    dy = rule.get("dy", 0)
    ref = rule.get("ref", "centre")
    if ref == "top":
        top = ay + dy
    elif ref == "bottom":
        top = ay + dy - im.height
    else:
        top = ay + dy - im.height / 2.0
    left = round(cx - im.width / 2.0)
    top = round(top)
    canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    canvas.alpha_composite(im, (left, top))
    bbox = canvas.getbbox()
    if not dry:
        if suffix:
            src = os.path.join(ROOT, "assets/mascot_skins/outfits", name,
                               f"layer_{suffix}.png")
        canvas.save(src)
        meta = dict(
            name=name,
            route="anchored: tool/anchor_place.py + tool/outfit_anchors.json",
            anchor=rule["anchor"], anchor_xy=list(anchors[rule["anchor"]]),
            ref=ref, dx=rule.get("dx", 0), dy=dy, width=rule["width"],
            height=rule.get("height"),
            placed=dict(width=im.width, height=im.height, left=left, top=top),
            bbox=list(bbox), behind=bool(rule.get("behind")),
            frame_canvas=[CANVAS, CANVAS])
        with open(os.path.join(ROOT, "assets/mascot_skins/outfits", name, "meta.json"),
                  "w", encoding="utf-8") as f:
            json.dump(meta, f, indent=2, ensure_ascii=False)
    return bbox


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", action="append", default=[])
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--skip-unsupported", action="store_true",
                    help="with --form: skip the items that body lists under unsupported")
    ap.add_argument("--out-suffix", default=None,
                    help="write layer_<suffix>.png next to layer.png instead of overwriting it")
    ap.add_argument("--form", default=None,
                    help="body id from outfit_anchors.json forms; shifts every anchor by that body's delta")
    a = ap.parse_args()
    t = load()
    anchors, items = dict(t["anchors"]), t["items"]
    if a.form:
        forms = t.get("forms", {})
        if a.form not in forms:
            raise SystemExit(f"no measured deltas for form {a.form!r}; add it to forms in outfit_anchors.json")
        for k, (dx, dy) in forms[a.form].get("delta", {}).items():
            if k in anchors:
                anchors[k] = [anchors[k][0] + dx, anchors[k][1] + dy]
        print(f"form {a.form}: anchors shifted by {forms[a.form]['delta']}")
    names = list(items) if a.all or not a.name else a.name
    if a.form and a.skip_unsupported:
        bad = set((t.get("forms", {}).get(a.form, {}).get("unsupported") or {})
                  .get("items") or [])
        dropped = [n for n in names if n in bad]
        names = [n for n in names if n not in bad]
        if dropped:
            print(f"form {a.form}: skipped {len(dropped)} unsupported -> {', '.join(dropped)}")
    print(f"{'name':13} {'anchor':10} {'ref':7} {'bbox (l,t,r,b)':22} {'w':>4} {'h':>4}")
    for n in names:
        if n not in items:
            raise SystemExit(f"no rule for {n}")
        sc = None
        if a.form:
            ws = (t.get("forms", {}).get(a.form, {}).get("width_scale") or {})
            sc = ws.get(items[n].get("slot"))
        bb = place(n, items[n], anchors, dry=a.dry_run, suffix=a.out_suffix,
                   width_scale=sc)
        print(f"{n:13} {items[n]['anchor']:10} {items[n].get('ref','centre'):7} "
              f"{str(tuple(bb)):22} {bb[2]-bb[0]:4d} {bb[3]-bb[1]:4d}")


if __name__ == "__main__":
    main()
