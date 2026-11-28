#!/bin/bash
# Review screenshots of S5 Tools, S6 Settings and S7 Setup from the real app (demo data, no CLI calls to workers).
# Usage: tools/capture-t6.sh <out-dir> <light|dark> <en|id>   Files: S5-diff, S5-installed, S6-settings, S7-<step>, …-<mode>-<lang>.png
# Needs cua-driver (Screen Recording + Accessibility) and build/Sidekick.app.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=${1:?out-dir}; MODE=${2:?light|dark}; LANG_=${3:?en|id}
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
APP=build/Sidekick.app
pid() { pgrep -f "$APP/Contents/MacOS"; }
start() {  # start <extra args…>
  pkill -f "$APP/Contents/MacOS" || true; sleep 0.5
  defaults delete io.github.sidekick "NSWindow Frame main-AppWindow-1" 2>/dev/null || true
  open -n "$APP" --args -appearance "$MODE" -AppleLanguages "($LANG_)" -demo 3w-normal "$@"; sleep 4
}
shot() {  # shot <name>: the app window, made key first so prominent buttons show their real colour (DBD §4 R-2)
  osascript -e "tell application \"System Events\" to set frontmost of (first process whose unix id is $(pid)) to true" >/dev/null
  sleep 0.8
  python3 tools/ax.py "$(pid)" '*' shot "$OUT/$1-$MODE-$LANG_.png" >/dev/null
}
ax() { python3 tools/ax.py "$(pid)" '*' "$@" >/dev/null; }

start -open alat; sleep 1; shot S5-diff
ax press '#6'; sleep 5; shot S5-installed     # first button after the sidebar rows = Install n on <worker>
start -open pengaturan; shot S6-settings
for s in role workers data ports done; do start -open setup -setupStep $s; sleep 1.5; shot S7-$s; done
# review T6 states (design review T6 A-1, A-2, A-4, B-5): login switch off, failed ssh test, done before save, released worker.
# Elements by index, labels differ per language: S6 #7 = login switch; S7 #8/#9 = VPN alias + its Test; S5 #8 = Mac Studio segment.
start -open pengaturan; ax press '#7'; sleep 0.8; shot S6-login-off
start -open setup -setupStep workers; sleep 1.5; ax type '#8' air-vpn; ax press '#9'; sleep 2; shot S7-workers-failed
start -open setup -setupStep done; sleep 2; shot S7-done-unsaved
pkill -f "$APP/Contents/MacOS" || true; sleep 0.5
open -n "$APP" --args -appearance "$MODE" -AppleLanguages "($LANG_)" -demo 3w-masalah -open alat; sleep 5
ax press '#8'; sleep 1; shot S5-released
pkill -f "$APP/Contents/MacOS" || true
ls "$OUT" | grep -c -- "-$MODE-$LANG_.png"
