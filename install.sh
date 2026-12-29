#!/usr/bin/env bash
# Usage: ./install.sh [--group GROUP] [--disable-capslock | --keep-capslock]
# Run as your normal user; sudo is used only for the udev rule.
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

usage="Usage: ./install.sh [--group GROUP] [--disable-capslock | --keep-capslock]"
group=""
capslock=ask
while (($#)); do
  case "$1" in
    --group) [[ -n "${2:-}" ]] || die "--group needs a value"; group="$2"; shift 2 ;;
    --disable-capslock) capslock=disable; shift ;;
    --keep-capslock) capslock=keep; shift ;;
    -h | --help) echo "$usage"; exit 0 ;;
    *) die "unknown option: $1" ;;
  esac
done

((EUID != 0)) || die "run this as your normal user, not root"
for cmd in sudo systemctl udevadm; do
  command -v "$cmd" >/dev/null || die "$cmd not found"
done

in_group() { [[ " $(id -nG) " == *" $1 "* ]]; }

if [[ -z "$group" ]]; then
  for candidate in wheel sudo; do
    if in_group "$candidate"; then group="$candidate"; break; fi
  done
  [[ -n "$group" ]] || die "you are not in wheel or sudo; pass --group with a group you belong to"
fi
[[ "$group" =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]*$ ]] || die "invalid group name: $group"
in_group "$group" || die "you are not in group '$group' (log in again if you were just added)"

have_kde() { command -v kwriteconfig6 >/dev/null && command -v kreadconfig6 >/dev/null; }
if [[ "$capslock" == disable ]]; then
  have_kde || die "--disable-capslock needs KDE Plasma 6"
elif [[ "$capslock" == ask ]]; then
  capslock=keep
  if have_kde && [[ -t 0 ]]; then
    echo "If Caps Lock is your Handy shortcut, its normal function should be turned off,"
    echo "or each press also toggles capitals. ./uninstall.sh puts it back."
    read -rp "Disable the normal Caps Lock function in KDE? [y/N] " answer
    [[ "$answer" != [Yy]* ]] || capslock=disable
  fi
fi

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
unit_dir="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

echo "Installing the udev rule for group '$group' (needs sudo)"
sed "s|chgrp wheel |chgrp $group |" "$here/udev/99-capslock-led.rules" |
  sudo tee /etc/udev/rules.d/99-capslock-led.rules >/dev/null
sudo chmod 644 /etc/udev/rules.d/99-capslock-led.rules
sudo udevadm control --reload
sudo udevadm trigger --action=add --subsystem-match=leds --settle

echo "Installing the script and the user service"
install -Dm755 "$here/bin/handy-capslock-led" "$HOME/.local/bin/handy-capslock-led"
install -Dm644 "$here/systemd/handy-capslock-led.service" "$unit_dir/handy-capslock-led.service"
systemctl --user daemon-reload
systemctl --user enable handy-capslock-led.service
systemctl --user restart handy-capslock-led.service

echo "Installed. Start a recording in Handy and the Caps Lock light should come on."

settings="${XDG_DATA_HOME:-$HOME/.local/share}/com.pais.handy/settings_store.json"
if grep -Eq '"log_level": *"(info|warn|error|off)"' "$settings" 2>/dev/null; then
  echo "WARNING: Handy's log level is too low, so the light will not work."
  echo "         Set it to Debug in Handy's settings."
fi

# Last, because it may end with logging out.
if [[ "$capslock" == disable ]]; then
  "$here/kde-capslock.sh" disable
fi
