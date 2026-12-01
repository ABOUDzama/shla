#!/usr/bin/env bash
# Run the live host/guest test pairs against the live Render server.
#
# Each pair is two separate test processes that find each other through a file
# in /tmp/shla_live_<abbr>. They only pass when both run at the same time, so
# they must be launched together with --concurrency=2. Running a host file on
# its own always fails with "guest never joined".
#
# Usage:
#   tool/live_pairs.sh                # every pair, one after another
#   tool/live_pairs.sh mt rq xo       # only these abbreviations
#
# Progress and results go to /tmp/live_pairs.log; the last line is a summary.

set -u
cd "$(dirname "$0")/.." || exit 1
export PATH="/home/sandbox/sdk/flutter/bin:$PATH"

LOG=/tmp/live_pairs.log
: > "$LOG"

if [ "$#" -gt 0 ]; then
  pairs=("$@")
else
  pairs=($(ls test/e2e_live/ | grep '^host_' |
    sed 's/^host_//;s/_live_test.dart//' | tr '\n' ' '))
fi

pass=0
fail=0
failed=()

for abbr in "${pairs[@]}"; do
  rm -rf "/tmp/shla_live_$abbr"
  echo "=== PAIR $abbr $(date +%H:%M:%S)" >> "$LOG"
  if timeout 360 flutter test --concurrency=2 \
      "test/e2e_live/host_${abbr}_live_test.dart" \
      "test/e2e_live/guest_${abbr}_live_test.dart" >> "$LOG" 2>&1; then
    echo "PAIR $abbr PASS" >> "$LOG"
    pass=$((pass + 1))
  else
    echo "PAIR $abbr FAIL" >> "$LOG"
    fail=$((fail + 1))
    failed+=("$abbr")
  fi
done

echo "LIVE PAIRS: pass=$pass fail=$fail failed=${failed[*]:-none}" | tee -a "$LOG"
