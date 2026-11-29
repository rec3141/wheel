"""
Instruments for the fidelity ladder: each realm's music is written in the
medium of its rung (see audio/README.md "Fidelity ladder").

    Hell      3-voice chiptune: pulse, square, noise (+ the triangle's thump),
              4-bit volume steps at a 60 Hz frame rate, LFSR noise, chords as
              arpeggios. Ships mono at 22.05 kHz.
    Ghosts    a richer tracker: 8-bit samples played back by nearest-neighbour
              resampling (no interpolation), looped single-cycle waves. 22.05 kHz.
    Animals   2-operator FM (OPL-style bells, growls, pads). 32 kHz.
    Asuras,   sampled-sounding (physical models of nga, dungchen, cymbals). 32 kHz.
    bardo
    Humans    clean, natural, 44.1 kHz mono.
    Gods,     dense, wide stereo arrangements at 48 kHz (decorrelated voices,
    finale    panning, stereo reverb).

All renders are at dsp.SR (44.1 kHz) and resampled by build_all.py to the
rung's rate; stereo renders return (n, 2) arrays.
"""
from __future__ import annotations

import numpy as np

from dsp import SR, n_of, phase_from_freq, white, place, make_ir, convolve, bp, lp, norm, wrap

FRAME = 1.0 / 60.0


# ---------------------------------------------------------------------------
# Chiptune (NES-style APU voices)
# ---------------------------------------------------------------------------

def pulse(freq, duty):
    """Naive pulse wave (deliberately not band-limited: that edge is the rung)."""
    ph = np.cumsum(freq) / SR
    return np.where((ph % 1.0) < duty, 1.0, -1.0)


def triangle(freq):
    """The APU triangle: a 4-bit stepped triangle (32 steps per cycle)."""
    ph = (np.cumsum(freq) / SR) % 1.0
    tri = 1.0 - 4.0 * np.abs(ph - 0.5)
    return np.round(tri * 7.5) / 7.5


def frame_env(n, levels):
    """4-bit volume envelope updated once per 60 Hz frame: `levels` are 0..15
    per frame; after the list the last value holds."""
    f = np.minimum((np.arange(n) / SR / FRAME).astype(int), len(levels) - 1)
    return np.asarray(levels, dtype=float)[f] / 15.0


def decay_levels(start=15, frames_per_step=1, end=0):
    out = []
    for v in range(start, end - 1, -1):
        out += [v] * frames_per_step
    return out


_LFSR = {}


def lfsr(short=False):
    """APU noise: a 15-bit LFSR, feedback bit 0 xor bit 1 (long) or bit 6
    (short, metallic). Returns the +/-1 output sequence over one period."""
    if short in _LFSR:
        return _LFSR[short]
    reg = 1
    tap = 6 if short else 1
    out = []
    seen = {}
    while reg not in seen:
        seen[reg] = len(out)
        out.append(1.0 if reg & 1 else -1.0)
        fb = (reg & 1) ^ ((reg >> tap) & 1)
        reg = (reg >> 1) | (fb << 14)
    seq = np.array(out[seen[reg]:])
    _LFSR[short] = seq
    return seq


def noise(n, clock_hz, short=False):
    seq = lfsr(short)
    clock = np.broadcast_to(np.asarray(clock_hz, dtype=float), (n,))
    idx = (np.cumsum(clock) / SR).astype(np.int64) % len(seq)
    return seq[idx]


def arpeggio(n, freqs):
    """A chord the chiptune way: cycle its notes once per frame."""
    f = (np.arange(n) / SR / FRAME).astype(int) % len(freqs)
    return np.asarray(freqs, dtype=float)[f]


# ---------------------------------------------------------------------------
# Tracker (8-bit samples, nearest-neighbour playback)
# ---------------------------------------------------------------------------

def bits8(x):
    """Quantise to 8-bit signed, the way a tracker sample is stored."""
    x = x / (np.max(np.abs(x)) + 1e-12)
    return np.round(x * 127.0) / 127.0


def play_sample(sample, root_hz, note_hz, dur, loop_start=None):
    """Nearest-neighbour playback of an 8-bit sample at note_hz (the sample
    plays at root_hz when stepped one sample per output sample). With
    loop_start the sample loops from there (a sustained instrument)."""
    n = n_of(dur)
    pos = np.floor(np.arange(n) * (note_hz / root_hz)).astype(np.int64)
    if loop_start is None:
        out = np.zeros(n)
        ok = pos < len(sample)
        out[ok] = sample[pos[ok]]
        return out
    L = len(sample) - loop_start
    pos = np.where(pos < len(sample), pos, loop_start + (pos - loop_start) % L)
    return sample[pos]


def single_cycle(harmonics, size=64):
    """A tracker waveform: one cycle in `size` samples, 8-bit."""
    t = np.arange(size) / size
    w = sum(a * np.sin(2 * np.pi * k * t) for k, a in harmonics)
    return bits8(w)


def tracker_volume(env, steps=64):
    """Tracker volume column: 0..64, so volume moves in coarse steps."""
    return np.round(env * steps) / steps


# ---------------------------------------------------------------------------
# FM (2-operator, OPL-style)
# ---------------------------------------------------------------------------

def fm(freq, ratio, index, feedback=0.0):
    """Two-operator FM: carrier at freq, modulator at ratio*freq, index (array
    or scalar) in radians. Optional modulator self-feedback (OPL's FB)."""
    pc = phase_from_freq(np.asarray(freq, dtype=float))
    pm = pc * ratio
    mod = np.sin(pm + feedback * np.sin(pm))
    return np.sin(pc + index * mod)


def fm_note(f, dur, ratio=3.5, index0=4.0, t_index=0.3, t_amp=1.2, attack=0.004):
    n = n_of(dur)
    t = np.arange(n) / SR
    idx = index0 * np.exp(-t / t_index)
    amp = np.minimum(t / attack, 1.0) * np.exp(-t / t_amp)
    return fm(np.full(n, f), ratio, idx) * amp


# ---------------------------------------------------------------------------
# Stereo (gods and finale)
# ---------------------------------------------------------------------------

def pan(x, p):
    """Equal-power pan, p in -1 (left) .. +1 (right). Mono -> (n, 2)."""
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=1)


def st(l, r):
    n = min(len(l), len(r))
    return np.stack([l[:n], r[:n]], axis=1)


def st_reverb(x2, t60, rng, mix=0.3, predelay=0.03, bright=7000.0, circular=False):
    """Stereo reverb: a different IR per channel, so the tail is wide."""
    chans = []
    for c in range(2):
        ir = make_ir(t60, rng, predelay * (1.0 + 0.13 * c), bright)
        wet = convolve(x2[:, c], ir, circular)
        dry = x2[:, c] if circular else np.pad(x2[:, c], (0, len(wet) - len(x2)))
        wet *= (np.sqrt(np.mean(dry ** 2)) + 1e-12) / (np.sqrt(np.mean(wet ** 2)) + 1e-12)
        chans.append((1 - mix) * dry + mix * wet)
    m = max(len(c) for c in chans)
    return np.stack([np.pad(c, (0, m - len(c))) for c in chans], axis=1)


def st_place(out2, x, t0, p=0.0, gain=1.0, circular=False):
    """place() for stereo: a mono or stereo one-shot at pan p."""
    x2 = pan(x, p) if x.ndim == 1 else x
    for c in range(2):
        place(out2[:, c], gain * x2[:, c], t0, circular=circular)
    return out2


def st_wrap(x2, L):
    return np.stack([wrap(x2[:, 0], L), wrap(x2[:, 1], L)], axis=1)
