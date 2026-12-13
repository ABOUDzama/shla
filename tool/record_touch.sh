#!/bin/bash
# Record a real touch session on the mascot: tap, triple tap, grab and drag,
# release. Chrome runs in Xvfb at 390x900 logical (scale 2), the harness puts
# the mascot at a fixed spot, and xdotool does the touches while ffmpeg records
# the screen. No mock: the taps land on the widget the phone runs.
#   bash tool/record_touch.sh out.mp4 [wait_s] [rec_s]
set -u
OUT=$1; WAIT=${2:-34}; REC=${3:-16}
cd "$(dirname "$0")/.." || exit 1
[ -f build/web/main.dart.js ] || { echo "NO BUNDLE" >&2; exit 1; }
PROFILE=/tmp/chromeprof_touch
rm -rf "$PROFILE"
cd build/web || exit 1
python3 -m http.server 8099 >/tmp/http_touch.log 2>&1 & HTTP=$!
Xvfb :97 -screen 0 820x2000x24 >/tmp/xvfb_touch.log 2>&1 & XV=$!
sleep 2
DISPLAY=:97 google-chrome --no-sandbox --disable-gpu --disable-dev-shm-usage \
  --test-type --no-first-run --no-default-browser-check \
  --disable-session-crashed-bubble --password-store=basic \
  --force-device-scale-factor=2 --user-data-dir=$PROFILE \
  --window-position=0,0 --window-size=390,900 \
  --app="http://localhost:8099/" >/tmp/chrome_touch.log 2>&1 & CH=$!
sleep "$WAIT"
DISPLAY=:97 xdotool mousemove 300 640
DISPLAY=:97 ffmpeg -y -loglevel error -f x11grab -draw_mouse 1 -framerate 15 \
  -video_size 780x1800 -i :97.0+0,0 -t "$REC" \
  -vf "scale=390:-2" -c:v libx264 -preset veryfast -pix_fmt yuv420p "$OUT" &
FF=$!
sleep 1.2
# ١) دوسة واحدة = ضربة
DISPLAY=:97 xdotool mousemove 300 640 click 1
sleep 1.4
# ٢) تلات دوسات سريعة = دوخة
DISPLAY=:97 xdotool click 1 click 1 click 1
sleep 2.4
# ٣) مسك وسحب: long press الأول (ده اللي بيمسك)، وبعدها ينزل مع الإصبع
DISPLAY=:97 xdotool mousedown 1
sleep 0.8
for i in $(seq 1 14); do
  DISPLAY=:97 xdotool mousemove_relative -- 0 12
  sleep 0.09
done
sleep 0.6
# ٤) إفلات: ينزل ويرتد
DISPLAY=:97 xdotool mouseup 1
sleep 3.0
wait $FF
kill $CH $XV $HTTP 2>/dev/null
wait 2>/dev/null
ls -l "$OUT" 2>/dev/null || echo "NO OUTPUT"
