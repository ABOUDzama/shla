#!/usr/bin/env python3
"""Import generated theme art into the bundle.

Each theme can ship one generated picture of its own scene. The picture is the
card image in the themes strip and the backdrop of the big live preview, so the
section stops showing the same generic mock for all 24 themes.

    python3 tool/theme_art_import.py ~/Downloads/theme_space.png space
    python3 tool/theme_art_import.py --list

Writes assets/theme_art/<id>.webp (600x800, quality 82) and refreshes
assets/theme_art/index.json, which the app reads to know which themes have art.
A theme without a picture keeps the painted preview, so a missing file can never
blank the section.
"""
from __future__ import annotations

import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "theme_art")
INDEX = os.path.join(OUT, "index.json")
SIZE = (600, 800)


def ids():
    p = os.path.join(ROOT, "tool", "theme_art_prompts.json")
    return list(json.load(open(p, encoding="utf-8")).keys())


def refresh_index():
    have = sorted(
        f[:-5] for f in os.listdir(OUT) if f.endswith(".webp")
    )
    json.dump(have, open(INDEX, "w", encoding="utf-8"), ensure_ascii=False)
    return have


def main():
    if len(sys.argv) == 2 and sys.argv[1] == "--list":
        have = set(refresh_index())
        for i in ids():
            print(f"{'x' if i in have else ' '} {i}")
        return
    if len(sys.argv) != 3:
        print(__doc__)
        raise SystemExit(2)
    src, theme_id = sys.argv[1], sys.argv[2]
    if theme_id not in ids():
        raise SystemExit(f"unknown theme id {theme_id}")
    os.makedirs(OUT, exist_ok=True)
    im = Image.open(src).convert("RGBA")
    # Cover-fit to 3:4 so a wide or square generation still fills the card.
    tw, th = SIZE
    scale = max(tw / im.width, th / im.height)
    im = im.resize((round(im.width * scale), round(im.height * scale)),
                   Image.LANCZOS)
    left = (im.width - tw) // 2
    top = (im.height - th) // 2
    im = im.crop((left, top, left + tw, top + th))
    dst = os.path.join(OUT, f"{theme_id}.webp")
    im.save(dst, "WEBP", quality=82, method=4)
    have = refresh_index()
    print(f"wrote {dst} ({os.path.getsize(dst)} B); themes with art: {len(have)}")


if __name__ == "__main__":
    main()
