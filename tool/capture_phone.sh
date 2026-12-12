#!/bin/bash
# Capture the app as it actually is, and refuse to look at a stale bundle.
#
# The harness serves build/web and drives chrome against it. Two traps, both paid
# for tonight:
#   1. chrome keeps the flutter service worker in a reused profile, so a rebuilt
#      bundle is served stale and a real fix looks like a no-op.
#   2. a capture of an old bundle confirms whatever you already believe.
# So: clear the profile, and fail before capturing if build/web is older than any
# source file it was built from. Print the bundle's hash into the log so the
# capture can be tied to the build it came from.
#
#   bash tool/capture_phone.sh "http://localhost:8099/?s=worn&skin=violet&outfit=belt" out.png [wait_s]
set -u
URL=$1; OUT=$2; WAIT=${3:-20}
cd "$(dirname "$0")/.." || exit 1
BUNDLE=build/web/main.dart.js
if [ ! -f "$BUNDLE" ]; then
  echo "NO BUNDLE - run tool/build_web.sh first" >&2; exit 1
fi
NEWER=$(find lib assets pubspec.yaml -newer "$BUNDLE" \( -name '*.dart' -o -name '*.json' -o -name '*.png' \) 2>/dev/null | head -5)
if [ -n "$NEWER" ]; then
  echo "STALE BUNDLE - these changed after $BUNDLE was built:" >&2
  echo "$NEWER" >&2
  echo "run tool/build_web.sh, then capture again" >&2
  exit 1
fi
echo "bundle $(sha1sum "$BUNDLE" | cut -c1-12) built $(date -r "$BUNDLE" '+%H:%M:%S')"
PROFILE=/tmp/chromeprof_capture
rm -rf "$PROFILE"
cd build/web || exit 1
python3 -m http.server 8099 >/tmp/http.log 2>&1 & HTTP=$!
Xvfb :99 -screen 0 820x3600x24 >/tmp/xvfb.log 2>&1 & XV=$!
sleep 2
DISPLAY=:99 google-chrome --no-sandbox --disable-gpu --disable-dev-shm-usage --test-type --no-first-run --no-default-browser-check --disable-session-crashed-bubble --password-store=basic --force-device-scale-factor=2 --user-data-dir=$PROFILE --window-position=0,0 --window-size=390,1750 --app="$URL" >/tmp/chrome.log 2>&1 & CH=$!
sleep "$WAIT"
DISPLAY=:99 xdotool mousemove 800 3550 2>/dev/null
DISPLAY=:99 ffmpeg -y -loglevel error -f x11grab -draw_mouse 0 -video_size 780x3500 -i :99.0+0,0 -frames:v 1 "$OUT"
kill $CH 2>/dev/null; kill $XV 2>/dev/null; kill $HTTP 2>/dev/null; sleep 1
python3 - "$OUT" <<'PY'
import sys
from PIL import Image
import numpy as np
a = np.array(Image.open(sys.argv[1]).convert("RGB"))
ink = int((a.min(-1) < 250).sum())
print("captured %s, %d ink px" % (sys.argv[1], ink))
if ink < 5000:
    print("EMPTY CAPTURE - the app had not rendered; raise the wait", file=sys.stderr)
    sys.exit(2)
PY
