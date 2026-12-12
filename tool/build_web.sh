#!/bin/bash
# Build the web bundle and prove every declared asset actually landed in it.
# A skin folder listed as a directory once bundled only its two top-level json
# files, dropped rig/, and the app silently fell back to the blue bird. A build
# that succeeds is not proof an asset shipped, so this refuses to finish quiet.
set -u
cd "$(dirname "$0")/.." || exit 1
export PATH=/home/sandbox/sdk/flutter/bin:$PATH
TARGET=${1:-lib/shot_harness.dart}
flutter build web --release -t "$TARGET" --no-wasm-dry-run || exit 1
python3 tool/check_assets.py || {
  echo "ASSET CHECK FAILED - the bundle is missing declared assets" >&2
  exit 1
}
echo "asset check passed"
# two anchor tables are read by different things; a drift between them means the
# matrix measures placements the app does not use, or the placer moves an item
# back onto a landmark that was already corrected.
python3 tool/registry_check.py || {
  echo "REGISTRY CHECK FAILED - the app lists an outfit that is not fully wired" >&2
  exit 1
}
python3 tool/bird_check.py || {
  echo "BIRD CHECK FAILED - a bird's rest pose no longer matches the artist's art" >&2
  exit 1
}
python3 tool/sync_landmarks.py --check || {
  echo "LANDMARKS DIVERGE - run python3 tool/sync_landmarks.py" >&2
  exit 1
}
python3 tool/sync_anchors.py --check || {
  echo "ANCHOR TABLES DIVERGE - run python3 tool/sync_anchors.py" >&2
  exit 1
}
