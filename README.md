# handy-capslock-led

**Does your keyboard have a light on the Caps Lock key? Turn it into a recording
indicator** for [Handy](https://github.com/cjpais/Handy), the offline speech-to-text app.

| Caps Lock light | Handy is |
|---|---|
| 💡 **On** | Recording or transcribing |
| ⚫ **Off** | Idle |

You can tell at a glance whether your microphone is live, without looking for a tray
icon or overlay. That helps most when you tap the shortcut to start recording and tap
again to stop, because it is easy to forget that a recording is still running.

It works best with Caps Lock as your Handy shortcut: the key you press is the key that
lights up. It is a small Bash script that runs as a systemd user service.

> **You need a keyboard with a Caps Lock light** that Linux can control. To check, run
> `ls -d /sys/class/leds/*::capslock`. Some keyboards are listed without having a real
> light, so also press Caps Lock and see if it lights up.

> **Does this disable Caps Lock?** Only if you say yes. On KDE Plasma 6 the installer
> asks whether to turn off the key's normal function, which you want if Caps Lock is
> your Handy shortcut. It takes effect at your next login, and uninstalling puts it back.

## Requirements

- Linux with systemd and udev, Bash, and GNU coreutils
- A keyboard with a Caps Lock light (see above)
- Handy with its log level set to **debug** or more verbose
- `sudo` access, for the udev rule

### Tested versions

| | Version |
|---|---|
| KDE Plasma | **6.8.4** (Wayland) |
| Handy | 0.10.3 |
| Distribution | Arch Linux |
| Keyboards | Logitech MX Keys, built-in laptop keyboard |

The light itself does not depend on KDE. Only the option to disable Caps Lock does: it
needs **Plasma 6 on Wayland**. Other Plasma 6 versions should work but are untested, and
Plasma 5 is not supported.

## Install

```bash
git clone https://github.com/chewycode/handy-capslock-led.git
cd handy-capslock-led
./install.sh
```

Run it as your normal user. It installs these files, plus the optional [tray icon](#tray-icon):

| File | Purpose |
|---|---|
| `~/.local/bin/handy-capslock-led` | The script |
| `~/.config/systemd/user/handy-capslock-led.service` | Starts it when you log in |
| `/etc/udev/rules.d/99-capslock-led.rules` | Lets your group write the Caps Lock LED |

The udev rule uses the `wheel` or `sudo` group, whichever you are in. To use another
group you belong to, run `./install.sh --group GROUP`.

## Tray icon

The installer also adds a small Caps Lock key to your system tray. If you don't see it,
look behind the tray's arrow for hidden icons.

| Icon | Meaning |
|---|---|
| Green key | The light is on: Handy is recording or transcribing |
| Dark key | Ready |
| Faded key | The light is turned off |

- **Left-click** turns the light on or off. The choice is kept after a reboot.
- **Right-click** opens a menu, where you can also disable the normal Caps Lock
  function (KDE only).

If you close the icon, open **Handy Caps Lock Light** from your app menu to get it back.
Closing it does not stop the light.

The icon needs Qt for Python: `pyside6` on Arch, `python3-pyside6` on Fedora, or
`python3-pyqt6` on Debian and Ubuntu. Without it, the installer skips the icon and
everything else still works. To leave the icon out, run `./install.sh --no-tray`.

## Disabling the normal Caps Lock function

If Caps Lock is your Handy shortcut, turn off its normal function. Otherwise each
press also toggles capitals, and the desktop changes the LED too.

**KDE Plasma 6 on Wayland (tested on 6.8.4):** answer yes when the installer asks, or choose up front:

```bash
./install.sh --disable-capslock    # or --keep-capslock
```

You can also change it at any time without reinstalling:

```bash
./kde-capslock.sh disable
./kde-capslock.sh restore
```

**Log out and back in afterwards.** KDE only loads the change at login, so the installer
offers to open the logout screen for you. From then on,
Caps Lock never turns on capitals, and Shift works as usual.

Your layout and other key options are kept, except that this replaces any `caps:`
option. Your previous settings are saved for `restore`.

**Don't use the common `caps:none` option for this.** It also removes the key's name,
so Handy can no longer find its Caps Lock shortcut. This project adds its own XKB
option instead, `handy:caps_nolock`, in `~/.config/xkb`. It keeps the name and removes
only the function.

**Other desktops:** the installer does not set this up for you.

## How it works

Handy logs a line each time its tray icon changes. The script follows
`~/.local/share/com.pais.handy/logs/handy.log` and writes to
`/sys/class/leds/*::capslock/brightness`:

| Icon in the log | LED |
|---|---|
| `recording.png`, `transcribing.png` | On |
| Any other icon | Off |

It also sends the "on" state again when the shortcut key is released, because some
keyboards switch their own Caps Lock light off at that point.

The log format is not a stable interface, so a Handy update could break this.

If your log is somewhere else, run `systemctl --user edit handy-capslock-led` and add:

```ini
[Service]
Environment=HANDY_LOG_FILE=/path/to/handy.log
```

## Troubleshooting

**The LED never lights up.** Check each step:

```bash
systemctl --user status handy-capslock-led
ls -l /sys/class/leds/*::capslock/brightness    # your group should have write access
grep 'icon=' ~/.local/share/com.pais.handy/logs/handy.log | tail
```

If the last command prints nothing after a recording, Handy's log level is too low.

**The LED stays on.** Handy probably quit in the middle of a recording. Record again,
or run `systemctl --user restart handy-capslock-led`.

## Uninstall

```bash
./uninstall.sh
```

This removes everything it installed and restores the LED permissions. If the installer disabled
Caps Lock in KDE, it also restores your previous keyboard settings, unless you have
changed the key options since.

## License

[MIT](LICENSE). This is an unofficial add-on, not affiliated with Handy.
