"""Compose a wardrobe tile: neutral head form + garment layer, fitted into a square
card of the requested size on the requested background."""
import numpy as np
from PIL import Image

LIGHT = (255, 255, 255)
DARK = (35, 22, 64)          # FunkyTheme.card


def composite(form_path, outfit, size, bg, fill=0.84):
    form = Image.open(form_path).convert('RGBA')
    import os
    src = f'assets/mascot_skins/outfits/{outfit}/tile.png'
    if not os.path.exists(src):
        src = f'assets/mascot_skins/outfits/{outfit}/layer.png'
    lay = Image.open(src).convert('RGBA')
    t = Image.new('RGBA', form.size, (0, 0, 0, 0))
    t.alpha_composite(form)
    t.alpha_composite(lay)
    bb = t.getbbox()
    t = t.crop(bb)
    box = int(size * fill)
    k = min(box / t.width, box / t.height)
    r = t.resize((max(1, round(t.width * k)), max(1, round(t.height * k))), Image.LANCZOS)
    card = Image.new('RGBA', (size, size), tuple(bg) + (255,))
    card.alpha_composite(r, ((size - r.width) // 2, (size - r.height) // 2))
    return card.convert('RGB')


def sheet(items, form_path, path, label=None):
    from PIL import ImageDraw
    big, small = 176, 48
    gap, pad = 16, 14
    cols = len(items)
    W = pad * 2 + cols * big + (cols - 1) * gap
    H = pad * 2 + big + 24 + small + 26 + 2 * big + 24 + small + 40
    sh = Image.new('RGB', (W, H), (240, 240, 240))
    d = ImageDraw.Draw(sh)
    y = pad
    d.text((pad, y), f'176 px on white #FFFFFF', fill=(20, 20, 20))
    y += 18
    for i, o in enumerate(items):
        sh.paste(composite(form_path, o, big, LIGHT), (pad + i * (big + gap), y))
    y += big + 6
    for i, o in enumerate(items):
        sh.paste(composite(form_path, o, small, LIGHT), (pad + i * (big + gap), y))
    y += small + 24
    d.text((pad, y), f'176 px on dark card #231640', fill=(20, 20, 20))
    y += 18
    for i, o in enumerate(items):
        sh.paste(composite(form_path, o, big, DARK), (pad + i * (big + gap), y))
    y += big + 6
    for i, o in enumerate(items):
        sh.paste(composite(form_path, o, small, DARK), (pad + i * (big + gap), y))
    sh.save(path)
    print(path, sh.size)
