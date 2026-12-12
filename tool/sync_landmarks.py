#!/usr/bin/env python3
"""One landmarks source, generated copies, and a check that fails on drift.

Every skin carries its own assets/mascot_skins/<skin>/rig/frames/landmarks.json.
They are the same body: violet, honey and rose are whole forms of the base (the
base's own frames recoloured) and ramadan, winter and ember are palette forms of
the same shape. So every copy must agree with the base's.

It did not. The belt's waist anchor was added to the table, the generator only
knew about four skins, and the other three kept a stale copy with no waist key
at all - so the belt's anchor resolved to nothing and the belt stopped following
the body, silently, behind a passing build and a passing matrix.

    python3 tool/sync_landmarks.py          # copy the base over the others
    python3 tool/sync_landmarks.py --check  # exit 1 and name every difference
"""
from __future__ import annotations
import glob, json, os, shutil, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(ROOT, "assets/mascot_rig/frames/landmarks.json")


def copies():
    out = []
    for p in sorted(glob.glob(os.path.join(ROOT, "assets/mascot_skins/*/rig/frames/landmarks.json"))):
        out.append(p)
    return out


def main():
    check = "--check" in sys.argv
    base = json.load(open(BASE, encoding="utf-8"))
    bad = []
    for p in copies():
        skin = p.split(os.sep)[-4]
        cur = json.load(open(p, encoding="utf-8"))
        diffs = []
        for frame, m in base.items():
            if frame not in cur:
                diffs.append(frame + " missing")
                continue
            for k, v in m.items():
                if k not in cur[frame]:
                    diffs.append("%s.%s missing" % (frame, k))
                elif cur[frame][k] != v:
                    diffs.append("%s.%s %s != %s" % (frame, k, cur[frame][k], v))
        for frame in cur:
            if frame in base:
                continue
            # a skin may carry a frame the base does not (winter has a no-crest
            # idle), but only if that frame's art is really there
            rig = os.path.dirname(p)
            alt = os.path.join(os.path.dirname(rig), "frames_nocrest", frame + ".png")
            if not (os.path.exists(os.path.join(rig, frame + ".png")) or os.path.exists(alt)):
                diffs.append(frame + " extra")
        if diffs:
            bad.append((skin, diffs))
            if not check:
                shutil.copyfile(BASE, p)
    if check:
        if bad:
            for skin, diffs in bad:
                print("  DIVERGES %s: %d differences, first: %s" % (skin, len(diffs), diffs[0]))
            print("LANDMARKS DIVERGE - run python3 tool/sync_landmarks.py")
            return 1
        print("landmarks agree (%d copies)" % len(copies()))
        return 0
    print("landmarks synced (%d copies)" % len(copies()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
