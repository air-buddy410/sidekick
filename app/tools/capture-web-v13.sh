#!/bin/bash
# Review screenshots of the web page (S9 v1.3) at 500 px (headless Chrome will not lay out narrower; the mockup is 390): tools/capture-web-v13.sh <out-dir> <board.json>
# Headless Chrome against a local stub server (index.html + that board.json; signed in, and without login = no quota).
# No Screen Recording permission, nothing of the owner's watch/config is touched. Files: S9-web-<masuk|tanpa-login>-<mode>-<lang>.png
# Light mode asks for preferredColorScheme=1, else headless Chrome draws the dark page (review D C-1).
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT=${1:?out-dir}; BOARD=${2:?board.json}; mkdir -p "$OUT"
CH="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
SRV=$(mktemp "${TMPDIR:-/tmp}/sk-web.XXXXXX")   # macOS mktemp only fills a trailing XXXX
cat > "$SRV" <<'RB'
require 'webrick'; require 'json'
html, board, port, lang = ARGV
s = WEBrick::HTTPServer.new(Port: port.to_i, BindAddress: '127.0.0.1', Logger: WEBrick::Log.new(File::NULL), AccessLog: [])
# the clock is frozen at the board's 14:32:30, so no "data from 14:32, 3 h ago" banner (review D C-4)
clock = "<script>{const T=Date.parse('2026-12-02T14:32:30+08:00'),D=Date;Date=class extends D{constructor(...a){super(...(a.length?a:[T]))}static now(){return T}}}</script>"
s.mount_proc('/') { |q, r| r['Content-Type'] = 'text/html; charset=utf-8'; r.body = File.read(html).sub('<script>', clock + '<script>') }
s.mount_proc('/board.json') { |q, r| j = JSON.parse(File.read(board)); j['lang'] = lang; j.delete('quota') if ENV['NOLOGIN']; r['Content-Type'] = 'application/json'; r.body = j.to_json }
s.mount_proc('/session') { |q, r| if ENV['NOLOGIN'] then r.status = 404 else r['Content-Type'] = 'application/json'; r.body = {user: 'owner', csrf: 'x'}.to_json end }
trap('TERM') { s.shutdown }; s.start
RB
for who in masuk tanpa-login; do for lang in en id; do for mode in light dark; do
  P=$((30000 + RANDOM % 20000))
  ( [ $who = tanpa-login ] && export NOLOGIN=1; exec /usr/bin/ruby "$SRV" cli/web/index.html "$BOARD" $P $lang ) & S=$!
  for _ in $(seq 50); do /usr/bin/curl -s -o /dev/null "http://127.0.0.1:$P/" && break; sleep 0.1; done
  "$CH" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 --window-size=500,${H:-2600} \
    $([ $mode = dark ] && echo --force-dark-mode --blink-settings=preferredColorScheme=0 || echo --blink-settings=preferredColorScheme=1)  --virtual-time-budget=4000 \
    --user-data-dir="$(mktemp -d)" --screenshot="$OUT/S9-web-$who-$mode-$lang.png" "http://127.0.0.1:$P/#working" >/dev/null 2>&1
  kill $S 2>/dev/null; wait $S 2>/dev/null || true
done; done; done
rm -f "$SRV"; ls "$OUT" | grep -c S9-web
