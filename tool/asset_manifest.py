#!/usr/bin/env python3
"""Rewrite the outfit asset block in pubspec.yaml from what is on disk.

Flutter lists assets file by file and does not recurse into subfolders, so every
layer.png, layer_<body>.png and icon.png has to be named in pubspec.yaml by hand.
A file that exists but is not listed is a red box in the wardrobe, which is a
silent failure with a loud colour. This generates the block instead.

    python3 tool/asset_manifest.py
"""
from __future__ import annotations
import os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTFITS = os.path.join(ROOT, "assets/mascot_skins/outfits")
PUBSPEC = os.path.join(ROOT, "pubspec.yaml")
MARK = "    - assets/mascot_skins/outfits/"


def entries():
    out = []
    for d in sorted(os.listdir(OUTFITS)):
        full = os.path.join(OUTFITS, d)
        if not os.path.isdir(full):
            continue
        for f in sorted(os.listdir(full)):
            if f.endswith(".png"):
                out.append(f"{MARK}{d}/{f}")
    return out


def main():
    lines = open(PUBSPEC, encoding="utf-8").read().split("\n")
    idx = [i for i, l in enumerate(lines) if l.startswith(MARK)]
    if not idx:
        raise SystemExit("no outfit asset lines in pubspec.yaml")
    first, last = idx[0], idx[-1]
    if last - first + 1 != len(idx):
        raise SystemExit("outfit asset lines are not one contiguous block")
    new = entries()
    lines[first:last + 1] = new
    open(PUBSPEC, "w", encoding="utf-8").write("\n".join(lines))
    print(f"outfit assets: {len(new)} lines")


if __name__ == "__main__":
    main()
