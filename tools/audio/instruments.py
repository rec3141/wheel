"""
Instruments and textures for Wheel, following docs/research/audio.md
(section numbers in the docstrings). Each returns a mono float64 array.
"""
from __future__ import annotations

import numpy as np

from dsp import (SR, MEMBRANE, BOWL_RATIOS, n_of, t_axis, db, t60_to_rate, phase_from_freq,
                 fft_filter, bandpass_gain, resonance, env_adsr, modal_bank, karplus_strong,
                 bell_strike, cymbal_stroke, bat_chirp, hp, lp, bp, padded, white, pink, brown,
                 loop_lfo, smooth_noise, additive, tv_filter, norm, place, fade_edges, wrap,
                 poisson_times, reverb)

# Peterson & Barney vowel formants (F1, F2, F3), audio.md 2.10.
VOWELS = {"i": (270, 2290, 3010), "I": (390, 1990, 2550), "e": (530, 1840, 2480),
          "a": (730, 1090, 2440), "o": (570, 840, 2410), "U": (440, 1020, 2240),
          "u": (300, 870, 2240)}


def lfo(n, rate, rng, loop):
    return loop_lfo(n, rate, rng) if loop else smooth_noise(n, rate, rng)


# ---------------------------------------------------------------------------
# Chant (2.10) and drones
# ---------------------------------------------------------------------------

def chant(dur, rng, f0=58.27, voices=3, f2_path=None, loop=False, detune=0.004,
          fixed_ring=2300.0, f2_bw=20.0, brightness=1.0):
    """Gyuto-style low chant: harmonics of f0 with 1/k roll-off through F1 on
    h5 (B 60), F2 on h10 (B 20, the whistle), F3 2300 Hz (B 120), F4 3300 Hz,
    nasal high-pass at 400 Hz. f2_path(t) -> harmonic number for F2 (glides
    between 8, 9, 10, 12 make the overtone melody). Vowels only, no text."""
    n = n_of(dur)
    t = np.arange(n) / SR
    tc = t[::64]
    f2h = f2_path(tc) if f2_path else np.full(len(tc), 10.0)
    out = np.zeros(n)
    dets = [1.0] + list(1.0 + detune * rng.uniform(-1, 1, voices - 1))
    for d in dets:
        f0v = f0 * d * (1 + 0.002 * lfo(n, 5.0, rng, loop))
        f0c = f0v[::64]
        shimmer = 1 + 0.05 * lfo(n, 9.0, rng, loop)

        def amp(k, fk, f0c=f0c):
            nasal = fk / np.sqrt(fk ** 2 + 400.0 ** 2)
            h = (resonance(fk, 5 * f0c, 60.0) * resonance(fk, f2h * f0c, f2_bw)
                 * resonance(fk, fixed_ring, 120.0) * resonance(fk, 3300.0, 250.0) * nasal)
            return (1.0 / k) * h * brightness ** (k / 10)

        out += additive(f0v, amp, 90, fmax=5000, rng=rng) * shimmer
    breath = bp(white(n, rng), 1500, 4000)
    return out + 0.01 * np.max(np.abs(out)) * breath / (np.std(breath) * 4 + 1e-9)


def dungchen(dur, rng, f0=58.27, partial=None, detune=0.8, env=None, loop=False, growl=0.0):
    """Dungchen pair (2.3): harmonics k^-p with p = 1.8 - 1.1*env (brassier as
    it swells), bell formant 0.3 + 2*Res(500, 450), +detune Hz second horn at
    0.85, pitch waver 0.3 % at 1.5 Hz, loudness wander 6 % at 3 Hz, breath.
    partial: per-sample multiplier (1, 2, 3 = overblown harmonics)."""
    n = n_of(dur)
    if env is None:
        env = env_adsr(n, a=1.0, d=0.6, s=0.85, r=1.0)
    env = env * (1.0 + 0.06 * lfo(n, 3.0, rng, loop))
    mult = partial if partial is not None else np.ones(n)
    out = np.zeros(n)
    envc = env[::64]
    for det, gain in ((0.0, 1.0), (detune, 0.85)):
        f0v = (f0 + det) * mult * (1 + 0.003 * lfo(n, 1.5, rng, loop))
        if growl:
            f0v *= 1 + growl * lfo(n, 6.0, rng, loop)

        def amp(k, fk):
            p = 1.8 - 1.1 * envc
            return (0.3 + 2.0 * resonance(fk, 500.0, 450.0)) * k ** (-p) / (1 + (fk / 4000.0) ** 4)

        out += gain * additive(f0v, amp, 70, fmax=8000, rng=rng)
    breath = bp(white(n, rng), 400, 2500)
    return out * env + 0.012 * breath * env * np.max(np.abs(out)) / 3


def rubbed_bowl(dur, rng, f0=330.0, split=2.6, attack=3.0, release=3.0, loop=False):
    """Rubbed bowl (2.1): harmonic lock-in, h2 -15 dB, h3 -25 dB, the split
    beat, stick-slip amplitude noise, slow fade-in."""
    n = n_of(dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k, a in ((1, 1.0), (2, db(-15)), (3, db(-25))):
        for s, g in ((-split / 2, 0.5), (split / 2, 0.5)):
            out += a * g * np.sin(2 * np.pi * (k * f0 + s * k) * t + rng.uniform(0, 6.28))
    # struck modes faintly under the rub (inharmonic colour)
    for r, a in zip(BOWL_RATIOS[1:3], (0.06, 0.03)):
        out += a * np.sin(2 * np.pi * f0 * r * t + rng.uniform(0, 6.28))
    out *= 1 + 0.08 * lfo(n, 4.0, rng, loop)
    if not loop:
        out *= env_adsr(n, a=attack, d=0.1, s=1.0, r=release)
    return out


def tingsha(rng, dur=7.0, f=2900.0, beat=14.0, t60=7.0):
    """Tingsha (2.5): two or three strong partials near 2.5-3.5 kHz beating
    10-20 Hz apart, long ring, a tiny contact click."""
    modes = [(f - beat / 2, 1.0, t60), (f + beat / 2, 0.9, t60 * 0.9),
             (f * 2.71, 0.25, t60 * 0.4), (f * 2.71 + beat, 0.2, t60 * 0.35)]
    x = modal_bank(dur, modes, rng)
    k = n_of(0.0015)
    x[:k] += 0.3 * rng.normal(0, 1, k) * np.hanning(k)
    return fade_edges(x, 0.0, 0.3)


def nga(rng, f0=65.0, dur=2.0, amp=1.0, center=0.5, t60=1.2, stick=True):
    """Nga frame drum (2.6): membrane modes, tension pitch drop 4 % over the
    first 80 ms, second head +1.5 %, stick noise 800 Hz - 3 kHz at -12 dB.
    center 0..1: centre strikes damp the (1,1)-type modes."""
    n = n_of(dur)
    t = np.arange(n) / SR
    out = np.zeros(n)
    levels = (1.0, 0.6 * (1 - center), 0.45, 0.3, 0.25 * (1 - center), 0.2, 0.15, 0.1)
    bend = 1 + 0.04 * np.exp(-t / 0.03)
    for r, a in zip(MEMBRANE, levels):
        f = f0 * r
        k = t60_to_rate(t60 * (f0 / f) ** 0.5)
        out += a * np.exp(-k * t) * np.sin(phase_from_freq(f * bend) + rng.uniform(0, 6.28))
    out += 0.5 * np.exp(-t60_to_rate(t60) * t) * np.sin(phase_from_freq(f0 * 1.015 * bend))
    if stick:
        m = n_of(0.003)
        s = rng.normal(0, 1, m) * np.hanning(m)
        s = padded(lambda z: bp(z, 800, 3000), s)
        out[:m] += db(-12) * 4 * norm(s)
    return amp * out


def damaru_burst(rng, dur=1.2, f0=380.0, rate=9.0):
    """Small tantric damaru (2.7), non-chod: alternating heads a whole tone
    apart at 6-12 Hz with timing and level jitter."""
    out = np.zeros(n_of(dur + 0.3))
    t = 0.0
    i = 0
    while t < dur:
        f = f0 * (1.0 if i % 2 == 0 else 1.122)
        hit = nga(rng, f0=f, dur=0.25, t60=rng.uniform(0.12, 0.2), stick=False)
        hit[:n_of(0.001)] += rng.normal(0, 0.5, n_of(0.001))
        place(out, hit, t, db(rng.uniform(-3, 3)))
        t += (1.0 / rate) * rng.uniform(0.85, 1.15)
        i += 1
    return out


def conch(rng, dur=2.0, f0=340.0):
    """Dungkar (2.8): near-pure tone (h2 -10, h3 -18, h4 -26 dB), breathy
    attack, scoop up from -200 cents over 300 ms, vibrato, fall at the end."""
    n = n_of(dur)
    t = np.arange(n) / SR
    cents = -200 * np.exp(-t / 0.1) + 10 * np.sin(2 * np.pi * 5 * t) * (t > 0.4)
    cents += -100 * np.clip((t - (dur - 0.3)) / 0.3, 0, 1)
    f0v = f0 * 2 ** (cents / 1200)
    amps = {1: 1.0, 2: db(-10), 3: db(-18), 4: db(-26)}
    x = additive(f0v, lambda k, fk: np.full(len(fk), amps.get(k, 0.0)), 4, rng=rng)
    env = env_adsr(n, a=0.25, d=0.3, s=0.9, r=0.35)
    breath = bp(white(n, rng), 1000, 4000) * (0.25 + 0.75 * np.exp(-t / 0.25))
    return (x + db(-24) * 4 * breath / (np.std(breath) * 4 + 1e-9)) * env


def gyaling(notes, rng, f0=360.0, ornaments=True, pair=True, bright=1.0):
    """Gyaling shawm (2.4): pulse-like source (all harmonics, slow roll-off)
    through Res(1100, 300) x Res(2800, 500) x Res(4200, 700), high-pass 250,
    grace notes a step above on note changes, a second voice 3-8 cents off with
    unsynchronised ornaments. notes: list of (ratio to f0, seconds)."""
    total = sum(d for _, d in notes)
    n = n_of(total + 0.2)
    out = np.zeros(n)
    for v in range(2 if pair else 1):
        curve = np.zeros(n)
        t = 0.02 * v
        prev = None
        cents_off = 0 if v == 0 else rng.uniform(3, 8)
        for r, d in notes:
            s = n_of(t)
            e = min(n, n_of(t + d))
            curve[s:e] = r
            if ornaments and prev is not None and r != prev:
                g = n_of(rng.uniform(0.04, 0.08))
                curve[s:min(e, s + g)] = r * 1.0595 ** rng.choice((1, 2))
            prev = r
            t += d
        curve[n_of(t):] = prev or 1.0
        k = np.hanning(n_of(0.012))
        curve = np.convolve(curve, k / k.sum(), mode="same")
        f0v = f0 * curve * 2 ** (cents_off / 1200) * (1 + 0.004 * smooth_noise(n, 5.0, rng))

        def amp(kk, fk):
            src = kk ** -0.9
            return src * (0.15 + resonance(fk, 1100, 300) * resonance(fk, 2800, 500) ** 0.5
                          * resonance(fk, 4200, 700) ** 0.3) * bright ** (kk / 8)

        out += (1.0 if v == 0 else 0.8) * additive(f0v, amp, 40, fmax=9000, rng=rng)
    out = hp(out, 250)
    env = env_adsr(n, a=0.08, d=0.1, s=1.0, r=0.15)
    env *= 1 + 0.03 * smooth_noise(n, 1.5, rng)
    reed = bp(white(n, rng), 2000, 6000)
    return out * env + db(-30) * np.std(out) * 3 * reed / (np.std(reed) + 1e-9) * env


def horn_guardian(rng, dur=3.0, f0=43.0):
    """Generic synthetic horn for a hell guardian (2.9 recipe pitched down,
    no bone association, so not a kangling): lip-buzz pulse with period jitter,
    formants 1.2 kHz and 2.6 kHz, rough amplitude."""
    n = n_of(dur)
    f0v = f0 * (1 + 0.04 * smooth_noise(n, 12.0, rng)) * (1 + 0.06 * smooth_noise(n, 0.7, rng))
    x = additive(f0v, lambda k, fk: k ** -0.7 * (0.2 + resonance(fk, 1200, 400) * 0.6
                                                + resonance(fk, 2600, 600) * 0.3), 120, fmax=6000, rng=rng)
    rough = 1 + 0.3 * smooth_noise(n, 15.0, rng)
    return x * rough * env_adsr(n, 0.4, 0.4, 0.8, 0.8)


# ---------------------------------------------------------------------------
# Voices without words: whispers (3.2), murmur, grunt
# ---------------------------------------------------------------------------

def _formant_track(times, sylls, bws):
    """Per-frame F1..F3 arrays from syllable list [(t0, t1, vowel)]."""
    F = np.zeros((len(times), 3))
    amp = np.zeros(len(times))
    for t0, t1, v in sylls:
        m = (times >= t0) & (times < t1)
        F[m] = VOWELS[v]
        ph = np.clip((times[m] - t0) / (t1 - t0), 0, 1)
        amp[m] = np.sin(np.pi * ph) ** 0.7
    # glide 60-120 ms between vowels: smooth the tracks
    k = 7
    ker = np.hanning(k) / np.hanning(k).sum()
    for j in range(3):
        filled = F[:, j].copy()
        last = filled[filled > 0][0] if np.any(filled > 0) else 500
        for i in range(len(filled)):
            if filled[i] == 0:
                filled[i] = last
            last = filled[i]
        F[:, j] = np.convolve(np.pad(filled, k), ker, mode="same")[k:-k]
    return F, amp


def syllables(rng, dur, rate=(4, 6), phrase=(3, 8), gap=(1.0, 6.0), lead=0.1):
    out = []
    t = lead
    while t < dur - 0.5:
        for _ in range(rng.integers(phrase[0], phrase[1] + 1)):
            d = rng.uniform(0.15, 0.4) if rng.random() < 0.4 else 1.0 / rng.uniform(*rate)
            if t + d > dur - 0.2:
                break
            out.append((t, t + d, str(rng.choice(list(VOWELS)))))
            t += d
        t += rng.uniform(*gap)
    return out


def whisper(rng, dur, voiced_f0=None, sylls=None, fricatives=True, rate=(4, 6),
            phrase=(3, 8), gap=(1.0, 6.0), bws=(80, 120, 200)):
    """Unvoiced formant 'speech' (3.2): white noise -> HP 300 -> F1/F2/F3 with
    B = 80/120/200 jumping between random vowels at 4-6 syllables/s, phrases
    of 3-8 syllables, fricatives /s/ (4-8 kHz) and /sh/ (2.5-5 kHz). With
    voiced_f0 a pulse source is added (the 'voiced pitch appears' threat
    state; dog-hearing mush; distant street voices). Unintelligible by design."""
    n = n_of(dur)
    sylls = sylls if sylls is not None else syllables(rng, dur, rate, phrase, gap)
    hop = 256

    def gains(freqs, times):
        F, amp = _formant_track(times, sylls, bws)
        g = np.ones((len(times), len(freqs)))
        for j, bw in enumerate(bws):
            fc = F[:, j:j + 1]
            g *= resonance(freqs[None, :], fc, bw) ** (1.0 if j < 2 else 0.6)
        g *= (freqs[None, :] / np.sqrt(freqs[None, :] ** 2 + 300.0 ** 2))
        g /= np.max(g, axis=1, keepdims=True) + 1e-9
        return g * amp[:, None]

    src = white(n, rng)
    x = tv_filter(src, gains, 1024, hop)
    if voiced_f0:
        f0v = voiced_f0 * (1 + 0.05 * smooth_noise(n, 3.0, rng))
        pulse = additive(f0v, lambda k, fk: np.full(len(fk), k ** -1.0), 60, fmax=5000, rng=rng)
        x = x + 1.5 * tv_filter(pulse / (np.std(pulse) + 1e-9), gains, 1024, hop)
    if fricatives:
        for t0, t1, v in sylls:
            if rng.random() < 0.25:
                d = rng.uniform(0.08, 0.15)
                lo, hi = (4000, 8000) if rng.random() < 0.5 else (2500, 5000)
                m = n_of(d)
                fr = padded(lambda z: bp(z, lo, hi, 3), white(m, rng)) * np.hanning(m)
                place(x, 0.35 * np.std(x) * 6 * fr / (np.std(fr) * 6 + 1e-9), t0 - d * 0.5 if rng.random() < 0.5 else t1)
    return x


def grunt(rng, dur=0.35, f0=120.0, vowel="a"):
    """Short voiced 'uh' (player hurt): pulse through vowel formants."""
    n = n_of(dur)
    t = np.arange(n) / SR
    f0v = f0 * (1.15 - 0.25 * t / dur) * (1 + 0.03 * smooth_noise(n, 30, rng))
    F = VOWELS[vowel]
    x = additive(f0v, lambda k, fk: k ** -1.0 * resonance(fk, F[0], 90) * resonance(fk, F[1], 120) ** 0.7
                 * resonance(fk, F[2], 200) ** 0.4, 60, fmax=5000, rng=rng)
    return x * env_adsr(n, 0.015, 0.1, 0.6, 0.15)


def growl(rng, dur, f0=75.0, loop=False):
    """Predator growl (3.3): 60-90 Hz pulse train with heavy jitter through
    formants 400/1100 Hz."""
    n = n_of(dur)
    f0v = f0 * (1 + 0.08 * lfo(n, 14.0, rng, loop)) * (1 + 0.1 * lfo(n, 0.5, rng, loop))
    x = additive(f0v, lambda k, fk: k ** -0.8 * (resonance(fk, 400, 150) + 0.6 * resonance(fk, 1100, 250)),
                 80, fmax=4000, rng=rng)
    return x * (1 + 0.5 * lfo(n, 9.0, rng, loop))


# ---------------------------------------------------------------------------
# Textures (2.13)
# ---------------------------------------------------------------------------

def fire(dur, rng, crackle_rate=14.0, roar=1.0, loop=True):
    """Roar: brown noise LP 400 Hz, AM 0.3-1 Hz. Hiss: pink noise 2-6 kHz at
    -20 dB. Crackles: Poisson 5-30/s, 0.5-3 ms bursts at random 1-5 kHz with
    power-law amplitudes."""
    n = n_of(dur)
    r = lp(brown(n, rng), 400)
    r = r / np.std(r) * (0.7 + 0.3 * lfo(n, 0.6, rng, loop)) * roar
    h = bp(pink(n, rng), 2000, 6000)
    h = db(-20) * h / np.std(h) * (0.8 + 0.2 * lfo(n, 1.3, rng, loop))
    c = np.zeros(n)
    for t0 in poisson_times(dur, crackle_rate, rng):
        m = n_of(rng.uniform(0.0005, 0.003))
        fc = rng.uniform(1000, 5000)
        b = padded(lambda z: bp(z, fc * 0.7, fc * 1.4), white(m + 64, rng))[:m]
        b *= np.exp(-np.arange(m) / (m / 3))
        place(c, b / (np.max(np.abs(b)) + 1e-9), t0, min(4.0, rng.pareto(1.6) + 0.2), circular=loop)
    return r + h + 0.9 * c


def wind(dur, rng, lo=300.0, hi=1200.0, whistle=True, gust_every=(8.0, 20.0), loop=True):
    """Band-passed noise whose centre and Q follow slow random walks, gusts
    every 8-20 s, a Q~30 whistle resonance at 600-1800 Hz on gusts."""
    n = n_of(dur)
    cen = lfo(n, 0.25, rng, loop)
    qv = lfo(n, 0.15, rng, loop)
    gust = np.zeros(n)
    t = rng.uniform(0, 5)
    while t < dur:
        place(gust, np.hanning(n_of(rng.uniform(3, 6))), t, rng.uniform(0.5, 1.0), circular=loop)
        t += rng.uniform(*gust_every)
    gust = np.minimum(gust, 1.0)
    wfreq = rng.uniform(600, 1800)
    hop = 256
    ctrl_t = np.arange(n) / SR

    def gains(freqs, times):
        ti = np.clip((times * SR).astype(int), 0, n - 1)
        fc = np.sqrt(lo * hi) * (hi / lo) ** (0.35 * cen[ti] + 0.25 * gust[ti])
        q = 2 + 3 * (qv[ti] + 1)
        g = resonance(freqs[None, :], fc[:, None], fc[:, None] / q[:, None])
        g /= np.max(g, axis=1, keepdims=True)
        if whistle:
            wf = wfreq * (1 + 0.1 * cen[ti])
            g += (0.6 * gust[ti])[:, None] * resonance(freqs[None, :], wf[:, None], wf[:, None] / 30) / 30
        return g * (0.35 + 0.65 * gust[ti] + 0.15 * cen[ti])[:, None]

    del ctrl_t
    src = white(n, rng)
    if loop:
        # circular STFT: filter three copies and keep the middle one
        y = tv_filter(np.concatenate([src, src, src]),
                      lambda f, tt: gains(f, np.mod(tt, dur)), 1024, hop)
        return y[n:2 * n]
    return tv_filter(src, gains, 1024, hop)


def drip(rng, f_lo=800.0, f_hi=2000.0, dur=0.6):
    """Cavity drip: a decaying sine whose pitch rises 800 -> 2000 Hz over
    20-40 ms, plus a 1 ms click."""
    n = n_of(dur)
    t = np.arange(n) / SR
    rise = rng.uniform(0.02, 0.04)
    f = f_lo + (f_hi - f_lo) * np.clip(t / rise, 0, 1) ** 0.7
    x = np.sin(phase_from_freq(f)) * np.exp(-t / (rise * 0.9))
    k = n_of(0.001)
    x[:k] += 0.4 * rng.normal(0, 1, k)
    return x


def mains_hum(dur, rng, f=50.0, loop=True):
    """Mains: 50 Hz + h2, h3, h5 at -6, -12, -20 dB; transformer buzz near 100 Hz."""
    t = t_axis(dur)
    n = len(t)
    x = sum(a * np.sin(2 * np.pi * f * k * t + rng.uniform(0, 6.28))
            for k, a in ((1, 1.0), (2, db(-6)), (3, db(-12)), (5, db(-20))))
    buzz = np.sign(np.sin(2 * np.pi * 2 * f * t)) * db(-24)
    buzz = lp(buzz, 1500)
    return (x + buzz) * (1 + 0.03 * lfo(n, 0.2, rng, loop))


def insects(dur, rng, rate=(20, 60), band=(3000, 8000), density=1.2, loop=True):
    """Stridulation: 3-8 kHz pulse trains at 20-60 Hz pulse rate in 0.3-1 s chirps."""
    out = np.zeros(n_of(dur))
    for t0 in poisson_times(dur, density, rng):
        pr = rng.uniform(*rate)
        cd = rng.uniform(0.3, 1.0)
        fc = rng.uniform(*band)
        m = n_of(cd)
        tt = np.arange(m) / SR
        carrier = np.sin(2 * np.pi * fc * tt) * (0.5 + 0.5 * np.sin(2 * np.pi * pr * tt)) ** 6
        carrier *= np.hanning(m)
        place(out, carrier, t0, rng.uniform(0.2, 1.0), circular=loop)
    return out


def footstep(rng, kind):
    """One footstep. A low body thump (heel) plus a material-specific layer."""
    dur = 0.32
    n = n_of(dur)
    t = np.arange(n) / SR
    thump = np.sin(2 * np.pi * rng.uniform(70, 110) * t) * np.exp(-t / 0.025)
    base = padded(lambda z: lp(z, 500), white(n, rng)) * np.exp(-t / 0.02)
    out = 0.6 * thump + 0.5 * norm(base)

    def grains(count, lo, hi, spread, decay):
        g = np.zeros(n)
        for _ in range(count):
            t0 = abs(rng.normal(0.0, spread))
            m = n_of(rng.uniform(0.001, 0.004))
            b = white(m, rng) * np.exp(-np.arange(m) / (m / 3))
            place(g, b, t0, rng.uniform(0.2, 1.0))
        g = padded(lambda z: bp(z, lo, hi), g)
        return norm(g) * np.exp(-t / decay)

    if kind == "hell":        # ash and grit over stone
        out += 0.9 * grains(40, 1200, 6000, 0.03, 0.08)
    elif kind == "ghosts":    # dry dust scuff, almost no heel
        s = padded(lambda z: bp(z, 1500, 5000), white(n, rng))
        out = 0.3 * out + 0.8 * norm(s) * np.sin(np.pi * np.clip(t / 0.18, 0, 1)) ** 2
    elif kind == "animals":   # leaf litter: crackly, high
        out = 0.5 * out + grains(70, 2000, 9000, 0.05, 0.12)
    elif kind == "asuras":    # stone + armour jingle
        out += 0.5 * grains(10, 800, 3000, 0.01, 0.04)
        jing = modal_bank(dur, [(rng.uniform(3000, 7000), rng.uniform(0.1, 0.3), 0.15) for _ in range(6)], rng, onset=0.03)
        out += 0.6 * jing
    elif kind == "gods":      # padded, soft, with a faint glint
        out = 0.7 * padded(lambda z: lp(z, 900), out)
        out += 0.05 * modal_bank(dur, [(rng.choice([1320, 1650, 1980]), 1.0, 0.4)], rng, onset=0.01)
    elif kind == "humans":    # shoe on concrete: heel click then sole scuff
        click = padded(lambda z: bp(z, 1500, 5000), white(n, rng)) * np.exp(-t / 0.006)
        scuff = padded(lambda z: bp(z, 800, 4000), white(n, rng)) * np.exp(-np.maximum(t - 0.06, 0) / 0.04) * (t > 0.06)
        out = 0.6 * out + 0.8 * norm(click) + 0.25 * norm(scuff)
    elif kind == "bardo":     # barely there
        out = 0.4 * padded(lambda z: lp(z, 400), out)
    return fade_edges(out, 0.0005, 0.05)
