#!/usr/bin/env bash
# Build the release downloads into dist/: release.sh [version]. Needs macOS with the Xcode command-line tools.
set -euo pipefail
cd "$(dirname "$0")"
version=${1:-0.0.0}
rm -rf dist
linux=dist/claudemeter-linux
mkdir -p "$linux"

macos/build.sh "${version#v}"
ditto -c -k --keepParent macos/build/Claudemeter.app dist/claudemeter-macos.zip

cp -R claudemeter install.sh gnome-extension gnome-extension-legacy LICENSE README.md "$linux"
COPYFILE_DISABLE=1 tar -C dist -czf dist/claudemeter-linux.tar.gz claudemeter-linux
rm -r "$linux"
ls -lh dist
