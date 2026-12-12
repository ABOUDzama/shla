#!/usr/bin/env python3
"""Render pose previews from the original keyed plume and hen, not recolours.

The wing roots are located in the inspected art. Movement tapers to zero at
those roots and outside the wing-height band. Inverse resampling of premultiplied
RGBA keeps the feather edge intact without drawing a hidden flank or retaining
stationary duplicate tips. These are preview poses, not expression frames.
"""
import argparse
import math
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates

ROOT = Path(__file__).resolve().parents[1]
# x positions: left root, right root, left tip, right tip. Then upper/lower wing y.
GUIDES = {'plume': (.34, .69, .08, .93, .30, .74),
          'hen': (.28, .72, .04, .97, .32, .73)}
POSES = {'rest': 0., 'lift': -.085, 'drop': .085}
FLIGHT_FRAMES = 12
FLIGHT = {f'beat{i:02}': -.085 * math.sin(2 * math.pi * i / FLIGHT_FRAMES)
          for i in range(FLIGHT_FRAMES)}


def smooth(x):
    x = np.clip(x, 0, 1)
    return x*x*(3 - 2*x)


def pose(image, guides, amplitude):
    if amplitude == 0:
        return image.copy()
    left, right, ltip, rtip, upper, bottom = guides
    a = np.asarray(image).astype(np.float32) / 255
    a[..., :3] *= a[..., 3:4]
    h, w, _ = a.shape
    y, x = np.mgrid[:h, :w].astype(np.float32)
    u, v = x/(w - 1), y/(h - 1)
    wing = np.maximum(smooth((left-u)/(left-ltip)), smooth((u-right)/(rtip-right)))
    band = smooth((v-(upper-.14))/.14) * smooth((bottom+.18-v)/.18)
    coordinates = [y-amplitude*h*wing*band, x]
    z = np.stack([map_coordinates(a[..., c], coordinates, order=1, mode='constant')
                  for c in range(4)], axis=-1)
    z[..., :3] /= np.maximum(z[..., 3:4], 1e-6)
    return Image.fromarray(np.round(np.clip(z, 0, 1)*255).astype(np.uint8))


def render(source, name, output):
    im = Image.open(source).convert('RGBA')
    im.thumbnail((720, 720), Image.Resampling.LANCZOS)
    output.mkdir(parents=True, exist_ok=True)
    for phase, amplitude in (POSES | FLIGHT).items():
        art = pose(im, GUIDES[name], amplitude)
        art.thumbnail((360, 350), Image.Resampling.LANCZOS)
        frame = Image.new('RGBA', (384, 384))
        frame.alpha_composite(art, ((384-art.width)//2, 364-art.height))
        frame.save(output / f'{name}_{phase}.png', optimize=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--plume', type=Path, required=True)
    parser.add_argument('--hen', type=Path, required=True)
    args = parser.parse_args()
    for name in GUIDES:
        render(getattr(args, name), name, ROOT / 'assets/sibling_previews')
