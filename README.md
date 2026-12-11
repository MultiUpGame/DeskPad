<p align="center"><img src="assets/logo.svg" width="120" alt="DeskPad logo"></p>

# DeskPad

Control the Omarchy desktop with a gamepad. DeskPad is an Omarchy shell plugin
plus a small watcher service, built on [makima](https://github.com/cyber-sushi/makima).

- **Cheatsheet overlay** (View button): a drawing of the pad with every binding,
  in the current Omarchy theme. Click a stick to change its speed and dead zone.
- **Layers**: hold **LT** for window actions (move, resize, close, fullscreen,
  focus), hold **Xbox** for desktop actions (workspaces, tabs, volume, terminal…).
- **Hint bar**: while LT or Xbox is held, the bar at the bottom of the screen
  shows what the other buttons do (can be turned off).
- **Smooth sticks**: right stick moves the cursor, left stick scrolls (with LT
  held it moves the cursor too). Round dead zone and a response curve, no
  snapping to the axes.
- **Game mode**: hold **Xbox + View** for 1 second to hand the pad to games;
  the same hold brings desktop control back.
- Keeps the gamepad's virtual keyboard on the same layout as your keyboard.

Tested with an Xbox Series S|X controller (xpad driver).

## Install

```bash
omarchy pkg add makima-bin python-evdev
dev/install
```

`dev/install` copies the plugin into `~/.config/omarchy/plugins/multi-man.deskpad`,
enables it, installs the `makima` and `deskpad-watch` user services and the
`gamepad-mode` / `gamepad-help` commands. An existing makima config is kept.

## Screenshots

The cheatsheet (View button). Click a stick to change its role, speed and dead zone:

![DeskPad cheatsheet](media/screens/deskpad.png)

Edit mode shows every button; click one to pick an action:

![Edit mode](media/screens/editing.png)
![Action picker](media/screens/picker.png)

While you hold LT or Xbox, a hint bar at the bottom shows what each button does:

![LT hint](media/screens/hint-lt.png)
![Xbox hint](media/screens/hint-xbox.png)

The interface is in Ukrainian for now. Regenerate these with `python3 -I dev/media/capture.py`.

## Configure

Bindings live in `~/.config/makima/<device name>.toml`. Each binding line ends
with `#@ <icon> | <label>`; DeskPad reads these labels for the cheatsheet and
the hint bar. Lines starting with `#@@ KEY icon | label` are shown but bind
nothing. After editing: `systemctl --user restart makima`.

## Status

Pre-release (0.x). 1.0 will add an in-plugin binding editor — see CHANGELOG.md.

## License

MIT
