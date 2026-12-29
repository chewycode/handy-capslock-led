#!/usr/bin/env bash
# Usage: ./install.sh [--group GROUP]
# Run as your normal user; sudo is used only for the udev rule.
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

group=""
while (($#)); do
  case "$1" in
    --group) [[ -n "${2:-}" ]] || die "--group needs a value"; group="$2"; shift 2 ;;
    -h | --help) echo "Usage: ./install.sh [--group GROUP]"; exit 0 ;;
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

echo "Done. Start a recording in Handy and the Caps Lock LED should light up."
