#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

bin=~/.local/bin
uuid=claudemeter@lionnus.github.io
ext=~/.local/share/gnome-shell/extensions/$uuid

if [[ ${1:-} == --uninstall ]]; then
  rm -rf "$bin/claudemeter" "$ext" "$HOME/.cache/claudemeter.json" "$HOME/.cache/claudemeter-usage.json"
  echo "Removed claudemeter. Take claudemeter out of the statusLine command in ~/.claude/settings.json."
  exit
fi
[[ -z ${1:-} ]] || { echo "Usage: $0 [--uninstall]" >&2; exit 2; }

install -Dm755 claudemeter "$bin/claudemeter"
echo "Installed $bin/claudemeter."

if command -v gnome-shell >/dev/null; then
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

grep -q claudemeter ~/.claude/settings.json 2>/dev/null ||
  echo "Now pipe the status line through $bin/claudemeter in ~/.claude/settings.json, see the README."
