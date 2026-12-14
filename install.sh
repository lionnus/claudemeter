#!/usr/bin/env bash
# Install claudemeter: the script, and the meter for this desktop (GNOME or macOS).
set -euo pipefail
cd "$(dirname "$0")"

bin=~/.local/bin
uuid=claudemeter@lionnus.github.io
ext=~/.local/share/gnome-shell/extensions/$uuid
app=~/Applications/Claudemeter.app
agent=~/Library/LaunchAgents/io.github.lionnus.claudemeter.plist

if [[ ${1:-} == --uninstall ]]; then
  if [[ $(uname) == Darwin ]]; then
    launchctl bootout "gui/$(id -u)" "$agent" 2>/dev/null || true
    rm -rf "$app" "$agent"
  fi
  rm -rf "$bin/claudemeter" "$ext" "${XDG_CACHE_HOME:-$HOME/.cache}/claudemeter.json" \
    "${XDG_CONFIG_HOME:-$HOME/.config}/claudemeter"
  echo "Removed claudemeter. Take claudemeter out of the statusLine command in ~/.claude/settings.json if it is there."
  exit
fi
[[ -z ${1:-} ]] || { echo "Usage: $0 [--uninstall]" >&2; exit 2; }

command -v jq >/dev/null || echo "Install jq: claudemeter needs it to fetch the limits."
install -d "$bin"
install -m755 claudemeter "$bin/claudemeter"
echo "Installed $bin/claudemeter."

if [[ $(uname) == Darwin ]]; then
  macos/build.sh >/dev/null
  launchctl bootout "gui/$(id -u)" "$agent" 2>/dev/null || true
  rm -rf "$app"
  mkdir -p ~/Applications ~/Library/LaunchAgents
  cp -R macos/build/Claudemeter.app "$app"
  cat > "$agent" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>io.github.lionnus.claudemeter</string>
  <key>ProgramArguments</key><array><string>$app/Contents/MacOS/Claudemeter</string></array>
  <key>RunAtLoad</key><true/>
  <key>ProcessType</key><string>Interactive</string>
</dict></plist>
PLIST
  launchctl bootstrap "gui/$(id -u)" "$agent"
  echo "Installed the menu-bar meter in $app. It starts at login."
elif command -v gnome-shell >/dev/null; then
  src=gnome-extension
  (( $(gnome-shell --version | grep -o '[0-9]*' | head -n1) >= 45 )) || src=gnome-extension-legacy
  mkdir -p "$ext"
  cp "$src"/* "$ext"/
  enabled=$(gsettings get org.gnome.shell enabled-extensions)
  if [[ $enabled != *"'$uuid'"* ]]; then
    if [[ $enabled == *'[]' ]]; then enabled="['$uuid']"; else enabled="${enabled%]}, '$uuid']"; fi
    gsettings set org.gnome.shell enabled-extensions "$enabled"
  fi
  echo "Installed the GNOME top-bar meter. It appears after you log out and back in."
fi
