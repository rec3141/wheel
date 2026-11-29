# Architecture

Follows `technical_design_sketch.md`. This page is the map of the code.

```
core/                 pure simulation + persistent state
  bus.gd              autoload Bus: synchronous named events (dicts)
  tuning.gd           autoload Tuning: data/tuning.json by dotted path, overrides, F5 reload
  game.gd             autoload Game: run seed, karma, ledger, recorder, gates, flow between lives
  world.gd            World: one life. level + player + entities + perception + stance + realm + director
  grid.gd             Grid: cells, doors, DDA raycast, LOS, BFS/A*, circle collision
  level.gd            Level: chunk slots on a macro grid, assembly from seed, Pig swap with reachability check
  player.gd           PlayerState: yaw-only kinematics
  input_frame.gd      InputFrame: one tick of intent (devices, tests and echoes all produce these)
  input_reader.gd     InputReader (Node): devices -> InputFrame, InputMap actions
  entity.gd           Entity: base salient (pos, kind, archetype, view hints)
  kit/pursuer.gd      approaches weaving, strikes, dissolves under Hold
  kit/bystander.gd    waypoint loop, needs-help, Tend
  kit/lure.gd         drifts, sharpens with dwell, recedes under Pursue
  perception.gd       visible cells (90-ray fan), per-salient angle/dist/gaze/dwell
  stance.gd           StanceClassifier: attack/charge/retreat/pursue/hold/ignore/tend/absent, probes
  karma.gd            six values, fast/slow, capped pushes
  router.gd           softmax routing over data/routing.json, human gate
  director.gd         spatial trust budgets, the Pig, the Snake, frustration level
  recorder.gd         semantic log, novel-event detection, route repetition
  echo.gd             EchoStore (on Game): rolling 10 s buffer, landmark-local clips, echo playback
  signatures.gd       Signatures (on Game): five habit detectors; frames()/behaviour() play them back exaggerated
realms/realm.gd       base class; realms/<id>.gd per realm
realms/generated.gd   interpreter for Weaver realm variants (data only; docs/WEAVER_SCHEMA.md)
weaver/               the Weaver, optional BYOK agent (docs/WEAVER.md): weaver.gd (node: settings,
                      budgets, queue, apply, replay), client.gd (raw HTTP Messages API), digest.gd,
                      schema.gd (validators + tool defs), registry.gd, mock.gd
ui/weaver_settings.gd F9 / pause W / touch WEAVER: key, model, toggles, budgets, "what was sent"
realms/realm_text.gd  RealmText: on-screen lines from data, with source/rights (US-only lines swap to alt)
render/
  pipeline.gd         world SubViewport (profile res or "native") -> post SubViewport (ping-pong only
                      for the melt) -> safety limiter -> native nearest upscale; rebirth cross-fade
  safety*.gdshader    always-on limiter: 16x9 regions, max luma step/frame, flash rate cap, brightness cap
  scent.gdshader      dog scent ribbons (entity.state.trail)
  presets.gd          data/render/presets.json: reference profile per realm and body (--profile)
  world_view.gd       meshes per slot, billboards per entity, camera
  world.gdshader      walls/floors: unlit texture + fog + shimmer
  billboard.gdshader  Y-billboard sprites, dithered alpha
  post.gdshader       one pass: echo (bat, depth-encoded world), sharpen, bloom, dichromat, grade,
                      vignette, sterile HUD, melt feedback, palette + dither, cross-fade, flash
  assets.gd           texture/sprite/palette loading with generated fallbacks
  tiers/world3d/      the free-3D view tier (docs/FIDELITY.md): a profile with "tier": "world3d"
                      is drawn by World3DView (Pipeline._pick_view); the grid stays the walkable blueprint
    world3d_view.gd   camera, actors per entity, decay easing, shared uniforms; tools --camera/--decay/
                      --quality/--stats/--spec/--w3d
    environment.gd    W3DEnv: quality presets (tuning world3d.presets), Compatibility fallback, sky/GI/fog/post
    decay.gd          W3DDecay: decay = 1 - realm.merit -> sign strengths (spec "decay.signs")
    mats.gd           W3DMats: shader material registry (shared uniforms each frame)
    build/            scene builders named by data/scenes/<realm>.json "builder" (gods: heaven.gd + arch,
                      flora, clouds, flowers, airavata); kit.gd = MeshKit procedural meshes
    actors/           3D stand-ins by archetype (deva, garland, marker, generic)
    shaders/          sky, lapis ground, gem, water, clouds, lotus, bodies, halos, rays...
  assets3d.gd         Assets3D: PBR materials, HDRI skies, glTF and AI-generated models by lock id,
                      with fallbacks when not fetched (docs/ASSETS3D.md)
ui/hud.gd             crosshair, health, face, messages, cue captions
ui/debug_overlay.gd   F1: stances, karma, routing odds, director, realm lines
ui/pause_menu.gd      Esc/Start: pause outside the fiction; Q quits (resume at the start of the life)
ui/retry_prompt.gd    after a death: Return (merit) or Let go
scenes/main.gd        boots a run, ticks World in _physics_process, swaps lives
data/                 tuning.json, routing.json, karma.json, game.json, realms/*.json, chunks/*.json,
                      scenes/<realm>.json (free-3D scene specs: builder, cameras, layout, decay signs)
tests/                runner.tscn + test_*.gd (extends T from helpers.gd)
tools/shot.sh         headless screenshot via xvfb
tools/assets3d/       fetch.py: CC0 fetch from assets3d.lock.json into assets3d/ (gitignored), AI-3D import
```

## Tick (60 Hz, World.tick)
input -> player.apply -> entity.tick -> perception.update -> stance.update (emits `stance`)
-> World.tick_hooks (Game: echoes, signatures see the raw InputFrame) -> tend handling -> realm.tick -> director.tick -> despawn -> `second` once per sim second.

## A life
`Main.start_life(id)` -> `Game.begin_life(id)` returns a context -> `World.new(id, seed, ctx)`
loads `data/realms/<id>.json`, builds the Level, places the player on marker `p`, loads
`realms/<id>.gd`, calls `setup()`. A realm ends the life with `exit_to(next)` or the player dies;
`World.end_life` emits `life_ended`; `Main` asks `Game.after_life(info)` for the next realm
(`bardo` after any life, the router after the bardo, or `info.next`).

## Realm JSON
```
name, profile{resolution, fov_deg, palette, dither, fog{color,start,end}, light,
  textures (set name), post_params{...}, movement{speed_scale}, eye_height},
pig (bool), snake{cooldown}, hud{health, face}, start_yaw_deg,
level{filler_tags, slots[{id, at, chunk?, rot?}], links[[a,b]]},
karma{ "<key>": {karma_key: weight} }   # overrides data/karma.json defaults
spawns, hints, bleed ...                 # realm-defined
```

## Chunks
8x8 cells, rows of `#` wall, `.` floor, `D` closed door; markers on floor:
`p` start, `g` gate/exit, `m` monster, `b` bystander, `l` lure, `o` object, `w` whisper, `x` echo spot.
Borders are forced to wall except 2-cell sockets at edge midpoints where slots link.
Landmarks (`"landmark": true`) never change; filler is drawn by tag and can be re-rolled (the Pig).

## Flow between lives, save, retry
- After any life: `bardo`, unless `info.next` (exits) or cause `finale` (run over). The bardo calls
  `Game.route_now(w.rng)` itself and exits to the result; each roll appends one "why this realm" line
  to `Game.route_log` (shown in the F1 overlay).
- Realm JSON flags: `"interlude": true` (bardo, practices: no karma.end_life, no frustration count),
  `"practice": true` (practices: Game ignores every event for the karma vector, decay included).
- Human gate: `open_gate {gate: human}` (white light, god descent) or earned by karma (Router); the roll
  spends it. Earning it by karma writes a ledger entry, so the finale's ledger is never empty.
- Save (`Game.save()/load_save()`, `user://wheel_save.json`): only {version, realm, run_seed, life,
  karma (fast, slow, merit)}, as checkpointed at the start of the current life. Autosave in
  `begin_life` (Main sets `Game.autosave`; never during screenshots). Booting with no --realm/--seed
  resumes it: same realm, same seed. Ledger, gates, flags, frustration, echoes and signatures live in
  memory for the session only. `Game.register_persist` registers in-memory stores to reset on new_run.
- Retry: on cause "death" (not expired/exit, not interludes) Main offers Return for
  `Game.retry_cost()` merit (`Karma.merit`, earned via the "merit" pseudo-key in karma tables) or
  Let go. `Game.retry()` replays the same life and seed, emits `retry`, pushes the "retry" rows.
  The prompt is skipped when Return is unaffordable (Let go is then the only choice).

## Render profiles
A realm's `profile` (and an animal body's, merged over it) drives render/: `resolution` ([w, h] or
"native"), `palette`, `dither`, `fog`, `light`, `fov_deg`, `eye_height`, `dynamic_lights`,
`post` (effects: echo, dichromat, scent, bloom, melt, sharpen, sterile, fisheye, vignette) and
`post_params` (defaults in tuning.json "render"). A profile with no post, palette or dither skips
the post pass. Reduced motion scales every effect's motion/flash part to ~30%; the safety limiter
(tuning "safety") always runs last; the UI is drawn above it. Reference profiles:
data/render/presets.json. Animal bodies: data/bodies/*.json via realms/animal_bodies.gd
(schema: docs/WEAVER_SCHEMA.md). Screenshot tools: tools/shot.sh (--profile, --flag, --tune,
--script, --flash, --swap; see the header of tools/shot.sh and scenes/main.gd).

## Audio fidelity ladder
The sound climbs the realms with the image. Each realm in data/audio.json has a `fidelity` rung,
applied by audio/audio_director.gd on the `World` bus (every bus but UI passes through it):
bit crush (AudioEffectDistortion LOFI), low-pass, stereo width (StereoEnhance; 0 = mono) and a
reverb tail. It cross-fades over `fidelity_fade` (4 s) at each new life, so a rebirth is heard
sharpening as it is seen. The music is also written for its rung (tools/audio/ladder.py):

| Realm | Render | Music medium | Asset rate | Crush | Low-pass | Width | Reverb |
|---|---|---|---|---|---|---|---|
| hell | 160x90 | 3-voice chiptune (pulse, square, noise) | 22.05 kHz mono | 0.72 | 3 kHz | 0 (mono) | 0 |
| ghosts | 240x135 | tracker, 8-bit samples | 22.05 kHz mono | 0.5 | 5 kHz | 0.3 | 0.06 |
| animals | 320x180 | 2-op FM | 32 kHz mono | 0.3 | 8 kHz | 0.6 | 0.06 |
| bardo | 480x270 | soft sines, sampled-sounding | 32 kHz mono | 0.15 | 11 kHz | 0.8 | 0.15 |
| asuras | 640x360 | sampled-sounding (physical models) | 32 kHz mono | 0.06 | 15 kHz | 0.9 | 0.05 |
| humans | native | clean, natural | 44.1 kHz mono | 0 | open | 1.0 | 0 |
| gods, finale | supersampled | dense layered stereo | 48 kHz stereo | 0 | open | 1.6 | 0.3 |

The Hell riff cut is a player volume change and stays on the same frame at any rung; Hell has no
reverb tail, so the cut is dry. tests/test_audio.gd checks that the ladder is monotonic. Details:
audio/README.md.
