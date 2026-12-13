#!/bin/bash
# لقطة حقيقية من جوه كل لعبة: بيفتح الملعب من الهارنس (?s=game&g=N، والإنترو
# بيدوس ابدأ لوحده) وبيسيب اللعبة تلعب ثانية، وبعدها بياخد فريم واحد.
#   bash tool/capture_intro_shots.sh <start> <end>
set -u
FROM=${1:-0}; TO=${2:-99}
BUNDLE=$(cd "$(dirname "$0")/.." && pwd)/build/web
OUT=${OUT:-/tmp/shots}
PORT=${PORT:-8200}; DISP=${DISP:-160}
mkdir -p "$OUT"
killall -9 chrome 2>/dev/null; killall -9 Xvfb 2>/dev/null; sleep 1
cd "$BUNDLE" || exit 1
python3 -m http.server "$PORT" >/tmp/http_shots.log 2>&1 & HTTP=$!
Xvfb ":$DISP" -screen 0 820x1900x24 >/tmp/xvfb_shots.log 2>&1 & XV=$!
sleep 2
for i in $(seq "$FROM" "$TO"); do
  PROFILE=/tmp/cpshot_shared
  DISPLAY=":$DISP" google-chrome --no-sandbox --disable-gpu \
    --disable-dev-shm-usage --test-type --no-first-run \
    --no-default-browser-check --disable-session-crashed-bubble \
    --password-store=basic --force-device-scale-factor=2 \
    --user-data-dir="$PROFILE" --window-position=0,0 --window-size=390,900 \
    --app="http://localhost:$PORT/?s=game&g=$i" >/tmp/cpshot_$i.log 2>&1 & CH=$!
  sleep ${WAIT:-4}
  DISPLAY=":$DISP" ffmpeg -y -loglevel error -f x11grab -draw_mouse 0 \
    -video_size 780x1800 -i ":$DISP.0+0,0" -frames:v 1 \
    -vf "scale=390:-2" "$OUT/$i.png" 2>/dev/null
  SZ=$(stat -c%s "$OUT/$i.png" 2>/dev/null || echo 0)
  echo -e "$i\t$SZ"
  kill $CH 2>/dev/null; wait $CH 2>/dev/null
done
kill $XV $HTTP 2>/dev/null
