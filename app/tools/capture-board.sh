#!/bin/bash
# Review screenshots of the real app's S8 Board tab with the design data: tools/capture-board.sh <out-dir> [light|dark ...] [en|id ...]
# BOARD=stopped|empty picks the background-report-off or all-empty demo board (file S8-board-<BOARD>-...).
# Needs cua-driver (Screen Recording) and build/Sidekick.app. Files: S8-board-<mode>-<lang>.png
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=${1:?out-dir}; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
APP=build/Sidekick.app
. tools/shot.sh
pid() { pgrep -f "$APP/Contents/MacOS"; }
for MODE in ${2:-light dark}; do for LANG_ in ${3:-en id}; do
  pkill -f "$APP/Contents/MacOS" || true; sleep 0.5
  defaults delete io.github.sidekick "NSWindow Frame main-AppWindow-1" 2>/dev/null || true
  open -n "$APP" --args -appearance "$MODE" -AppleLanguages "($LANG_)" -demo 3w-normal ${BOARD:+-demoBoard $BOARD} -open papan; sleep 4
  osascript -e "tell application \"System Events\" to set frontmost of (first process whose unix id is $(pid)) to true" >/dev/null; sleep 0.8
  wid=$(cua-driver call list_windows "{\"pid\":$(pid)}" | python3 -c "import json,sys;w=[w for w in json.load(sys.stdin)['windows'] if w['bounds']['width']>500];print(w[0]['window_id'] if w else '')")
  [ -n "$wid" ] || { echo "window did not open" >&2; exit 1; }
  shot "$wid" "$OUT/S8-board-${BOARD:+$BOARD-}$MODE-$LANG_.png"
done; done
pkill -f "$APP/Contents/MacOS" || true
ls "$OUT"
