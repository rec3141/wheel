#!/usr/bin/env python3
"""
Spectrogram + level envelope PNGs of the key assets, to check by eye that a
render matches its recipe (tools/audio/spectrograms/<name>.png), plus a few
numeric checks printed to stdout (harmonic levels of the chant drones, the
bat sweep range, the bardo chord partials, the phone pattern).

    python3 tools/audio/spectrograms.py            # the default key set
    python3 tools/audio/spectrograms.py god_drone  # any asset by name

Needs matplotlib and ffmpeg (to decode OGG).
"""
from __future__ import annotations

import subprocess
import sys
import wave
from pathlib import Path

import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parents[1] / "assets" / "audio"
OUT = HERE / "spectrograms"
SR = 44100

# name: (max Hz, FFT size, seconds shown or None)
VIEWS = {
    "hell_riff": (5000, 4096, 6.0), "hell_drums": (10000, 2048, 6.0), "hell_drilbu": (8000, 4096, None),
    "bat_click": (12000, 128, None), "ghosts_whisper_1": (8000, 1024, None), "ghosts_hunger": (1000, 16384, 12.0),
    "god_drone": (1500, 16384, 12.0), "bardo_chord": (800, 16384, 15.0), "human_phone": (4000, 1024, None),
    "asura_drums_a": (600, 4096, 7.5), "stinger_ledger_merit": (8000, 2048, None), "lm_drip": (4000, 2048, 10.0),
    "sfx_shot": (8000, 1024, None), "ghosts_tingsha": (9000, 4096, None), "stinger_gate_open": (8000, 2048, None),
    "lm_wind": (3000, 4096, 20.0), "hell_fire": (8000, 2048, 8.0),
    "hell_chug": (11000, 1024, 3.0), "ghosts_hunger": (4000, 4096, 12.0), "animals_fm": (4000, 4096, 12.0),
    "god_choir": (3000, 8192, None),
}


def load(name):
    for ext in ("wav", "ogg"):
        p = ASSETS / f"{name}.{ext}"
        if p.exists():
            break
    else:
        sys.exit(f"no asset {name}")
    if p.suffix == ".wav":
        with wave.open(str(p)) as w:
            return np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768.0
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(p), "-f", "s16le", "-ac", "1", "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<i2") / 32768.0


def harmonic_levels(x, f0, count=14, start=2.0, dur=4.0):
    seg = x[int(start * SR):int((start + dur) * SR)]
    spec = np.abs(np.fft.rfft(seg * np.hanning(len(seg))))
    f = np.fft.rfftfreq(len(seg), 1 / SR)
    lv = []
    for k in range(1, count + 1):
        m = (f > k * f0 * 0.985) & (f < k * f0 * 1.015)
        lv.append(spec[m].max() if m.any() else 0)
    lv = np.array(lv)
    return 20 * np.log10(lv / lv.max() + 1e-9)


def plot(name):
    fmax, nfft, secs = VIEWS.get(name, (8000, 2048, None))
    x = load(name)
    if secs:
        x = x[:int(secs * SR)]
    OUT.mkdir(exist_ok=True)
    fig, (a1, a2) = plt.subplots(2, 1, figsize=(10, 6), gridspec_kw={"height_ratios": [3, 1]}, sharex=True)
    a1.specgram(x, NFFT=nfft, Fs=SR, noverlap=int(nfft * 0.75), cmap="magma", vmin=-130)
    a1.set_ylim(0, fmax)
    a1.set_ylabel("Hz")
    a1.set_title(name)
    w = max(64, int(0.01 * SR))
    env = 20 * np.log10(np.sqrt(np.convolve(x ** 2, np.ones(w) / w, mode="same")) + 1e-9)
    a2.plot(np.arange(len(x)) / SR, env, lw=0.6)
    a2.set_ylim(-80, 0)
    a2.set_ylabel("dBFS (10 ms RMS)")
    a2.set_xlabel("s")
    fig.tight_layout()
    fig.savefig(OUT / f"{name}.png", dpi=80)
    plt.close(fig)
    return x


def main():
    names = sys.argv[1:] or list(VIEWS)
    for n in names:
        x = plot(n)
        print(f"{n}: {len(x) / SR:.2f} s -> spectrograms/{n}.png")
        if n in ("god_drone", "hell_chant"):
            f0 = 55.0 if n == "god_drone" else 58.27
            lv = harmonic_levels(x, f0)
            print("   harmonic levels re loudest:", " ".join(f"h{k + 1} {v:.0f}" for k, v in enumerate(lv)))
        if n == "bat_click":
            # instantaneous frequency of the chirp via zero crossings
            s = x[np.abs(x) > 0.05 * np.max(np.abs(x))]
            zc = np.where(np.diff(np.signbit(s)))[0]
            per = np.diff(zc) * 2 / SR
            print(f"   sweep: first cycles {1 / per[:3].mean():.0f} Hz, last cycles {1 / per[-3:].mean():.0f} Hz")
        if n == "bardo_chord":
            spec = np.abs(np.fft.rfft(x * np.hanning(len(x))))
            f = np.fft.rfftfreq(len(x), 1 / SR)
            pk = [f[i] for i in np.argsort(spec)[::-1] if f[i] < 500][:200]
            found = sorted({round(p) for p in pk})
            want = [55, 58, 220, 233, 311, 415]
            print("   chord partials present:", {w: any(abs(w - p) <= 1 for p in found) for w in want})
        if n == "human_phone":
            env = np.sqrt(np.convolve(x ** 2, np.ones(441) / 441, mode="same"))
            on = env > 0.3 * env.max()
            edges = np.where(np.diff(on.astype(int)))[0] / SR
            print("   on/off edges (s):", np.round(edges, 2))


if __name__ == "__main__":
    main()
