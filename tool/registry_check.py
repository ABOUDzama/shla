#!/usr/bin/env python3
"""Check the app's outfit registry against what is actually on disk and in the build.

The registry (lib/mascot/outfit_registry.dart) is the list the app draws. The
anchor table, the asset folders and pubspec are three other places that have to
agree with it, and nothing used to check: an item could be in the registry with
no layer, or have a layer the build never bundled, and the only symptom was a
blank tile. The outfit matrix had the same problem from the other side - it
built its list from the anchor table, so it could test items the app cannot show
and miss items the app can.

    python3 tool/registry_check.py            # exit 1 on any mismatch
    python3 tool/registry_check.py --ids      # print the registry ids, one per line
"""
from __future__ import annotations
import argparse, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
DART = os.path.join(ROOT, "lib/mascot/outfit_registry.dart")
OUT = os.path.join(ROOT, "assets/mascot_skins/outfits")
PUBSPEC = os.path.join(ROOT, "pubspec.yaml")

ID_RE = re.compile(r"Outfit\(\s*'([A-Za-z0-9_]+)'")


def registry_ids():
    with open(DART, encoding="utf-8") as f:
        src = f.read()
    seen, out = set(), []
    for m in ID_RE.finditer(src):
        if m.group(1) not in seen:
            seen.add(m.group(1))
            out.append(m.group(1))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ids", action="store_true")
    a = ap.parse_args()
    ids = registry_ids()
    if a.ids:
        print("\n".join(ids))
        return
    with open(os.path.join(OUT, "anchors.json"), encoding="utf-8") as f:
        rules = json.load(f)["items"]
    with open(PUBSPEC, encoding="utf-8") as f:
        pub = f.read()
    problems = []
    for oid in ids:
        d = os.path.join(OUT, oid)
        if not os.path.isfile(os.path.join(d, "layer.webp")):
            problems.append(f"{oid}: in the registry, no layer.webp")
        if not os.path.isfile(os.path.join(d, "icon.webp")):
            problems.append(f"{oid}: in the registry, no icon.webp")
        if oid not in rules:
            problems.append(f"{oid}: in the registry, no rule in the anchor table")
        for asset in ("icon.webp", "layer.webp"):
            line = f"    - assets/mascot_skins/outfits/{oid}/{asset}"
            if line not in pub:
                problems.append(f"{oid}: {asset} not listed in pubspec.yaml")
    for oid in rules:
        if oid not in ids:
            problems.append(f"{oid}: has a rule but is not in the registry")
    if problems:
        print("registry check failed:")
        for p in problems:
            print("  " + p)
        sys.exit(1)
    print(f"registry check passed ({len(ids)} outfits, layer + icon + rule + pubspec)")


if __name__ == "__main__":
    main()
