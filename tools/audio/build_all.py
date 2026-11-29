#!/usr/bin/env python3
"""
Build every Wheel audio asset into assets/audio/.

    python3 tools/audio/build_all.py                # everything (about 2 min on 4 cores)
    python3 tools/audio/build_all.py hell_riff bat_click   # only these
    python3 tools/audio/build_all.py --list          # names, classes, loop flags
    python3 tools/audio/build_all.py --wav           # no OGG encoding (everything .wav)
    python3 tools/audio/build_all.py --jobs 1        # serial

Pipeline per asset (see README.md):
  render (catalog.py) -> DC/rumble block -> seam check for loops ->
  gain to the class loudness target (BS.1770 / pyloudnorm) -> true-peak
  limiter if needed (4x oversampled, circular for loops) -> 16-bit WAV ->
  loops are encoded to OGG Vorbis with ffmpeg (bit-exact flags) and decoded
  back to re-check length, true peak and the seam -> assets/audio/manifest.json.

Deterministic: every render is seeded from the CRC32 of its name.
Needs numpy, scipy, pyloudnorm (pip install scipy pyloudnorm) and, for OGG,
ffmpeg with libvorbis. Without ffmpeg everything is written as WAV.
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
import tempfile
import wave
import zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True   # keep tools/audio free of __pycache__
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
ROOT = HERE.parents[1]
OUT = ROOT / "assets" / "audio"

# Loudness targets per class, LUFS integrated (audio.md section 5: stems
# -28..-30 so the loudest state sums near -24; stingers about -22; UI -26).
TARGETS = {
    "stem": -29.0,      # music stems; 3-4 together land near -24
    "bed": -32.0,       # ambience beds under the music
    "landmark": -30.0,  # positional landmark loops (distance attenuates further)
    "whisper": -27.0,   # positional one-shots heard through walls
    "music1": -26.0,    # one-shot music (drilbu, bowls, bardo tones)
    "stinger": -22.0,   # short-term target for stingers
    "sfx": -20.0,       # weapons, impacts
    "step": -30.0,      # footsteps
    "ui": -26.0,
}
CEILING_WAV = -1.0      # dBTP
CEILING_OGG = -2.0      # dBTP before encoding: Vorbis overshoots 0.5-1 dB
MAX_LIMIT_DB = 4.0      # never squash more than this; report the shortfall instead
SR = 44100


def lufs(x, sr=SR):
    """BS.1770 loudness as the engine plays it: Godot sends a mono stream to
    both speakers at full level, so mono is measured as dual mono (+3 dB
    against a one-channel measurement) and sits level with the stereo rung."""
    import pyloudnorm as pyln
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    dur = len(x) / sr
    block = 0.4 if dur > 0.401 else dur * 0.98
    m = pyln.Meter(sr, block_size=block)
    with np.errstate(divide="ignore"):
        v = m.integrated_loudness(x)
    return float(v)


def true_peak_db(x):
    from scipy.signal import resample_poly
    y = resample_poly(x, 4, 1, axis=0)
    return 20 * np.log10(max(np.max(np.abs(y)), np.max(np.abs(x))) + 1e-12)


def limit(x, ceiling_db, loop):
    """Look-ahead peak limiter: gain = min-filtered need, then box-smoothed
    over the same radius, so the smoothed gain never exceeds the need at a
    peak. Circular for loops (the loop stays seamless)."""
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    from scipy.signal import resample_poly
    c = 10 ** (ceiling_db / 20)
    y4 = np.abs(resample_poly(x, 4, 1, axis=0))[:4 * len(x)]
    if x.ndim == 2:                       # stereo: one gain for both channels
        y4 = y4.max(axis=1)
    pk = np.maximum(np.abs(x) if x.ndim == 1 else np.abs(x).max(axis=1), y4.reshape(-1, 4).max(axis=1))
    need = np.minimum(1.0, c / np.maximum(pk, 1e-12))
    r = int(0.02 * SR)
    mode = "wrap" if loop else "nearest"
    g = uniform_filter1d(minimum_filter1d(need, 2 * r + 1, mode=mode), 2 * r + 1, mode=mode)
    return x * (g if x.ndim == 1 else g[:, None])


def seam_ratio(x, ref=None):
    """Click detector for loops: high-passed (>3 kHz) energy in a 5 ms window
    across the wrap point, against the median of such windows elsewhere (or,
    for metrically timed loops whose downbeat sits on the seam, against the
    same window at a matching bar line `ref`). About 1 when seamless; a
    click reads 10x or more."""
    from dsp import hp
    w = 220
    k = min(len(x) // 2, SR)

    def window_energy(center):
        idx = (np.arange(-k, k) + center) % len(x)
        h = hp(x[idx], 3000.0, 4)[w:-w]
        e = np.convolve(h ** 2, np.ones(w) / w, mode="same")
        return e, e[k - w - w // 2:k - w + w // 2].max()

    e, seam = window_energy(0)
    seam_db = float(10 * np.log10(seam + 1e-20))
    if ref is not None:
        _, base = window_energy(ref)
        return float(seam / (base + 1e-12)), seam_db
    base = max(np.median(e), np.percentile(e, 99) * 0.25) + 1e-12
    return float(seam / base), seam_db


def jump_ratio(x, ref=None):
    """Sample-step at the wrap against the 99.9th-percentile step inside the
    file (or the step at the matching bar line `ref` for metric loops)."""
    d = np.abs(np.diff(x))
    base = max(d[ref - 88:ref + 88].max(), np.percentile(d, 99.9)) if ref else np.percentile(d, 99.9)
    return float(abs(x[0] - x[-1]) / (base + 1e-12))


# Output sample rate and Vorbis quality per class (all mono). Beds and
# landmark loops have nothing above ~10 kHz worth the bits (24 kHz); music
# ships at 32 kHz; transients (sfx, stingers, UI, steps) keep 44.1 kHz.
RATES = {"bed": 24000, "landmark": 24000, "stem": 32000, "whisper": 32000, "music1": 32000}
QUALITY = {"bed": 0, "landmark": 0, "stem": 2, "music1": 2, "whisper": 2}


def resample(x, sr, loop):
    """44.1 kHz -> sr. Loops use FFT resampling, which is circular, so the
    loop stays seamless; one-shots use a polyphase filter."""
    if sr == SR:
        return x
    from scipy.signal import resample as fft_resample, resample_poly
    from math import gcd
    if loop:
        return fft_resample(x, int(round(len(x) * sr / SR)), axis=0)
    g = gcd(sr, SR)
    return resample_poly(x, sr // g, SR // g, axis=0)


def write_wav(path, x, sr=SR):
    pcm = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2")  # (n,) or (n, 2): C order interleaves
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1 if x.ndim == 1 else x.shape[1])
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())
    return pcm.astype(np.float64) / 32768.0


def encode_ogg(wav, ogg, q=4, ch=1):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-fflags", "+bitexact", "-i", str(wav),
                    "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", str(q),
                    "-flags:a", "+bitexact", "-fflags", "+bitexact", str(ogg)], check=True)
    out = subprocess.run(["ffmpeg", "-v", "error", "-i", str(ogg), "-f", "s16le", "-ac", str(ch), "-"],
                         check=True, capture_output=True).stdout
    y = np.frombuffer(out, dtype="<i2").astype(np.float64) / 32768.0
    return y if ch == 1 else y.reshape(-1, ch)


def build_one(name, use_ogg=True):
    import catalog
    from dsp import hp, padded
    spec = catalog.REGISTRY[name]
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    x = np.asarray(spec["fn"](rng), dtype=np.float64)
    if not np.all(np.isfinite(x)) or np.max(np.abs(x)) == 0:
        raise RuntimeError(f"{name}: silent or non-finite render")
    loop = spec["loop"]
    def dc(z):
        return hp(z, 20.0, 1) if loop else padded(lambda q: hp(q, 20.0, 1), z)
    x = dc(x) if x.ndim == 1 else np.stack([dc(x[:, 0]), dc(x[:, 1])], axis=1)
    x = x / np.max(np.abs(x))
    cat = spec["cat"]
    target = TARGETS[cat]
    ogg = use_ogg and shutil.which("ffmpeg") is not None
    ceiling = CEILING_OGG if ogg else CEILING_WAV
    limited = 0.0
    for _ in range(4):
        x = x * 10 ** ((target - lufs(x)) / 20)
        tp = true_peak_db(x)
        if tp <= ceiling:
            break
        over = tp - ceiling
        if limited + over > MAX_LIMIT_DB:
            # cannot reach the target without squashing: trade loudness for peak
            x = limit(x, ceiling + (MAX_LIMIT_DB - limited), loop)
            x = x * 10 ** ((ceiling - true_peak_db(x)) / 20)
            limited = MAX_LIMIT_DB
            break
        x = limit(x, ceiling, loop)
        limited += over
    if true_peak_db(x) > ceiling:
        x = x * 10 ** ((ceiling - true_peak_db(x) - 0.05) / 20)
    entry = {"name": name, "class": cat, "loop": loop, "target_lufs": target}
    sr = spec["meta"].get("rate", RATES.get(cat, SR)) if ogg else SR
    x = resample(x, sr, loop)
    if not loop:
        # Vorbis may trim a few ms at the end of a stream; give one-shots a
        # silent tail so nothing audible is lost.
        x = np.concatenate([x, np.zeros((int(0.02 * sr),) + x.shape[1:])])
    if true_peak_db(x) > ceiling:
        x = x * 10 ** ((ceiling - true_peak_db(x) - 0.05) / 20)
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as td:
        wav_tmp = Path(td) / f"{name}.wav"
        written = write_wav(wav_tmp, x, sr)
        if ogg:
            dec = encode_ogg(wav_tmp, OUT / f"{name}.ogg", spec["meta"].get("q", QUALITY.get(cat, 4)), 1 if x.ndim == 1 else 2)
            (OUT / f"{name}.wav").unlink(missing_ok=True)
            (OUT / f"{name}.wav.import").unlink(missing_ok=True)
            entry["file"] = f"{name}.ogg"
            final = dec
            want = len(written) if loop else len(written) - int(0.02 * sr)
            entry["decoded_len_ok"] = bool(len(dec) == len(written) if loop else len(dec) >= want)
        else:
            shutil.copyfile(wav_tmp, OUT / f"{name}.wav")
            (OUT / f"{name}.ogg").unlink(missing_ok=True)
            entry["file"] = f"{name}.wav"
            final = written
    entry["rate"] = sr
    entry["channels"] = 1 if x.ndim == 1 else 2
    entry["frames"] = int(len(written))
    entry["seconds"] = round(len(written) / sr, 4)
    entry["lufs"] = round(lufs(final, sr), 2)
    entry["true_peak_dbtp"] = round(true_peak_db(final), 2)
    entry["clipped"] = int(np.sum(np.abs(final) >= 32767 / 32768))
    entry["limited_db"] = round(limited, 2)
    if loop:
        bars = spec["meta"].get("bars")
        ref = (len(final) // bars) * (bars // 2) if bars else None
        mono = final if final.ndim == 1 else final.mean(axis=1)
        ratio, seam_db = seam_ratio(mono, ref)
        entry["seam_ratio"] = round(ratio, 2)
        entry["seam_hf_dbfs"] = round(seam_db, 1)
        entry["seam_jump"] = round(jump_ratio(mono, ref), 2)
        entry["seam_ok"] = bool((ratio <= 4 or seam_db < -60) and (entry["seam_jump"] <= 1.5 or abs(mono[0] - mono[-1]) < 0.01))
    entry.update(spec["meta"])
    doc = (spec["fn"].__doc__ or "").strip().split("\n\n")[0]
    entry["doc"] = " ".join(doc.split())
    return entry


def main():
    import catalog
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*")
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--wav", action="store_true", help="write WAV only, no OGG")
    ap.add_argument("--jobs", type=int, default=4)
    a = ap.parse_args()
    if a.list:
        for k, v in catalog.REGISTRY.items():
            print(f"{k:<26} {v['cat']:<9} {'loop' if v['loop'] else ''}")
        return
    names = a.names or list(catalog.REGISTRY)
    bad = [n for n in names if n not in catalog.REGISTRY]
    if bad:
        sys.exit("unknown: " + ", ".join(bad))
    use_ogg = not a.wav
    if use_ogg and shutil.which("ffmpeg") is None:
        print("ffmpeg not found: writing WAV only")
    results = []
    if a.jobs > 1 and len(names) > 1:
        with ProcessPoolExecutor(a.jobs) as ex:
            futs = {n: ex.submit(build_one, n, use_ogg) for n in names}
            for n in names:
                results.append(futs[n].result())
                print_row(results[-1])
    else:
        for n in names:
            results.append(build_one(n, use_ogg))
            print_row(results[-1])
    man_path = OUT / "manifest.json"
    manifest = {}
    if man_path.exists() and a.names:
        manifest = json.loads(man_path.read_text()).get("assets", {})
    for r in results:
        manifest[r["name"]] = r
    manifest = {k: manifest[k] for k in catalog.REGISTRY if k in manifest}
    man_path.write_text(json.dumps({"_doc": "Generated by tools/audio/build_all.py. Do not edit.",
                                    "sample_rate": SR, "assets": manifest}, indent=1) + "\n")
    problems = [r for r in results if r["true_peak_dbtp"] > -1.0 or r["clipped"]
                or (r["loop"] and not r["seam_ok"])
                or not r.get("decoded_len_ok", True)]
    print(f"\n{len(results)} assets -> {OUT.relative_to(ROOT)}; problems: {len(problems)}")
    for p in problems:
        print("  PROBLEM", p["name"], {k: p.get(k) for k in ("true_peak_dbtp", "clipped", "seam_ratio", "seam_hf_dbfs", "seam_jump", "decoded_len_ok")})
    return 1 if problems else 0


def print_row(r):
    seam = (f"seam x{r['seam_ratio']:.1f} {r['seam_hf_dbfs']:.0f}dB jump {r['seam_jump']:.2f} "
            f"{'ok' if r['seam_ok'] else 'BAD'}") if r["loop"] else ""
    print(f"{r['file']:<28} {r['class']:<8} {r['seconds']:6.2f}s  {r['lufs']:6.1f} LUFS (target {r['target_lufs']:5.1f})"
          f"  TP {r['true_peak_dbtp']:5.1f}  lim {r['limited_db']:3.1f}  {seam}", flush=True)


if __name__ == "__main__":
    sys.exit(main())
