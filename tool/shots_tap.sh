#!/bin/bash
# تصوير «جوه اللعب»: بيفتح اللعبة، ولو ظهرت شاشة «مين هيلعب؟» بيختار أول لاعب
# وبعدها «ابدأ اللعبة»، وبعدها خيار «لاعب واحد» لو اللعبة بتسأل عدد اللاعبين.
#   bash tool/shots_tap.sh <from> <to>
set -u
FROM=${1:-0}; TO=${2:-99}
BUNDLE=$(cd "$(dirname "$0")/.." && pwd)/build/web
OUT=${OUT:-/tmp/tap}; PORT=${PORT:-8300}; DISP=${DISP:-200}
mkdir -p "$OUT"
killall -9 chrome 2>/dev/null; killall -9 Xvfb 2>/dev/null; sleep 1
rm -f /tmp/.X${DISP}-lock /tmp/.X11-unix/X${DISP}
cd "$BUNDLE" || exit 1
python3 -m http.server "$PORT" >/tmp/http_tap.log 2>&1 & HTTP=$!
Xvfb ":$DISP" -screen 0 820x1900x24 >/tmp/xvfb_tap.log 2>&1 & XV=$!
sleep 2
grab() { DISPLAY=":$DISP" ffmpeg -y -loglevel error -f x11grab -draw_mouse 0 \
  -video_size 780x1800 -i ":$DISP.0+0,0" -frames:v 1 -vf "scale=390:-2" "$1"; }
for i in $(seq "$FROM" "$TO"); do
  PROFILE=/tmp/cptap_$i; rm -rf "$PROFILE"
  DISPLAY=":$DISP" google-chrome --no-sandbox --disable-gpu \
    --disable-dev-shm-usage --test-type --no-first-run \
    --no-default-browser-check --disable-session-crashed-bubble \
    --password-store=basic --force-device-scale-factor=2 \
    --user-data-dir="$PROFILE" --window-position=0,0 --window-size=390,900 \
    --app="http://localhost:$PORT/?s=game&seed=1&g=$i" >/tmp/cptap_$i.log 2>&1 & CH=$!
  sleep ${WAIT:-5}
  # الدوس الصناعي مش بيوصل للتطبيق في Xvfb من غير window manager، فالمسار
  # المعتمد هو kAutoPickPlayers في شاشة اختيار اللاعبين.
  sleep ${SETTLE:-3}
  grab "$OUT/$i.png"
  echo -e "$i\t$(stat -c%s "$OUT/$i.png" 2>/dev/null || echo 0)"
  kill $CH 2>/dev/null; wait $CH 2>/dev/null; rm -rf "$PROFILE"
done
kill $XV $HTTP 2>/dev/null
