# DeskPad — notes for agents

Gamepad → desktop control for Omarchy. Owner: multi-man (Ukrainian-speaking; reply in Ukrainian).

## Layout
- Repo root = the Omarchy shell plugin `multi-man.deskpad` (kind overlay), so `omarchy plugin add <repo>` works: `manifest.json`, `DeskPad.qml`, helper `bin/deskpad` (data / bind / pref / setup …), `i18n/`. `bin/deskpad setup` installs the services from `service/`, `systemd/`, `config/`.
  Shell IPC target `deskpad`: `omarchy-shell deskpad toggle`, `omarchy-shell deskpad hint xbox|lt|none`.
- `service/deskpad-watch.py` — user service: sticks (own uinput "DeskPad Sticks"), hint bar trigger, game mode (Xbox+View 1 s), layout sync. Not grabbing the pad (makima GRAB_DEVICE=false). Test with a fake pad: `DESKPAD_DEV=/dev/input/eventN`.
- `bin/gamepad-mode`, `bin/gamepad-help`; `systemd/` user units; `config/makima/` default bindings.
- Deploy: `dev/install` (all) or `dev/install sync` (plugin only). Always deploy via a fresh `v<time>/` folder (shell caches QML by URL).

## Rules
- QML: `textFormat: Text.PlainText` for anything from config. No `layer`/`Binding` names (clash with QtQuick).
- Never let a change lock the user out: View (cheatsheet) and Xbox+View (game mode) must always exist.
- Bump version in `manifest.json` + CHANGELOG for every user-visible change; 1.0.0 = first public release (GitHub + Omarchy plugins site).

## Roadmap to 1.0 — in-plugin binding editor (agreed with the user 2026-12-11)
- "✎ Редагувати" toggle. View mode = only bound buttons (as now). Edit mode = every button incl. empty ("— не призначено").
- Click a button (row or on the drawing) → action picker: groups left, actions right, search; plus custom key combo (recorded), custom command, clear.
- Action groups: mouse; keys (Enter, Esc, Tab, Space, Backspace, Delete, arrows, Home/End, PgUp/PgDn, copy/paste/cut/undo/redo/select all);
  windows; window groups (Super+G toggle group, move out, next/prev in group…); workspaces (next/prev, 1–10, move window to, scratchpad/hidden Super+S);
  launch (Omarchy menu, apps, terminal, browser, files, Herdr, any .desktop app); system (volume, media, screenshot, recording, notifications, lock, power);
  navigation "Назад/Вперед" (works in browser AND file manager — don't call it "browser"), tabs (next/prev/new/close, reload, zoom);
  language/text (dictation hold/toggle, switch layout, emoji); DeskPad (cheatsheet, game mode); custom.
- Layers LT / Xbox: click the layer chip → choose which button is the layer modifier; only FREE buttons are offered. If the button is in use, ask, then move it (old place becomes empty).
  In edit mode each layer lists all buttons; picking an action shows it immediately.
- Conflicts: picking an action already bound elsewhere → "вже на B — перенести?" → moves it.
- View/cheatsheet cannot be deleted or cleared — only moved to another button (old place empties).
- Safety: each change written immediately; backup before write; if makima fails to start → auto-restore; "Скинути до стандартних". Undo/Redo are just actions in the "Клавіші" list (Ctrl+Z, Ctrl+Shift+Z).
- NO separate short-press vs hold actions (user rejected the idea).
- "Editor" here = the DeskPad binding-edit mode in the plugin (not Unreal). It is used with the gamepad cursor like a mouse (stick + A = left click) — nothing special.
