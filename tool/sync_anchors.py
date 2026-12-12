#!/usr/bin/env python3
"""Keep the two anchor tables identical, or say where they diverge.

There are two tables because they are read by different things: the tools read
tool/outfit_anchors.json, and the app and the outfit matrix read
assets/mascot_skins/outfits/anchors.json. Nothing checked that they agreed, and
they had already drifted: the tool table still had wingscarf on the eye anchor
after the runtime table was corrected to collar, so `anchor_place.py --all`
would have quietly moved the scarf back onto a landmark that drops 20 px on
sleepy frames.

tool/outfit_anchors.json is the source. This copies it over the runtime table
and, with --check, only reports.

    python3 tool/sync_anchors.py --check    # exit 1 if they differ
    python3 tool/sync_anchors.py            # rewrite the runtime table
"""
from __future__ import annotations
import argparse, json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SRC = os.path.join(HERE, "outfit_anchors.json")
DST = os.path.join(ROOT, "assets/mascot_skins/outfits/anchors.json")


def load(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def diff(a, b):
    out = []
    for key in ("anchors", "measured", "forms", "rules"):
        if a.get(key) != b.get(key):
            out.append(f"{key}: differs")
    ai, bi = a.get("items", {}), b.get("items", {})
    for name in sorted(set(ai) | set(bi)):
        if name not in ai:
            out.append(f"item {name}: only in the runtime table")
        elif name not in bi:
            out.append(f"item {name}: only in the tool table")
        elif ai[name] != bi[name]:
            out.append(f"item {name}: rules differ")
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    src, dst = load(SRC), load(DST)
    problems = diff(src, dst)
    if a.check:
        if problems:
            print("anchor tables diverge:")
            for p in problems:
                print("  " + p)
            sys.exit(1)
        print(f"anchor tables agree ({len(src['items'])} items)")
        return
    if not problems:
        print(f"anchor tables already agree ({len(src['items'])} items)")
        return
    # the runtime table keeps its own _comment; everything else comes from the source
    dst = dict(src, _comment=dst.get("_comment", src.get("_comment", "")))
    with open(DST, "w", encoding="utf-8") as f:
        json.dump(dst, f, indent=1, ensure_ascii=False)
    print(f"rewrote {DST} from the tool table ({len(src['items'])} items)")
    for p in problems:
        print("  fixed: " + p)


if __name__ == "__main__":
    main()
