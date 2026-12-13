#!/bin/bash
# Record the three moments that prove the "wow" pass: the splash, the home
# (parallax + a tile tap that flies the cover into the game), and the win
# overlay with its confetti. Real chrome, real clicks, ffmpeg on the X server.
set -u
OUT=${1:-/tmp/wow}; mkdir -p "$OUT"
cd "$(dirname "$0")/../build/web" || exit 1
killall -9 -x chrome 2>/dev/null; killall -9 -x Xvfb 2>/dev/null; sleep 1
rm -f /tmp/.X115-lock /tmp/.X11-unix/X115 2>/dev/null
python3 -m http.server 8111 >/tmp/http_wow.log 2>&1 & HTTP=$!
Xvfb :115 -screen 0 820x1900x24 >/tmp/xvfb_wow.log 2>&1 & XV=$!
sleep 2

take () { # name url wait rec
  local NAME=$1 URL=$2 WAIT=$3 REC=$4
  local PROF=/tmp/cp_wow_$NAME; rm -rf "$PROF"
  DISPLAY=:115 google-chrome --no-sandbox --disable-gpu --disable-dev-shm-usage \
    --test-type --no-first-run --no-default-browser-check \
    --disable-session-crashed-bubble --password-store=basic \
    --force-device-scale-factor=2 --user-data-dir="$PROF" \
    --window-position=0,0 --window-size=390,900 --app="$URL" \
    >/tmp/chrome_wow_$NAME.log 2>&1 & local CH=$!
  sleep "$WAIT"
  DISPLAY=:115 xdotool mousemove 390 600
  DISPLAY=:115 ffmpeg -y -loglevel error -f x11grab -draw_mouse 1 -framerate 20 \
    -video_size 780x1800 -i :115.0+0,0 -t "$REC" -vf "scale=390:-2" \
    -c:v libx264 -preset veryfast -pix_fmt yuv420p "$OUT/$NAME.mp4" &
  local FF=$!
  sleep 1.0
  case "$NAME" in
    home)
      # بارالاكس: سكرول لتحت وطلع
      for i in $(seq 1 6); do DISPLAY=:115 xdotool click 5; sleep 0.06; done
      sleep 0.5
      for i in $(seq 1 6); do DISPLAY=:115 xdotool click 4; sleep 0.06; done
      sleep 0.6
      # دوسة على أول تايل لعبة: الغلاف بيطير لجوه اللعبة (Hero)
      # أول دوسة بتاخد الفوكس للويندو، فبنعملها على الهيدر وبعدها الدوسة
      # الحقيقية على التايل.
      DISPLAY=:115 xdotool mousemove 390 80 click 1
      sleep 0.5
      DISPLAY=:115 xdotool mousemove 220 1240
      sleep 0.6
      DISPLAY=:115 xdotool click 1
      sleep 3.2
      ;;
  esac
  wait $FF
  kill $CH 2>/dev/null; sleep 1
}

take splash "http://localhost:8111/?s=splash" 9 5
take home   "http://localhost:8111/?s=home-mascot" 11 14
take win    "http://localhost:8111/?s=result" 1 10
kill $XV $HTTP 2>/dev/null
wait 2>/dev/null
ls -l "$OUT"/*.mp4 | awk '{print $5, $9}'
