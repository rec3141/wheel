"""
Every asset Wheel ships, as a render function registered with @sound.

    name     asset name (assets/audio/<name>.ogg|wav), the name code uses
    cat      loudness class (see master.TARGETS): stem, bed, landmark, whisper,
             music1 (one-shot music), stinger, sfx, step, ui
    loop     True if the runtime loops it; the render must then be seamless
             (built with dsp.wrap, dsp.xfade_loop, circular filters/reverb or
             frequencies quantised to the loop length)
    meta     extra fields copied to assets/audio/manifest.json (bpm, bars...)

Recipes and numbers come from docs/research/audio.md; section numbers are in
the docstrings. Randomness: each render gets its own Generator seeded from a
CRC of its name, so adding a sound never changes another one.
"""
from __future__ import annotations

import numpy as np

from dsp import (SR, n_of, t_axis, db, t60_to_rate, phase_from_freq, resonance, env_adsr,
                 modal_bank, karplus_strong, bell_strike, drilbu_ring, cymbal_stroke, bat_chirp,
                 kick, snare, amp_sim, hp, lp, bp, peak_eq, high_shelf, padded, white, pink, brown,
                 loop_lfo, smooth_noise, wrap, xfade_loop, place, fade_edges, norm, poisson_times,
                 reverb, convolve, make_ir, additive, rumble_block, BOWL_RATIOS)
import instruments as ins

REGISTRY: dict[str, dict] = {}
_CACHE: dict[str, np.ndarray] = {}


def sound(name, cat, loop=False, **meta):
    def deco(fn):
        REGISTRY[name] = {"fn": fn, "cat": cat, "loop": loop, "meta": meta}
        return fn
    return deco


def shared(key, fn):
    """Render a building block once per process (e.g. the radio chant that
    two assets filter differently, so they can crossfade in sync)."""
    if key not in _CACHE:
        import zlib
        _CACHE[key] = fn(np.random.default_rng(zlib.crc32(key.encode())))
    return _CACHE[key]


def qf(f, L):
    """Quantise a frequency so a whole number of cycles fits in L seconds:
    a sum of such sines is exactly periodic, so the loop is seamless."""
    return max(1, round(f * L)) / L


def tone_loop(freqs_amps, L, rng, harmonics=((1, 1.0),)):
    t = t_axis(L)
    out = np.zeros(len(t))
    for f, a in freqs_amps:
        for k, ha in harmonics:
            out += a * ha * np.sin(2 * np.pi * qf(f * k, L) * t + rng.uniform(0, 6.28))
    return out


def drone_loop(render, L, X=2.0):
    """Render L + X seconds with render(dur) and crossfade into a loop."""
    return xfade_loop(render(L + X), n_of(L), n_of(X))


def swell(x, attack):
    """Raised-cosine attack: the bardo rule (no attack faster than 300 ms)."""
    a = n_of(attack)
    x = x.copy()
    x[:a] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, a))
    return x


# ===========================================================================
# HELL (3.1): riff in loopable, sample-locked stems + fire + the silence
# ===========================================================================

HELL_BPM = 168.0
HELL_S16 = 60.0 / HELL_BPM / 4
HELL_BARS = 8
HELL_L = n_of(HELL_BARS * 16 * HELL_S16)           # 504000 samples = 11.43 s
B1 = 61.74
# 16 steps per bar: m muted root, P power chord, T tritone stab, F power on
# the flat second (C2) for the turnaround, . rest. Bars 4 and 8 turn around.
HELL_PATTERN = [
    "m m m . m m P . m m m . m m T .",
    "m m m . m m P . m m m . m m T .",
    "m m m . m m P . m m m . m m T .",
    "m m P . T . P . m m P . T . P .",
    "m m m . m m P . m m m . m m T .",
    "m m m . m m P . m m m . m m T .",
    "m m m . m m P . m m m . m m F .",
    "m m P . T . P . T . F . T . T .",
]
HELL_META = {"bpm": HELL_BPM, "bars": HELL_BARS, "beats_per_bar": 4, "sync_group": "hell"}


def _hell_steps():
    for b, bar in enumerate(HELL_PATTERN):
        for i, step in enumerate(bar.split()):
            yield (b * 16 + i) * HELL_S16, step, b, i


@sound("hell_riff", "stem", loop=True, **HELL_META)
def hell_riff(rng):
    """Full riff: palm-muted chugs, power chords, tritone stabs (2.12)."""
    return _hell_guitar(rng, muted_only=False)


@sound("hell_chug", "stem", loop=True, **HELL_META)
def hell_chug(rng):
    """Explore1 stem: the muted chugs only, same timeline as hell_riff."""
    return _hell_guitar(rng, muted_only=True)


@sound("hell_fire", "bed", loop=True)
def hell_fire(rng):
    """Hot-hell bed: fire roar, hiss and crackles (2.13)."""
    return rumble_block(ins.fire(30.0, rng, crackle_rate=12.0))


@sound("hell_chant", "stem", loop=True)
def hell_chant(rng):
    """After the cut: one chant drone, f0 = 58.27 Hz (the dungchen B-flat),
    no articulation, F2 on h10 (3.1 'the silence')."""
    return rumble_block(drone_loop(lambda d: ins.chant(d, rng, f0=58.27, voices=2), 24.0))


@sound("hell_drilbu", "music1")
def hell_drilbu(rng):
    """The single drilbu strike 150 ms after the cut (3.1)."""
    return drilbu_ring(5.0, rng)


@sound("hell_guardian", "sfx")
def hell_guardian(rng):
    """Hell guardian call: generic synthetic horn at ~43 Hz with growl
    (not a kangling, section 6)."""
    return rumble_block(ins.horn_guardian(rng, 3.0, 43.0))


# ===========================================================================
# HUNGRY GHOSTS (3.2)
# ===========================================================================

def _whisper_one(rng, dur, reverse=False):
    sy = ins.syllables(rng, dur, phrase=(4, 8), gap=(9.0, 9.0), lead=0.15)
    x = ins.whisper(rng, dur, sylls=sy)
    x = fade_edges(x, 0.02, 0.2)
    return x[::-1].copy() if reverse else x


for _i, (_d, _rev) in enumerate([(3.0, False), (3.5, False), (4.0, False), (2.6, False), (4.5, False), (3.2, True)], 1):
    def _mk(d=_d, rev=_rev, i=_i):
        def render(rng):
            """One whispered phrase (3.2): unvoiced formant speech, vowels
            jumping at 4-6 syllables/s, fricatives; #6 is reversed."""
            return _whisper_one(rng, d, rev)
        return render
    sound(f"ghosts_whisper_{_i}", "whisper")(_mk())


@sound("ghosts_voiced", "stem", loop=True)
def ghosts_voiced(rng):
    """Threat state: whispers converge and a voiced pitch appears. Three
    overlapping voiced whisper streams (f0 120-170 Hz), circular in time."""
    L = 16.0
    n = n_of(L)
    out = np.zeros(n)
    for f0 in (120.0, 145.0, 170.0):
        sy = ins.syllables(rng, L + 2, phrase=(4, 8), gap=(0.5, 2.0))
        x = ins.whisper(rng, L + 2, voiced_f0=f0, sylls=sy)
        out += wrap(x, n)
    return hp(out, 120)


@sound("ghosts_thirst", "bed", loop=True)
def ghosts_thirst(rng):
    """Dry clicks (Poisson 1-4/s, 2 ms, 2-4 kHz) and distant water you can
    never reach: drips heard only through the reverb, no direct sound."""
    L = 20.0
    n = n_of(L)
    clicks = np.zeros(n)
    for t0 in poisson_times(L, 2.5, rng):
        c = padded(lambda z: bp(z, 2000, 4000), white(n_of(0.002), rng))
        place(clicks, c * np.hanning(len(c)), t0, rng.uniform(0.3, 1.0), circular=True)
    drips = np.zeros(n)
    for t0 in poisson_times(L, 0.6, rng, lo_gap=0.7):
        place(drips, ins.drip(rng, rng.uniform(600, 900), rng.uniform(1500, 2100)), t0, circular=True)
    wet = convolve(drips, make_ir(4.0, rng, predelay=0.12, bright=3000), circular=True)
    air = lp(brown(n, rng), 250)
    return rumble_block(0.5 * norm(clicks) + 0.8 * norm(wet) + 0.15 * norm(air))


@sound("ghosts_tingsha", "music1")
def ghosts_tingsha(rng):
    """Completed offering: a tingsha pair strike (two clashes 0.3 s apart)."""
    out = np.zeros(n_of(7.5))
    place(out, ins.tingsha(rng, 7.0, 2900.0, 14.0), 0.0)
    place(out, ins.tingsha(rng, 7.0, 2905.0, 12.0), 0.3, 0.7)
    return fade_edges(out, 0.0, 0.5)


def _pour(rng, dur, f_from, f_to, loop=False):
    """Water poured into a bowl: noisy stream through a resonance whose pitch
    falls as the bowl fills (the water-loading formula in 2.1)."""
    n = n_of(dur)
    t = np.arange(n) / SR
    fill = (t % dur) / dur
    fc = f_from * (f_to / f_from) ** fill
    stream = white(n, rng)
    from dsp import tv_filter

    def g(freqs, times):
        ti = np.clip((times * SR).astype(int), 0, n - 1)
        c = fc[ti][:, None]
        return 0.15 + resonance(freqs[None, :], c, 60.0) / 12 + resonance(freqs[None, :], 2.7 * c, 120) / 20
    x = tv_filter(stream, g)
    bubbles = np.zeros(n)
    for t0 in poisson_times(dur, 12, rng):
        place(bubbles, ins.drip(rng, 500, rng.uniform(900, 1600), 0.08), t0, rng.uniform(0.1, 0.4), circular=loop)
    return hp(lp(x, 6000) + 0.5 * bubbles * np.std(x) * 3, 150)


@sound("ghosts_water", "music1")
def ghosts_water(rng):
    """Offering reveal: water poured into a bowl, pitch falling as it fills."""
    x = _pour(rng, 5.0, 900.0, 480.0)
    return fade_edges(x * env_adsr(len(x), 0.3, 0.2, 1.0, 1.2), 0.0, 0.1)


# ===========================================================================
# ANIMALS (3.3): bat, dog, moth bodies, forest, heartbeat
# ===========================================================================

@sound("animals_forest", "bed", loop=True)
def animals_forest(rng):
    """Forest bed: insect stridulation (3-8 kHz chirps at 20-60 Hz pulse
    rate), leaf wind, a soft low air."""
    L = 30.0
    n = n_of(L)
    bugs = ins.insects(L, rng, density=1.5)
    leaves = ins.wind(L, rng, lo=800, hi=4000, whistle=False, gust_every=(6, 14))
    air = lp(brown(n, rng), 300)
    return rumble_block(0.45 * norm(bugs) + 0.6 * norm(leaves) + 0.25 * norm(air))


@sound("animals_heart", "sfx")
def animals_heart(rng):
    """One heartbeat (nga at 55 Hz, lub-dub 120 ms apart). The runtime
    schedules it from a fear parameter, 50-120 BPM, continuous."""
    out = np.zeros(n_of(0.9))
    place(out, ins.nga(rng, f0=55.0, dur=0.8, t60=0.5, center=0.8, stick=False), 0.0, 1.0)
    place(out, ins.nga(rng, f0=60.0, dur=0.7, t60=0.4, center=0.8, stick=False), 0.12, 0.6)
    return lp(rumble_block(out), 600)


@sound("animals_bell", "music1")
def animals_bell(rng):
    """Reveal in the animal realm: after the heartbeat slows, a single small bell."""
    return bell_strike(1480.0, 5.0, rng, amps=(1.0, 0.4, 0.2, 0.08, 0.04),
                       t60s=(4.5, 2.2, 1.2, 0.7, 0.4), split_hz=(3, 5, 7, 9, 11), mallet_ms=1.0)


@sound("bat_click", "sfx")
def bat_click(rng):
    """Echolocation click (2.11): exponential sweep 9 -> 3.5 kHz in 4 ms with
    a Gaussian envelope. Echoes are made at runtime from raycasts."""
    x = np.zeros(n_of(0.03))
    place(x, bat_chirp(rng), 0.002)
    return x


@sound("bat_echo", "sfx")
def bat_echo(rng):
    """The click as an echo returns it: low-passed at 4.5 kHz, softer edges."""
    c = np.pad(bat_chirp(rng, dur_ms=5.0), (n_of(0.002), n_of(0.03)))
    return padded(lambda z: lp(z, 4500, 2), c)


@sound("bat_wings", "stem", loop=True)
def bat_wings(rng):
    """Wing beats: noise puffs at ~11 Hz band-passed 200-800 Hz."""
    L = 4.0
    n = n_of(L)
    t = np.arange(n) / SR
    rate = 44 / L  # 11 Hz, a whole number of beats per loop
    env = (0.5 + 0.5 * np.sin(2 * np.pi * rate * t)) ** 3 * (0.8 + 0.2 * loop_lfo(n, 1.0, rng))
    return bp(white(n, rng), 200, 800) * env


@sound("bat_cave", "bed", loop=True)
def bat_cave(rng):
    """Cave bed: drips through a cave reverb and a distant colony chatter of
    many short 2-5 kHz FM chirps, 20-60 per second."""
    L = 30.0
    n = n_of(L)
    drips = np.zeros(n)
    for t0 in poisson_times(L, 0.8, rng, lo_gap=0.5):
        place(drips, ins.drip(rng, rng.uniform(700, 1000), rng.uniform(1600, 2400)), t0, rng.uniform(0.4, 1.0), circular=True)
    drips = reverb(drips, 3.5, rng, mix=0.55, predelay=0.03, bright=5000, circular=True)
    chat = np.zeros(n)
    for t0 in poisson_times(L, 35, rng):
        d = rng.uniform(0.008, 0.02)
        m = n_of(d)
        tt = np.arange(m) / SR
        f = rng.uniform(3000, 5000) * np.exp(-tt / d * rng.uniform(0.3, 0.8))
        place(chat, np.sin(phase_from_freq(f)) * np.hanning(m), t0, rng.uniform(0.1, 1.0), circular=True)
    chat = lp(convolve(chat, make_ir(2.0, rng, 0.05, 3500), circular=True), 5000)
    return rumble_block(0.8 * norm(drips) + 0.25 * norm(chat) + 0.1 * norm(lp(brown(n, rng), 200)))


@sound("dog_pant", "stem", loop=True)
def dog_pant(rng):
    """Panting at 2.5 Hz: in/out breaths of band-passed noise."""
    L = 4.0
    n = n_of(L)
    out = np.zeros(n)
    for i in range(10):
        for j, (lo, hi, g) in enumerate(((900, 3500, 1.0), (600, 2500, 0.7))):
            d = 0.16
            m = n_of(d)
            b = padded(lambda z: bp(z, lo, hi), white(m, rng)) * np.sin(np.pi * np.arange(m) / m) ** 2
            place(out, b, i * 0.4 + j * 0.2 + rng.uniform(-0.01, 0.01), g * rng.uniform(0.8, 1.0), circular=True)
    return out


@sound("dog_bed", "bed", loop=True)
def dog_bed(rng):
    """The dog's world is brighter and wider: forest with +4 dB above 4 kHz
    and more distant detail."""
    L = 30.0
    n = n_of(L)
    bugs = ins.insects(L, rng, density=2.2, band=(2500, 9000))
    leaves = ins.wind(L, rng, lo=700, hi=5000, whistle=False, gust_every=(5, 12))
    far = np.zeros(n)
    for t0 in poisson_times(L, 0.25, rng):
        far_bark = lp(ins.grunt(rng, 0.18, rng.uniform(300, 450), "a"), 2500)
        place(far, far_bark, t0, rng.uniform(0.2, 0.5), circular=True)
    far = convolve(far, make_ir(1.5, rng, 0.08, 3000), circular=True)
    return rumble_block(high_shelf(0.4 * norm(bugs) + 0.6 * norm(leaves) + 0.2 * norm(far), 4000, 4.0))


@sound("dog_scent", "stem", loop=True)
def dog_scent(rng):
    """Scent trail hum: sine ~280 Hz with FM sparkle; the runtime raises its
    pitch (200 -> 400 Hz) as the scent strengthens."""
    L = 6.0
    t = t_axis(L)
    f = qf(280.0, L)
    mod = 0.004 * np.sin(2 * np.pi * qf(5.0, L) * t)
    x = np.sin(2 * np.pi * f * t + 2 * np.sin(2 * np.pi * qf(3 * f, L) * t) * (0.3 + 0.3 * np.sin(2 * np.pi * t / L)))
    x += 0.3 * np.sin(2 * np.pi * qf(2 * f, L) * t + mod * 50)
    return x * (0.8 + 0.2 * np.sin(2 * np.pi * qf(0.5, L) * t))


@sound("moth_flutter", "stem", loop=True)
def moth_flutter(rng):
    """Wing flutter: noise amplitude-modulated at 40 Hz, band-passed 150-600 Hz."""
    L = 4.0
    n = n_of(L)
    t = np.arange(n) / SR
    am = (0.5 + 0.5 * np.sin(2 * np.pi * 40.0 * t)) ** 2 * (0.7 + 0.3 * loop_lfo(n, 2.0, rng))
    return bp(white(n, rng), 150, 600) * am


@sound("moth_pull", "stem", loop=True)
def moth_pull(rng):
    """The flame's pull: a 220 Hz hum with tremolo. The runtime raises
    pitch and level as the moth nears the light (220 -> 440 Hz)."""
    L = 4.0
    t = t_axis(L)
    x = tone_loop([(220.0, 1.0), (220.0 * 1.003, 0.6)], L, rng, harmonics=((1, 1.0), (2, 0.3), (3, 0.12)))
    return x * (0.75 + 0.25 * np.sin(2 * np.pi * qf(6.0, L) * t))


@sound("moth_crackle", "sfx")
def moth_crackle(rng):
    """Death at the flame: a tiny crackle, then silence."""
    out = np.zeros(n_of(0.5))
    for t0 in np.sort(rng.uniform(0, 0.15, 9)):
        m = n_of(rng.uniform(0.0005, 0.002))
        fc = rng.uniform(1500, 6000)
        b = padded(lambda z: bp(z, fc * 0.7, fc * 1.4), white(m, rng))
        place(out, b * np.exp(-np.arange(m) / (m / 3)), t0, rng.uniform(0.3, 1.0))
    return out


# ===========================================================================
# ASURAS (3.4): polyrhythm, brass, the surrender drop, the tree motif
# ===========================================================================

AS_BPM = 128.0
AS_BEAT = 60.0 / AS_BPM
AS_BARS = 8
AS_L = n_of(AS_BARS * 4 * AS_BEAT)                 # 15.0 s
AS_META = {"bpm": AS_BPM, "bars": AS_BARS, "beats_per_bar": 4, "sync_group": "asuras"}


@sound("asura_drums_a", "stem", loop=True, **AS_META)
def asura_drums_a(rng):
    """Drum group A: three strokes across every two beats (nga 55 and 80 Hz),
    against group B's two: jealousy as two tempos competing."""
    buf = np.zeros(AS_L + n_of(2.0))
    step = 2 * AS_BEAT / 3
    for i in range(int(AS_BARS * 4 / 2 * 3)):
        f = 55.0 if i % 3 == 0 else 80.0
        place(buf, ins.nga(rng, f0=f * rng.uniform(0.99, 1.01), dur=1.4, t60=0.9),
              i * step, (1.0 if i % 3 == 0 else 0.6) * db(rng.uniform(-1.5, 1.5)))
    return rumble_block(wrap(buf, AS_L))


@sound("asura_drums_b", "stem", loop=True, **AS_META)
def asura_drums_b(rng):
    """Drum group B: a steady duple pulse (nga 65 Hz) with rolmo crashes on
    phrase ends and a decelerating roll (battle cry) into bar 1. Alone it is
    the 'single steady pulse' the surrender collapses to."""
    buf = np.zeros(AS_L + n_of(3.0))
    for b in range(AS_BARS * 4):
        place(buf, ins.nga(rng, f0=65.0, dur=1.4, t60=1.0, center=0.3), b * AS_BEAT, 0.9 if b % 2 == 0 else 0.7)
    for bar in (3, 7):
        place(buf, cymbal_stroke(2.5, rng, size=1.0, amp=0.5), (bar * 4 + 3) * AS_BEAT)
    t, gap, lv = (AS_BARS * 4 - 2) * AS_BEAT, 0.06, 0.25
    while t < AS_BARS * 4 * AS_BEAT - 0.05:
        place(buf, cymbal_stroke(1.2, rng, size=0.9, amp=lv), t)
        t += gap
        gap *= 1.25
        lv *= 1.1
    return rumble_block(wrap(buf, AS_L))


@sound("asura_brass", "stem", loop=True, **AS_META)
def asura_brass(rng):
    """Dungchen pairs detuned 3 Hz (aggressive beating), stabs of 0.5-1 s on
    harmonics 2 and 3, on bars 1, 3, 5, 7."""
    buf = np.zeros(AS_L + n_of(2.0))
    for bar, h in ((0, 2), (2, 3), (4, 2), (6, 3)):
        d = rng.uniform(0.6, 1.0) + 0.4
        n = n_of(d)
        env = env_adsr(n, 0.06, 0.2, 0.8, 0.25)
        x = ins.dungchen(d, rng, f0=55.0, partial=np.full(n, float(h)), detune=3.0, env=env)
        place(buf, x, bar * 4 * AS_BEAT)
    return rumble_block(wrap(buf, AS_L))


@sound("asura_clash", "sfx")
def asura_clash(rng):
    """Clash of arms: short cymbal stroke at size 2 (metal on metal) plus a
    noise transient (3.4)."""
    x = cymbal_stroke(0.9, rng, size=2.0)
    x *= np.exp(-np.arange(len(x)) / SR / 0.25)
    tr = padded(lambda z: bp(z, 2000, 9000), white(n_of(0.01), rng))
    place(x, 2 * tr, 0.0)
    return fade_edges(x, 0.0, 0.1)


@sound("asura_drop", "stinger")
def asura_drop(rng):
    """The surrender audio drop: the drum bed tape-stops into nothing
    (speed falls to zero over 0.9 s) under a low thud."""
    src = np.zeros(n_of(3.0))
    for b in range(6):
        place(src, ins.nga(rng, f0=65.0, dur=1.0, t60=0.8), b * AS_BEAT * 0.5, 0.8)
        place(src, ins.nga(rng, f0=55.0, dur=1.0, t60=0.8), b * AS_BEAT * 0.5 + AS_BEAT / 3, 0.6)
    n = n_of(1.4)
    t = np.arange(n) / SR
    speed = np.clip(1 - t / 0.9, 0, 1) ** 1.5
    pos = np.cumsum(speed)
    y = np.interp(pos, np.arange(len(src)), src) * (speed > 0)
    th = ins.nga(rng, f0=45.0, dur=1.4, t60=1.2, center=0.9)
    return rumble_block(fade_edges(0.8 * norm(y) + 0.6 * norm(th[:n]), 0.0, 0.2))


def _tree(rng, pure):
    """Wish-fulfilling tree motif: h8-h9-h10 of 55 Hz (440, 495, 550) as a
    gyaling figure. Pure in the god realm, distorted for the asuras."""
    notes = [(1.0, 0.45), (9 / 8, 0.45), (10 / 8, 0.9), (9 / 8, 0.4), (10 / 8, 1.3)]
    x = ins.gyaling(notes, rng, f0=440.0, ornaments=not pure, pair=True, bright=0.8 if pure else 1.2)
    if not pure:
        x = np.tanh(4 * norm(x)) + 0.3 * ins.gyaling(notes, rng, f0=440.0 * 1.03, ornaments=True)
    x = reverb(x, 2.5 if pure else 1.2, rng, mix=0.3)
    return fade_edges(x, 0.0, 0.3)


@sound("asura_tree", "music1")
def asura_tree(rng):
    return _tree(rng, pure=False)


# ===========================================================================
# GODS (3.5): layered loops that pass for generative
# ===========================================================================

GOD_SET = [55.0 * k for k in range(6, 13)]        # 330 ... 660 Hz


# ===========================================================================
# HUMANS (3.6)
# ===========================================================================

def _car(rng, d=8.0):
    n = n_of(d)
    t = np.arange(n) / SR
    env = np.exp(-0.5 * ((t - d / 2) / (d / 6)) ** 2)
    f = rng.uniform(80, 150) * (1 - 0.05 * 0.5 * (1 + np.tanh((t - d / 2) / 0.4)))
    eng = np.sin(phase_from_freq(f)) + 0.5 * np.sin(2 * phase_from_freq(f)) + 0.25 * np.sin(3 * phase_from_freq(f))
    tyre = bp(white(n, rng), 300, 2500)
    return (0.4 * eng + norm(tyre)) * env


@sound("human_street", "bed", loop=True)
def human_street(rng):
    """Street: traffic bed (pink noise LP 1.2 kHz), passing cars with a
    Doppler drop, distant voiced murmur, one far dog bark."""
    L = 40.0
    n = n_of(L)
    bed = lp(pink(n, rng), 1200)
    cars = np.zeros(n)
    for t0 in (3.0, 15.5, 27.0, 34.0):
        place(cars, _car(rng, rng.uniform(6, 9)), t0 + rng.uniform(-1, 1), rng.uniform(0.5, 1.0), circular=True)
    voices = np.zeros(n)
    for t0 in (6.0, 21.0, 31.0):
        v = ins.whisper(rng, 4.0, voiced_f0=rng.uniform(100, 220), gap=(0.3, 1.0))
        place(voices, lp(v, 2500), t0, rng.uniform(0.3, 0.6), circular=True)
    bark = np.zeros(n)
    for k in range(2):
        place(bark, ins.grunt(rng, 0.15, 420.0, "a"), 24.0 + k * 0.25, 1.0, circular=True)
    far = convolve(0.6 * norm(voices) + 0.4 * norm(bark), make_ir(1.5, rng, 0.05, 3000), circular=True)
    return rumble_block(0.5 * norm(bed) + 0.7 * norm(cars) + 0.25 * norm(far))


@sound("human_kitchen", "bed", loop=True)
def human_kitchen(rng):
    """Kitchen: fridge hum (50 Hz + harmonics) with a compressor cycle and 2 s
    ramps, a clock tick at 1 Hz, an occasional tap drip."""
    L = 30.0
    n = n_of(L)
    t = np.arange(n) / SR
    hum = ins.mains_hum(L, rng, 50.0)
    comp = np.clip(np.minimum((t - 4) / 2, (22 - t) / 2), 0, 1)
    motor = bp(white(n, rng), 80, 400) * comp + 0.6 * np.sin(2 * np.pi * 100 * t) * comp
    ticks = np.zeros(n)
    for s in range(int(L)):
        m = n_of(0.03)
        tt = np.arange(m) / SR
        tk = np.sin(2 * np.pi * 3000 * tt) * np.exp(-tt / 0.001) + 0.6 * np.sin(2 * np.pi * 600 * tt) * np.exp(-tt / 0.006)
        place(ticks, tk, s + 0.5, 1.0 if s % 2 == 0 else 0.8)
    drips = np.zeros(n)
    for t0 in (7.3, 19.1, 26.4):
        place(drips, ins.drip(rng), t0, 0.6)
    return rumble_block(0.35 * norm(hum) + 0.25 * norm(motor) + 0.3 * norm(ticks) + 0.3 * norm(drips))


@sound("human_phone", "stem", loop=True)
def human_phone(rng):
    """Buzzing phone (3.6): square-ish 170 Hz motor (h1, h3, h5) and a table
    rattle (noise 1-4 kHz AM at the motor rate), 400 on / 200 off / 400 on /
    1200 off."""
    L = 2.2
    n = n_of(L)
    t = np.arange(n) / SR
    gate = ((t < 0.4) | ((t >= 0.6) & (t < 1.0))).astype(float)
    k = np.hanning(n_of(0.01))
    gate = np.convolve(gate, k / k.sum(), mode="same")
    f = qf(170.0, L)
    motor = np.sin(2 * np.pi * f * t) + np.sin(2 * np.pi * 3 * f * t) / 3 + np.sin(2 * np.pi * 5 * f * t) / 5
    rattle = bp(white(n, rng), 1000, 4000) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * f * t)))
    return (0.6 * motor + 0.5 * norm(rattle)) * gate


def _radio_src(rng):
    return ins.chant(26.0, rng, f0=110.0, voices=4, detune=0.006,
                     f2_path=lambda tc: 10 + 2 * (np.sin(2 * np.pi * tc / 13.0) > 0.4))


@sound("human_radio", "stem", loop=True)
def human_radio(rng):
    """The chant heard diegetically through a neighbour's wall: small speaker
    band (300 Hz - 3.4 kHz), then the wall's low-pass at 3 kHz, some hiss."""
    src = shared("radio_chant", _radio_src)
    x = bp(src, 300, 3400, 3)
    x = lp(x, 1200, 3) + 0.004 * np.max(np.abs(x)) * bp(white(len(x), rng), 2000, 6000)
    return xfade_loop(x, n_of(24.0), n_of(2.0))


@sound("human_radio_clear", "stem", loop=True)
def human_radio_clear(rng):
    """Practice state: the same radio chant, clear (speaker band only)."""
    src = shared("radio_chant", _radio_src)
    return xfade_loop(bp(src, 300, 3400, 3), n_of(24.0), n_of(2.0))


# ===========================================================================
# BARDO (3.7)
# ===========================================================================

@sound("bardo_chord", "stem", loop=True)
def bardo_chord(rng):
    """The chord: A1+B-flat1 (3.3 Hz throb), A3 B-flat3 E-flat4 G-sharp4
    (minor second, tritone, major seventh). Soft spectra (h2 -12 dB, h3 -18),
    slow independent swells, long reverb (T60 10 s, pre-delay 80 ms). No
    transients: everything fades in over seconds."""
    L = 30.0
    n = n_of(L)
    t = np.arange(n) / SR
    out = np.zeros(n)
    voices = [(55.0, 0.8), (58.27, 0.7), (220.0, 0.5), (233.08, 0.45), (311.13, 0.35), (415.30, 0.3)]
    for f, a in voices:
        sw = 0.6 + 0.4 * loop_lfo(n, 0.08, rng)
        out += a * sw * tone_loop([(f, 1.0)], L, rng, harmonics=((1, 1.0), (2, db(-12)), (3, db(-18))))
    out = reverb(out, 10.0, rng, mix=0.45, predelay=0.08, bright=4000, circular=True)
    return rumble_block(lp(out, 6000))


@sound("bardo_dark", "bed", loop=True)
def bardo_dark(rng):
    """Darkness: brown noise LP 200 Hz, and once per loop the 'sound of
    dharmata' rendered without transients: a 25-80 Hz swell, 4 s attack, 6 s
    release. Never thunder cracks."""
    L = 40.0
    n = n_of(L)
    t = np.arange(n) / SR
    bed = lp(brown(n, rng), 200)
    sw_env = np.clip(np.where(t < 18, (t - 14) / 4, 1 - (t - 18 - 2) / 6), 0, 1)
    sw_env = 0.5 - 0.5 * np.cos(np.pi * sw_env)
    swell_n = bp(brown(n, rng), 25, 80, 3) * sw_env
    return rumble_block(0.6 * norm(bed) + 0.5 * norm(swell_n))


def _bardo_tone(rng, kind):
    """A realm's home tone in its home timbre, entering slowly (>= 400 ms)."""
    d = 8.0
    if kind == "hell":
        x = bell_strike(880.0, d, rng, amps=(1.0, 0.4, 0.2, 0.1, 0.05), t60s=(7, 3.5, 1.8, 1, 0.6))
    elif kind == "ghosts":
        x = ins.tingsha(rng, d, 2489.0, 13.0, 7.0)
    elif kind == "animals":
        x = np.zeros(n_of(d))
        for i in range(10):
            place(x, ins.nga(rng, f0=55.0, dur=2.0, t60=1.0, stick=False), i * 0.6, 0.4 + 0.06 * i)
    elif kind == "asuras":
        x = ins.dungchen(d, rng, f0=58.27, detune=0.8, env=env_adsr(n_of(d), 1.5, 0.5, 0.85, 2.5))
    elif kind == "gods":
        x = ins.rubbed_bowl(d, rng, f0=415.30, attack=1.5, release=3.0)
    else:  # humans
        x = ins.chant(d, rng, f0=55.0, voices=3) * env_adsr(n_of(d), 1.5, 0.5, 0.9, 2.5)
    return rumble_block(fade_edges(swell(x, 0.4), 0.0, 1.0))


for _k in ("hell", "ghosts", "animals", "asuras", "gods", "humans"):
    def _mkb(k=_k):
        def render(rng):
            return _bardo_tone(rng, k)
        render.__doc__ = f"Bardo resolution onto {k}'s home tone (3.7)."
        return render
    sound(f"bardo_tone_{_k}", "music1")(_mkb())


# ===========================================================================
# FINALE (3.8)
# ===========================================================================

# ===========================================================================
# STINGERS (4.3)
# ===========================================================================

@sound("stinger_rebirth", "stinger")
def stinger_rebirth(rng):
    """Heartbeat pair (nga 55 Hz, lub-dub 120 ms), then the dungchen overblow
    h1 -> h2 swelling over 0.8 s. The runtime adds bowl_home at the new
    realm's pitch."""
    out = np.zeros(n_of(3.0))
    place(out, ins.nga(rng, 55.0, 0.8, center=0.8, t60=0.5, stick=False), 0.0)
    place(out, ins.nga(rng, 60.0, 0.7, center=0.8, t60=0.4, stick=False), 0.12, 0.6)
    d = 2.3
    n = n_of(d)
    t = np.arange(n) / SR
    part = 1 + 0.5 * (1 + np.tanh((t - 0.9) / 0.04))
    horn = ins.dungchen(d, rng, partial=part, env=env_adsr(n, 0.8, 0.3, 0.9, 0.6))
    place(out, 0.8 * norm(horn) * np.max(np.abs(out)), 0.5)
    return rumble_block(fade_edges(out, 0.0, 0.3))


@sound("bowl_home", "stinger")
def bowl_home(rng):
    """Struck bowl at 220 Hz; the runtime pitches it to each realm's home tone."""
    return bell_strike(220.0, 4.0, rng, t60s=(6, 3.5, 2, 1.2, 0.8))


def _quill(rng):
    d = 0.15
    n = n_of(d)
    t = np.arange(n) / SR
    scratch = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * np.cumsum(rng.uniform(30, 60, n)) / SR))
    return bp(white(n, rng), 2000, 6000) * scratch * np.sin(np.pi * t / d)


def _ledger(rng, ratio, detune):
    out = np.zeros(n_of(3.0))
    place(out, 0.5 * norm(_quill(rng)), 0.0)
    if ratio:
        place(out, ins.tingsha(rng, 2.7, 2400.0, 12.0, 2.5), 0.2, 0.7)
        place(out, ins.tingsha(rng, 2.5, 2400.0 * ratio + detune, 12.0, 2.3), 0.38, 0.6)
    else:
        place(out, ins.tingsha(rng, 2.7, 2400.0, 12.0, 2.5), 0.2, 0.7)
    return fade_edges(out, 0.0, 0.3)


@sound("stinger_ledger", "stinger")
def stinger_ledger(rng):
    """Ledger entry: a quill stroke (noise 2-6 kHz, 150 ms, 30-60 Hz scratch)
    then a single tingsha."""
    return _ledger(rng, None, 0.0)


@sound("stinger_ledger_merit", "stinger")
def stinger_ledger_merit(rng):
    """Merit: tingsha pair a just major third apart (5:4)."""
    return _ledger(rng, 5 / 4, 0.0)


@sound("stinger_ledger_demerit", "stinger")
def stinger_ledger_demerit(rng):
    """Demerit: the pair a tritone apart (45:32), slightly detuned."""
    return _ledger(rng, 45 / 32, 9.0)


@sound("stinger_gate_open", "stinger")
def stinger_gate_open(rng):
    """Gate opening: conch call with a rising scoop, then a decelerating rolmo
    roll (gaps x1.25) as the gate swings, then the boss hum."""
    out = np.zeros(n_of(3.6))
    place(out, ins.conch(rng, 1.5, 340.0), 0.0)
    t, gap, lv = 1.2, 0.035, 0.35
    while t < 3.0:
        place(out, cymbal_stroke(1.5, rng, size=1.0, amp=lv) * np.exp(-np.arange(n_of(1.5)) / SR / 0.3), t)
        t += gap
        gap *= 1.25
        lv = min(1.0, lv * 1.08)
    hum = modal_bank(2.0, [(f, 1.0, 4.0) for f in rng.uniform(180, 420, 6)], rng)
    place(out, 0.3 * norm(hum) * np.hanning(len(hum)) ** 0.3, 1.6)
    return rumble_block(reverb(fade_edges(out, 0.0, 0.5), 1.8, rng, mix=0.2)[:len(out)])


@sound("stinger_gate_slam", "stinger")
def stinger_gate_slam(rng):
    """Gate slam: a heavy low thud, a metal clang (cymbal size 2.2) and a
    short rattle."""
    out = np.zeros(n_of(2.0))
    place(out, ins.nga(rng, 48.0, 1.5, t60=0.6, center=0.9), 0.0, 1.0)
    clang = cymbal_stroke(1.5, rng, size=2.2) * np.exp(-np.arange(n_of(1.5)) / SR / 0.35)
    place(out, 0.5 * clang, 0.005)
    for i in range(6):
        place(out, padded(lambda z: bp(z, 1500, 6000), white(n_of(0.01), rng)), 0.12 + i * 0.05 + rng.uniform(0, 0.02), 0.15 * 0.8 ** i)
    return rumble_block(fade_edges(out, 0.0, 0.3))


# ===========================================================================
# LANDMARK LOOPS (4.4): one mechanism per room
# ===========================================================================

@sound("lm_drip", "landmark", loop=True)
def lm_drip(rng):
    """Drip: three sources at different pitches, intervals 0.7-3 s, through a
    cave reverb (circular, so the tail wraps into the head)."""
    L = 31.0
    n = n_of(L)
    out = np.zeros(n)
    for lo, hi, rate in ((800, 2000, 0.5), (650, 1500, 0.35), (1000, 2600, 0.25)):
        for t0 in poisson_times(L, rate, rng, lo_gap=0.7):
            place(out, ins.drip(rng, lo * rng.uniform(0.95, 1.05), hi * rng.uniform(0.95, 1.05)), t0, rng.uniform(0.5, 1.0), circular=True)
    return rumble_block(reverb(out, 3.0, rng, mix=0.45, predelay=0.025, bright=6000, circular=True))


@sound("lm_wind", "landmark", loop=True)
def lm_wind(rng):
    """Wind with a whistle resonance, gusts every 8-20 s."""
    return rumble_block(ins.wind(40.0, rng))


@sound("lm_hum_low", "landmark", loop=True, q=2)  # tonal/clicky: q0 smears it
def lm_hum_low(rng):
    """Hum: mains hum and a compressor cycle (on 18 s with 2 s ramps)."""
    L = 36.0
    n = n_of(L)
    t = np.arange(n) / SR
    comp = np.clip(np.minimum((t - 6) / 2, (26 - t) / 2), 0, 1)
    return rumble_block(0.6 * norm(ins.mains_hum(L, rng, 50.0)) + 0.4 * norm(bp(white(n, rng), 60, 300) * comp))


@sound("lm_drone", "landmark", loop=True, q=2)  # tonal/clicky: q0 smears it
def lm_drone(rng):
    """Drone: a dungchen pair at a soft level with slow formant drift."""
    def r(d):
        n = n_of(d)
        env = 0.7 + 0.3 * smooth_noise(n, 0.1, rng)
        return ins.dungchen(d, rng, f0=58.27, detune=0.7, env=env)
    return rumble_block(drone_loop(r, 26.0, 3.0))


@sound("lm_bowl", "landmark", loop=True, q=2)  # tonal/clicky: q0 smears it
def lm_bowl(rng):
    """Bowl: rubbed bowl, slow beating."""
    L = 20.0
    t = t_axis(L)
    x = tone_loop([(330.0 - 1.3, 0.5), (330.0 + 1.3, 0.5)], L, rng, harmonics=((1, 1.0), (2, db(-15)), (3, db(-25))))
    return x * (0.85 + 0.15 * loop_lfo(len(t), 0.3, rng))


@sound("lm_fire", "landmark", loop=True)
def lm_fire(rng):
    """Fire: roar and crackles, closer and drier than the hell bed."""
    return rumble_block(ins.fire(24.0, rng, crackle_rate=20.0, roar=0.8))


@sound("lm_pulse", "landmark", loop=True)
def lm_pulse(rng):
    """Pulse: a distant nga every 4 s, in a large room."""
    L = 24.0
    out = np.zeros(n_of(L))
    for i in range(6):
        place(out, ins.nga(rng, 62.0, 2.0, t60=1.3), 0.5 + i * 4.0, circular=True)
    return rumble_block(lp(reverb(out, 3.5, rng, mix=0.5, predelay=0.06, circular=True), 2500))


@sound("lm_water", "landmark", loop=True)
def lm_water(rng):
    """Water: a pouring stream that never fills; the falling-pitch bowl
    resonance resets each 6 s cycle (crossfaded so the reset is soft)."""
    L = 12.0
    out = np.zeros(n_of(L))
    for k in range(2):
        cyc = _pour(rng, 6.0 + 1.5, 900.0, 480.0)
        cyc *= env_adsr(len(cyc), 1.2, 0.1, 1.0, 1.8)
        place(out, cyc, k * 6.0 - 0.75, circular=True)
    return out


# ===========================================================================
# WEAPONS, IMPACTS, ACTIONS
# ===========================================================================

def _boom(rng, f_hi=150.0, f_lo=50.0, tau=0.06, body=0.25):
    n = n_of(1.0)
    t = np.arange(n) / SR
    f = f_lo + (f_hi - f_lo) * np.exp(-t / tau)
    return np.sin(phase_from_freq(f)) * np.exp(-t / body)


@sound("sfx_shot", "sfx")
def sfx_shot(rng):
    """Hell's gun (DOOM-era shotgun): a low boom (sine 150 -> 50 Hz), a
    1-6 kHz crack, saturation, a short room, and the pump at 0.38 s."""
    n = n_of(0.9)
    t = np.arange(n) / SR
    crack = bp(white(n, rng), 1000, 6000) * np.exp(-t / 0.015)
    body = lp(white(n, rng), 1200) * np.exp(-t / 0.07)
    x = 0.9 * _boom(rng)[:n] + 0.8 * norm(crack) + 0.6 * norm(body)
    x = np.tanh(2.2 * x)
    x = reverb(x, 0.6, rng, mix=0.2)[:n]
    for t0, f in ((0.38, 2200), (0.47, 1600)):
        m = n_of(0.02)
        c = padded(lambda z: bp(z, f, f * 2.5), white(m, rng)) * np.exp(-np.arange(m) / SR / 0.004)
        place(x, 0.25 * norm(c), t0)
    return rumble_block(fade_edges(x, 0.0, 0.1))


@sound("sfx_shot_rival", "sfx")
def sfx_shot_rival(rng):
    """The asura rival's gun: tighter and higher, made to sit far off."""
    n = n_of(0.5)
    t = np.arange(n) / SR
    crack = bp(white(n, rng), 1500, 8000) * np.exp(-t / 0.01)
    x = 0.6 * _boom(rng, 220, 90, 0.03, 0.08)[:n] + norm(crack)
    x = np.tanh(2.0 * x)
    return rumble_block(fade_edges(reverb(x, 1.0, rng, mix=0.3)[:n], 0.0, 0.1))


@sound("sfx_hit", "sfx")
def sfx_hit(rng):
    """A blow landing on flesh: low thud and a wet band of noise."""
    n = n_of(0.3)
    t = np.arange(n) / SR
    x = 0.8 * _boom(rng, 120, 60, 0.02, 0.06)[:n] + 0.5 * norm(bp(white(n, rng), 400, 2500)) * np.exp(-t / 0.04)
    return rumble_block(fade_edges(x, 0.0, 0.05))


@sound("sfx_hit_wall", "sfx")
def sfx_hit_wall(rng):
    """A shot striking a wall: sharp click and a scatter of grit."""
    n = n_of(0.35)
    t = np.arange(n) / SR
    click = bp(white(n, rng), 2000, 8000) * np.exp(-t / 0.004)
    grit = np.zeros(n)
    for _ in range(25):
        m = n_of(0.002)
        place(grit, white(m, rng) * np.hanning(m), abs(rng.normal(0.02, 0.06)), rng.uniform(0.1, 0.5))
    return fade_edges(norm(click) + 0.6 * norm(bp(grit, 1500, 7000)), 0.0, 0.05)


@sound("sfx_kill", "sfx")
def sfx_kill(rng):
    """A demon bursting: a falling noise sweep over a dropping low growl."""
    n = n_of(0.9)
    t = np.arange(n) / SR
    from dsp import tv_filter
    sweep = tv_filter(white(n, rng), lambda f, tt: resonance(f[None, :], (3000 * np.exp(-np.maximum(tt, 0) / 0.25) + 200)[:, None], 400) / 8)
    gr = ins.growl(rng, 0.9, 90.0) * np.exp(-t / 0.2)
    x = norm(sweep) * np.exp(-t / 0.3) + 0.5 * norm(gr)
    return rumble_block(fade_edges(x, 0.002, 0.1))


@sound("sfx_dissolve", "sfx")
def sfx_dissolve(rng):
    """A pursuer dissolving under Hold: a soft upward shimmer (a cymbal tail
    reversed and darkened). Gentle, never triumphant."""
    x = cymbal_stroke(1.6, rng, size=0.8)[::-1]
    x = lp(x, 5000) * np.linspace(0, 1, len(x)) ** 2
    return fade_edges(x, 0.05, 0.15)


@sound("sfx_hurt", "sfx")
def sfx_hurt(rng):
    """The player hurt: a short voiced grunt over a body thud."""
    n = n_of(0.4)
    x = np.zeros(n)
    place(x, ins.grunt(rng, 0.35, 115.0, "a"), 0.01)
    place(x, 0.7 * _boom(rng, 100, 55, 0.02, 0.07)[:n_of(0.3)], 0.0)
    return rumble_block(x)


@sound("sfx_whoosh", "sfx")
def sfx_whoosh(rng):
    """A blow passing through a player who holds: a band-noise sweep."""
    n = n_of(0.45)
    t = np.arange(n) / SR
    from dsp import tv_filter
    x = tv_filter(white(n, rng), lambda f, tt: resonance(f[None, :], (500 + 2500 * np.sin(np.pi * np.clip(tt / 0.45, 0, 1)))[:, None], 600) / 4)
    return fade_edges(x * np.sin(np.pi * t / 0.45) ** 2, 0.01, 0.05)


@sound("sfx_strike", "sfx")
def sfx_strike(rng):
    """A pursuer's blow wind-up: a quick, lower whoosh."""
    n = n_of(0.3)
    t = np.arange(n) / SR
    x = bp(white(n, rng), 300, 1800) * np.sin(np.pi * t / 0.3) ** 3
    return fade_edges(x, 0.005, 0.05)


@sound("sfx_pickup", "sfx")
def sfx_pickup(rng):
    """A pickup taken: two soft rising tones, slightly hollow (the hungry
    ghosts' pickups give less each time)."""
    out = np.zeros(n_of(0.8))
    for t0, f in ((0.0, 660.0), (0.12, 880.0)):
        x = modal_bank(0.6, [(f, 1.0, 0.6), (f * 2.01, 0.2, 0.3)], rng)
        place(out, x, t0, 0.7)
    return fade_edges(out, 0.002, 0.1)


@sound("sfx_tend", "sfx")
def sfx_tend(rng):
    """Tending someone: a warm, short rubbed-bowl swell."""
    x = ins.rubbed_bowl(1.8, rng, f0=275.0, split=2.0, attack=0.35, release=0.9)
    return fade_edges(x, 0.0, 0.1)


@sound("sfx_door", "sfx")
def sfx_door(rng):
    """A stone door sliding: low rumble and grind."""
    n = n_of(1.3)
    t = np.arange(n) / SR
    rumble = lp(brown(n, rng), 300) * (0.7 + 0.3 * smooth_noise(n, 8, rng))
    grind = bp(white(n, rng), 400, 2500) * (0.5 + 0.5 * smooth_noise(n, 20, rng)) ** 2
    x = (norm(rumble) + 0.4 * norm(grind)) * env_adsr(n, 0.1, 0.2, 0.9, 0.3)
    place(x, 0.8 * norm(ins.nga(rng, 70.0, 0.5, t60=0.3, center=0.9)), 1.05)
    return rumble_block(fade_edges(x, 0.0, 0.1))


# ===========================================================================
# FOOTSTEPS (three variants per realm) and UI
# ===========================================================================

for _realm in ("hell", "ghosts", "animals", "asuras", "gods", "humans", "bardo"):
    for _v in (1, 2, 3):
        def _mks(kind=_realm):
            def render(rng):
                return ins.footstep(rng, kind)
            render.__doc__ = f"Footstep on {kind} ground."
            return render
        sound(f"step_{_realm}_{_v}", "step")(_mks())


def _ui_tone(rng, freqs, dur=0.12, t60=0.15, spacing=0.06):
    out = np.zeros(n_of(dur + spacing * len(freqs) + 0.1))
    for i, f in enumerate(freqs):
        x = modal_bank(dur + 0.1, [(f, 1.0, t60), (f * 3.9, 0.15, t60 / 3)], rng)
        place(out, x, i * spacing)
    return fade_edges(out, 0.001, 0.05)


@sound("ui_move", "ui")
def ui_move(rng):
    """Menu move: a soft wooden tick."""
    return _ui_tone(rng, [1180.0], 0.05, 0.05)


@sound("ui_select", "ui")
def ui_select(rng):
    """Menu select: two rising soft tones (a fifth)."""
    return _ui_tone(rng, [660.0, 990.0], 0.15, 0.2)


@sound("ui_back", "ui")
def ui_back(rng):
    """Menu back: two falling soft tones."""
    return _ui_tone(rng, [990.0, 660.0], 0.15, 0.2)


@sound("ui_message", "ui")
def ui_message(rng):
    """A HUD message appearing: a low wooden 'tock'."""
    return _ui_tone(rng, [520.0], 0.1, 0.12)


# ===========================================================================
# Names the realm scripts emit (Bus "sfx" {name} and captioned cues), and
# the landmark "sound" fields found in data/chunks/*.json
# ===========================================================================

@sound("demon_howl", "sfx")
def demon_howl(rng):
    """Two more demons howl somewhere unseen: a growl that rises and falls
    through open formants (generic, no ritual instrument)."""
    d = 1.4
    n = n_of(d)
    t = np.arange(n) / SR
    f0 = 70.0 * (1 + 0.6 * np.sin(np.pi * t / d) ** 2) * (1 + 0.05 * smooth_noise(n, 12, rng))
    x = additive(f0, lambda k, fk: k ** -0.8 * (resonance(fk, 500, 200) + 0.7 * resonance(fk, 1300, 300)), 80, fmax=5000, rng=rng)
    x *= 1 + 0.4 * smooth_noise(n, 15, rng)
    x = reverb(x * env_adsr(n, 0.15, 0.3, 0.8, 0.4), 1.8, rng, mix=0.35)
    return rumble_block(fade_edges(x, 0.0, 0.2))


@sound("demon_kneel", "sfx")
def demon_kneel(rng):
    """A demon kneels: a heavy body settling and one long exhale."""
    out = np.zeros(n_of(1.6))
    place(out, ins.nga(rng, 52.0, 0.6, t60=0.3, center=0.9, stick=False), 0.0, 0.8)
    m = n_of(1.2)
    tt = np.arange(m) / SR
    breath = bp(white(m, rng), 300, 1800) * np.sin(np.pi * tt / 1.2) ** 2 * np.exp(-tt / 0.8)
    place(out, 0.5 * norm(breath), 0.2)
    return rumble_block(fade_edges(out, 0.0, 0.1))


@sound("messenger_thanks", "sfx")
def messenger_thanks(rng):
    """The messenger breathes easier: a soft voiced sigh, falling."""
    n = n_of(1.1)
    t = np.arange(n) / SR
    f0 = 180.0 * (1 - 0.25 * t / 1.1)
    F = ins.VOWELS["a"]
    v = additive(f0, lambda k, fk: k ** -1.2 * resonance(fk, F[0], 120) * resonance(fk, F[1], 160) ** 0.6, 40, fmax=4000, rng=rng)
    air = bp(white(n, rng), 600, 3000)
    x = (0.4 * norm(v) + 0.6 * norm(air)) * env_adsr(n, 0.15, 0.3, 0.6, 0.5)
    return fade_edges(x, 0.0, 0.1)


@sound("gate_pass", "sfx")
def gate_pass(rng):
    """Walking through an open gate: a low air swell and a faint boss hum."""
    n = n_of(1.8)
    x = lp(brown(n, rng), 500) * env_adsr(n, 0.5, 0.3, 0.6, 0.8)
    hum = modal_bank(1.8, [(f, 1.0, 3.0) for f in rng.uniform(180, 420, 4)], rng) * env_adsr(n, 0.3, 0.2, 1.0, 0.8)
    return rumble_block(norm(x) + 0.25 * norm(hum))


@sound("asura_gunshot", "sfx")
def asura_gunshot(rng):
    """The player's gun among the asuras: a clean, regimental rifle report."""
    n = n_of(0.7)
    t = np.arange(n) / SR
    crack = bp(white(n, rng), 1200, 9000) * np.exp(-t / 0.012)
    x = 0.8 * _boom(rng, 180, 60, 0.04, 0.12)[:n] + norm(crack)
    x = np.tanh(1.8 * x)
    return rumble_block(fade_edges(reverb(x, 0.9, rng, mix=0.22)[:n], 0.0, 0.1))


@sound("asura_door", "sfx")
def asura_door(rng):
    """A heavy bolt drawn back, then the door's weight moving."""
    out = np.zeros(n_of(1.6))
    clank = modal_bank(0.6, [(f, rng.uniform(0.3, 1.0), 0.25) for f in rng.uniform(600, 4000, 10)], rng)
    place(out, norm(clank), 0.0, 0.8)
    m = n_of(0.35)
    slide = bp(white(m, rng), 1500, 6000) * np.hanning(m)
    place(out, 0.4 * norm(slide), 0.15)
    place(out, 0.6 * norm(modal_bank(0.6, [(f, 1.0, 0.3) for f in rng.uniform(300, 2500, 8)], rng)), 0.5)
    place(out, 0.7 * norm(lp(brown(n_of(0.9), rng), 300) * np.hanning(n_of(0.9))), 0.6)
    return rumble_block(fade_edges(out, 0.0, 0.1))


@sound("asura_bystander_dies", "stinger")
def asura_bystander_dies(rng):
    """The one you were guarding falls: a dull body fall and a low horn sigh."""
    out = np.zeros(n_of(3.0))
    place(out, ins.nga(rng, 50.0, 1.0, t60=0.5, center=0.9), 0.0, 0.8)
    d = 2.6
    n = n_of(d)
    t = np.arange(n) / SR
    horn = ins.dungchen(d, rng, f0=58.27 * 2, partial=1 - 0.06 * t / d, detune=0.5, env=env_adsr(n, 0.4, 0.3, 0.7, 1.2))
    place(out, 0.6 * norm(horn) * np.max(np.abs(out)), 0.25)
    return rumble_block(fade_edges(out, 0.0, 0.3))


@sound("owl_strike", "sfx")
def owl_strike(rng):
    """The predator, sudden and short: a rush of wings and a hard thump."""
    n = n_of(0.8)
    t = np.arange(n) / SR
    env = (0.5 + 0.5 * np.sin(2 * np.pi * 7 * t)) ** 2 * np.clip(t / 0.25, 0, 1) * np.exp(-np.maximum(t - 0.35, 0) / 0.08)
    wings = bp(white(n, rng), 250, 2500) * env
    out = norm(wings)
    place(out, 0.9 * norm(ins.nga(rng, 70.0, 0.4, t60=0.2, center=0.9)), 0.33)
    return rumble_block(fade_edges(out, 0.005, 0.1))


@sound("moth_singe", "sfx")
def moth_singe(rng):
    """The flame: a short hiss over a tiny crackle, then nothing."""
    n = n_of(0.7)
    t = np.arange(n) / SR
    hiss = bp(white(n, rng), 2500, 8000) * np.exp(-t / 0.15) * np.clip(t / 0.01, 0, 1)
    out = 0.7 * norm(hiss)
    place(out, 0.8 * norm(moth_crackle(rng)), 0.02)
    return fade_edges(out, 0.0, 0.1)


@sound("creature_settles", "sfx")
def creature_settles(rng):
    """The tended creature settles: a small breath out and a soft low purr."""
    n = n_of(1.6)
    t = np.arange(n) / SR
    breath = bp(white(n, rng), 400, 2200) * np.sin(np.pi * np.clip(t / 0.9, 0, 1)) ** 2
    purr = lp(white(n, rng), 300) * (0.5 + 0.5 * np.sin(2 * np.pi * 24 * t)) ** 2 * env_adsr(n, 0.3, 0.2, 0.7, 0.6)
    return fade_edges(0.6 * norm(breath) + 0.5 * norm(purr), 0.02, 0.2)


@sound("garland_rustle", "sfx")
def garland_rustle(rng):
    """Petals fall from the garland: a soft dry rustle."""
    out = np.zeros(n_of(1.4))
    for t0 in np.sort(rng.uniform(0, 1.0, 60)):
        m = n_of(rng.uniform(0.003, 0.012))
        place(out, white(m, rng) * np.hanning(m), t0, rng.uniform(0.1, 1.0))
    return fade_edges(bp(out, 2500, 9000), 0.01, 0.2)


@sound("descend_bell", "music1")
def descend_bell(rng):
    """A bell rings far below: a struck bell, distant, in a large space."""
    x = bell_strike(740.0, 6.0, rng, amps=(1.0, 0.4, 0.2, 0.08, 0.04), t60s=(6, 3, 1.5, 0.8, 0.5))
    x = lp(reverb(x, 4.5, rng, mix=0.6, predelay=0.09)[:n_of(7.0)], 3500)
    return fade_edges(x, 0.0, 0.5)


@sound("decay_tone", "music1")
def decay_tone(rng):
    """The garland falls to dust: a rubbed bowl whose pitch sags and beats."""
    d = 6.0
    n = n_of(d)
    t = np.arange(n) / SR
    f = 330.0 * (1 - 0.06 * (t / d) ** 1.5)
    x = np.sin(phase_from_freq(f)) + 0.9 * np.sin(phase_from_freq(f * 1.012)) + 0.2 * np.sin(phase_from_freq(2 * f))
    x += 0.3 * np.sin(phase_from_freq(f * 233.08 / 220.0))
    return fade_edges(x * env_adsr(n, 0.5, 0.3, 0.9, 3.0), 0.0, 0.2)


@sound("phone_buzz", "sfx")
def phone_buzz(rng):
    """The phone buzzing on a table, one burst (400 on, 200 off, 400 on)."""
    x = human_phone(rng)[:n_of(1.1)]
    return fade_edges(x, 0.005, 0.05)


@sound("ghost_eat", "sfx")
def ghost_eat(rng):
    """A hollow swallow that tastes of ash: a dull gulp and dry grit."""
    out = np.zeros(n_of(0.9))
    m = n_of(0.25)
    tt = np.arange(m) / SR
    gulp = np.sin(phase_from_freq(300 - 150 * tt / 0.25)) * np.sin(np.pi * tt / 0.25)
    place(out, 0.7 * gulp, 0.05)
    grit = np.zeros(n_of(0.5))
    for t0 in rng.uniform(0, 0.45, 30):
        k = n_of(0.002)
        place(grit, white(k, rng) * np.hanning(k), t0, rng.uniform(0.1, 0.5))
    place(out, 0.4 * norm(bp(grit, 1500, 6000)), 0.3)
    return rumble_block(fade_edges(out, 0.005, 0.1))


@sound("whispers_soften", "music1")
def whispers_soften(rng):
    """The whisper bed thinning to a breath."""
    x = ins.whisper(rng, 4.0, sylls=ins.syllables(rng, 3.0, phrase=(6, 10), gap=(9, 9), lead=0.05))
    n = len(x)
    t = np.arange(n) / SR
    x = x * np.exp(-t / 1.0)
    breath = bp(white(n, rng), 500, 2500) * np.sin(np.pi * np.clip((t - 1.5) / 2.3, 0, 1)) ** 2
    return fade_edges(norm(x) + 0.3 * norm(breath), 0.01, 0.3)


@sound("cough", "sfx")
def cough(rng):
    """Someone coughs nearby: two short noisy voiced bursts."""
    out = np.zeros(n_of(0.8))
    for t0, g in ((0.0, 1.0), (0.28, 0.7)):
        m = n_of(0.16)
        tt = np.arange(m) / SR
        burst = bp(white(m, rng), 300, 3000) * np.exp(-tt / 0.05) * np.clip(tt / 0.005, 0, 1)
        v = ins.grunt(rng, 0.16, 140.0, "a") * np.exp(-tt / 0.06)
        place(out, g * (norm(burst) + 0.5 * norm(v)), t0)
    return fade_edges(out, 0.002, 0.1)


@sound("breath_in", "ui")
def breath_in(rng):
    """Practice: a slow, soft in-breath (noise rising 300 Hz-2 kHz)."""
    n = n_of(2.5)
    t = np.arange(n) / SR
    x = bp(white(n, rng), 300, 2000) * np.sin(np.pi * t / 2.5) ** 2
    return fade_edges(lp(x, 2500), 0.05, 0.2)


@sound("breath_out", "ui")
def breath_out(rng):
    """Practice: a slow, soft out-breath, a little lower and longer."""
    n = n_of(3.0)
    t = np.arange(n) / SR
    x = bp(white(n, rng), 200, 1500) * np.sin(np.pi * t / 3.0) ** 2 * np.exp(-t / 2.5)
    return fade_edges(lp(x, 1800), 0.05, 0.2)


@sound("lm_clock", "landmark", loop=True, q=2)  # tonal/clicky: q0 smears it
def lm_clock(rng):
    """A clock: 1 Hz tick (3 kHz click + 600 Hz body), alternate ticks softer."""
    L = 20.0
    out = np.zeros(n_of(L))
    for s in range(int(L)):
        m = n_of(0.03)
        tt = np.arange(m) / SR
        tk = np.sin(2 * np.pi * 3000 * tt) * np.exp(-tt / 0.001) + 0.6 * np.sin(2 * np.pi * 600 * tt) * np.exp(-tt / 0.006)
        place(out, tk, s + 0.5, 1.0 if s % 2 == 0 else 0.75)
    return out + db(-50) * lp(brown(len(out), rng), 400)


@sound("lm_kettle", "landmark", loop=True)
def lm_kettle(rng):
    """A kettle: band-passed noise rising 200 -> 800 Hz over the loop, then a
    2.2-2.8 kHz whistle with +/-30 cents wobble, falling back to the start."""
    L = 30.0
    n = n_of(L)
    t = np.arange(n) / SR
    from dsp import tv_filter
    heat = np.clip(t / 20.0, 0, 1)
    fc = 200 * 4 ** heat
    boil = tv_filter(white(n, rng), lambda f, tt: resonance(f[None, :], fc[np.clip((tt * SR).astype(int), 0, n - 1)][:, None], 150) / 3)
    wh_env = np.clip((t - 20) / 2, 0, 1) * np.clip((L - 1.5 - t) / 1.5, 0, 1)
    wf = 2500 * 2 ** (30 * smooth_noise(n, 3, rng) / 1200)
    whistle = np.sin(phase_from_freq(wf)) * wh_env
    bed_env = np.clip(t / 2.0, 0, 1) * np.clip((L - t) / 1.5, 0, 1)
    return norm(boil) * (0.4 + 0.6 * heat) * bed_env + db(-8) * whistle


@sound("lm_leaves", "landmark", loop=True)
def lm_leaves(rng):
    """Leaves: high, broken wind through foliage."""
    x = ins.wind(30.0, rng, lo=1200, hi=6000, whistle=False, gust_every=(5, 12))
    return x * (0.7 + 0.3 * loop_lfo(len(x), 3.0, rng))


@sound("lm_night_wind", "landmark", loop=True)
def lm_night_wind(rng):
    """Night wind: lower, slower wind with a far whistle."""
    return rumble_block(ins.wind(40.0, rng, lo=150, hi=700, whistle=True, gust_every=(10, 20)))


@sound("lm_office_hum", "landmark", loop=True, q=2)  # tonal/clicky: q0 smears it
def lm_office_hum(rng):
    """Office: 50 Hz hum, a fluorescent tube's 100 Hz buzz and air handling."""
    L = 30.0
    n = n_of(L)
    hum = ins.mains_hum(L, rng, 50.0)
    t = np.arange(n) / SR
    tube = np.sign(np.sin(2 * np.pi * 100 * t)) * db(-12)
    tube = bp(tube, 100, 4000)
    air = lp(pink(n, rng), 900)
    return rumble_block(0.5 * norm(hum) + 0.25 * norm(tube) + 0.5 * norm(air))


@sound("lm_traffic", "landmark", loop=True)
def lm_traffic(rng):
    """Traffic close by: the street bed with more passing cars."""
    L = 30.0
    n = n_of(L)
    bed = lp(pink(n, rng), 1200)
    cars = np.zeros(n)
    for t0 in np.arange(1.0, L, 5.0):
        place(cars, _car(rng, rng.uniform(5, 8)), t0 + rng.uniform(-1, 1), rng.uniform(0.5, 1.0), circular=True)
    return rumble_block(0.5 * norm(bed) + 0.8 * norm(cars))


@sound("lm_practice_room_tone", "landmark", loop=True)
def lm_practice_room_tone(rng):
    """A quiet room: soft air and a distant, almost inaudible hum."""
    L = 20.0
    n = n_of(L)
    air = lp(pink(n, rng), 600) * (0.8 + 0.2 * loop_lfo(n, 0.1, rng))
    return rumble_block(norm(air) + db(-24) * norm(ins.mains_hum(L, rng, 50.0)))


@sound("lm_bardo_drone", "landmark", loop=True, q=2)  # tonal/clicky: q0 smears it
def lm_bardo_drone(rng):
    """Bardo gate: one chant voice with no articulation, low."""
    return rumble_block(drone_loop(lambda d: ins.chant(d, rng, f0=55.0, voices=1), 24.0, 3.0))


@sound("lm_bardo_hush", "landmark", loop=True)
def lm_bardo_hush(rng):
    """Bardo hush: dark air (brown noise below 250 Hz), very slow breathing."""
    L = 30.0
    n = n_of(L)
    t = np.arange(n) / SR
    x = lp(brown(n, rng), 250) * (0.7 + 0.3 * np.sin(2 * np.pi * t / 7.5))
    return rumble_block(x)


@sound("lash", "sfx")
def lash(rng):
    """A whip cracks over the one in the harness: a swish rising into a
    sharp broadband crack, short room tail."""
    n = n_of(0.6)
    t = np.arange(n) / SR
    swish = bp(white(n, rng), 600, 3000) * np.clip(t / 0.18, 0, 1) ** 2 * (t < 0.2)
    crack = bp(white(n, rng), 1500, 12000) * np.exp(-np.maximum(t - 0.2, 0) / 0.004) * (t >= 0.2)
    x = 0.4 * norm(swish) + norm(crack)
    return fade_edges(reverb(x, 0.8, rng, mix=0.25)[:n], 0.005, 0.1)


@sound("demon_whimper", "sfx")
def demon_whimper(rng):
    """A wounded demon whimpers: a thin voiced whine falling, with breath."""
    n = n_of(1.3)
    t = np.arange(n) / SR
    f0 = 330.0 * (1.1 - 0.3 * t / 1.3) * (1 + 0.03 * smooth_noise(n, 9, rng))
    F = ins.VOWELS["u"]
    v = additive(f0, lambda k, fk: k ** -1.3 * resonance(fk, F[0], 100) * resonance(fk, F[1], 150) ** 0.5, 25, fmax=5000, rng=rng)
    x = (norm(v) + 0.3 * norm(bp(white(n, rng), 800, 3000))) * env_adsr(n, 0.08, 0.3, 0.6, 0.5)
    return fade_edges(x, 0.0, 0.1)


@sound("harness_take", "sfx")
def harness_take(rng):
    """You take the harness: chain links and leather taking weight, a breath in."""
    out = np.zeros(n_of(1.5))
    for i in range(7):
        ch = modal_bank(0.4, [(f, rng.uniform(0.3, 1.0), 0.15) for f in rng.uniform(1800, 6000, 5)], rng)
        place(out, ch, 0.05 + i * 0.07 + rng.uniform(0, 0.03), rng.uniform(0.3, 0.8))
    m = n_of(0.5)
    creak = bp(white(m, rng), 200, 900) * np.hanning(m)
    place(out, 0.8 * norm(creak) * np.max(np.abs(out)), 0.5)
    place(out, 0.5 * norm(ins.nga(rng, 60.0, 0.5, t60=0.25, center=0.9, stick=False)) * np.max(np.abs(out)), 0.55)
    return rumble_block(fade_edges(out, 0.0, 0.1))


@sound("demon_healed", "sfx")
def demon_healed(rng):
    """The demon's wound closes and it lets go: a slow exhale over a warm,
    rising consonant fifth (bowl-like, soft)."""
    n = n_of(2.2)
    t = np.arange(n) / SR
    tone = sum(a * np.sin(phase_from_freq(f * (1 + 0.02 * np.clip(t / 1.0, 0, 1)))) for f, a in ((220.0, 1.0), (330.0, 0.6), (440.0, 0.25)))
    breath = bp(white(n, rng), 300, 1500) * np.sin(np.pi * np.clip(t / 1.6, 0, 1)) ** 2
    return fade_edges((0.6 * norm(tone) + 0.4 * norm(breath)) * env_adsr(n, 0.4, 0.3, 0.8, 1.0), 0.0, 0.2)


@sound("ghost_carry", "sfx")
def ghost_carry(rng):
    """A bowl lifted and held: a soft ceramic clink and a short brush of cloth."""
    out = np.zeros(n_of(1.0))
    clink = modal_bank(0.8, [(f, a, t) for f, a, t in ((1870.0, 1.0, 0.5), (1870 * 2.7, 0.4, 0.25), (1870 * 5.1, 0.15, 0.1))], rng)
    place(out, clink, 0.02, 0.6)
    m = n_of(0.3)
    place(out, 0.3 * norm(bp(white(m, rng), 1500, 6000)) * np.hanning(m) * np.max(np.abs(clink)), 0.15)
    return fade_edges(out, 0.002, 0.1)


@sound("ghost_given", "music1")
def ghost_given(rng):
    """The gift: a warm, filling tone. A bowl's rubbed tone whose harmonics
    fill in one by one (h1, h2, h3 of 220 Hz) as if it were being filled."""
    d = 4.5
    n = n_of(d)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for k, t0 in ((1, 0.0), (2, 0.6), (3, 1.2), (4, 1.8)):
        e = np.clip((t - t0) / 1.0, 0, 1) ** 2
        x += (1.0 / k) * e * (np.sin(2 * np.pi * 220.0 * k * t) + 0.8 * np.sin(2 * np.pi * (220.0 * k + 1.5) * t))
    return fade_edges(x * env_adsr(n, 0.3, 0.2, 1.0, 1.5), 0.0, 0.2)


# ===========================================================================
# THE FIDELITY LADDER: each realm's music written in the medium of its rung
# (ladder.py). Hell is a 3-voice chiptune, the hungry ghosts a tracker,
# animals FM, asuras/bardo sampled-sounding, humans clean, gods and finale
# dense 48 kHz stereo. Rates per rung are set at the end of this file.
# ===========================================================================

import ladder as lad  # noqa: E402

B2 = B1 * 2


def _chip_note(kind, dur, root):
    """One step of the Hell riff on the APU. m: palm-muted pulse (12.5 %
    duty, 4-bit volume falling 15 -> 0 in six frames); P: power chord as a
    root/fifth/octave arpeggio on the 25 % pulse; T: the tritone arpeggio."""
    n = n_of(dur)
    if kind == "m":
        return lad.pulse(np.full(n, root), 0.125) * lad.frame_env(n, [15, 12, 9, 6, 3, 1, 0])
    ratios = (1.0, 1.4142, 2.0) if kind == "T" else (1.0, 1.4983, 2.0)
    f = lad.arpeggio(n, [root * r for r in ratios])
    return lad.pulse(f, 0.25) * lad.frame_env(n, lad.decay_levels(15, 2, 4))


def _hell_guitar(rng, muted_only):
    buf = np.zeros(HELL_L + n_of(1.0))
    for t0, step, b, i in _hell_steps():
        root = B2 * (1.0595 if step == "F" else 1.0)
        if step == "m":
            place(buf, _chip_note("m", HELL_S16 * 1.0, root), t0)
        elif step in "PTF" and not muted_only:
            place(buf, _chip_note("T" if step == "T" else "P", HELL_S16 * (3.8 if step == "P" else 2.0), root), t0)
    return wrap(buf, HELL_L)


@sound("hell_riff", "stem", loop=True, **HELL_META)
def hell_riff(rng):
    """Hell riff as chiptune (2.12 pattern, 168 BPM, B): pulse-wave chugs and
    arpeggiated power chords and tritone stabs, 4-bit volume steps."""
    return _hell_guitar(rng, muted_only=False)


@sound("hell_chug", "stem", loop=True, **HELL_META)
def hell_chug(rng):
    """Explore/falter stem: the riff's muted pulse chugs only."""
    return _hell_guitar(rng, muted_only=True)


@sound("hell_drums", "stem", loop=True, **HELL_META)
def hell_drums(rng):
    """The noise channel: kick = low-clocked LFSR burst over a triangle drop,
    snare on 2 and 4 = long-mode noise, hats = short-mode (metallic) noise;
    a slow triangle 'nga' on bars 1 and 5."""
    buf = np.zeros(HELL_L + n_of(1.5))
    for t0, step, b, i in _hell_steps():
        if step in "mP":
            n = n_of(0.12)
            f = 50 + 100 * np.exp(-np.arange(n) / SR / 0.02)
            k = 0.8 * lad.triangle(f) * lad.frame_env(n, [15, 13, 10, 7, 4, 2, 0])
            k += 0.5 * lad.noise(n, 1500.0) * lad.frame_env(n, [12, 6, 0])
            place(buf, k, t0)
        if i in (4, 12):
            n = n_of(0.2)
            place(buf, 0.7 * lad.noise(n, 9000.0) * lad.frame_env(n, lad.decay_levels(14, 1, 0)), t0)
        if i in (2, 6, 10, 14):
            n = n_of(0.05)
            place(buf, 0.25 * lad.noise(n, 18000.0, short=True) * lad.frame_env(n, [10, 5, 2, 0]), t0)
        if i == 0 and b in (0, 4):
            n = n_of(1.2)
            place(buf, 0.5 * lad.triangle(np.full(n, 60.0)) * lad.frame_env(n, lad.decay_levels(15, 4, 0)), t0)
    return rumble_block(wrap(buf, HELL_L))


@sound("hell_bass", "stem", loop=True, **HELL_META)
def hell_bass(rng):
    """The square channel: a 50 % square on B1 following the root rhythm."""
    buf = np.zeros(HELL_L + n_of(1.0))
    for t0, step, b, i in _hell_steps():
        if step == ".":
            continue
        f = B1 * (1.0595 if step == "F" else 1.0)
        n = n_of(HELL_S16 * (0.95 if step == "m" else 1.9))
        place(buf, lad.pulse(np.full(n, f), 0.5) * lad.frame_env(n, [12, 11, 10, 9, 8, 7, 6, 5, 4]), t0)
    return lp(rumble_block(wrap(buf, HELL_L)), 4000)


@sound("ghosts_hunger", "stem", loop=True)
def ghosts_hunger(rng):
    """Hunger as a tracker module: an 8-bit single-cycle 'stomach' wave looped
    at 40 Hz and 80.3 Hz (slow beating) with a breathing volume column, an
    8-bit narrow-throat noise loop, and a sparse figure on a sampled bowl
    (8-bit, nearest-neighbour pitched) in E-flat minor, every few seconds."""
    L = 30.0
    n = n_of(L)
    t = np.arange(n) / SR
    wave = lad.single_cycle([(1, 1.0), (2, 0.6), (3, 0.5), (5, 0.25), (6, 0.15)], size=128)
    drone = lad.play_sample(wave, SR / 128, 40.0, L, loop_start=0)
    drone2 = lad.play_sample(wave, SR / 128, qf(80.3, L), L, loop_start=0)
    breath = lad.tracker_volume(0.6 + 0.4 * np.sin(2 * np.pi * t / 7.5) ** 2)
    throat = lad.bits8(bp(white(n, rng), 280, 320, 3)) * lad.tracker_volume(0.5 + 0.5 * loop_lfo(n, 0.2, rng))
    bowl = lad.bits8(bell_strike(311.13, 2.0, rng, amps=(1.0, 0.4, 0.2, 0.1, 0.05), t60s=(2, 1, 0.6, 0.4, 0.3))[::4])
    fig = np.zeros(n)
    notes = [311.13, 369.99, 415.30, 466.16, 415.30, 311.13]
    for k, tt in enumerate(np.arange(1.0, L, 5.0)):
        x = lad.play_sample(bowl, 311.13 * 4, notes[k % len(notes)], 2.0)   # bowl was decimated x4
        place(fig, x, tt, circular=True)
    out = 0.5 * drone + 0.28 * drone2
    out = out * breath + 0.18 * throat + 0.12 * fig
    return rumble_block(lad.bits8(out))


@sound("animals_predator", "stem", loop=True)
def animals_predator(rng):
    """Threat as FM: a 2-operator growl (carrier 72 Hz, ratio 1, feedback),
    the index breathing 1 -> 5, plus a sub operator an octave down."""
    L = 12.8
    n = n_of(L)
    t = np.arange(n) / SR
    breath = 0.5 + 0.5 * np.sin(2 * np.pi * t / 3.2)
    f = qf(72.0, L) * (1 + 0.02 * np.sin(2 * np.pi * qf(5.0, L) * t))
    g = lad.fm(f, 1.0, 1.0 + 4.0 * breath, feedback=0.8) * (0.3 + 0.7 * breath ** 2)
    sub = lad.fm(np.full(n, qf(36.0, L)), 2.0, 0.8) * 0.4 * (0.3 + 0.7 * breath)
    return rumble_block(g + sub)


@sound("animals_fm", "stem", loop=True)
def animals_fm(rng):
    """The animal realm's music on an FM chip: sparse 2-op bells (ratio 3.5)
    in a pentatonic over a soft FM pad (ratio 1, low index), 32 s."""
    L = 32.0
    n = n_of(L)
    out = np.zeros(n)
    penta = [220.0, 247.5, 275.0, 330.0, 366.7, 440.0, 495.0]
    for tt in np.arange(0.5, L, 2.0):
        if rng.random() < 0.7:
            f = float(rng.choice(penta))
            place(out, 0.5 * lad.fm_note(f, 3.0, 3.5, 3.0, 0.25, 0.9), tt + rng.choice((0.0, 0.5)), circular=True)
    t = np.arange(n) / SR
    for f in (110.0, 165.0):
        out += 0.15 * lad.fm(np.full(n, qf(f, L)), 1.0, 0.6 + 0.3 * np.sin(2 * np.pi * t / L)) * (0.6 + 0.4 * np.sin(2 * np.pi * 2 * t / L))
    return out


# ----- gods and finale: 48 kHz stereo ---------------------------------------

def _st_bowl(rng, f0, dur, split, attack, release):
    return lad.st(ins.rubbed_bowl(dur, rng, f0=f0, split=split, attack=attack, release=release),
                  ins.rubbed_bowl(dur, rng, f0=f0 * 1.0007, split=split * 1.1, attack=attack, release=release))


@sound("god_drone", "stem", loop=True)
def god_drone(rng):
    """Layer 1, wide: three unarticulated chant voices on 55 Hz (F2 on h10)
    panned left, centre, right, and a voice an octave up, 41 s."""
    L, X = 41.0, 3.0
    out = np.zeros((n_of(L), 2))
    for p, f0, g in ((-0.8, 55.0, 1.0), (0.0, 55.0 * 1.003, 0.9), (0.8, 55.0 * 0.997, 1.0), (0.35, 110.0, 0.35)):
        v = drone_loop(lambda d: ins.chant(d, rng, f0=f0, voices=1), L, X)
        out += lad.pan(g * v, p)
    return np.stack([rumble_block(out[:, 0]), rumble_block(out[:, 1])], axis=1)


@sound("god_bowl_a", "music1", layer=True)
def god_bowl_a(rng):
    """Layer 2: rubbed bowl at 330 Hz, left and right rubbed separately, 23 s."""
    return lad.st_reverb(_st_bowl(rng, 330.0, 23.0, 2.6, 4.0, 6.0), 3.5, rng, 0.25)[:n_of(23.0)]


@sound("god_bowl_b", "music1", layer=True)
def god_bowl_b(rng):
    """Layer 2b: rubbed bowl at 440 Hz, stereo, 29 s."""
    return lad.st_reverb(_st_bowl(rng, 440.0, 29.0, 3.1, 5.0, 7.0), 3.5, rng, 0.25)[:n_of(29.0)]


@sound("god_plucks", "music1", layer=True)
def god_plucks(rng):
    """Layer 3: struck bowl and bell plucks in the just pitch set, each placed
    somewhere in the stereo field, in a wide hall, 17 s."""
    out = np.zeros((n_of(17.0), 2))
    t = rng.uniform(0.0, 0.5)
    while t < 11.0:
        x = bell_strike(float(rng.choice(GOD_SET)), 6.0, rng, amps=(1.0, 0.35, 0.15, 0.06, 0.03), t60s=(6, 3, 1.5, 0.9, 0.5))
        lad.st_place(out, x, t, rng.uniform(-0.9, 0.9), rng.uniform(0.4, 1.0))
        t += rng.choice((1.5, 2.25, 3.0))
    return fade_edges_st(lad.st_reverb(out, 3.5, rng, 0.35)[:len(out)], 1.5)


def fade_edges_st(x2, fout):
    return np.stack([fade_edges(x2[:, 0], 0.0, fout), fade_edges(x2[:, 1], 0.0, fout)], axis=1)


@sound("god_line", "music1", layer=True)
def god_line(rng):
    """Layer 4: a soft gyaling-like line without ornaments; the pair of
    players sit left and right, 31 s."""
    ratios = [k / 6 for k in range(6, 13)]
    out = np.zeros((n_of(31.0), 2))
    t = 1.0
    while t < 24.0:
        phrase = [(float(rng.choice(ratios)), float(rng.choice((0.75, 1.5, 2.25)))) for _ in range(rng.integers(3, 7))]
        for p, cents in ((-0.6, 0.0), (0.6, 6.0)):
            x = lp(ins.gyaling(phrase, rng, f0=330.0 * 2 ** (cents / 1200), ornaments=False, pair=False, bright=0.6), 3500)
            lad.st_place(out, x, t + (0.0 if p < 0 else 0.03), p)
        t += sum(d for _, d in phrase) + rng.uniform(1.5, 3.0)
    return fade_edges_st(lad.st_reverb(out, 4.0, rng, 0.35)[:len(out)], 2.0)


@sound("god_pad", "music1", layer=True)
def god_pad(rng):
    """Layer 5: high shimmering pad (660, 825, 990 Hz) with different
    detunes left and right (that difference is the width), 37 s."""
    d = 37.0
    t = t_axis(d)
    chans = []
    for side in (0, 1):
        x = np.zeros(len(t))
        for f in (660.0, 825.0, 990.0):
            for det in ((-0.6, 0.4) if side == 0 else (0.7, -0.3)):
                x += np.sin(2 * np.pi * (f + det) * t + rng.uniform(0, 6.28))
        x *= 0.7 + 0.3 * np.sin(2 * np.pi * 0.21 * t + side * np.pi / 2)
        chans.append(x * env_adsr(len(t), 8.0, 0.1, 1.0, 10.0))
    return lad.st(*chans)


@sound("god_silnyen", "music1", layer=True)
def god_silnyen(rng):
    """Layer 6: an occasional silnyen roll, the two plates panned apart."""
    out = np.zeros((n_of(7.0), 2))
    t, gap, lv = 0.2, 0.42, 1.0
    while gap > 0.03:
        lad.st_place(out, cymbal_stroke(2.5, rng, size=0.65, amp=lv), t, -0.4)
        lad.st_place(out, cymbal_stroke(2.5, rng, size=0.66, amp=lv * 0.8), t + 0.004, 0.4)
        t += gap
        gap *= 0.8
        lv *= 0.88
    return fade_edges_st(out, 1.0)


@sound("god_choir", "music1", layer=True)
def god_choir(rng):
    """Layer 7 (the densest rung only): a high unworded choir, four voices on
    110 Hz spread wide, swelling in and out, 19 s. Vowels only."""
    d = 19.0
    out = np.zeros((n_of(d), 2))
    for p, f0 in ((-0.9, 110.0), (-0.3, 110.0 * 1.004), (0.3, 165.0), (0.9, 110.0 * 0.996)):
        v = ins.chant(d, rng, f0=f0, voices=1, f2_path=lambda tc: 8 + 2 * (np.sin(2 * np.pi * tc / 9.5) > 0))
        out += lad.pan(v * env_adsr(n_of(d), 5.0, 0.5, 1.0, 6.0), p)
    return lad.st_reverb(out, 4.5, rng, 0.35)[:len(out)]


@sound("god_sour", "stem", loop=True)
def god_sour(rng):
    """The decline: the bardo chord's minor second under the bliss, the two
    tones on opposite sides so the beating swims across the field."""
    L = 13.0
    h = ((1, 1.0), (2, db(-12)), (3, db(-18)))
    return lad.st(tone_loop([(220.0, 1.0), (55.0, 0.5)], L, rng, h), tone_loop([(233.08, 0.9), (58.27, 0.45)], L, rng, h))


@sound("god_reveal", "music1")
def god_reveal(rng):
    """Reveal: one plain rubbed bowl in the decayed silence (stereo)."""
    return _st_bowl(rng, 330.0, 12.0, 1.8, 2.5, 5.0)


@sound("god_tree", "music1")
def god_tree(rng):
    """The wish-fulfilling tree motif, pure, in a wide hall."""
    return lad.st_reverb(lad.pan(_tree(rng, pure=True), 0.0), 3.0, rng, 0.35)


for _i, _f in enumerate((330.0, 440.0, 495.0, 550.0, 660.0), 1):
    def _mkp(f=_f, i=_i):
        def render(rng):
            """A soft struck-bowl pluck in the god pitch set (flowers in the
            finale replace weapon impacts with these), stereo."""
            x = bell_strike(f, 4.0, rng, amps=(1.0, 0.3, 0.12, 0.05, 0.02), t60s=(4, 2, 1, 0.6, 0.4))
            return lad.st_reverb(lad.pan(x, (i - 3) * 0.3), 2.5, rng, 0.3)
        return render
    sound(f"god_pluck_{_i}", "music1")(_mkp())


@sound("finale_daughters", "stem", loop=True)
def finale_daughters(rng):
    """Mara's daughters: the god loops made seductive, bowl plucks across the
    field plus a sweet gyaling line, 23 s, stereo."""
    L = 23.0
    n = n_of(L)
    buf = np.zeros((n + n_of(6.0), 2))
    t = 0.4
    while t < L:
        x = bell_strike(float(rng.choice(GOD_SET)), 5.0, rng, amps=(1, .3, .12, .05, .02), t60s=(4, 2, 1, .6, .4))
        lad.st_place(buf, x, t, rng.uniform(-0.8, 0.8), 0.5)
        t += rng.choice((0.75, 1.5))
    line = ins.gyaling([(1.0, 1.5), (5 / 4, 1.5), (4 / 3, 3.0), (5 / 4, 1.5), (1.0, 3.0), (3 / 2, 3.0), (4 / 3, 6.0)],
                       rng, f0=440.0, ornaments=True, bright=0.7)
    lad.st_place(buf, 0.6 * norm(lp(line, 3500)) * np.max(np.abs(buf)), 2.0, 0.15)
    return lad.st_reverb(lad.st_wrap(buf, n), 3.0, rng, 0.3, circular=True)


@sound("finale_earth", "music1")
def finale_earth(rng):
    """Earth-touching: a deep earth roar (30-50 Hz swell, a little 60-110 Hz
    so small speakers hear it), decorrelated left and right, no transient."""
    d = 7.0
    n = n_of(d)
    env = env_adsr(n, 3.0, 0.5, 1.0, 3.0)
    ch = [rumble_block((bp(brown(n, rng), 30, 50, 3) + 0.3 * bp(brown(n, rng), 60, 110, 3)) * env) for _ in range(2)]
    return lad.st(*ch)


@sound("finale_dungchen", "music1")
def finale_dungchen(rng):
    """One dungchen pair, harmonic 1 then 2: one horn left, one right."""
    d = 9.0
    n = n_of(d)
    t = np.arange(n) / SR
    part = 1 + 0.5 * (1 + np.tanh((t - 4.5) / 0.03))
    env = env_adsr(n, 1.2, 0.6, 0.85, 1.5)
    a = ins.dungchen(d, rng, f0=58.27, partial=part, detune=0.0, env=env)
    b = ins.dungchen(d, rng, f0=58.27 + 0.8, partial=part, detune=0.0, env=env)
    return lad.st_reverb(lad.pan(a, -0.6) + lad.pan(0.85 * b, 0.6), 3.0, rng, 0.25)[:n]


@sound("finale_drilbu", "music1")
def finale_drilbu(rng):
    """A single drilbu strike decaying into true silence; left and right hear
    different mode phases and splits, so the ring is wide."""
    kw = dict(amps=(1.0, 0.45, 0.25, 0.1, 0.05), t60s=(11.0, 5.0, 2.5, 1.2, 0.6), mallet_ms=1.5)
    mid = bell_strike(1250.0, 14.0, rng, split_hz=(3.0, 5.0, 7.0, 9.0, 11.0), **kw)
    side = bell_strike(1250.0, 14.0, rng, split_hz=(3.4, 5.5, 7.6, 9.5, 11.8), **kw)
    return lad.st(mid + 0.45 * side, mid - 0.45 * side)   # mid/side: wide, and sums safely to mono


# ----- the rung of every music asset: output rate (and stereo above) --------

RUNG_RATE = [("hell_fire", 16000), ("hell_", 22050), ("ghosts_", 22050), ("whispers_soften", 22050),
             ("human_", 44100), ("god_", 48000), ("finale_", 48000)]
for _name, _spec in REGISTRY.items():
    if _spec["cat"] not in ("stem", "bed", "music1", "whisper"):
        continue
    for _pre, _rate in RUNG_RATE:
        if _name.startswith(_pre):
            _spec["meta"].setdefault("rate", _rate)
            break
    if _name.startswith(("god_", "finale_")):
        _spec["meta"].setdefault("q", 2)
