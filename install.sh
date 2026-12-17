#!/usr/bin/env bash
# Install claudemeter: the script, and the meter for this desktop (GNOME or macOS).
set -euo pipefail
cd "$(dirname "$0")"

bin=~/.local/bin
uuid=claudemeter@lionnus.github.io
ext=~/.local/share/gnome-shell/extensions/$uuid
app=~/Applications/Claudemeter.app
meter=$app/Contents/MacOS/Claudemeter
agent=~/Library/LaunchAgents/io.github.lionnus.claudemeter.plist  # from before the Open at Login switch

# Stop the macOS meter, and print whether it opens at login: on, off, or nothing if it is not installed.
stop_meter() {
  if [[ -f $agent ]]; then
    launchctl bootout "gui/$(id -u)" "$agent" 2>/dev/null || true
    rm "$agent"
    echo on
  elif [[ -x $meter ]]; then
    "$meter" login
  fi
  pkill -f "^$meter\$" || true
}

if [[ ${1:-} == --uninstall ]]; then
  if [[ $(uname) == Darwin ]]; then
    # The version with the launch agent has no login command.
    [[ -f $agent || ! -x $meter ]] || "$meter" login off >/dev/null || true
    stop_meter >/dev/null
    rm -rf "$app"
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
  login=$(stop_meter)
  rm -rf "$app"
  mkdir -p ~/Applications
  cp -R macos/build/Claudemeter.app "$app"
  login=$("$meter" login "${login:-on}") || echo "Turn on Open at Login in the menu of the meter." >&2
  open "$app"
  echo "Installed the menu-bar meter in $app. Open at Login is $login."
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
