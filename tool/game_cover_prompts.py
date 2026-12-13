#!/usr/bin/env python3
"""Which games still have no cover, and the prompt to generate one.

    python3 tool/game_cover_prompts.py            # list the gaps
    python3 tool/game_cover_prompts.py --json     # prompts keyed by title

A game with no entry in kGameArt draws an empty orange square on its intro
page. This prints one line per missing game plus a prompt that describes that
game's own scene, so the generated picture reads as the game and not as a
generic tile.
"""
from __future__ import annotations

import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def slug(title: str) -> str:
    keep = re.sub(r"[^\u0621-\u064A0-9A-Za-z]+", "_", title).strip("_")
    return keep or "game"


def main() -> None:
    art = open(os.path.join(ROOT, "lib/data/game_art.dart"), encoding="utf-8").read()
    pairs = dict(re.findall(r"'([^']+)':\s*'([^']+)'", art))
    reg = open(os.path.join(ROOT, "lib/services/game_registry.dart"), encoding="utf-8").read()
    entries = re.findall(
        r"title:\s*'([^']+)'.*?(?:description:\s*'([^']*)')?", reg, re.S
    )
    out = {}
    for title, desc in entries:
        t = re.sub(r"[^\u0600-\u06FF\s]", "", title).strip()
        hit = t in pairs or any(t and (t in k or k in t) for k in pairs)
        if hit:
            continue
        d = (desc or "").strip()
        out[title] = {
            "slug": slug(title),
            "prompt": (
                f"Flat vector game cover illustration for an Arabic party game "
                f"called '{title}'. {d + '. ' if d else ''}"
                "One clear focal object that shows what the game is, bright flat "
                "shapes with soft shading, centered, generous padding, background "
                "that reads on both a light cream and a dark night theme, no text, "
                "no letters, no logos. Square 1:1."
            ),
        }
    if "--json" in sys.argv:
        print(json.dumps(out, ensure_ascii=False, indent=1))
        return
    print(f"{len(out)} games without a cover:")
    for title, v in out.items():
        print(f"  {v['slug']:26s} {title}")


if __name__ == "__main__":
    main()
