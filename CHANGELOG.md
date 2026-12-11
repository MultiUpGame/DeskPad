# Changelog

Versions follow semver. 0.x are pre-releases; 1.0.0 is the first public release.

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
