#!/bin/bash
# B-22 check on the real app: a new heavy-work name is announced once, a number change is not.
# tools/check-b22-announce.sh <out.log>  (needs Accessibility permission for the shell; ~2 min per language)
set -uo pipefail
cd "$(dirname "$0")/.."
OUT=${1:?out.log}; : > "$OUT"
AX=${TMPDIR:-/tmp}/axannounce; swiftc -O -o "$AX" tools/axannounce.swift || exit 1
F=${TMPDIR:-/tmp}/b22-board.json; B=tools/v14/board-3w.json
NODE='{"name":"node","cpuPct":%s,"since":"2026-12-07T14:05:00+08:00","pgid":4122}'
for L in en id; do
  jq '.machines[0].heavy=[.machines[0].heavy[0]]' "$B" > "$F"
  pkill -f build/Sidekick.app/Contents/MacOS; sleep 0.5
  build/Sidekick.app/Contents/MacOS/Sidekick -AppleLanguages "($L)" -AppleLocale "$([ $L = id ] && echo id_ID || echo en_US)" \
    -demo v14 -open papan -demoBoardFile "$F" > /dev/null 2>&1 &
  APP=$!; sleep 10   # first board read must land before step 1
  echo "== $L pid $APP: first read = swift-frontend only (no announcement expected)" >> "$OUT"
  "$AX" "$APP" 130 >> "$OUT" & AXP=$!
  sleep 2; echo "$(date +%T) step 1: node added (new name, two process groups 4122 + 4200), swift-frontend 120 -> 150" >> "$OUT"
  jq ".machines[0].heavy = [.machines[0].heavy[0] | .cpuPct=150, $(printf "$NODE" 180), $(printf "$NODE" 170 | sed s/4122/4200/)]" "$B" > "$F"
  sleep 63; echo "$(date +%T) step 2: numbers only, node 180 -> 240" >> "$OUT"
  jq ".machines[0].heavy = [.machines[0].heavy[0] | .cpuPct=150, $(printf "$NODE" 240), $(printf "$NODE" 170 | sed s/4122/4200/)]" "$B" > "$F"
  sleep 63; kill -0 $APP 2>/dev/null && echo "app $APP still running at the end" >> "$OUT" || echo "app $APP EXITED early" >> "$OUT"
  kill $APP 2>/dev/null; wait $AXP 2>/dev/null
done
n=$(grep -c ANNOUNCE "$OUT")
echo "announcements: $n (expected 2: one per language, at step 1)" >> "$OUT"; cat "$OUT"; [ "$n" = 2 ]
