#!/bin/bash
# S3 Overview at a fixed window width: tools/capture-s3.sh <out-dir> <width> [scene...]   (default 1w-normal 3w-normal worker)
# Every mode × lang. Width is set after launch through System Events, height kept. Files: S3-<scene>-<mode>-<lang>-<width>.png
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=${1:?out-dir}; W=${2:?width}; shift 2; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
APP=build/Sidekick.app
. tools/shot.sh
pid() { pgrep -f "$APP/Contents/MacOS"; }
for sc in ${@:-1w-normal 3w-normal worker}; do for MODE in light dark; do for LANG_ in en id; do
  pkill -f "$APP/Contents/MacOS" || true; sleep 0.5
  defaults delete io.github.sidekick "NSWindow Frame main-AppWindow-1" 2>/dev/null || true
  open -n "$APP" --args -appearance "$MODE" -AppleLanguages "($LANG_)" -demo "$sc" -open ringkasan; sleep 4
  osascript -e "tell application \"System Events\" to tell (first process whose unix id is $(pid))
    set frontmost to true
    set {h} to {item 2 of (get size of window 1)}
    set size of window 1 to {$W, h}
  end tell" >/dev/null; sleep 1
  wid=$(cua-driver call list_windows "{\"pid\":$(pid)}" | python3 -c "import json,sys;w=[w for w in json.load(sys.stdin)['windows'] if w['bounds']['width']>500];print(w[0]['window_id'] if w else '')")
  [ -n "$wid" ] || { echo "window did not open" >&2; exit 1; }
  shot "$wid" "$OUT/S3-$sc-$MODE-$LANG_-$W.png"
done; done; done
pkill -f "$APP/Contents/MacOS" || true
ls "$OUT" | grep -c "\-$W.png"
