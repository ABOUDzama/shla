#!/usr/bin/env python3
"""Build Zaqzouq's three dig frames from flat-white renders.

The renders come back on pure white, so they are keyed here the same way the
reaction frames are (white removed, edge un-blended, 384x384 RGBA) and written
into the bird's frame set as dg_1..dg_3.

    python3 tool/dig_frame_build.py /downloads/zaqdig_1.png 1
"""
from __future__ import annotations

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from PIL import Image  # noqa: E402

from reaction_rebuild import key  # noqa: E402  (same matte pipeline)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "mascot_rig", "frames")


def main() -> None:
    src, index = sys.argv[1], sys.argv[2]
    os.makedirs(OUT, exist_ok=True)
    frame = key(src)
    # نفس مقاس باقي فريمات الريج (٣٨٤) عشان الحجم في الأصول مايتضاعفش.
    if frame.size != (384, 384):
        frame = frame.resize((384, 384), Image.LANCZOS)
    path = os.path.join(OUT, f"dg_{index}.webp")
    frame.save(path, "WEBP", quality=92, method=6)
    print(f"wrote {path} {frame.size}")


if __name__ == "__main__":
    main()
