#!/usr/bin/env python3
"""
Render a spectrogram + level-envelope PNG for every WAV in ./out/ and print
the strongest spectral peaks, so the partials, formants and envelopes the
recipes promise can be checked by eye and by number.

Needs numpy and matplotlib (pip install matplotlib). Not needed by synth.py.

    python3 spectrograms.py
"""
from __future__ import annotations

import wave
from pathlib import Path

import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

OUT_DIR = Path(__file__).resolve().parent / "out"

# Per-file view: (max freq Hz shown, FFT window in samples, log-frequency?)
VIEWS = {
    "bowl": (6500, 8192, False),
    "dungchen": (1500, 16384, False),
    "chant": (3000, 16384, False),
    "rolmo": (16000, 2048, False),
    "bat_click": (12000, 256, False),
    "hell_riff": (5000, 4096, False),
}


# For pitched drones: report the level of each harmonic of this f0 (Hz), so
# formant tuning ("is harmonic 10 the loudest?") can be checked by number.
HARMONIC_F0 = {"chant": 63.0, "dungchen": 58.27}


def harmonic_levels(x, sr, f0, start_s=1.0, dur_s=1.5, count=16):
    seg = x[int(start_s * sr):int((start_s + dur_s) * sr)]
    seg = seg * np.hanning(len(seg))
    mag = np.abs(np.fft.rfft(seg))
    f = np.fft.rfftfreq(len(seg), 1 / sr)
    levels = []
    for k in range(1, count + 1):
        band = (f > k * f0 * 0.985) & (f < k * f0 * 1.015)
        levels.append(mag[band].max())
    ref = max(levels)
    return [20 * np.log10(v / ref) for v in levels]


def read_wav(path: Path):
    with wave.open(str(path)) as w:
        sr = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2") / 32768.0
    return x, sr


def stft_db(x, sr, win):
    hop = max(win // 8, 32)
    w = np.hanning(win)
    frames = [x[i:i + win] * w for i in range(0, len(x) - win, hop)]
    S = np.abs(np.fft.rfft(np.array(frames), axis=1)).T
    S_db = 20 * np.log10(S / (S.max() + 1e-12) + 1e-9)
    times = (np.arange(S.shape[1]) * hop + win / 2) / sr
    freqs = np.fft.rfftfreq(win, 1 / sr)
    return S_db, times, freqs


def top_peaks(x, sr, start_s, dur_s, fmax, n=8):
    """Strongest local maxima of the magnitude spectrum of a segment."""
    seg = x[int(start_s * sr):int((start_s + dur_s) * sr)]
    seg = seg * np.hanning(len(seg))
    mag = np.abs(np.fft.rfft(seg))
    f = np.fft.rfftfreq(len(seg), 1 / sr)
    mask = (f > 20) & (f < fmax)
    idx = np.where(mask[1:-1] & (mag[1:-1] > mag[:-2]) & (mag[1:-1] > mag[2:]))[0] + 1
    idx = idx[np.argsort(mag[idx])[::-1][:n]]
    ref = mag[idx].max()
    return sorted((f[i], 20 * np.log10(mag[i] / ref)) for i in idx)


def main():
    for path in sorted(OUT_DIR.glob("*.wav")):
        name = path.stem
        fmax, win, _ = VIEWS.get(name, (8000, 4096, False))
        x, sr = read_wav(path)
        S_db, times, freqs = stft_db(x, sr, win)
        keep = freqs <= fmax
        fig, (a1, a2) = plt.subplots(2, 1, figsize=(10, 6.5), sharex=True,
                                     gridspec_kw={"height_ratios": [3, 1]})
        a1.pcolormesh(times, freqs[keep], S_db[keep], vmin=-80, vmax=0,
                      shading="auto", cmap="magma")
        a1.set_ylabel("Hz")
        a1.set_title(f"{name}.wav  (window {win} samples)")
        hop = int(0.01 * sr)
        rms = [np.sqrt(np.mean(x[i:i + hop] ** 2)) for i in range(0, len(x) - hop, hop)]
        a2.plot(np.arange(len(rms)) * 0.01, 20 * np.log10(np.array(rms) + 1e-9))
        a2.set_ylim(-80, 0)
        a2.set_ylabel("RMS dBFS (10 ms)")
        a2.set_xlabel("s")
        a2.grid(alpha=0.3)
        fig.tight_layout()
        png = OUT_DIR / f"{name}_spectrogram.png"
        fig.savefig(png, dpi=90)
        plt.close(fig)
        seg_start = {"bat_click": 0.1, "rolmo": 0.05}.get(name, 1.0)
        seg_dur = {"bat_click": 0.004, "rolmo": 0.5, "hell_riff": 1.0}.get(name, 1.5)
        peaks = top_peaks(x, sr, seg_start, seg_dur, fmax)
        print(f"{png.name}: peaks in {seg_start:.2f}-{seg_start + seg_dur:.2f} s: "
              + ", ".join(f"{f:.0f} Hz ({d:+.0f} dB)" for f, d in peaks))
        if name in HARMONIC_F0:
            lv = harmonic_levels(x, sr, HARMONIC_F0[name])
            print(f"    harmonics of {HARMONIC_F0[name]} Hz (dB re loudest): "
                  + " ".join(f"h{k + 1}:{v:+.0f}" for k, v in enumerate(lv)))


if __name__ == "__main__":
    main()
