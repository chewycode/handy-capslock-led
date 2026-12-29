#!/usr/bin/env bash
# Usage: ./kde-capslock.sh disable|restore
# Turn off the normal Caps Lock function in KDE Plasma 6, or put the previous
# keyboard settings back. install.sh and uninstall.sh call this for you.
set -euo pipefail

KEYS=(Use ResetOldOptions LayoutList VariantList Model Options)
UNSET="__unset__"
state_file="${XDG_STATE_HOME:-$HOME/.local/state}/handy-capslock-led/kxkbrc.saved"

get() { kreadconfig6 --file kxkbrc --group Layout --key "$1" --default "$UNSET"; }
put() {
  if [[ "$2" == "$UNSET" ]]; then
    kwriteconfig6 --file kxkbrc --group Layout --key "$1" --delete
  else
    kwriteconfig6 --file kxkbrc --group Layout --key "$1" -- "$2"
  fi
}

# Plasma re-reads kxkbrc on this signal, so no logout is needed.
reload() {
  busctl --user emit /Layouts org.kde.keyboard reloadConfig 2>/dev/null ||
    echo "Could not reach the desktop session; log out and back in to apply this."
}

# A field from the system-wide keyboard settings, e.g. "X11 Layout".
system_setting() {
  LC_ALL=C localectl status 2>/dev/null | sed -n "s/^ *$1: *//p" | sed 's/^(unset)$//' || true
}

disable() {
  local options kept="" option key
  local -a list
  options="$(get Options)"
  if [[ "$(get Use)" == true && ",$options," == *,caps:none,* ]]; then
    echo "Caps Lock is already disabled in KDE; nothing to change."
    return
  fi

  mkdir -p -- "$(dirname -- "$state_file")"
  for key in "${KEYS[@]}"; do printf '%s=%s\n' "$key" "$(get "$key")"; done > "$state_file"

  # With Use=true, KDE stops using the system keyboard settings. Copy them over
  # first so that nobody's layout changes.
  if [[ "$(get Use)" != true ]]; then
    put LayoutList "$(system_setting 'X11 Layout')"
    put VariantList "$(system_setting 'X11 Variant')"
    put Model "$(system_setting 'X11 Model')"
    options="$(system_setting 'X11 Options')"
  fi
  [[ "$options" != "$UNSET" ]] || options=""

  # Keep the other options, but replace any other caps:* behavior.
  IFS=, read -ra list <<< "$options"
  for option in "${list[@]}"; do
    [[ -z "$option" || "$option" == caps:* ]] || kept+="$option,"
  done
  put Options "${kept}caps:none"
  put ResetOldOptions true
  put Use true
  printf 'Written=%s\n' "${kept}caps:none" >> "$state_file"
  reload
  echo "Disabled the normal Caps Lock function in KDE."
}

restore() {
  local key value written
  if [[ ! -f "$state_file" ]]; then
    echo "No saved KDE keyboard settings; leaving them alone."
    return
  fi
  written="$(sed -n 's/^Written=//p' "$state_file")"
  if [[ "$(get Options)" != "$written" ]]; then
    echo "Your KDE keyboard options changed since install; leaving them alone."
    echo "The earlier settings are in $state_file"
    return
  fi
  while IFS='=' read -r key value; do
    [[ "$key" == Written ]] || put "$key" "$value"
  done < "$state_file"
  rm -f -- "$state_file"
  reload
  echo "Restored your previous KDE keyboard settings."
}

for cmd in kreadconfig6 kwriteconfig6; do
  command -v "$cmd" >/dev/null || { echo "error: $cmd not found; this needs KDE Plasma 6" >&2; exit 1; }
done
case "${1:-}" in
  disable | restore) "$1" ;;
  *) echo "Usage: ./kde-capslock.sh disable|restore" >&2; exit 2 ;;
esac
