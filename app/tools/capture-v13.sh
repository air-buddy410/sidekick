#!/bin/bash
# Review screenshots of the v1.3 pages with the brief's moment (Wed 2 Dec 14:32): tools/capture-v13.sh <out-dir> [page...]
# page = <scene>:<open>:<file>[:<height>]; open = a sidebar page or "menu" (S2); height = taller image for long pages. MODES / LANGS override "light dark" / "en id".
# The app draws its own window (-snapshot), so no Screen Recording permission is needed; never touches /Applications.
# Files: <file>-<mode>-<lang>.png
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=${1:?out-dir}; shift; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
APP=build/Sidekick.app
PAGES=${*:-v13:ringkasan:S3-ringkasan-antrean:1500 v13:menu:S2-menu-antrean v13:kuota:S15-kuota-host v13:worker:S16-S17-worker:1700 v13:riwayat:S4-riwayat-kedaluwarsa v13:papan:S8-papan-kedaluwarsa v13:pengaturan:S6-pengaturan-host:2800 v13-worker:kuota:S15-worker-kuota v13-worker:pengaturan:S6-worker-pengaturan:1400}
for MODE in ${MODES:-light dark}; do for LANG_ in ${LANGS:-en id}; do for pg in $PAGES; do
  IFS=: read -r scene page file hh <<< "$pg"
  pkill -f "$APP/Contents/MacOS" || true; sleep 0.3
  defaults delete io.github.sidekick "NSWindow Frame main-AppWindow-1" 2>/dev/null || true   # start from defaultSize
  f="$OUT/$file-$MODE-$LANG_.png"; rm -f "$f"
  "$APP/Contents/MacOS/Sidekick" -appearance "$MODE" -AppleLanguages "($LANG_)" -AppleLocale "$([ "$LANG_" = id ] && echo id_ID || echo en_US)" -demo "$scene" -open "$page" -snapshot "$f" ${hh:+-snapHeight $hh} ${EXTRA:-} 2>/dev/null
  [ -s "$f" ] || echo "no image: $pg $MODE $LANG_" >&2
done; done; done
ls "$OUT" | wc -l
