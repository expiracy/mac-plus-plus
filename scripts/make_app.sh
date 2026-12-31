#!/usr/bin/env bash
# Wrap a built mac-plus-plus binary in mac++.app: the bundle layout, its icon and its Info.plist.
# Signing is left to the caller (run.sh signs for development, release.sh for distribution).
#   scripts/make_app.sh <binary> <mac++.app> <version> <build>
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$1"
APP="$2"
VERSION="$3"
BUILD="$4"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/mac++"
cp "$ROOT/App/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp "$ROOT/LICENSE" "$ROOT/NOTICE.md" "$ROOT/LICENSES/GPL-3.0-or-later.txt" "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>mac++</string>
  <key>CFBundleIdentifier</key><string>com.jgray.mac-plus-plus</string>
  <key>CFBundleName</key><string>mac++</string>
  <key>CFBundleDisplayName</key><string>mac++</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSLocationWhenInUseUsageDescription</key><string>Network Limiter lists your networks by their Wi-Fi names, which macOS gives only to apps allowed to use Location. mac++ never reads where you are.</string>
  <key>NSHumanReadableCopyright</key><string>Copyright © 2026 James Gray. Licensed under the GNU AGPL v3 or later. Portions copyright © 2026 Vorssaint, licensed under the GNU GPL v3 or later.</string>
</dict></plist>
PLIST
