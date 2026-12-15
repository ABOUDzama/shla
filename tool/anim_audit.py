#!/usr/bin/env python3
"""Frame-by-frame animation audit for every animal body.

    python3 tool/anim_audit.py              # report only the suspicious frames
    python3 tool/anim_audit.py --all        # every body, every frame metric

For each body it reads the rig frames (assets/mascot_skins/<skin>/rig/frames,
falling back to assets/mascot_rig/frames) and measures, per frame:

  * the alpha bounding box (left, top, right, bottom)
  * the centroid of the opaque pixels
  * the opaque pixel count

A body whose centroid jumps more than JUMP px between consecutive frames, or
whose size changes more than SIZE %, or whose baseline (bottom of the bbox)
moves more than BASE px, is reported. That is what reads on screen as a flash,
a hop or a snap.
"""
from __future__ import annotations

import glob
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKINS = os.path.join(ROOT, "assets", "mascot_skins")
BASE_RIG = os.path.join(ROOT, "assets", "mascot_rig", "frames")
ALIGN_FILE = os.path.join(ROOT, "assets", "mascot_rig", "frames", "align.json")
ALIGNED = "--aligned" in sys.argv   # measure what the app renders, not the raw files
ALIGN = {}
if ALIGNED and os.path.exists(ALIGN_FILE):
    with open(ALIGN_FILE, "r", encoding="utf-8") as fh:
        ALIGN = json.load(fh)

JUMP = 6.0      # px between consecutive frames (on the 512 rig canvas)
SIZE = 6.0      # percent change of the opaque area
BASE = 5.0      # px the feet line may move


def apply_align(im, skin: str, frame: str):
    """Same transform the rig widget applies: scale about bottom-center, then
    shift by dy*width. Frame and outfit share it, so measuring the frame here
    matches what the player sees."""
    entry = ALIGN.get(skin, {}).get(frame)
    if not entry:
        return im
    scale, dy = entry[0], entry[1]
    w, h = im.size
    nw, nh = max(1, int(w * scale)), max(1, int(h * scale))
    scaled = im.resize((nw, nh), Image.LANCZOS)
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    canvas.alpha_composite(scaled, ((w - nw) // 2, h - nh + int(dy * w)))
    return canvas


def measure(path: str, skin: str = ""):
    im = Image.open(path).convert("RGBA")
    if ALIGNED:
        im = apply_align(im, skin, os.path.basename(path)[:-5])
    alpha = im.getchannel("A")
    box = alpha.getbbox()
    if box is None:
        return None
    w, h = im.size
    # centroid + opaque count from a downsampled mask (fast, stable enough)
    small = alpha.resize((w // 2, h // 2), Image.BILINEAR)
    px = list(small.getdata())
    total = 0
    sx = sy = 0.0
    for i, a in enumerate(px):
        if a > 24:
            total += 1
            sx += i % (w // 2)
            sy += i // (w // 2)
    if total == 0:
        return None
    return {
        "box": box,
        "cx": sx / total * 2,
        "cy": sy / total * 2,
        "area": total,
        "bottom": box[3],
    }


def frames_for(skin: str):
    d = os.path.join(SKINS, skin, "rig", "frames")
    if not os.path.isdir(d):
        d = BASE_RIG
    return sorted(glob.glob(os.path.join(d, "*.webp")))


def main() -> None:
    show_all = "--all" in sys.argv
    bodies = sorted(
        s for s in os.listdir(SKINS) if os.path.isdir(os.path.join(SKINS, s))
    )
    problems = 0
    for skin in bodies:
        files = frames_for(skin)
        if not files:
            continue
        data = []
        for f in files:
            m = measure(f, skin)
            if m is None:
                print(f"{skin}: EMPTY FRAME {os.path.basename(f)}")
                problems += 1
                continue
            data.append((os.path.basename(f)[:-5], m))
        lines = []
        for i in range(1, len(data)):
            pn, pm = data[i - 1]
            cn, cm = data[i]
            dx = abs(cm["cx"] - pm["cx"])
            dy = abs(cm["cy"] - pm["cy"])
            d = (dx * dx + dy * dy) ** 0.5
            da = abs(cm["area"] - pm["area"]) / max(pm["area"], 1) * 100
            db = abs(cm["bottom"] - pm["bottom"])
            flags = []
            if d > JUMP:
                flags.append(f"jump {d:.1f}px")
            if da > SIZE:
                flags.append(f"size {da:.1f}%")
            if db > BASE:
                flags.append(f"feet {db}px")
            if flags:
                lines.append(f"  {pn} -> {cn}: " + ", ".join(flags))
        if lines:
            problems += len(lines)
            print(f"{skin} ({len(data)} frames):")
            for line in lines:
                print(line)
        elif show_all:
            print(f"{skin}: clean ({len(data)} frames)")
    print(f"\n{problems} suspicious transitions across {len(bodies)} bodies")


if __name__ == "__main__":
    main()
