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

## Dev affordances (preview builds)
- `F2` or `` ` `` opens the dev menu (touch: the DEV button): jump to any realm, pick an animal body,
  end the life now, die, serve the karmic sentence, heal, god mode, sim speed, karma +/-, merit,
  open the human gate, new run. The sim pauses while it's open.
- `F3` skips to the next realm, `F4` ends this life (on to the bardo), `F1` toggles the overlay.
- Web URL parameters: `?realm=gods`, `?seed=7`, `?dev=0` (hide dev tools), `?new=1` (ignore the save).
- Desktop: `godot --path . -- --realm asuras --seed 7 --dev 1`.
- Turn dev tools off for a release: `dev.enabled` in `data/tuning.json`.
