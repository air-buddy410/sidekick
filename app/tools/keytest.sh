#!/bin/bash
# Keyboard test for Release (review v3 S2-b), real key events into the open S2 panel (demo scene, no CLI calls).
# Usage: tools/keytest.sh <out-dir> [scene] [delay]   delay = seconds per key (default 0.6).
# Each sequence ends in PASS, FAIL (every key arrived, app did the wrong thing) or MISS (a key never reached the app,
# so the run says nothing about the app; rerun it). Review v3b C: cua-driver press_key only reports effect "unverifiable",
# so the app itself logs each keyDown to stderr in demo mode and this script counts them.
# Self-check of the MISS path: KEYTEST_DROP=<n> skips sending the n-th key of every run; that run must read MISS.
# Needs cua-driver (Accessibility + Screen Recording) and build/Sidekick.app.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=${1:?out-dir}; SC=${2:-1w-normal}; DELAY=${3:-0.6}; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"; pkill -f "$APP/Contents/MacOS" || true' EXIT
APP=build/Sidekick.app
swiftc -O tools/axitem.swift -o "$T/axitem"
cat > "$T/panel.swift" <<'SW'
import CoreGraphics
let pid = Int32(CommandLine.arguments[1])!
for w in (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]])
where (w[kCGWindowOwnerPID as String] as? Int32) == pid && (w[kCGWindowLayer as String] as? Int) == 101 { print(w[kCGWindowNumber as String]!); break }
SW
swiftc -O "$T/panel.swift" -o "$T/panel"
pid() { pgrep -f "$APP/Contents/MacOS"; }
nkeys() { grep -c '^key ' "$T/keys.log" || true; }
key() {  # GOT=1 when the app logged a new keyDown
  local n; n=$(nkeys); KI=$((KI + 1))
  [ "$KI" = "${KEYTEST_DROP:-0}" ] || cua-driver call press_key "{\"pid\":$(pid),\"window_id\":$WID,\"key\":\"$1\",\"delivery_mode\":\"foreground\"}" >/dev/null; sleep "$DELAY"
  if [ "$(nkeys)" -gt "$n" ]; then GOT=1; else GOT=0; fi
}
# AX value of the first worker switch (checkbox) + whether the confirm is open
ax() {
  cua-driver call get_window_state "{\"pid\":$(pid),\"window_id\":$WID,\"include_screenshot\":false}" | python3 -c '
import json,sys
d=json.load(sys.stdin); els=d.get("structuredContent",d).get("elements",[])
sw=[e for e in els if e.get("role") in ("AXCheckBox","AXSwitch","AXToggle")]
rel=[e for e in els if e.get("role")=="AXButton" and (e.get("title") or e.get("label") or "") in ("Release","Lepas")]
print("switch=%s confirm=%s" % (sw[0].get("value") if sw else "?", "open" if rel else "closed"))'
}
open_panel() {
  pkill -f "$APP/Contents/MacOS" || true; sleep 0.5; : > "$T/keys.log"
  open -n "$APP" --stderr "$T/keys.log" --args -demo "$SC" -AppleLanguages "(en)"; sleep 4
  read -r x y w h _ < <("$T/axitem" "$(pid)")
  WID=""
  for _ in 1 2 3; do
    cua-driver call click "{\"scope\":\"desktop\",\"x\":$((x + w / 2)),\"y\":$((y + h / 2))}" >/dev/null; sleep 1.5
    WID=$("$T/panel" "$(pid)"); [ -n "$WID" ] && break
  done
  [ -n "$WID" ] || { echo "panel did not open" >&2; exit 1; }
}
PASS=0; FAIL=0; MISS=0
run() {  # run <name> <switch value expected at the end: 0 released, 1 kept> <keys...>
  local name=$1 want=$2 lost="" after v; shift 2
  open_panel; KI=0
  printf '%-16s start  %s\n' "$name" "$(ax)"
  for k in "$@"; do key "$k"
    [ "$GOT" = 1 ] || lost="$lost $k"
    printf '%-16s %-6s %s%s\n' "" "$k" "$(ax)" "$([ "$GOT" = 1 ] || echo '  MISS: key did not reach the app')"
  done
  sleep 2   # demo switch takes 1.5 s
  after=$(ax)
  if [ -n "$lost" ]; then v="MISS (lost:$lost)"; MISS=$((MISS + 1))
  elif [ "$after" = "switch=$want confirm=closed" ]; then v=PASS; PASS=$((PASS + 1))
  else v="FAIL (want switch=$want confirm=closed)"; FAIL=$((FAIL + 1)); fi
  printf '%-16s after  %s  => %s\n' "" "$after" "$v"
  # press_key foreground gives the front back to the previous app; an inactive app draws borderedProminent grey (R-2)
  osascript -e "tell application \"System Events\" to set frontmost of (first process whose unix id is $(pid)) to true" >/dev/null; sleep 0.8
  cua-driver call get_window_state "{\"pid\":$(pid),\"window_id\":$WID,\"include_accessibility_tree\":false,\"screenshot_out_file\":\"$OUT/key-$name.png\"}" >/dev/null
}
{
  echo "scene=$SC delay=$DELAY  $(date '+%F %T')"
  run return-return  0 down return return             # row, open confirm, Return = Release
  run tab-return     1 down return tab return         # Tab moves to Cancel inside the confirm, Return = Cancel
  run tab-tab-return 0 down return tab tab return     # Tab Tab back to Release, Return = Release (design review v3 sequence)
  run arrows-cancel  1 down return up return          # ↑ from Release lands on Cancel, Return = Cancel
  run escape         1 down return escape             # Esc = Cancel
  run arrows-release 0 down return up down return     # ↑ then ↓ back to Release, Return = Release
  echo "PASS=$PASS FAIL=$FAIL MISS=$MISS   (FAIL = app wrong; MISS = a key was lost by the test tool, rerun)"
} | tee "$OUT/keytest.txt"
