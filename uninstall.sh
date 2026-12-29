#!/usr/bin/env bash
# Usage: ./uninstall.sh
# Run as your normal user; sudo is used only for the udev rule.
set -euo pipefail
shopt -s nullglob

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

((EUID != 0)) || { echo "error: run this as your normal user, not root" >&2; exit 1; }

echo "Removing the user service and the script"
systemctl --user disable --now handy-capslock-led.service 2>/dev/null || true
rm -f -- "${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/handy-capslock-led.service" \
  "$HOME/.local/bin/handy-capslock-led"
systemctl --user daemon-reload

echo "Removing the udev rule (needs sudo)"
sudo rm -f /etc/udev/rules.d/99-capslock-led.rules
sudo udevadm control --reload

# Put the LED files back to the kernel default, root:root 0644.
leds=(/sys/class/leds/*::capslock/brightness)
if ((${#leds[@]})); then
  sudo chown root:root "${leds[@]}"
  sudo chmod 644 "${leds[@]}"
fi

echo "Uninstalled."

# Last, because it may end with logging out.
if command -v kwriteconfig6 >/dev/null && command -v kreadconfig6 >/dev/null; then
  "$here/kde-capslock.sh" restore
fi
