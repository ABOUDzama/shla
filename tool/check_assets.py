#!/usr/bin/env python3
"""Fail loudly if a declared asset never landed in the built bundle.

Why this exists: a skin folder listed in pubspec as a directory bundled only its
two top-level json files, silently dropped rig/, and the app fell back to the
blue bird with no error anywhere. A build that succeeds is not proof an asset
shipped, so this compares the declaration against build/web.

    python3 tool/check_assets.py            # exit 1 if anything is missing
"""
import os, sys, glob
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = os.path.join(ROOT, "build/web/assets")

lines = open(os.path.join(ROOT, "pubspec.yaml"), encoding="utf-8").read().splitlines()
declared, inside = [], False
for ln in lines:
    s = ln.strip()
    if s.startswith("assets:"):
        inside = True
        continue
    if inside:
        if s.startswith("- "):
            declared.append(s[2:].strip())
        elif s and not s.startswith("#"):
            break

if not os.path.isdir(BUILD):
    print("no build/web/assets - build first"); sys.exit(1)

missing, dirs, subdirs = [], [], []
for d in declared:
    if d.endswith("/"):
        # Flutter's directory entry bundles the files directly inside it, NOT
        # its subdirectories. So check the bundle file by file, and flag any
        # subdirectory as files that will silently not ship.
        dirs.append(d)
        for f in sorted(glob.glob(os.path.join(ROOT, d, "*"))):
            if os.path.isdir(f):
                n = len(glob.glob(os.path.join(f, "**", "*"), recursive=True))
                subdirs.append((d, os.path.basename(f), n))
                continue
            rel = os.path.join(d, os.path.basename(f))
            if not os.path.exists(os.path.join(BUILD, rel)):
                missing.append(rel)
    elif not os.path.exists(os.path.join(BUILD, d)):
        missing.append(d)

print(f"declared {len(declared)} assets, {len(dirs)} directory entries, "
      f"{len(missing)} missing from the bundle")
for m in missing[:40]:
    print("  MISSING", m)
for d, name, n in subdirs:
    print(f"  SUBDIR not covered by a directory entry: {d}{name}/ ({n} paths)")
sys.exit(1 if missing else 0)
