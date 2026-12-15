#!/usr/bin/env python3
"""Import a generated game cover and wire it to its game.

    python3 tool/game_cover_import.py ~/Downloads/cover_whack.png "اضرب الخلد"

Writes assets/covers/<slug>.webp (512x512) and adds the title -> path pair to
lib/data/game_art_generated.dart, which kGameArtAll merges over the hand-written
map. Nothing else in the app has to change: the intro page, the home grid and
the home widget all read kGameArtAll.
"""
from __future__ import annotations

import json
import os
import re
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "covers")
GEN = os.path.join(ROOT, "lib", "data", "game_art_generated.dart")


# أسماء عربية في مسار الأصل بتتحوّل percent-encoded جوه الـAPK، وImage.asset
# بيدوّر بالمسار الخام، فالغلاف بيقع على الأيقونة الافتراضية على الجهاز.
# عشان كده السلاك بيبقى ASCII: بنستخدم ترجمة يدوية أو hash قصير.
ASCII_SLUGS = {
    "حجر ورقة مقص": "rock_paper_scissors",
    "خمّن الرقم": "guess_number",
    "حساب سريع": "quick_math",
    "صح ولا غلط": "true_or_false",
    "ترتيب الأرقام": "number_order",
    "الكلمة الناقصة": "missing_word",
}


def slug(title: str) -> str:
    if title in ASCII_SLUGS:
        return ASCII_SLUGS[title]
    ascii_only = re.sub(r"[^0-9A-Za-z]+", "_", title).strip("_")
    if ascii_only:
        return ascii_only
    return "cover_" + str(abs(hash(title)) % 10**8)


def write_gen(pairs: dict[str, str]) -> None:
    lines = [
        "/// Generated game covers, one per game that had none.",
        "///",
        "/// Written by tool/game_cover_import.py; merged over kGameArt by",
        "/// kGameArtAll so every screen picks it up without edits.",
        "const Map<String, String> kGameArtGenerated = <String, String>{",
    ]
    for title, path in sorted(pairs.items()):
        lines.append(f"  '{title}': '{path}',")
    lines.append("};")
    lines.append("")
    open(GEN, "w", encoding="utf-8").write("\n".join(lines))


def read_gen() -> dict[str, str]:
    if not os.path.exists(GEN):
        return {}
    return dict(re.findall(r"'([^']+)':\s*'([^']+)'", open(GEN, encoding="utf-8").read()))


def main() -> None:
    if len(sys.argv) != 3:
        print(__doc__)
        raise SystemExit(2)
    src, title = sys.argv[1], sys.argv[2]
    os.makedirs(OUT, exist_ok=True)
    im = Image.open(src).convert("RGBA")
    side = max(im.width, im.height)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(im, ((side - im.width) // 2, (side - im.height) // 2), im)
    canvas = canvas.resize((512, 512), Image.LANCZOS)
    dst = os.path.join(OUT, f"{slug(title)}.webp")
    canvas.save(dst, "WEBP", quality=86, method=4)
    pairs = read_gen()
    pairs[title] = f"assets/covers/{slug(title)}.webp"
    write_gen(pairs)
    print(f"wrote {dst}; generated covers now {len(pairs)}")


if __name__ == "__main__":
    main()
