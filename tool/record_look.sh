#!/bin/bash
# Record the same short interaction on each main screen of one bundle, so two
# builds can be put side by side as before/after. Real chrome, real xdotool
# input, ffmpeg on the X server: nothing here is a mock.
#   bash tool/record_look.sh <bundle_dir> <port> <display> <outdir>
set -u
BUNDLE=$1; PORT=$2; DISP=$3; OUT=$4
mkdir -p "$OUT"
killall -9 chrome 2>/dev/null; killall -9 Xvfb 2>/dev/null; sleep 1
cd "$BUNDLE" || exit 1
python3 -m http.server "$PORT" >/tmp/http_$PORT.log 2>&1 & HTTP=$!
Xvfb ":$DISP" -screen 0 820x1900x24 >/tmp/xvfb_$DISP.log 2>&1 & XV=$!
sleep 2
for SPEC in ${SCREENS:-home-mascot packs store profile intro arcade}; do
  S=${SPEC%%:*}
  NAME=${SPEC##*:}
  PROFILE=/tmp/chromeprof_${DISP}_$NAME
  rm -rf "$PROFILE"
  DISPLAY=":$DISP" google-chrome --no-sandbox --disable-gpu \
    --disable-dev-shm-usage --test-type --no-first-run \
    --no-default-browser-check --disable-session-crashed-bubble \
    --password-store=basic --force-device-scale-factor=2 \
    --user-data-dir="$PROFILE" --window-position=0,0 --window-size=390,900 \
    --app="http://localhost:$PORT/?s=$S" >/tmp/chrome_${DISP}_$NAME.log 2>&1 & CH=$!
  sleep ${WAIT:-9}
  DISPLAY=":$DISP" ffmpeg -y -loglevel error -f x11grab -draw_mouse 0 \
    -framerate 20 -video_size 780x1800 -i ":$DISP.0+0,0" -t ${REC:-9} \
    -vf "scale=390:-2" -c:v libx264 -preset veryfast -pix_fmt yuv420p \
    "$OUT/$NAME.mp4" &
  FF=$!
  sleep 1.2
  # سكرول لتحت وطلع، عشان دخول الأقسام والطير يبانوا في الحركة
  DISPLAY=":$DISP" xdotool mousemove 195 620
  for i in $(seq 1 10); do
    DISPLAY=":$DISP" xdotool click 5; sleep 0.07
  done
  sleep 0.7
  for i in $(seq 1 10); do
    DISPLAY=":$DISP" xdotool click 4; sleep 0.07
  done
  sleep ${TAPSLEEP:-0.6}
  if [ "${TAP:-0}" = "1" ]; then
    # دوسة على الزرار الكبير: بتورّي رد الفعل والانتقال، وبعدها رجوع
    DISPLAY=":$DISP" xdotool mousemove 195 328 click 1
    sleep 2.4
    DISPLAY=":$DISP" xdotool mousemove 26 30 click 1
    sleep 2.0
  fi
  wait $FF
  kill $CH 2>/dev/null; sleep 1
done
kill $XV $HTTP 2>/dev/null
wait 2>/dev/null
ls -l "$OUT"/*.mp4 | awk '{print $5, $9}'
