#!/usr/bin/env bash
# Build macos/build/Claudemeter.app. Needs the Xcode command-line tools.
set -euo pipefail
cd "$(dirname "$0")"
app=build/Claudemeter.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -O -swift-version 5 -o "$app/Contents/MacOS/Claudemeter" Claudemeter.swift
cp ../gnome-extension-legacy/meter.js "$app/Contents/Resources/meter.js"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>io.github.lionnus.claudemeter</string>
  <key>CFBundleName</key><string>claudemeter</string>
  <key>CFBundleExecutable</key><string>Claudemeter</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
echo "Built macos/$app."
