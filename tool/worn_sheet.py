#!/usr/bin/env python3
"""Build the worn check sheet: the bird wearing each outfit at a size a person can judge.

Four per row, each worn render at 380 px on the 384 canvas, id and Arabic label
under every cell, category band above each row, and one panel that shows where
the anchors were measured on the bare frame.

    python3 tool/worn_sheet.py --out /downloads/worn_anchor_sheet.png
"""
from __future__ import annotations
import argparse, json, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "assets/mascot_skins/outfits")
BASE = os.path.join(ROOT, "assets/mascot_rig/frames/base.webp")

AR = "/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf"
ARB = "/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf"
LAT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

BG = (255, 246, 233)
INK = (36, 26, 56)
MUT = (128, 112, 100)

GROUPS = [
    ("حاجات الراس", ["cap", "earmuffs", "partyhat", "halo", "bandana",
                      "crown", "tophat", "gradcap", "wizard", "headphones", "propbeanie"]),
    ("وش", ["glasses", "sunglasses", "sunglasses2", "goggles", "vr", "eyepatch",
            "moustache"]),
    ("الرقبة والصدر", ["scarf", "trailscarf", "wingscarf", "bowtie", "bowtie2",
                        "medal", "goldchain", "necktie"]),
    ("الجسم", ["apron", "cape", "sash", "hoodie", "tuxedo", "jersey", "labcoat", "belt",
               "backpack", "angelwings", "duckring"]),
]

LABELS = {
    "cap": "طاقية", "earmuffs": "غطا ودان", "partyhat": "طاقية حفلة", "halo": "هالة",
    "bandana": "بندانة", "glasses": "نضارة", "sunglasses": "نضارة سودة",
    "sunglasses2": "نضارة بيضا", "goggles": "نضارة سباحة", "vr": "هيدست",
    "eyepatch": "غطا عين", "crown": "تاج", "tophat": "قبعة",
    "gradcap": "طاقية تخرج", "wizard": "طاقية ساحر", "headphones": "هيدفون",
    "moustache": "شنب", "propbeanie": "طاقية مروحة", "hoodie": "هودي", "tuxedo": "بدلة", "jersey": "تيشيرت فريق", "labcoat": "بالطو", "backpack": "شنطة ضهر", "angelwings": "أجنحة", "duckring": "عوامة بطة", "goldchain": "سلسلة", "necktie": "كرافة", "scarf": "سكارف", "trailscarf": "سكارف طويل",
    "wingscarf": "سكارف طاير", "bowtie": "بابيون", "bowtie2": "بابيون أحمر",
    "medal": "ميدالية", "apron": "مرولة", "cape": "برنس", "sash": "وشاح", "belt": "حزام",
}

CELL = 380
PAD = 14
COLS = 4


def font(path, size):
    return ImageFont.truetype(path, size, layout_engine=ImageFont.Layout.RAQM)


def worn(name):
    base = Image.open(BASE).convert("RGBA")
    meta_path = os.path.join(OUT, name, "meta.json")
    layer_path = os.path.join(OUT, name, "layer.png")
    layer = Image.open(layer_path).convert("RGBA")
    behind = False
    if os.path.exists(meta_path):
        with open(meta_path, encoding="utf-8") as f:
            behind = bool(json.load(f).get("behind"))
    canvas = Image.new("RGBA", (384, 384), (0, 0, 0, 0))
    if behind:
        canvas.alpha_composite(layer)
        canvas.alpha_composite(base)
    else:
        canvas.alpha_composite(base)
        canvas.alpha_composite(layer)
    return canvas


def anchor_panel():
    """base.png with the measured landmarks marked."""
    with open(os.path.join(HERE, "outfit_anchors.json"), encoding="utf-8") as f:
        t = json.load(f)
    im = Image.open(BASE).convert("RGBA").resize((CELL, CELL), Image.LANCZOS)
    d = ImageDraw.Draw(im)
    s = CELL / 384.0
    for name, (x, y) in t["anchors"].items():
        px, py = x * s, y * s
        d.line([(px - 9, py), (px + 9, py)], fill=(220, 20, 60, 255), width=2)
        d.line([(px, py - 9), (px, py + 9)], fill=(220, 20, 60, 255), width=2)
        d.text((px + 8, py + 4), name, font=font(LAT, 11), fill=(220, 20, 60))
    return im


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="/downloads/worn_anchor_sheet.png")
    ap.add_argument("--title", default="Worn check, anchored placement")
    a = ap.parse_args()

    rows = []
    for label, ids in GROUPS:
        for i in range(0, len(ids), COLS):
            rows.append((label if i == 0 else "", ids[i:i + COLS]))

    cw = CELL + PAD
    width = cw * COLS + PAD
    head = 64
    band = 40
    cellh = CELL + 58
    height = head + sum(band + cellh for _ in rows) + PAD + CELL + 60
    sheet = Image.new("RGB", (width, height), BG)
    d = ImageDraw.Draw(sheet)
    d.text((PAD, 16), a.title, font=font(LAT, 22), fill=INK)
    d.text((PAD, 42), "headless render, 384 rig canvas shown at 380 px, not filmed from a phone",
           font=font(LAT, 12), fill=MUT)

    y = head
    for band_label, ids in rows:
        if band_label:
            d.text((PAD, y + 6), band_label, font=font(ARB, 20), fill=INK,
                   direction="rtl", language="ar")
        y += band
        for j, name in enumerate(ids):
            x = PAD + j * cw
            im = worn(name).resize((CELL, CELL), Image.LANCZOS)
            sheet.paste(im, (x, y), im)
            d.rectangle([x, y, x + CELL - 1, y + CELL - 1], outline=(232, 220, 203))
            d.text((x + CELL / 2, y + CELL + 4), name, font=font(LAT, 13), fill=INK,
                   anchor="ma")
            d.text((x + CELL / 2, y + CELL + 24), LABELS.get(name, ""),
                   font=font(AR, 15), fill=MUT, anchor="ma", direction="rtl",
                   language="ar")
        y += cellh

    d.text((PAD, y + 4), "anchors measured on the bare frame", font=font(LAT, 13), fill=MUT)
    panel = anchor_panel()
    sheet.paste(panel, (PAD, y + 24), panel)
    sheet.save(a.out)
    print("sheet", sheet.size, "->", a.out)


if __name__ == "__main__":
    main()
