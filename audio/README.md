# audio/: the runtime

`AudioDirector` (a Node, added by `scenes/main.gd`) plays everything. It only
listens on the Bus and reads the World (and the pipeline's SubViewport for 3D
audio). `MusicMachine` is the pure state machine it drives, one per life.
Data: `data/audio.json`. Options: `data/tuning.json` "audio". Assets:
`assets/audio/` built by `tools/audio/` (see its README).

## Buses (created in code, `_ensure_buses`)

`Master` (mono downmix option, limiter) <- `Music`, `Stingers`, `Ambience`,
`Positional`, `SFX`, `UI`. Every stem gets its own bus `<realm>.<stem>`
(sending to `Music`, or to the bus its data names, e.g. `Ambience`); the god
layers share `gods.layers` with a low-pass that follows decay. Stingers duck
`Music` by `audio.duck_db` and release over `audio.duck_release`.

## data/audio.json

Per realm (`realms.<id>`; `use` aliases another realm and overrides keys;
unknown realms get `default`):

- `stems` {key: {asset, bus?, sync?, pitch?}}: every stem starts at life start,
  silent, so a sync group is sample-locked and a state change is only ever a
  volume change.
- `states` {name: {stems {key: dB}, fade, fades {key: s}, enter [plays], cue,
  after [s, next], layers dB, whispers dB, pulse_bpm}}. Stems not listed are
  silent.
- `rules` [{on, match, match_not, from, once, to, quantize "bar", fade, play,
  cue, param {name, field|value, map}, op "silence"|"echoes"}]. `{field}` in
  an asset or state name is filled from the payload.
- extras: `whispers` (emitters in wall cells), `layers` (god-realm loops with
  random gaps, pitch choices and decay), `pulse` (heartbeat from fear or the
  nearest pursuer), `param_gain`, `bodies` (animal body -> state, footsteps),
  `swap` (finale: weapon sounds become bowl plucks), `steps`, `home_pitch`.

Global: `rules` (run after the realm's own), `sfx_names` (Bus `sfx` {name}
-> asset), `cue_sounds` (a captioned cue with no sfx of its own), `landmarks`
(chunk `"sound"` -> loop + caption), `entities` (loops that follow an entity,
e.g. the moth's flame pull, pitch rising as it nears), `steps`.

Bus `music` drives a realm directly: {state, volume?} enters a state,
{cue} matches realm rules (hell: riff_start / riff_falter / riff_cut / riff_resume;
asuras: asura_skirmish / asura_drop; gods: gods_layers / gods_fade),
{param, value} sets a parameter. Internal events `audio_still` {seconds}
and `audio_moving` (the player stopping and starting) feed the machine only
(humans: six seconds of stillness clears the radio chant).

Events a new World emits while it is being built (its realm's `setup()`)
arrive before Main presents it; the director buffers everything from
`life_started` to `life_presented` and replays it to the new life's machine.

## Positional audio

`AudioStreamPlayer3D` under a `Node3D` in `pipeline.viewport` (the SubViewport
that owns the 3D world). The director switches on
`viewport.audio_listener_enable_3d`, so the world camera is the listener and
panning matches the picture. Whispers sit in wall cells (next to `w`
markers, or the positions the ghosts realm sends, or `auto` random wall
cells), with a through-wall low-pass (`attenuation_filter_cutoff_hz` 2.5 kHz)
that opens to 8 kHz when the player puts an ear to the wall; each whisper
near the player captions its direction. Landmark loops play from their
chunk's centre at -10 dB until the chunk is entered, then rise over 2 s with
a one-time caption. Bat echoes are raycast at the click (5 rays, delay
2d/343, gain (1.5/d)^2, panned to the hit point).

## The Hell cut: latency

Requirement: the riff stops within about 100 ms of the first Hold, never
waiting for a beat.

Path: the stance classifier labels Hold in `World.tick` (physics, 60 Hz);
`realms/hell.gd` emits Bus `music` {cue: riff_falter} in the same tick; the
director's Bus callback runs synchronously inside that `emit`, the machine
returns the `falter` state with fade 0, and the director sets the riff,
drums and chug players to -80 dB before `emit` returns (asserted in
`tests/test_audio.gd: test_director_cuts_on_the_same_frame`). Godot's mixer
ramps a volume change linearly across one mix block (512 frames), so the
fade is 10.7 ms at 48 kHz / 11.6 ms at 44.1 kHz, inside the 25 ms budget.

Measured (Movie Maker, `--fixed-fps 60`, which mixes audio in lockstep with
frames):

```
xvfb-run -a $GODOT --path . --rendering-driver opengl3 --resolution 320x180 \
  --write-movie /tmp/m/f.png --fixed-fps 60 --quit-after 240 -- \
  --realm sandbox --new 1 --audio-probe 150
```

`--audio-probe N` emits `music {state: cut}` at physics frame N and mutes
every bus but the music, `--audio-log` prints each cut. Result: the event
was applied 0.13 ms after `emit` (same physics frame 150 / process frame
149); in the recorded WAV the riff's peak envelope falls from -28 dBFS to
below -84 dBFS between 2.485 s and 2.496 s, i.e. the ramp starts in the first
mix block after the event's frame and lasts one block (about 11 ms); the
drilbu enters 150 ms later.

Wall-clock budget, worst case:

| Stage | Desktop | Web export |
|---|---|---|
| Hold detected -> event (one physics tick) | <= 16.7 ms | <= 16.7 ms |
| Event -> volume set | < 0.2 ms (same call) | same |
| Wait for the next mix block | 0-11.6 ms | 0-11.6 ms |
| Mixer ramp (one block) | 11.6 ms | 11.6 ms |
| Output latency (`AudioServer.get_output_latency()`) | ~15 ms (Godot default) | ~50 ms default (`audio/driver/output_latency.web`) plus the browser's own 10-40 ms |
| **Total** | **about 55 ms** | **about 90-130 ms** |

The engine side is about 40 ms. On the web the output latency dominates and
the worst case can pass 100 ms; lowering `audio/driver/output_latency.web` in
project.godot (owned by the lead; not changed here) to about 20-30 ms brings
it back inside budget at some risk of crackle on slow machines. The visual
twin (`cue` riff_falter / riff_cut, emitted by the realm in the same tick)
has no such latency.

Note the Hold itself is judged over `stance.window` (0.75 s) by the
classifier; that is design, not audio latency. The cut follows the
classifier's first Hold event.

## Options (data/tuning.json "audio")

Per-bus dB (`master_db`, `music_db`, `stingers_db`, `ambience_db`,
`positional_db`, `sfx_db`, `ui_db`); `reduced_intensity` (music -6 dB,
stingers -6 dB, SFX -4 dB and a limiter on SFX/Stingers/UI, so nothing
jumps); `reduce_high_freq` (-6 dB shelf above 6 kHz on SFX/Stingers/UI);
`mono`; `bat_click_pitch`; `duck_db`, `duck_release`, `realm_fade_out`.
Call `AudioDirector.apply_options()` after changing them at runtime.
