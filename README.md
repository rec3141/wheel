# Wheel

A first-person game through the six realms of the Wheel of Life, built like a 1993 raycaster
and painted like a thangka. Godot 4.3.

- Play in a browser (desktop or phone in landscape): https://rec3141.github.io/wheel/
  (built by `.github/workflows/pages.yml` on every push)
- Design: `docs/technical_design_sketch.md`; code map: `docs/ARCHITECTURE.md`; agent notes: `CLAUDE.md`
- Run locally: `godot --path . -- --realm hell`; tests: `godot --headless --path . res://tests/runner.tscn`

Controls: WASD / left stick move, mouse / right stick / arrows turn, click / Space / RT fire,
E / A use, Shift sprint, F1 debug overlay. On a phone: left thumb stick, drag right side to look,
FIRE / USE / RUN buttons, INFO toggles the overlay.
