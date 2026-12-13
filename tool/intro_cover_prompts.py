#!/usr/bin/env python3
"""برومبتات الغلاف الداخلي (صفحة «إزاي تلعب») لكل لعبة.

    python3 tool/intro_cover_prompts.py --json > tool/intro_cover_prompts.json

الغلاف الخارجي (التايل) بيفضل زي ما هو. ده غلاف تاني مختلف تماماً، متعمول
للشرح ومربوط بمكنيكا اللعبة: قطع اللعبة نفسها هي البطل، مفيش ولاد ولا موبايل
ولا لقطة شاشة، والثلث الأسفل سايب فاضي عشان بلوك الشرح يتدمج فوقه.
"""
from __future__ import annotations

import json
import re
import sys

ROOT = "."

# مكنيكا مختصرة بالإنجليزي للحاجات المشهورة، عشان الصورة تطلع على الميكانيكا.
HINTS = {
    'إكس أو': 'an X and an O as two sculpted pieces closing in on an empty 3x3 grid, three of one mark about to line up',
    'السيجة': 'three rows of carved stones, a line of three locking into place',
    'جوبلت': 'stacked goblet pieces of three sizes nesting into each other on a small board',
    'قنبلة الحروف': 'a ticking letter bomb with a lit fuse, letters scattering out of it',
    'كود نيمز': 'a grid of word cards with two coloured key marks, one card marked as the assassin',
    'مافيا': 'a table of face-down role cards at night, one card lit by a single beam',
    'أونو': 'a fan of coloured number cards with a wild card on top',
    'دومينو': 'domino tiles chaining end to end in an S curve',
    'الضامة': 'checker pieces mid-jump over an opponent piece',
    'طاولة الزهر': 'two dice and a backgammon board with a stack of checkers',
    'رسم وتمثيل': 'a pad with a single quick sketch and a marker resting on it',
    'تمثيل صامت': 'a mime mask and a card face-down beside it',
    'حبل المشنقة': 'a hangman gallows drawn in chalk with a few blank letter slots',
    'أربعة في صف': 'a vertical board with discs dropping into a column',
    'إزاي تلعب': 'game pieces arranged as a how-to diagram',
    'كورة اللمسة': 'a glowing ball with coloured trails, each trail owned by a different player corner',
    'سنيك أرينا': 'snakes as coloured ribbons coiling around apples on a dark arena floor',
    'فلابي': 'a bird silhouette threading a gap between two pipes',
    'بينج بونج': 'a puck and two paddles frozen mid-rally',
    'كيرم': 'a striker and a coin stack on a polished board',
}

COLORS = {
    'mint': 'mint green', 'orange': 'warm orange', 'pink': 'rose pink',
    'amber': 'amber yellow', 'coral': 'coral red', 'sky': 'sky blue',
    'lavender': 'lavender purple', 'teal': 'deep teal', 'lime': 'lime green',
}


def slug(title: str) -> str:
    keep = re.sub(r"[^\u0621-\u064A0-9A-Za-z]+", "_", title).strip("_")
    return keep or "game"


def main() -> None:
    reg = open("lib/services/game_registry.dart", encoding="utf-8").read()
    block = reg[reg.index('static List<GameModel> games'):]
    entries = re.findall(
        r"title:\s*'([^']+)'\s*,\s*description:\s*'([^']*)'\s*,\s*icon:[^,]+,\s*color:\s*FunkyColors\.(\w+)",
        block,
    )
    out = {}
    for title, desc, color in entries:
        hint = HINTS.get(title)
        if not hint:
            hint = f"the game's own pieces arranged to show one move ({desc})" if desc else \
                   "the game's own pieces arranged to show one move"
        accent = COLORS.get(color, 'pastel')
        prompt = (
            f"Inner cover illustration for the how-to-play page of the Arabic party game '{title}'. "
            f"Scene: {hint}. "
            "This is a SECOND, different cover: it must not repeat the outer cover and must not be a screenshot. "
            "No children, no group of friends, no hands, no phone, no app interface, no text, no letters, no logos. "
            "The game's own pieces are the single hero, flat vector with soft shading, one clear angle, centered, "
            f"calm empty space in the bottom third for a caption panel, palette built on {accent} with cream and ink. "
            "Portrait 4:5."
        )
        out[title] = {'slug': slug(title), 'color': color, 'prompt': prompt}
    json.dump(out, sys.stdout, ensure_ascii=False, indent=1)
    sys.stdout.write("\n")


if __name__ == '__main__':
    main()
