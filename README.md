![DeskPad — drive Omarchy with a gamepad](media/hero.png)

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
- **Binding editor** right in the overlay: click any button, pick an action from
  grouped lists (or record your own key combo / command), change which button
  opens a layer. Every change is backed up; a broken config rolls back by itself.
- **50 languages** — every language Omarchy ships. Follows Omarchy's language,
  or pick your own with the language button.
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

**Edit** shows every button; click one to pick an action:

![Edit mode](media/screens/editing.png)
![Action picker](media/screens/picker.png)

The language button lists every Omarchy language:

![Language picker](media/screens/language.png)

While you hold LT or Xbox, a hint bar at the bottom shows what each button does:

![LT hint](media/screens/hint-lt.png)
![Xbox hint](media/screens/hint-xbox.png)

## Configure

Everything is set up from the overlay (View → **Edit**). Under the hood DeskPad
keeps your layout in `~/.config/deskpad/settings.json` and writes the makima
config (`~/.config/makima/<device name>.toml`) from it; backups go to
`~/.config/deskpad/backups/`. **Reset to defaults** in edit mode restores the
stock layout.

## Translations

UI strings live in `plugin/i18n/<code>.json` (English is `en.json`). Missing
keys fall back to the base language, then English. Fixes are welcome.

## Status

Pre-release (0.x) — see CHANGELOG.md. 1.0 is the first public release.

## License

MIT
