# Wheel — working notes for agents

Godot 4.3, GDScript. Renderer: Forward+ on desktop (Vulkan), GL Compatibility on web.
Design: `docs/technical_design_sketch.md`. Fidelity ladder and the 3D plan: `docs/FIDELITY.md`.
Architecture: `docs/ARCHITECTURE.md`. Events: `docs/EVENTS.md`. Asset names: `docs/ASSETS.md`.
Research briefs (art, texts, audio): `docs/research/`.

## Commands
- Godot binary: `$GODOT` (in this container: `/opt/godot/Godot_v4.3-stable_linux.x86_64`).
- After adding or renaming a `class_name`, refresh the class cache: `$GODOT --headless --path . --import`.
- Tests: `$GODOT --headless --path . res://tests/runner.tscn` (exit code = failures).
  One suite or test: `WHEEL_TEST=test_hell.gd $GODOT --headless --path . res://tests/runner.tscn`.
- Screenshots use Vulkan via lavapipe (software; slow but faithful). `WHEEL_DRIVER=opengl3` for the old path.
- Screenshot without a display: `GODOT=$GODOT tools/shot.sh <realm> <out.png> [yaw_deg] [frames] [seed]`.
  Extra args go after `--` to the game: `--realm`, `--seed`, `--yaw`, `--spawn demon,lure` (sprites in a row in front of you).
  Look at the screenshots: the Read tool shows images.
- Run the game: `$GODOT --path . -- --realm hell`.
- 3D assets (CC0 + AI-generated, never committed): `python3 tools/assets3d/fetch.py`, then `--import`.
  Load by id with `Assets3D` (falls back when not fetched). See `docs/ASSETS3D.md`.

## Rules
- Simulation is pure: `World` and everything it owns are RefCounted, ticked at 60 Hz, no nodes.
  Rendering, audio and UI only read the world and listen on the Bus. Tests drive worlds headless.
- Systems talk through `Bus.emit(name, dict)` / `Bus.subscribe(name, callable)`. Register every new
  event name in `docs/EVENTS.md`. Realms may read `Game` (persistent state) directly.
- Every tunable number goes in `data/tuning.json` (own section per system) or the realm's JSON, read
  with `Tuning.f("section.key", default)`. No magic numbers in realm logic.
- A realm = `data/realms/<id>.json` + `realms/<id>.gd` (extends Realm) + optional
  `data/chunks/<id>.json`. No realm-specific code in `core/`.
- Seeded randomness only: use `w.rng` in sim code, never `randf()`.
- GDScript typing: the project treats "cannot infer type" as an error. When the right-hand side is
  a Dictionary lookup, an untyped variable or a `w.something` chain, write `var x: float = ...` not `:=`.
- Every sound cue that matters gets a visual twin: `Bus.emit(&"cue", {"name": ..., "text": ...})`.
- Add a test for each trap and exit (`tests/test_<realm>.gd`, extends `T`; see `tests/test_core.gd`).
- Shared files (`core/*`, `scenes/main.gd`, `render/pipeline.gd`, `data/tuning.json`): keep edits
  small and additive; don't reformat or rewrite other people's code. Re-read right before editing.
- Don't commit; the lead commits.
