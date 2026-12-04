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
# v1.3.3 R103: what `sidekick update` will accept (TRD U82-U84), checked before anyone uploads it
fail() { echo "release contract: $*" >&2; exit 1; }
[[ $V =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "version $V is not X.Y.Z (tag must be v$V)"
T=$(git tag --points-at HEAD | grep '^v' || true)
[ -z "$T" ] || [ "$T" = "v$V" ] || fail "HEAD is tagged $T, not v$V"
[ "$(ls "$OUT" | tr '\n' ' ')" = "SHA256SUMS Sidekick-$V.dmg Sidekick-$V.zip " ] || fail "assets must be exactly Sidekick-$V.zip, Sidekick-$V.dmg, SHA256SUMS"
grep -Eq "^[0-9a-f]{64}  Sidekick-$V\.zip$" "$OUT/SHA256SUMS" && [ "$(grep -Evc "^[0-9a-f]{64}  Sidekick-$V\.(zip|dmg)$" "$OUT/SHA256SUMS")" = 0 ] || fail "SHA256SUMS lines must be '<sha256>  Sidekick-$V.zip|dmg'"
[ "$(zipinfo -1 "$OUT/Sidekick-$V.zip" | cut -d/ -f1 | sort -u)" = Sidekick.app ] || fail "the zip must hold Sidekick.app only"
echo "release contract ok: tag v$V, assets, SHA256SUMS"
