#!/usr/bin/env bash
# Live host+guest pass for the new online games against the live Render server.
#
# Each game runs as one host process plus N-1 guest processes, all started
# together with --concurrency=N+1. They find each other through files in
# /tmp/shla_live_<abbr>. A host file on its own always fails with
# "only 1 of N players joined".
#
# Usage:
#   tool/live_pass.sh                 # every game in the list below
#   tool/live_pass.sh ludo blocade    # only these game ids
#
# Progress goes to /tmp/live_pass.log, the table to /tmp/live_pass_table.txt.

set -u
cd "$(dirname "$0")/.." || exit 1
export PATH="/home/sandbox/sdk/flutter/bin:$PATH"
export JAVA_HOME=/home/sandbox/sdk/jdk17

LOG=/tmp/live_pass.log
TABLE=/tmp/live_pass_table.txt
: > "$LOG"
: > "$TABLE"

# game-id:player-count (server ids, same as room_screen)
ALL=(
  never_have_i:2 proverb:2 who_said:2 word_story:2 travel_bag:2 password:2
  bluff:2 ai_real:2 ghost_word:3 pair_quiz:2 wink_murder:2 three_rounds:2
  fake_artist:2 reactor_quiz:2 love_letter:2 ludo:2 blocade:4
)

if [ "$#" -gt 0 ]; then
  wanted=("$@")
  games=()
  for entry in "${ALL[@]}"; do
    id="${entry%%:*}"
    for w in "${wanted[@]}"; do
      [ "$w" = "$id" ] && games+=("$entry")
    done
  done
else
  games=("${ALL[@]}")
fi

pass=0
fail=0
failed=()

for entry in "${games[@]}"; do
  id="${entry%%:*}"
  players="${entry##*:}"
  abbr="$(echo "$id" | tr -d '_')"
  rm -rf "/tmp/shla_live_$abbr"
  GAMELOG="/tmp/live_pass_$abbr.log"
  : > "$GAMELOG"
  echo "=== GAME $id players=$players $(date +%H:%M:%S)" >> "$GAMELOG"

  files=("test/e2e_live/generic_host_live_test.dart")
  for ((k = 2; k <= players; k++)); do
    files+=("test/e2e_live/generic_guest${k}_live_test.dart")
  done
  # One flutter test invocation runs host and guests together (separate
  # processes would fight over the build directory).
  if timeout 300 flutter test --concurrency=$((players + 1)) \
      --dart-define="GAME=$id" --dart-define="ABBR=$abbr" \
      --dart-define="PLAYERS=$players" "${files[@]}" >> "$GAMELOG" 2>&1; then
    ok=1
  else
    ok=0
  fi

  if [ "$ok" = "1" ]; then
    echo "PAIR $id PASS" >> "$GAMELOG"
    echo "$id PASS" >> "$TABLE"
    pass=$((pass + 1))
  else
    echo "PAIR $id FAIL" >> "$GAMELOG"
    echo "$id FAIL" >> "$TABLE"
    fail=$((fail + 1))
    failed+=("$id")
  fi
done

echo "LIVE PASS: pass=$pass fail=$fail failed=${failed[*]:-none}" | tee -a "$LOG" | tee -a "$TABLE"
