#!/usr/bin/env bash
# Build macos/build/Claudemeter.app for Apple silicon and Intel: build.sh [version].
# Needs the Xcode command-line tools.
set -euo pipefail
cd "$(dirname "$0")"
version=${1:-0.0.0}
app=build/Claudemeter.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -target "$arch-apple-macos13.0" -o "build/$arch" Claudemeter.swift
done
lipo -create build/arm64 build/x86_64 -output "$app/Contents/MacOS/Claudemeter"
rm build/arm64 build/x86_64
cp ../claudemeter ../gnome-extension-legacy/meter.js "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>io.github.lionnus.claudemeter</string>
  <key>CFBundleName</key><string>claudemeter</string>
  <key>CFBundleExecutable</key><string>Claudemeter</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
echo "Built macos/$app."
