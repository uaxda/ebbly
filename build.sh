#!/bin/zsh
# Builds Ebbly.app, generates its icon, signs it ad-hoc and installs it to ~/Applications.
set -euo pipefail
cd "${0:A:h}"
APP=build/Ebbly.app
rm -rf "$APP" build/AppIcon.iconset
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"
swift tools/make-icon.swift build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
swiftc -O -swift-version 5 -parse-as-library -target arm64-apple-macos14.0 \
  Sources/*.swift -o "$APP/Contents/MacOS/Ebbly"
codesign --force --sign - "$APP"
mkdir -p ~/Applications
pkill -x Ebbly 2>/dev/null || true
rm -rf ~/Applications/Ebbly.app
cp -R "$APP" ~/Applications/
touch ~/Applications/Ebbly.app
echo "Installed: ~/Applications/Ebbly.app"
