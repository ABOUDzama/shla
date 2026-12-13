#!/bin/bash
# Record a continuous video of a harness screen while the page is scrolled,
# so a scroll-time glitch is visible in motion instead of inferred from stills.
#   bash tool/record_scroll.sh "http://localhost:8099/?s=home&skin=plume&outfit=cap" out.mp4 [wait_s] [rec_s]
set -u
URL=$1; OUT=$2; WAIT=${3:-18}; REC=${4:-14}
cd "$(dirname "$0")/.." || exit 1
[ -f build/web/main.dart.js ] || { echo "NO BUNDLE" >&2; exit 1; }
PROFILE=/tmp/chromeprof_rec
rm -rf "$PROFILE"
cd build/web || exit 1
python3 -m http.server 8099 >/tmp/http_rec.log 2>&1 & HTTP=$!
Xvfb :98 -screen 0 820x2000x24 >/tmp/xvfb_rec.log 2>&1 & XV=$!
sleep 2
DISPLAY=:98 google-chrome --no-sandbox --disable-gpu --disable-dev-shm-usage --test-type --no-first-run --no-default-browser-check --disable-session-crashed-bubble --password-store=basic --force-device-scale-factor=2 --user-data-dir=$PROFILE --window-position=0,0 --window-size=390,900 --app="$URL" >/tmp/chrome_rec.log 2>&1 & CH=$!
sleep "$WAIT"
DISPLAY=:98 xdotool mousemove 195 450
DISPLAY=:98 ffmpeg -y -loglevel error -f x11grab -draw_mouse 0 -framerate 15 -video_size 780x1800 -i :98.0+0,0 -t "$REC" -vf "scale=390:-2" -c:v libx264 -preset veryfast -pix_fmt yuv420p "$OUT" &
FF=$!
sleep 1.5
END=$((SECONDS+REC-2))
while [ $SECONDS -lt $END ]; do
  DISPLAY=:98 xdotool click 5 2>/dev/null
  sleep 0.18
  DISPLAY=:98 xdotool click 5 2>/dev/null
  sleep 0.18
  DISPLAY=:98 xdotool click 5 2>/dev/null
  sleep 0.4
done
wait $FF
kill $CH 2>/dev/null; kill $XV 2>/dev/null; kill $HTTP 2>/dev/null
ls -l "$OUT"
