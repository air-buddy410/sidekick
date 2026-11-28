#!/bin/bash
# Review screenshots from the real app (not mockups): S1 menu bar, S2 menu, S3 Overview, S4 History.
# Usage: tools/capture.sh <out-dir> <light|dark> <en|id> <scene...>   scene = real | a Demo.scenes name (Sources/Demo.swift)
# Needs cua-driver (Screen Recording + Accessibility) and build/Sidekick.app. Files: S<n>-<scene>-<mode>-<lang>.png
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=${1:?out-dir}; MODE=${2:?light|dark}; LANG_=${3:?en|id}; shift 3
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
AX=$T/axitem; swiftc -O tools/axitem.swift -o "$AX"
# window id of the open menu panel (layer 101 = status-bar popover); captured directly, so nearby tooltips never land in it
cat > "$T/panel.swift" <<'SW'
import CoreGraphics
let pid = Int32(CommandLine.arguments[1])!
for w in (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]])
where (w[kCGWindowOwnerPID as String] as? Int32) == pid && (w[kCGWindowLayer as String] as? Int) == 101 { print(w[kCGWindowNumber as String]!); break }
SW
swiftc -O "$T/panel.swift" -o "$T/panel"
APP=build/Sidekick.app
pid() { pgrep -f "$APP/Contents/MacOS"; }
start() {  # start <scene> [extra args]
  pkill -f "$APP/Contents/MacOS" || true; sleep 0.5
  defaults delete io.github.sidekick "NSWindow Frame main-AppWindow-1" 2>/dev/null || true   # start from defaultSize, not a saved frame
  local a=(-appearance "$MODE" -AppleLanguages "($LANG_)")
  [ "$1" = real ] || a+=(-demo "$1")
  open -n "$APP" --args "${a[@]}" "${@:2}"; sleep 4   # real data: first `sidekick status --json` takes about 1 s
}
desk() { cua-driver call get_desktop_state "{\"screenshot_out_file\":\"$1\"}" >/dev/null; }
win() {  # screenshot of the app's main window after making it key, so selection and switches show their real colour
  osascript -e "tell application \"System Events\" to set frontmost of (first process whose unix id is $(pid)) to true" >/dev/null
  sleep 0.8
  local wid
  wid=$(cua-driver call list_windows "{\"pid\":$(pid)}" | python3 -c "import json,sys;w=[w for w in json.load(sys.stdin)['windows'] if w['bounds']['width']>500];print(w[0]['window_id'] if w else '')")
  [ -n "$wid" ] || { echo "window did not open" >&2; return 1; }
  cua-driver call get_window_state "{\"pid\":$(pid),\"window_id\":$wid,\"include_accessibility_tree\":false,\"screenshot_out_file\":\"$1\"}" >/dev/null
}

for sc in "$@"; do
  tag="$sc-$MODE-$LANG_"
  start "$sc"
  read -r x y w h _ < <("$AX" "$(pid)")
  desk "$T/d.png"
  sips -c 30 $((w + 240)) --cropOffset 0 $((x - 120)) "$T/d.png" --out "$OUT/S1-$tag.png" >/dev/null   # item + system icons around it
  wid=""
  for _ in 1 2 3; do   # real data: the first click can land before the status item is ready
    cua-driver call click "{\"scope\":\"desktop\",\"x\":$((x + w / 2)),\"y\":$((y + h / 2))}" >/dev/null; sleep 1.5
    wid=$("$T/panel" "$(pid)"); [ -n "$wid" ] && break
  done
  [ -n "$wid" ] || { echo "panel did not open ($tag)" >&2; continue; }
  cua-driver call get_window_state "{\"pid\":$(pid),\"window_id\":$wid,\"include_accessibility_tree\":false,\"screenshot_out_file\":\"$OUT/S2-$tag.png\"}" >/dev/null
  start "$sc" -open ringkasan; win "$OUT/S3-$tag.png"
  start "$sc" -open riwayat; win "$OUT/S4-$tag.png"
done
pkill -f "$APP/Contents/MacOS" || true
ls "$OUT" | wc -l
