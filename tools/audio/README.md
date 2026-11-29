# tools/audio: Wheel's sound, synthesized

Every sound in the game is rendered here from code: no samples, no
recordings. The recipes and their numbers are in `docs/research/audio.md`
(section numbers are cited in each render's docstring); the proof of concept
in `docs/research/audio_poc/synth.py` is imported, not copied.

```
python3 tools/audio/build_all.py              # all assets (about 75 s on 4 cores)
python3 tools/audio/build_all.py hell_riff    # only some (manifest entries are merged)
python3 tools/audio/build_all.py --list       # names, loudness class, loop flag
python3 tools/audio/spectrograms.py [names]   # PNGs in tools/audio/spectrograms/ + numeric checks
```

Needs `numpy`, `scipy`, `pyloudnorm` (`pip install scipy pyloudnorm`) and
`ffmpeg` with libvorbis. `matplotlib` for spectrograms only. Output:
`assets/audio/<name>.ogg` (mono Ogg Vorbis, everything) and
`assets/audio/manifest.json` (per asset: file, loop, rate, frames, seconds,
measured LUFS and true peak, seam checks, bpm/bars for metric stems, the
recipe line). The runtime reads the manifest for loop flags and bar lengths.
`--wav` writes 44.1 kHz WAV instead (debugging only; nothing in the game
expects WAV).

## Files

| File | What |
|---|---|
| `dsp.py` | Toolkit on top of the POC: FFT filters (zero-phase, circular), periodic LFOs, `wrap` / `xfade_loop`, circular reverb, control-rate additive synthesis, STFT time-varying filter |
| `instruments.py` | Chant (Gyuto formants on h5/h10), dungchen pair, rubbed bowl, tingsha, nga, damaru, conch, gyaling, guardian horn, whispers, growl, fire, wind, drip, hum, insects, footsteps |
| `catalog.py` | Every asset, registered with `@sound(name, class, loop=..., **meta)` |
| `build_all.py` | Render, master, encode, verify, write the manifest |
| `spectrograms.py` | Spectrogram + envelope PNGs, harmonic levels, sweep range, chord partials, phone pattern |

## Mastering (build_all.build_one)

1. Render at 44.1 kHz with `np.random.default_rng(crc32(name))`: deterministic
   (rebuilding gives byte-identical OGGs on the same ffmpeg), and adding a
   sound never changes another.
2. 20 Hz DC block (renders already high-pass at 28 Hz: audio.md section 5).
3. Gain to the class target (BS.1770 integrated, pyloudnorm; clips shorter
   than 0.4 s are measured over their whole length), then a look-ahead
   true-peak limiter (4x oversampled, circular for loops) if the peak would
   pass -2 dBTP. The limiter may take at most 4 dB; beyond that loudness is
   given up instead (reported as `limited_db` and a lower `lufs`).
4. Resample (FFT, circular for loops so they stay seamless): beds and landmark
   loops 24 kHz, music and whispers 32 kHz, transients 44.1 kHz. Encode Vorbis
   (q0 beds and landmarks, q2 music, q4 transients; tonal landmark loops q2);
   one-shots get a 20 ms silent tail because Vorbis trims the stream end.
5. Decode the OGG again and re-measure: length (loops must decode to exactly
   their frame count), LUFS, true peak, clipping, and for loops the seam:
   high-passed energy across the wrap against the rest of the file (or the
   same bar line mid-loop for metric stems), plus the sample step at the
   wrap. A build with any problem exits non-zero.

| Class | Target | Used for |
|---|---|---|
| stem | -29 LUFS | music stems; 3-4 together make the loudest state about -24 LUFS |
| bed | -32 | ambience beds under the music |
| landmark | -30 | positional landmark loops |
| whisper | -27 | whisper phrases in walls |
| music1 | -26 | one-shot music (drilbu, bowls, bardo tones, god layers) |
| stinger | -22 | rebirth, ledger, gates |
| sfx | -20 | weapons, impacts, realm events |
| step | -30 | footsteps |
| ui | -26 | UI, practice breath |

Last build: 157 assets, 7.3 MB. Every asset within 0.5 dB of its target
except seven peaky transients that hit the 4 dB limiter cap
(`bat_click` and `bat_echo` -28, `lash` -25, `sfx_hit_wall` -21,
`moth_crackle`/`asura_clash` about -27, `stinger_gate_slam` -23.5).
Highest true peak -1.8 dBTP, no clipped samples, every loop seam OK.
Summed states, decoded and mixed at their data/audio.json gains:
hell `riff` -24.0 LUFS (the loudest state; target -24), asuras `battle`
-25.5, gods `bliss` -25.9, finale `mara` -26.6, bardo -27.1, ghosts
`threat` -27.8, humans -30.5, animals `forest` -31.6.

## Loops

Loops are seamless by construction, one of:
- `wrap` (metric stems: render with a tail, fold it onto the start, so a
  ringing chord continues on the next pass; the Hell riff stems are exactly
  504000 samples = 8 bars at 168 BPM, the asura stems 8 bars at 128 BPM);
- circular placement, circular filters and circular reverb (noise beds);
- frequencies quantised to whole cycles per loop (`qf`: chord, hum, phone);
- `xfade_loop` (drones with free-running jitter: 2-3 s equal-power crossfade).

## Checks worth repeating

`spectrograms.py` prints: the god drone's harmonic levels (h5 and h10 the
strongest, as in Gyuto chant), the bat sweep (about 9 -> 3.5 kHz), the
bardo chord partials (55, 58, 220, 233, 311, 415 Hz) and the phone's
400/200/400 ms pattern. Look at the PNGs after changing a recipe.

## Adding a sound

Write `@sound("name", "class", loop=...)` in `catalog.py` with a docstring
saying which recipe it follows, build it by name, then reference it from
`data/audio.json` (a stem, a state's `enter`, a rule's `play`, `sfx_names`
for a realm's Bus `sfx` name, `cue_sounds`, or a landmark `sound`).
`tests/test_audio.gd` fails if data/audio.json names an asset the manifest
lacks, or a chunk's `"sound"` has no loop.

## Sensitivity

Chant is vowels only (no mantra syllables). No kangling or chod damaru: the
hell guardian is a generic synthetic horn. The drilbu is used only at moments
of insight (the Hell cut, the finale). The singing bowl is used as a sound,
never captioned as an old ritual object.
