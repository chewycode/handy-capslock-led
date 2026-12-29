#!/usr/bin/env bash
# Usage: ./kde-capslock.sh disable|restore|status
# Turn off the normal Caps Lock function in KDE Plasma 6, or put the previous
# keyboard settings back. install.sh and uninstall.sh call this for you.
#
# The usual option for this, caps:none, also renames the key, and Handy then no
# longer sees it. This adds a small XKB option instead that keeps the key's name
# and only removes what it does.
set -euo pipefail

OPTION="handy:caps_nolock"
KEYS=(Use ResetOldOptions LayoutList VariantList Model Options)
UNSET="__unset__"
state_file="${XDG_STATE_HOME:-$HOME/.local/state}/handy-capslock-led/kxkbrc.saved"
xkb_dir="${XDG_CONFIG_HOME:-$HOME/.config}/xkb"
symbols_file="$xkb_dir/symbols/handy_capslock"
rules_file="$xkb_dir/rules/evdev"

get() { kreadconfig6 --file kxkbrc --group Layout --key "$1" --default "$UNSET"; }
put() {
  if [[ "$2" == "$UNSET" ]]; then
    kwriteconfig6 --file kxkbrc --group Layout --key "$1" --delete
  else
    kwriteconfig6 --file kxkbrc --group Layout --key "$1" -- "$2"
  fi
}

rules() {
  cat <<END
// Added by handy-capslock-led
! option = symbols
  $OPTION = +handy_capslock(nolock)

! include %S/evdev
END
}

# Prints yes or no, or nothing if it cannot tell.
live_disabled() {
  local keymap
  command -v xkbcli >/dev/null || return 0
  keymap="$(xkbcli dump-keymap-wayland 2>/dev/null)" || return 0
  [[ "$keymap" == *"key <CAPS>"* ]] || return 0
  keymap="${keymap#*key <CAPS>}"
  if [[ "${keymap%%\};*}" == *"SetMods(modifiers=none)"* ]]; then echo yes; else echo no; fi
}

# KDE only reads this at login, so say so loudly and offer to log out.
offer_logout() {
  local on="" off="" answer
  if [[ -t 1 ]]; then on=$'\e[1;33m' off=$'\e[0m'; fi
  printf '\n%s' "$on"
  echo "=================================================================="
  echo " NOT FINISHED YET: log out of KDE and back in (or reboot)."
  echo " $1"
  echo "=================================================================="
  printf '%s\n' "$off"
  [[ -t 0 && -t 1 ]] || return 0
  echo "Save your work first: logging out closes your open apps, and KDE's logout"
  echo "screen logs you out by itself after about 30 seconds unless you cancel."
  read -rp "Open KDE's logout screen now? [y/N] " answer || return 0
  if [[ "$answer" == [Yy]* ]]; then
    busctl --user call org.kde.LogoutPrompt /LogoutPrompt org.kde.LogoutPrompt promptLogout 2>/dev/null ||
      echo "Could not open it. Please log out from the KDE menu."
  else
    echo "OK. Remember to log out and back in later."
  fi
}

configured() { [[ "$(get Use)" == true && ",$(get Options)," == *,"$OPTION",* ]]; }

# For the tray icon.
status() {
  if configured; then echo "configured=yes"; else echo "configured=no"; fi
  echo "live=$(live_disabled)"
}

add_xkb_option() {
  if [[ -e "$rules_file" ]] && ! grep -Fq -- "$OPTION" "$rules_file"; then
    echo "error: you already have custom XKB rules in $rules_file" >&2
    echo "Add this to them, then run this again:" >&2
    printf '! option = symbols\n  %s = +handy_capslock(nolock)\n' "$OPTION" >&2
    exit 1
  fi
  mkdir -p -- "$xkb_dir/symbols" "$xkb_dir/rules"
  cat > "$symbols_file" <<'END'
// Added by handy-capslock-led: Caps Lock keeps its name but does nothing.
partial modifier_keys
xkb_symbols "nolock" {
    replace key <CAPS> {
        type[Group1] = "ONE_LEVEL",
        symbols[Group1] = [ Caps_Lock ],
        actions[Group1] = [ SetMods(modifiers=none) ]
    };
};
END
  [[ -e "$rules_file" ]] || rules > "$rules_file"
}

remove_xkb_option() {
  rm -f -- "$symbols_file"
  # Only delete the rules if they are exactly the ones written above.
  if [[ -f "$rules_file" ]] && cmp -s -- "$rules_file" <(rules); then
    rm -f -- "$rules_file"
  fi
  rmdir -- "$xkb_dir/symbols" "$xkb_dir/rules" "$xkb_dir" 2>/dev/null || true
}

# A field from the system-wide keyboard settings, e.g. "X11 Layout".
system_setting() {
  LC_ALL=C localectl status 2>/dev/null | sed -n "s/^ *$1: *//p" | sed 's/^(unset)$//' || true
}

disable() {
  local options kept="" option key
  local -a list
  options="$(get Options)"
  if configured; then
    add_xkb_option
    echo "Caps Lock is already disabled in your KDE settings."
    case "$(live_disabled)" in
      yes) ;;
      no) offer_logout "Until then, Caps Lock still turns on capitals." ;;
      *) echo "If it still turns on capitals, log out and back in." ;;
    esac
    return
  fi

  add_xkb_option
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
  put Options "$kept$OPTION"
  put ResetOldOptions true
  put Use true
  printf 'Written=%s\n' "$kept$OPTION" >> "$state_file"
  echo "Disabled the normal Caps Lock function in KDE."
  offer_logout "Until then, Caps Lock still turns on capitals."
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
  remove_xkb_option
  echo "Restored your previous KDE keyboard settings."
  if [[ "$(live_disabled)" != no ]]; then
    offer_logout "Until then, Caps Lock stays disabled."
  fi
}

for cmd in kreadconfig6 kwriteconfig6; do
  command -v "$cmd" >/dev/null || { echo "error: $cmd not found; this needs KDE Plasma 6" >&2; exit 1; }
done
case "${1:-}" in
  disable | restore | status) "$1" ;;
  *) echo "Usage: ./kde-capslock.sh disable|restore|status" >&2; exit 2 ;;
esac
