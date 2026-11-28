#!/bin/bash
# Bangun Sidekick.app tanpa proyek Xcode: swiftc → bundel → string dari Localizable.xcstrings → tanda tangan ad-hoc.
# shortcut: belum ada .xcodeproj/CI; pindah ke xcodebuild saat T7 (rilis GitHub Actions).
set -euo pipefail
cd "$(dirname "$0")"
B=build; APP=$B/Sidekick.app; C=$APP/Contents
rm -rf "$APP"; mkdir -p "$C/MacOS" "$C/Resources" "$B/strings"
swiftc -O -swift-version 6 -parse-as-library -target arm64-apple-macos14.0 \
  -emit-localized-strings -emit-localized-strings-path "$B/strings" \
  -o "$C/MacOS/Sidekick" Sources/*.swift
# tambah string baru dari kode ke katalog (tidak menghapus terjemahan yang ada)
xcrun xcstringstool sync Resources/Localizable.xcstrings --stringsdata "$B"/strings/*.stringsdata
python3 tools/strings-id.py   # fails the build if a new string has no Indonesian translation
xcrun xcstringstool compile Resources/Localizable.xcstrings -o "$C/Resources"
xcrun actool Resources/Assets.xcassets --compile "$C/Resources" --platform macosx --minimum-deployment-target 14.0 \
  --output-partial-info-plist "$B/assets.plist" >/dev/null
cp Resources/Info.plist "$C/"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$C/Resources/"
# the app runs its own copy of the CLI: a CLI on an external drive would need the removable-volume permission first
cp ../cli/sidekick "$C/Resources/sidekick"
codesign --force --sign - --options runtime "$APP"
"$C/MacOS/Sidekick" --selftest
echo "ok $APP"
