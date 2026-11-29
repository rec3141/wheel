"""
DSP toolkit for the Wheel audio builder.

Builds on the proof of concept in docs/research/audio_poc/synth.py (imported,
not copied, so the recipes verified there stay the single source) and adds
what production assets need: loop construction, circular reverb, STFT
time-varying filters, control-rate additive synthesis and placement helpers.

Conventions (same as the POC): mono float64 at SR, frequencies in Hz, times in
seconds, gains linear unless the name ends in _db. Every random draw comes from
an explicit numpy Generator so a build is byte-identical run to run.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

_POC = Path(__file__).resolve().parents[2] / "docs" / "research" / "audio_poc"
sys.path.insert(0, str(_POC))
import synth as poc  # noqa: E402  (the verified recipes)

SR = poc.SR
t_axis = poc.t_axis
db = poc.db
t60_to_rate = poc.t60_to_rate
phase_from_freq = poc.phase_from_freq
smooth_noise = poc.smooth_noise
fft_filter = poc.fft_filter
bandpass_gain = poc.bandpass_gain
resonance = poc.resonance
env_adsr = poc.env_adsr
modal_bank = poc.modal_bank
karplus_strong = poc.karplus_strong
bell_strike = poc.bell_strike
drilbu_ring = poc.drilbu_ring
cymbal_stroke = poc.cymbal_stroke
bat_chirp = poc.bat_chirp
kick = poc.kick
snare = poc.snare
amp_sim = poc.amp_sim
BOWL_RATIOS = poc.BOWL_RATIOS

# Circular-membrane mode ratios (Bessel zeros), section 2.6 of audio.md.
MEMBRANE = (1.0, 1.594, 2.136, 2.296, 2.653, 2.918, 3.156, 3.501)


def n_of(dur: float) -> int:
    return int(round(dur * SR))


# ---------------------------------------------------------------------------
# Filters (zero-phase FFT; circular, so loops stay seamless; pad one-shots)
# ---------------------------------------------------------------------------

def hp(x, fc, order=2.0):
    return fft_filter(x, lambda f: 1.0 / np.sqrt(1.0 + (fc / np.maximum(f, 1e-3)) ** (2 * order)))


def lp(x, fc, order=2.0):
    return fft_filter(x, lambda f: 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order)))


def bp(x, lo, hi, order=2.0):
    return fft_filter(x, bandpass_gain(lo, hi, order))


def peak_eq(x, fc, gain_db, width):
    g = db(gain_db) - 1.0
    return fft_filter(x, lambda f: 1.0 + g * np.exp(-0.5 * ((f - fc) / width) ** 2))


def high_shelf(x, fc, gain_db):
    g = db(gain_db)
    return fft_filter(x, lambda f: 1.0 + (g - 1.0) / (1.0 + (fc / np.maximum(f, 1e-3)) ** 4))


def padded(fn, x, pad_s=0.5):
    """Apply a circular filter to a one-shot without wrapping its tail."""
    n = len(x)
    y = fn(np.pad(x, (0, n_of(pad_s))))
    return y[:n]


def rumble_block(x):
    """High-pass at 28 Hz: audio.md section 5 asks for nothing below 25-30 Hz."""
    return hp(x, 28.0, 2.0)


# ---------------------------------------------------------------------------
# Noise
# ---------------------------------------------------------------------------

def white(n, rng):
    return rng.normal(0.0, 1.0, n)


def pink(n, rng):
    x = fft_filter(white(n, rng), lambda f: 1.0 / np.sqrt(np.maximum(f, 20.0)))
    return x / (np.std(x) + 1e-12)


def brown(n, rng):
    x = fft_filter(white(n, rng), lambda f: 1.0 / np.maximum(f, 20.0))
    return x / (np.std(x) + 1e-12)


def loop_lfo(n, rate_hz, rng, smooth=True):
    """Like poc.smooth_noise but periodic over n samples (for seamless loops):
    the control points wrap, so the last segment interpolates back to the first."""
    k = max(3, int(round(n * rate_hz / SR)))
    pts = rng.uniform(-1.0, 1.0, k)
    x = np.arange(n) * k / n
    i = np.floor(x).astype(int) % k
    f = x - np.floor(x)
    if smooth:
        f = f * f * (3 - 2 * f)
    return pts[i] * (1 - f) + pts[(i + 1) % k] * f


# ---------------------------------------------------------------------------
# Loops and placement
# ---------------------------------------------------------------------------

def wrap(buf, L):
    """Fold everything past sample L back onto the start (circular time).
    For metrically timed loops: a note ringing over the loop end continues at
    the start, exactly as it would on the next pass."""
    out = buf[:L].copy()
    tail = buf[L:]
    while len(tail):
        m = min(L, len(tail))
        out[:m] += tail[:m]
        tail = tail[m:]
    return out


def xfade_loop(buf, L, X):
    """Crossfade loop (audio.md 4.4): buf must be at least L + X long. The
    tail L..L+X is crossfaded (equal power) into the head 0..X, so sample L-1
    flows into sample 0. For beds of uncorrelated material."""
    out = buf[:L].copy()
    th = np.linspace(0, np.pi / 2, X)
    out[:X] = buf[:X] * np.sin(th) + buf[L:L + X] * np.cos(th)
    return out


def place(out, x, t0, gain=1.0, circular=False):
    """Add one-shot x into out at t0 seconds; circular wraps past the end."""
    s = int(round(t0 * SR))
    if circular:
        L = len(out)
        s %= L
        idx = (np.arange(len(x)) + s) % L
        np.add.at(out, idx, gain * x)
        return out
    if s >= len(out):
        return out
    m = min(len(x), len(out) - s)
    out[s:s + m] += gain * x[:m]
    return out


def fade_edges(x, fin=0.005, fout=0.05):
    x = x.copy()
    a = n_of(fin)
    b = n_of(fout)
    if a:
        x[:a] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, a))
    if b:
        x[-b:] *= (0.5 + 0.5 * np.cos(np.linspace(0, np.pi, b)))
    return x


def norm(x):
    return x / (np.max(np.abs(x)) + 1e-12)


def poisson_times(dur, rate, rng, lo_gap=0.0):
    out = []
    t = rng.exponential(1.0 / rate)
    while t < dur:
        out.append(t)
        t += lo_gap + rng.exponential(1.0 / rate)
    return out


# ---------------------------------------------------------------------------
# Reverb (synthetic IR, frequency-dependent decay)
# ---------------------------------------------------------------------------

def make_ir(t60, rng, predelay=0.02, bright=6000.0, dur=None, early=6):
    """Exponentially decaying noise whose highs die faster (three bands), with
    a few early reflections. Not a measured space; a plausible one."""
    dur = dur or min(t60 * 1.1, 16.0)
    n = n_of(dur)
    t = np.arange(n) / SR
    ir = np.zeros(n)
    for lo, hi, scale in ((20, 600, 1.0), (600, 3000, 0.7), (3000, bright, 0.4)):
        band = bp(white(n, rng), lo, hi, 2.0)
        ir += band * np.exp(-t60_to_rate(t60 * scale) * t)
    ir *= 1.0 - np.exp(-t / 0.01)
    pd = n_of(predelay)
    ir = np.concatenate([np.zeros(pd), ir])
    for _ in range(early):
        k = pd + n_of(rng.uniform(0.003, 0.04))
        if k < len(ir):
            ir[k] += rng.uniform(0.3, 0.8) * rng.choice((-1, 1)) * np.max(np.abs(ir))
    return ir / np.sqrt(np.sum(ir ** 2))


def convolve(x, ir, circular=False):
    if circular:
        n = len(x)
        if len(ir) > n:
            ir = wrap(ir, n)
        return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ir, n), n=n)
    n = len(x) + len(ir) - 1
    nf = 1 << (n - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(x, nf) * np.fft.rfft(ir, nf), n=nf)[:n]


def reverb(x, t60, rng, mix=0.3, predelay=0.02, bright=6000.0, circular=False):
    """Wet/dry mix with RMS-matched wet. circular=True for loops (the tail
    wraps into the head, so the loop stays seamless); otherwise the output is
    longer than x by the IR length."""
    ir = make_ir(t60, rng, predelay, bright)
    wet = convolve(x, ir, circular)
    dry = x if circular else np.pad(x, (0, len(wet) - len(x)))
    wet *= (np.sqrt(np.mean(dry ** 2)) + 1e-12) / (np.sqrt(np.mean(wet ** 2)) + 1e-12)
    return (1 - mix) * dry + mix * wet


# ---------------------------------------------------------------------------
# Control-rate additive synthesis
# ---------------------------------------------------------------------------

CTRL = 64  # samples per control step for slowly varying harmonic amplitudes


def additive(f0, amp_fn, kmax, fmax=None, rng=None, phases=None):
    """Sum of harmonics k*f0(t). f0 is a per-sample array. amp_fn(k, fk_ctrl,
    ctrl_index) returns the amplitude of harmonic k at control rate (fk_ctrl =
    k*f0 decimated by CTRL); it is linearly interpolated to audio rate. This
    keeps formant filters that track pitch (chant, shawm) affordable."""
    n = len(f0)
    fmax = fmax or SR / 2 - 500
    ph = phase_from_freq(f0)
    f0c = f0[::CTRL]
    xc = np.arange(len(f0c)) * CTRL
    xs = np.arange(n)
    out = np.zeros(n)
    for k in range(1, kmax + 1):
        fk = k * f0c
        if fk.min() > fmax:
            break
        a = amp_fn(k, fk) * (fk < fmax)
        if np.max(np.abs(a)) < 1e-6:
            continue
        p0 = rng.uniform(0, 2 * np.pi) if rng is not None else (phases[k] if phases is not None else 0.0)
        out += np.interp(xs, xc, a) * np.sin(k * ph + p0)
    return out


# ---------------------------------------------------------------------------
# STFT time-varying filter (whispers, wind)
# ---------------------------------------------------------------------------

def tv_filter(x, gain_fn, nfft=1024, hop=256):
    """Time-varying zero-phase filter: gain_fn(freqs, frame_times) returns a
    (frames, bins) magnitude array. Hann analysis/synthesis, overlap-add."""
    n = len(x)
    win = np.hanning(nfft + 1)[:-1]
    pad = np.pad(x, (nfft, nfft + hop))
    frames = 1 + (len(pad) - nfft) // hop
    idx = np.arange(nfft)[None, :] + hop * np.arange(frames)[:, None]
    spec = np.fft.rfft(pad[idx] * win, axis=1)
    freqs = np.fft.rfftfreq(nfft, 1.0 / SR)
    times = (hop * np.arange(frames) + nfft / 2 - nfft) / SR
    spec *= gain_fn(freqs, times)
    y = np.fft.irfft(spec, n=nfft, axis=1) * win
    out = np.zeros(len(pad))
    np.add.at(out, idx, y)
    wsum = np.zeros(len(pad))
    np.add.at(wsum, idx, np.broadcast_to(win ** 2, y.shape))
    out /= np.maximum(wsum, 1e-3)
    return out[nfft:nfft + n]
