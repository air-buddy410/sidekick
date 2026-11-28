#!/bin/bash
# Build the release artifacts: Sidekick-<version>.zip and .dmg (ad hoc signed, not notarized) + SHA256SUMS.
# Usage: tools/release.sh [out-dir]   (default: app/build/release). Version comes from app/Resources/Info.plist.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
V=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" app/Resources/Info.plist)
[ "$(sed -n 's/^VERSION=//p' cli/sidekick)" = "$V" ] || { echo "cli VERSION != app $V" >&2; exit 1; }
OUT=${1:-app/build/release}; rm -rf "$OUT"; mkdir -p "$OUT"
app/build.sh
APP=app/build/Sidekick.app
codesign --verify --deep --strict "$APP"
"$APP/Contents/MacOS/Sidekick" --selftest
ditto -c -k --keepParent --norsrc "$APP" "$OUT/Sidekick-$V.zip"
S=$(mktemp -d); trap 'rm -rf "$S"' EXIT
ditto --norsrc "$APP" "$S/Sidekick.app"; ln -s /Applications "$S/Applications"
hdiutil create -quiet -volname "Sidekick $V" -srcfolder "$S" -fs HFS+ -format UDZO -ov "$OUT/Sidekick-$V.dmg"
(cd "$OUT" && shasum -a 256 Sidekick-"$V".zip Sidekick-"$V".dmg > SHA256SUMS && cat SHA256SUMS)
