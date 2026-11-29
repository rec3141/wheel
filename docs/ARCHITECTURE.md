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
render/
  pipeline.gd         SubViewport at realm resolution -> TextureRect + post shader
  world_view.gd       meshes per slot, billboards per entity, camera
  world.gdshader      walls/floors: unlit texture + fog + shimmer
  billboard.gdshader  Y-billboard sprites, dithered alpha
  post.gdshader       palette quantise + dither + realm effects
  assets.gd           texture/sprite/palette loading with generated fallbacks
ui/hud.gd             crosshair, health, face, messages, cue captions
ui/debug_overlay.gd   F1: stances, karma, routing odds, director, realm lines
scenes/main.gd        boots a run, ticks World in _physics_process, swaps lives
data/                 tuning.json, routing.json, karma.json, game.json, realms/*.json, chunks/*.json
tests/                runner.tscn + test_*.gd (extends T from helpers.gd)
tools/shot.sh         headless screenshot via xvfb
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
