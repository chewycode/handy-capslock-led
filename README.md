# handy-capslock-led

Use your keyboard's Caps Lock LED as a recording light for
[Handy](https://github.com/cjpais/Handy), the offline speech-to-text app.

- **On** while Handy is recording or transcribing
- **Off** when it is idle

It is a small Bash script that runs as a systemd user service. It pairs well with
using Caps Lock as your Handy shortcut.

> **Does this disable Caps Lock?** No. It only controls the light, and the installer
> does not change your keyboard settings. If you use Caps Lock as your Handy shortcut,
> you will probably want to disable its normal function yourself:
> see [Stop Caps Lock from toggling](#stop-caps-lock-from-toggling-kde-plasma).

## Requirements

- Linux with systemd and udev, Bash, and GNU coreutils
- A keyboard with a Caps Lock LED that the kernel exposes
  (`ls -d /sys/class/leds/*::capslock` lists it)
- Handy with its log level set to **debug** or more verbose
- `sudo` access, for the udev rule

Tested with Handy 0.10.3 on Arch Linux with KDE Plasma 6.8.

## Install

```bash
git clone https://github.com/chewycode/handy-capslock-led.git
cd handy-capslock-led
./install.sh
```

Run it as your normal user. It installs three files:

| File | Purpose |
|---|---|
| `~/.local/bin/handy-capslock-led` | The script |
| `~/.config/systemd/user/handy-capslock-led.service` | Starts it when you log in |
| `/etc/udev/rules.d/99-capslock-led.rules` | Lets your group write the Caps Lock LED |

The udev rule uses the `wheel` or `sudo` group, whichever you are in. To use another
group you belong to, run `./install.sh --group GROUP`.

## Stop Caps Lock from toggling (KDE Plasma)

If Caps Lock is your Handy shortcut, turn off its normal behavior. Otherwise each
press also toggles capitals, and the desktop changes the LED too.

In `~/.config/kxkbrc`, set:

```ini
[Layout]
Options=caps:none
ResetOldOptions=true
Use=true
```

Or from a terminal:

```bash
kwriteconfig6 --file kxkbrc --group Layout --key Options caps:none
kwriteconfig6 --file kxkbrc --group Layout --key ResetOldOptions true
kwriteconfig6 --file kxkbrc --group Layout --key Use true
```

Then log out and back in. If `Options` already has values, keep them and add
`caps:none` after a comma; the command above replaces them.

On other desktops, look for the same XKB option, `caps:none`.

## How it works

Handy logs a line each time its tray icon changes. The script follows
`~/.local/share/com.pais.handy/logs/handy.log` and writes to
`/sys/class/leds/*::capslock/brightness`:

| Icon in the log | LED |
|---|---|
| `recording.png`, `transcribing.png` | On |
| Any other icon | Off |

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

This removes the three files and restores the LED permissions. It does not change your
keyboard settings, so undo `caps:none` yourself.

## License

[MIT](LICENSE). This is an unofficial add-on, not affiliated with Handy.
