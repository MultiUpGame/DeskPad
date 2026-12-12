# Changelog

Versions follow semver. 0.x are pre-releases; 1.0.0 is the first public release.




## 0.6.1 (marketplace review fixes)
- Opening DeskPad no longer touches the services: an outdated install only shows an **Update services** button. `setup` records what it installed (sha256) and backs up any file that was changed by the user as `<file>.deskpad-backup-<time>` before replacing it.
- Settings writes are serialized: an exclusive file lock in `bin/deskpad`, unique temp files with fsync + atomic rename, and a write queue in the overlay (preference changes go through it too).
## 0.6.0
- Installs like any Omarchy plugin: `omarchy plugin add https://github.com/MultiUpGame/DeskPad` (the repo root is the plugin).
- `preview.png` for the plugin marketplace card; README: removal instructions.
- `bin/deskpad setup` installs the gamepad services (an existing different file is backed up as `<file>.deskpad-backup`); DeskPad offers a **Set up** button when they are missing and refreshes them after a plugin update.
## 0.5.0
- English interface by default; translations for all 50 Omarchy languages (`i18n/`).
- Language button in the header: follow Omarchy's language or pick your own.
- Fix: the card stayed wide after leaving edit mode.
- Fix: Esc in the language picker closed the whole window.
- New English screenshots and hero images (`media/`).
## 0.4.1 — 2026-12-12

- Callout lines from every row to its button on the pad drawing (highlighted on hover); rows ordered top-to-bottom like the pad so lines don't cross.
- Pad block centered; labels padded to one width so ✎ / ⚙ line up in a column.
- Layer lists flow top-to-bottom in two columns: A B X Y LB RB LT RT … then the D-pad, View, Menu, Share.
- Picker: arrow keys / D-pad move through groups and actions, Enter picks, Esc closes; modifier picker and confirmations work from the keyboard too.
- Fixed: "Скасувати" in the modifier picker also opened the action picker underneath (clicks now stop at the button).
- Groups "Вкладки" and "Навігація" replace "Назад / Вперед"; fixed group order.
- Logo: diamond with the gamepad (header + assets/logo.svg). Picker uses Omarchy's durations and easing.

## 0.4.0 — 2026-12-11

- Binding editor inside DeskPad: "✎ Редагувати" shows every button (empty ones too); click a row or the button on the pad drawing to pick an action from grouped catalog with search, record your own key combo, or set a shell command.
- Layer chips (LT / Xbox) are clickable in edit mode: pick which button opens the layer; busy buttons ask first, the old modifier becomes free.
- Conflict prompt when an action is already on another button: move it here or keep both. The cheatsheet can only be moved, never removed.
- Stick role chooser (cursor / scroll / off) next to speed and dead zone.
- "Скинути до стандартних" with confirmation. Every change keeps a backup (~/.config/deskpad/backups) and rolls back automatically if makima fails to start.
- Undo / Redo (Ctrl+Z, Ctrl+Shift+Z) added to the "Клавіші" group.
- Watcher reads layer buttons, cheatsheet button and stick roles from ~/.config/deskpad/settings.json.
- makima.service: no start-rate limit (many quick edits no longer block it).

## 0.3.0 — 2026-12-11

- Sticks handled by `deskpad-watch` instead of makima: round dead zone, response
  curve, sub-pixel movement (no 45° snapping). Right stick = cursor, left = scroll,
  LT held = left stick moves the cursor too. Speed/dead-zone sliders still apply.
- LT is a pure modifier layer: LT+A drag = move window, LT+B drag = resize,
  LT+Y close, LT+X fullscreen, LT+D-pad focus.
- Hint bar at the bottom while LT or Xbox is held; checkbox to turn it off.
- Game mode toggles only after holding Xbox + View for 1 s.
- Gamepad virtual keyboard follows the main keyboard layout.
- Repo, `dev/install`, versioned plugin deploys.

## 0.2.0

- Omarchy shell plugin (overlay) using the shell's own components, theme and corners.
- Stick settings panel (speed, dead zone).

## 0.1.0

- makima config with labelled bindings, standalone quickshell cheatsheet.
