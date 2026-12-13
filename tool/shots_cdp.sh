#!/bin/bash
# تصوير سريع بجلسة كروم واحدة: بيفتح تاب جديد لكل لعبة عبر remote debugging
# بدل ما يشغّل كروم من الأول كل مرة.  bash tool/shots_cdp.sh <from> <to> [wait]
set -u
FROM=${1:-0}; TO=${2:-99}; W=${3:-6}
BUNDLE=$(cd "$(dirname "$0")/.." && pwd)/build/web
OUT=${OUT:-/tmp/shots_cdp}; PORT=${PORT:-8230}; DISP=${DISP:-190}; DBG=${DBG:-9230}
mkdir -p "$OUT"
killall -9 chrome 2>/dev/null; killall -9 Xvfb 2>/dev/null; sleep 1
rm -f /tmp/.X${DISP}-lock /tmp/.X11-unix/X${DISP}
cd "$BUNDLE" || exit 1
python3 -m http.server "$PORT" >/tmp/http_cdp.log 2>&1 & HTTP=$!
Xvfb ":$DISP" -screen 0 820x1900x24 >/tmp/xvfb_cdp.log 2>&1 & XV=$!
sleep 2
DISPLAY=":$DISP" google-chrome --no-sandbox --disable-gpu --disable-dev-shm-usage \
  --test-type --no-first-run --no-default-browser-check --password-store=basic \
  --disable-session-crashed-bubble --remote-debugging-port=$DBG \
  --remote-allow-origins='*' --force-device-scale-factor=2 \
  --user-data-dir=/tmp/cpcdp --window-position=0,0 --window-size=390,900 \
  "about:blank" >/tmp/chrome_cdp.log 2>&1 & CH=$!
sleep 4
for i in $(seq "$FROM" "$TO"); do
  TAB=$(curl -s -X PUT "http://127.0.0.1:$DBG/json/new?http://localhost:$PORT/%3Fs=game%26g=$i" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("id",""))' 2>/dev/null)
  sleep "$W"
  DISPLAY=":$DISP" ffmpeg -y -loglevel error -f x11grab -draw_mouse 0 \
    -video_size 780x1800 -i ":$DISP.0+0,0" -frames:v 1 -vf "scale=390:-2" "$OUT/$i.png"
  echo -e "$i\t$(stat -c%s "$OUT/$i.png" 2>/dev/null || echo 0)"
  [ -n "$TAB" ] && curl -s "http://127.0.0.1:$DBG/json/close/$TAB" >/dev/null
  sleep 0.4
done
kill $CH $XV $HTTP 2>/dev/null
