#!/usr/bin/env python3
"""
Wheel - procedural audio proof of concept.

Renders a handful of short example sounds that demonstrate the synthesis
recipes in ../audio.md. Dependencies: numpy and the standard library only.

    python3 synth.py            # render every example into ./out/
    python3 synth.py bowl bat   # render only the named examples

Every renderer returns a mono float64 numpy array at SR samples per second.
`write_wav` peak-normalises to PEAK_DBFS and writes 16-bit PCM, then prints the
peak and RMS so clipping or a silent render is obvious.

Design notes for the asset builder who extends this file:
  * Everything is additive or FFT-domain, so there are no per-sample Python
    loops except where a recursion is unavoidable (Karplus-Strong is
    vectorised in blocks of one period, see `karplus_strong`).
  * Pass an explicit `rng` (numpy Generator) to anything random. All renders
    are seeded so the same command produces byte-identical files.
  * Frequencies are in Hz, times in seconds, gains linear unless the name
    ends in `_db`.
"""
from __future__ import annotations

import sys
import wave
from pathlib import Path

import numpy as np

SR = 44100            # sample rate for every render
PEAK_DBFS = -1.0      # normalisation target; leaves headroom for OGG encoding
OUT_DIR = Path(__file__).resolve().parent / "out"


# ---------------------------------------------------------------------------
# Small DSP toolkit
# ---------------------------------------------------------------------------

def t_axis(dur: float) -> np.ndarray:
    """Time in seconds for `dur` seconds of audio."""
    return np.arange(int(round(dur * SR))) / SR


def db(x_db: float) -> float:
    """Decibels to linear gain."""
    return 10.0 ** (x_db / 20.0)


def t60_to_rate(t60: float) -> float:
    """Exponential decay rate k (in exp(-k t)) that falls 60 dB in t60 s."""
    return np.log(1000.0) / t60


def phase_from_freq(freq: np.ndarray) -> np.ndarray:
    """Integrate an instantaneous-frequency curve (Hz per sample) to phase."""
    return 2.0 * np.pi * np.cumsum(freq) / SR


def smooth_noise(n: int, rate_hz: float, rng: np.random.Generator) -> np.ndarray:
    """Band-limited random wobble in [-1, 1] that changes about `rate_hz` times
    a second. Used for pitch drift, breath and loudness wander."""
    k = max(2, int(n * rate_hz / SR) + 2)
    pts = rng.uniform(-1.0, 1.0, k)
    x = np.linspace(0, k - 1, n)
    i = np.floor(x).astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)                     # smoothstep interpolation
    i2 = np.minimum(i + 1, k - 1)
    return pts[i] * (1 - f) + pts[i2] * f


def fft_filter(x: np.ndarray, gain_fn) -> np.ndarray:
    """Zero-phase filter: multiply the spectrum by gain_fn(freqs_hz).
    Fine for offline rendering of one-shots and loops (it is circular, so pad
    with silence if the tail must not wrap)."""
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    return np.fft.irfft(spec * gain_fn(f), n=len(x))


def bandpass_gain(lo: float, hi: float, order: float = 2.0):
    """Butterworth-like magnitude response between lo and hi (Hz)."""
    def g(f):
        f = np.maximum(f, 1e-3)
        hp = 1.0 / np.sqrt(1.0 + (lo / f) ** (2 * order))
        lp = 1.0 / np.sqrt(1.0 + (f / hi) ** (2 * order))
        return hp * lp
    return g


def resonance(f: np.ndarray, fc: float, bw: float) -> np.ndarray:
    """Magnitude of a two-pole resonator (formant) at fc with bandwidth bw,
    normalised to 1 at DC as in a Klatt cascade formant synthesiser."""
    return fc ** 2 / np.sqrt((fc ** 2 - f ** 2) ** 2 + (bw * f) ** 2)


def env_adsr(n: int, a: float, d: float, s: float, r: float) -> np.ndarray:
    """Attack/decay/sustain/release envelope of n samples, with no corners.

    a, d, r in seconds; s is sustain level 0..1; the release ends at sample n.
    The attack is a raised cosine and the whole curve is smoothed with a
    20 ms Hann kernel: a corner in an envelope that also drives brightness
    (see render_dungchen) is audible as a faint click.
    """
    t = np.arange(n) / SR
    rel_start = n / SR - r
    e = np.where(t < a, 0.5 - 0.5 * np.cos(np.pi * t / max(a, 1e-6)), 1.0)
    dec = s + (1 - s) * np.exp(-(t - a) / max(d / 5, 1e-6))
    e = np.where(t >= a, dec, e)
    rel = np.clip((t - rel_start) / max(r, 1e-6), 0, 1)
    e = e * (1 - rel) ** 2
    k = np.hanning(int(0.02 * SR))
    return np.convolve(e, k / k.sum(), mode="same")


def modal_bank(dur: float, modes, rng: np.random.Generator, onset: float = 0.0):
    """Sum of exponentially decaying sinusoids.

    modes: iterable of (freq_hz, amplitude, t60_s). Phases are random so
    repeated strikes do not sound copy-pasted. This is the struck-bell, bowl,
    cymbal and drum workhorse (a modal resonator bank driven by an impulse).
    """
    t = t_axis(dur)
    out = np.zeros_like(t)
    tt = np.maximum(t - onset, 0.0)
    live = t >= onset
    for f, a, t60 in modes:
        if f >= SR / 2:
            continue
        ph = rng.uniform(0, 2 * np.pi)
        out += live * a * np.exp(-t60_to_rate(t60) * tt) * np.sin(2 * np.pi * f * tt + ph)
    return out


def karplus_strong(f0: float, dur: float, rng: np.random.Generator,
                   loop_gain: float = 0.996, brightness: float = 0.5,
                   pick_lp_hz: float = 3000.0) -> np.ndarray:
    """Plucked string (Karplus-Strong), vectorised one period at a time.

    y[n] = g * ((1-b) * y[n-N] + b * y[n-N-1]); the recursion only reaches
    back N samples so a whole block of N samples is computed per numpy step.
    loop_gain < 1 shortens the decay (palm mute ~0.97, open ~0.996).
    brightness b in (0, 0.5]: 0.5 is the classic averaging filter (darkest).
    pick_lp_hz low-passes the noise burst to soften the attack.
    """
    n_total = int(dur * SR)
    N = max(2, int(round(SR / f0)))
    y = np.zeros(n_total + N + 1)
    burst = rng.uniform(-1, 1, N + 1)
    burst = fft_filter(burst, lambda f: 1 / np.sqrt(1 + (f / pick_lp_hz) ** 2))
    y[:N + 1] = burst - burst.mean()
    start = N + 1
    while start < len(y):
        end = min(start + N, len(y))
        m = end - start
        y[start:end] = loop_gain * ((1 - brightness) * y[start - N:start - N + m]
                                    + brightness * y[start - N - 1:start - N - 1 + m])
        start = end
    return y[N + 1:N + 1 + n_total]


def write_wav(name: str, x: np.ndarray, peak_dbfs: float = PEAK_DBFS) -> Path:
    """Peak-normalise, report levels, write 16-bit mono PCM to OUT_DIR."""
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    x = np.asarray(x, dtype=np.float64)                 # renderers block their own DC
    pk = np.max(np.abs(x))
    if pk > 0:
        x = x * (db(peak_dbfs) / pk)
    pcm = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2")
    path = OUT_DIR / f"{name}.wav"
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    xs = pcm.astype(np.float64) / 32768.0
    peak = 20 * np.log10(np.max(np.abs(xs)) + 1e-12)
    rms = 20 * np.log10(np.sqrt(np.mean(xs ** 2)) + 1e-12)
    clipped = int(np.sum(np.abs(pcm.astype(int)) >= 32767))
    print(f"{path.name:<16} {len(xs) / SR:5.2f} s  peak {peak:6.2f} dBFS  "
          f"RMS {rms:6.2f} dBFS  crest {peak - rms:5.1f} dB  clipped samples {clipped}")
    return path


# ---------------------------------------------------------------------------
# Instruments
# ---------------------------------------------------------------------------

# Struck-bowl mode ratios (n,0) for n = 2..6, read off the struck spectrum of
# bowl "Tibet 4" in Terwagne & Bush (2011), fig. 3a: peaks at ~428, 1220,
# 2300, 3650, 5050 Hz. The thin-ring formula f_n ~ (n^2-1)/sqrt(1+1/n^2)
# predicts 1, 2.83, 5.42, 8.77, 12.9 - close, real bowls run a little flat.
BOWL_RATIOS = (1.0, 2.85, 5.37, 8.53, 11.8)


def bell_strike(f0: float, dur: float, rng: np.random.Generator,
                ratios=BOWL_RATIOS, amps=(1.0, 0.55, 0.28, 0.12, 0.07),
                t60s=(14.0, 7.0, 3.5, 2.0, 1.2), split_hz=(2.6, 4.0, 5.0, 6.0, 7.0),
                mallet_ms: float = 4.0) -> np.ndarray:
    """Struck bowl or bell: each mode is a *pair* of slightly detuned
    sinusoids (the asymmetric bowl splits every (n,0) mode), which gives the
    slow beating 'wah-wah' that makes a bowl sound alive. A short low-passed
    noise tick models the mallet contact; a softer mallet means a longer,
    darker tick and weaker upper modes.
    """
    modes = []
    for r, a, t60, s in zip(ratios, amps, t60s, split_hz):
        f = f0 * r
        modes.append((f - s / 2, a * 0.5, t60))
        modes.append((f + s / 2, a * 0.5, t60 * 0.9))
    x = modal_bank(dur, modes, rng)
    n_tick = int(mallet_ms / 1000 * SR)
    tick = rng.normal(0, 1, n_tick) * np.hanning(n_tick)
    tick = fft_filter(np.pad(tick, (0, 2048)), bandpass_gain(f0, 6 * f0))[:n_tick]
    x[:n_tick] += 0.15 * tick / (np.max(np.abs(tick)) + 1e-9)
    fade = np.ones_like(x)
    nf = int(0.25 * SR)
    fade[-nf:] = np.linspace(1, 0, nf) ** 2            # end the file cleanly
    return x * fade


def render_bowl(rng):
    """Struck singing bowl, f(2,0) = 220 Hz (A3), soft leather mallet."""
    return bell_strike(220.0, 5.5, rng)


def drilbu_ring(dur: float, rng: np.random.Generator) -> np.ndarray:
    """Hand bell (drilbu / ghanta) preset: same physics family as the bowl but
    smaller and brighter. f0 = 1250 Hz is an estimate (no published modal
    data found); check against a recording before shipping."""
    return bell_strike(1250.0, dur, rng,
                       amps=(1.0, 0.45, 0.25, 0.1, 0.05),
                       t60s=(6.0, 3.0, 1.6, 0.9, 0.5),
                       split_hz=(3.0, 5.0, 7.0, 9.0, 11.0), mallet_ms=1.5)


def render_dungchen(rng):
    """Pair of dungchen long horns.

    * Pitch: B-flat1 (58.3 Hz), overblown to the octave B-flat2 at 3.0 s
      (museum measurements give B-flat1, B-flat2, F3 for a ~1.7 m horn).
    * Two horns detuned by ~0.8 Hz: the slow beating of a pair.
    * Brass 'brassiness': the spectral roll-off flattens as the note swells,
      so loud = bright. Harmonic k amplitude ~ k^-p, p from 1.8 (soft) to 0.7 (full).
    * A broad bell resonance around 500 Hz, breath noise, slow pitch waver.
    """
    dur = 5.6
    n = int(dur * SR)
    t = np.arange(n) / SR
    env = env_adsr(n, a=0.9, d=0.6, s=0.85, r=0.9)
    env *= 1.0 + 0.06 * smooth_noise(n, 3.0, rng)
    out = np.zeros(n)
    base = 58.27
    step = 0.5 * (1 + np.tanh((t - 3.0) / 0.03))        # 0 -> 1 at 3.0 s
    for detune, gain in ((0.0, 1.0), (0.8, 0.85)):
        f0 = (base + detune) * (1 + step) * (1 + 0.003 * smooth_noise(n, 1.5, rng))
        ph = phase_from_freq(f0)
        p = 1.8 - 1.1 * env                              # brightness tracks loudness
        for k in range(1, 60):
            fk = k * f0
            if fk[0] * 2 > SR / 2:
                break
            bell = 0.3 + 2.0 * resonance(fk, 500.0, 450.0)  # wide horn/bell formant
            amp = bell * k ** (-p) / (1 + (fk / 4000.0) ** 4)   # smooth top roll-off
            out += gain * amp * np.sin(k * ph + rng.uniform(0, 2 * np.pi))
    breath = fft_filter(rng.normal(0, 1, n), bandpass_gain(400, 2500))
    out = out * env + 0.012 * breath * env
    return out


def render_chant(rng):
    """Gyuto-style low overtone chant drone, three voices.

    Source: harmonic series of f0 = 63 Hz with 1/k roll-off (-6 dB/octave,
    glottal source plus lip radiation), tiny jitter and shimmer.
    Filter: cascade of formants evaluated at every harmonic, plus a gentle
    high-pass standing in for nasalisation. F1 (B = 60 Hz) and especially F2
    (B = 20 Hz, very narrow) are *tuned onto harmonics 5 and 10* (315, 630 Hz):
    the 5th (major third, two octaves up) and 10th (major third, three
    octaves up) are the overtones Gyuto chanters are documented to
    reinforce on the vowel /o/. F3 is a fixed ~2300 Hz 'ring' as seen in
    published spectrograms. Halfway through, F2 glides to harmonic 12 (756
    Hz, the fifth), a vowel change towards /a/, to show how a melody of
    overtones is played.
    """
    dur = 5.8
    n = int(dur * SR)
    t = np.arange(n) / SR
    env = env_adsr(n, a=0.6, d=0.5, s=0.9, r=0.8)
    out = np.zeros(n)
    move = 0.5 * (1 + np.tanh((t - 3.0) / 0.25))        # vowel glide at 3 s
    for v, detune in enumerate((1.0, 1.004, 0.997)):
        f0 = 63.0 * detune * (1 + 0.002 * smooth_noise(n, 5.0, rng))
        ph = phase_from_freq(f0)
        shimmer = 1 + 0.05 * smooth_noise(n, 9.0, rng)
        F1 = 5 * f0                                     # tracks the harmonic
        F2 = (10 + 2 * move) * f0
        for k in range(1, 70):
            fk = k * f0
            if fk.max() > 5000:
                break
            nasal = fk / np.sqrt(fk ** 2 + 400.0 ** 2)  # 1st-order HP: nasal damping of lows
            h = (resonance(fk, F1, 60.0) * resonance(fk, F2, 20.0)
                 * resonance(fk, 2300.0, 120.0) * resonance(fk, 3300.0, 250.0) * nasal)
            out += (1.0 / k) * h * np.sin(k * ph + rng.uniform(0, 2 * np.pi)) * shimmer
    breath = fft_filter(rng.normal(0, 1, n), bandpass_gain(1500, 4000))
    return (out + 0.01 * np.max(np.abs(out)) * breath) * env


def cymbal_stroke(dur: float, rng: np.random.Generator, size: float = 1.0,
                  amp: float = 1.0) -> np.ndarray:
    """One clash of a pair of large bossed cymbals (rolmo).

    Three layers: (1) ~120 inharmonic modes spread log-uniformly from 250 Hz
    to 12 kHz with T60 falling as frequency rises (the shimmer); (2) a low
    cluster near the boss, 180-420 Hz, long T60 (the 'hum' that rolmo
    players draw out); (3) a burst of band-passed noise for the clash.
    `size` < 1 shifts everything up for smaller cymbals (silnyen, tingsha).
    """
    modes = []
    for _ in range(120):
        f = np.exp(rng.uniform(np.log(250), np.log(12000))) / size
        t60 = 3.2 * (1000.0 / f) ** 0.6
        a = (1000.0 / f) ** 0.3 * rng.uniform(0.3, 1.0)
        modes.append((f, a, t60))
    for f in rng.uniform(180, 420, 6) / size:
        modes.append((f, 1.4 * rng.uniform(0.5, 1.0), 4.0))
    x = modal_bank(dur, modes, rng)
    x /= np.max(np.abs(x)) + 1e-9
    n = len(x)
    t = np.arange(n) / SR
    noise = rng.normal(0, 1, n) * np.exp(-t / 0.12) * (1 - np.exp(-t / 0.002))
    noise = fft_filter(noise, bandpass_gain(1500 / size, 11000, 1.5))
    noise /= np.max(np.abs(noise)) + 1e-9
    return amp * (0.75 * x + 0.6 * noise)


def render_rolmo(rng):
    """Rolmo demo: one full crash, then the 'bouncing ball' accelerando, a
    series of strokes whose spacing shrinks geometrically (x0.8 per stroke,
    from 0.42 s down to ~30 ms) and whose loudness falls away. The decaying
    accelerando is the rhythmic signature of Tibetan cymbal playing."""
    dur = 5.8
    out = np.zeros(int(dur * SR))
    hits = [(0.0, 1.0)]                 # (time s, level): the opening crash
    t_hit, gap, level = 1.6, 0.42, 1.0  # roll starts at 1.6 s
    while gap > 0.03 and t_hit < dur - 0.5:
        hits.append((t_hit, level))
        t_hit += gap
        gap *= 0.8
        level *= 0.88
    for th, lv in hits:
        start = int(th * SR)
        length = min(len(out) - start, int(2.5 * SR))
        out[start:start + length] += cymbal_stroke(length / SR, rng, amp=lv)[:length]
    fade = np.ones_like(out)
    nf = int(0.6 * SR)
    fade[-nf:] = np.linspace(1, 0, nf) ** 2
    return out * fade


def bat_chirp(rng: np.random.Generator, f_start: float = 9000.0, f_end: float = 3500.0,
              dur_ms: float = 4.0) -> np.ndarray:
    """One echolocation click: an exponential downward FM sweep with a
    Gaussian envelope. Real pipistrelle calls sweep ~80 -> 45 kHz in ~5 ms;
    this is that call transposed down ~3 octaves into the audible band (what a
    'time-expansion' bat detector does)."""
    n = int(dur_ms / 1000 * SR)
    t = np.arange(n) / SR
    T = n / SR
    k = np.log(f_end / f_start) / T
    phase = 2 * np.pi * f_start * (np.exp(k * t) - 1) / k
    env = np.exp(-0.5 * ((t - T * 0.4) / (T * 0.22)) ** 2)
    return np.sin(phase) * env


def render_bat(rng):
    """Three clicks, each followed by two simulated echoes (wall at ~5 m and
    ~9 m: delays 29 ms and 52 ms). Echoes are quieter and duller (air
    absorbs high frequencies) so the ear reads distance from delay and tone."""
    dur = 1.6
    out = np.zeros(int(dur * SR))
    c = bat_chirp(rng)
    pad = np.pad(c, (0, 4096))
    dull = fft_filter(pad, lambda f: 1 / np.sqrt(1 + (f / 4500.0) ** 4))[:len(c)]
    for i, t0 in enumerate((0.1, 0.55, 1.0)):
        s = int(t0 * SR)
        out[s:s + len(c)] += c
        for delay, g in ((0.029, 0.35), (0.052, 0.18)):
            e = int((t0 + delay) * SR)
            out[e:e + len(c)] += g * dull
    return out


def kick(dur: float, rng) -> np.ndarray:
    """Metal kick: sine swept 120 -> 45 Hz plus a click."""
    t = t_axis(dur)
    f = 45 + 75 * np.exp(-t / 0.03)
    body = np.sin(phase_from_freq(f)) * np.exp(-t / 0.18)
    click = rng.normal(0, 1, len(t)) * np.exp(-t / 0.003)
    return body + 0.3 * fft_filter(click, bandpass_gain(2000, 8000))


def snare(dur: float, rng) -> np.ndarray:
    """Snare: 190 Hz shell tone plus band-passed noise."""
    t = t_axis(dur)
    tone = np.sin(2 * np.pi * 190 * t) * np.exp(-t / 0.05)
    noise = fft_filter(rng.normal(0, 1, len(t)), bandpass_gain(1500, 9000)) * np.exp(-t / 0.12)
    return 0.6 * tone + 0.5 * noise / (np.max(np.abs(noise)) + 1e-9)


def amp_sim(x: np.ndarray, drive: float = 18.0) -> np.ndarray:
    """High-gain amp + 4x12 cab approximation: pre-emphasis, tanh clipping,
    then a cabinet-like band-pass (80 Hz - 5 kHz) with a presence bump
    near 2.2 kHz and a scoop near 600 Hz."""
    pre = fft_filter(x, lambda f: 1 / np.sqrt(1 + (90 / np.maximum(f, 1)) ** 2)
                     * (1 + 0.8 * resonance(f, 1000.0, 1500.0) / 4))
    y = np.tanh(drive * pre / (np.max(np.abs(pre)) + 1e-9))
    def cab(f):
        f = np.maximum(f, 1)
        g = bandpass_gain(80, 5000, 2.0)(f)
        g *= 1 + 0.9 * np.exp(-0.5 * ((f - 2200) / 600) ** 2)   # presence
        g *= 1 - 0.35 * np.exp(-0.5 * ((f - 600) / 200) ** 2)   # mid scoop
        return g
    return fft_filter(y, cab)


def render_hell_riff(rng):
    """Two bars of a chugging low-tuned riff at 168 BPM, then the CUT.

    Guitar: Karplus-Strong strings tuned to B1 (61.7 Hz, 7-string low B).
    Palm-muted 16ths on the root (loop gain 0.965, dark pick) alternate with
    open power chords (root + fifth + octave) and a tritone stab (B + F),
    all through `amp_sim`. Kick on the chugs, snare on 2 and 4.
    At the end of bar 2 everything is cut with a 25 ms fade (the
    'player stood still facing a demon' cue must land inside 100 ms) and the
    silence is filled by a quiet drilbu ring.
    """
    bpm = 168.0
    s16 = 60.0 / bpm / 4                       # one sixteenth note
    bars = 2
    riff_len = bars * 16 * s16
    tail = 2.3
    n = int((riff_len + tail) * SR)
    gtr = np.zeros(n)
    drums = np.zeros(n)
    B1 = 61.74
    # one bar = 16 steps: 'm' palm-muted root, 'P' open power chord,
    # 'T' tritone stab, '.' rest
    pattern = ["m m m . m m P . m m m . m m T .",
               "m m m . m m P . m m P . T . P ."]
    for b, bar in enumerate(pattern):
        for i, step in enumerate(bar.split()):
            t0 = (b * 16 + i) * s16
            s = int(t0 * SR)
            if step == "m":
                note = karplus_strong(B1, s16 * 1.05, rng, loop_gain=0.965,
                                      brightness=0.5, pick_lp_hz=1800)
                note *= np.exp(-np.arange(len(note)) / SR / 0.06)
            elif step in "PT":
                length = s16 * (3.8 if step == "P" else 2.0)
                ratios = (1.0, 1.4983, 2.0) if step == "P" else (1.0, 1.4142, 2.0)
                note = sum(karplus_strong(B1 * r, length, rng, loop_gain=0.996,
                                          brightness=0.35, pick_lp_hz=5000)
                           for r in ratios)
            else:
                continue
            m = min(len(note), n - s)
            gtr[s:s + m] += note[:m]
            if step in "mP":
                k = kick(0.3, rng)
                mk = min(len(k), n - s)
                drums[s:s + mk] += 0.9 * k[:mk]
        for beat in (1, 3):                    # snare on 2 and 4
            s = int((b * 16 + beat * 4) * s16 * SR)
            sn = snare(0.3, rng)
            drums[s:s + len(sn)] += 0.6 * sn
    guitar = amp_sim(gtr)
    mix = 0.75 * guitar / (np.max(np.abs(guitar)) + 1e-9) + 0.55 * drums
    mix = fft_filter(mix, lambda f: f / np.sqrt(f ** 2 + 25.0 ** 2))   # DC / rumble block
    # THE CUT: 25 ms raised-cosine fade at the end of bar 2 (budget is 100 ms).
    cut = int(riff_len * SR)
    fade_n = int(0.025 * SR)
    mix[cut:cut + fade_n] *= 0.5 * (1 + np.cos(np.linspace(0, np.pi, fade_n)))
    mix[cut + fade_n:] = 0.0
    # The silence that follows: a drilbu ring ~18 dB under the riff.
    ring = drilbu_ring(tail - 0.15, rng)
    s = cut + int(0.15 * SR)
    m = min(len(ring), n - s)
    mix[s:s + m] += db(-18) * np.max(np.abs(mix)) * ring[:m] / (np.max(np.abs(ring)) + 1e-9)
    return mix


RENDERS = {
    "bowl": render_bowl,
    "dungchen": render_dungchen,
    "chant": render_chant,
    "rolmo": render_rolmo,
    "bat_click": render_bat,
    "hell_riff": render_hell_riff,
}


def main(argv):
    names = argv or list(RENDERS)
    for name in names:
        if name not in RENDERS:
            sys.exit(f"unknown render '{name}'; choose from {', '.join(RENDERS)}")
        rng = np.random.default_rng(1000 + list(RENDERS).index(name))
        write_wav(name, RENDERS[name](rng))


if __name__ == "__main__":
    main(sys.argv[1:])
