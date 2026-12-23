"""Transcode step of the personal pack: decode -> trim digital silence -> loudnorm (two-pass) -> OGG Vorbis.

Timing contract: the OGG starts exactly at the first kept sample of the decoded source (no resampler or
filter delay; verified by cross-correlation in `check_alignment`). Charts are analysed on the decoded OGG,
so whatever the encoder does, analysis and playback see the same timeline.
"""
from __future__ import annotations

import json
import re
import subprocess
from pathlib import Path

import numpy as np

SR = 44100
SILENCE_DB = -70.0  # "digital silence" (MP3 dither/noise floor stays below this)
TRIM_MIN_S = 1.0  # only trim leading/trailing silence longer than this
KEEP_S = 0.25  # silence kept before the first / after the last sound when trimming


def run(cmd: list[str], **kw) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, check=True, capture_output=True, **kw)


def decode(path: Path, sr: int = SR, channels: int = 2) -> np.ndarray:
    """Float32 PCM, shape (channels, n)."""
    out = run(["ffmpeg", "-nostdin", "-loglevel", "error", "-i", str(path), "-map", "0:a:0", "-f", "f32le",
               "-ac", str(channels), "-ar", str(sr), "-"]).stdout
    return np.frombuffer(out, dtype=np.float32).reshape(-1, channels).T.copy()


def probe_tags(path: Path) -> dict:
    out = run(["ffprobe", "-v", "quiet", "-print_format", "json", "-show_format", str(path)]).stdout
    fmt = json.loads(out).get("format", {})
    tags = {k.lower(): str(v).replace("\ufeff", "").strip() for k, v in (fmt.get("tags") or {}).items()}
    return {"title": tags.get("title", ""), "artist": tags.get("artist", ""), "album": tags.get("album", ""),
            "genre": tags.get("genre", ""), "duration": float(fmt.get("duration", 0) or 0)}


def silence_bounds(x: np.ndarray, sr: int = SR) -> tuple[float, float]:
    """(start_s, end_s) of the part to keep."""
    mono = np.abs(x).max(axis=0)
    thr = 10 ** (SILENCE_DB / 20)
    idx = np.flatnonzero(mono > thr)
    n = mono.size
    if idx.size == 0:
        return 0.0, n / sr
    lead = idx[0] / sr
    tail = (n - 1 - idx[-1]) / sr
    start = max(0.0, lead - KEEP_S) if lead > TRIM_MIN_S else 0.0
    end = (idx[-1] / sr + KEEP_S) if tail > TRIM_MIN_S else n / sr
    # sample-exact start (integer samples at SR)
    return round(start * sr) / sr, min(n / sr, round(end * sr) / sr)


def trim_filter(start: float, end: float) -> str:
    """Sample-exact trim in OUTPUT (44.1 kHz) samples. The resampler goes first: atrim counts the samples
    of its own input, so trimming before resampling a 48 kHz source would cut at end*48000/44100 s."""
    return f"aresample={SR},atrim=start_sample={round(start * SR)}:end_sample={round(end * SR)},asetpts=PTS-STARTPTS"


def loudnorm_measure(src: Path, start: float, end: float, target: float, tp: float) -> dict:
    af = f"{trim_filter(start, end)},loudnorm=I={target}:TP={tp}:LRA=11:print_format=json"
    p = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-i", str(src), "-ar", str(SR), "-af", af, "-f", "null", "-"],
                       capture_output=True, text=True, check=True)
    m = re.search(r"\{[^{}]*\"input_i\"[^{}]*\}", p.stderr, re.S)
    if not m:
        raise RuntimeError("loudnorm: no measurement")
    return json.loads(m.group(0))


def transcode(src: Path, dst: Path, *, target_lufs: float = -14.0, true_peak: float = -1.0, quality: float = 4.0,
              extra_headroom_db: float = 0.0) -> dict:
    """Writes dst (OGG Vorbis 44.1 kHz stereo). Returns a report dict."""
    x = decode(src)
    start, end = silence_bounds(x)
    meas = loudnorm_measure(src, start, end, target_lufs, true_peak)
    gain = target_lufs - float(meas["input_i"])
    tp_after = float(meas["input_tp"]) + gain
    trim = trim_filter(start, end)
    if tp_after <= true_peak - 0.7 and extra_headroom_db == 0:  # margin for the Vorbis encoder's inter-sample overshoot
        # plain gain: exact, no lookahead, no timing change
        af = f"{trim},volume={gain:.3f}dB"
        mode = "gain"
    else:
        # quieter masters that would clip: gain + transparent true-peak limiter (alimiter has no latency
        # when latency=1 compensation is on)
        lim = 10 ** ((true_peak - 0.8 - extra_headroom_db) / 20)
        af = f"{trim},volume={gain:.3f}dB,alimiter=limit={lim:.4f}:attack=2:release=60:level=disabled:latency=1"
        mode = "gain+limiter"
    dst.parent.mkdir(parents=True, exist_ok=True)
    run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", str(src), "-ar", str(SR), "-af", af, "-ac", "2",
         "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", f"{quality}", str(dst)])
    return {"trimStartS": start, "trimEndS": end, "sourceDurationS": x.shape[1] / SR, "expectSamples": round(end * SR) - round(start * SR), "inputLufs": float(meas["input_i"]),
            "inputTp": float(meas["input_tp"]), "gainDb": round(gain, 2), "mode": mode, "bytes": dst.stat().st_size}


def check_alignment(src: Path, ogg: Path, start: float, end: float) -> dict:
    """OGG vs the trimmed source: decoded length (samples) and the lag (samples, integer cross-correlation)
    of a 10 s excerpt near the start (30-40 s) and one ending 5 s before the end. All must be exact."""
    a = decode(src, channels=1)[0]
    b = decode(ogg, channels=1)[0]
    s0, s1 = round(start * SR), round(end * SR)
    ref_all = a[s0:s1]
    out = {"expectSamples": int(s1 - s0), "oggSamples": int(b.size), "lags": []}
    n = b.size
    for lo, hi in ((30.0 * SR, 40.0 * SR), (n - 15.0 * SR, n - 5.0 * SR)):
        lo, hi = int(max(2000, lo)), int(min(n - 2000, hi))
        if hi - lo < SR:
            lo, hi = 2000, int(min(n - 2000, 2000 + 10 * SR))
        if hi - lo < SR // 2 or hi > ref_all.size:
            continue
        ref = ref_all[lo:hi]
        seg = b[lo - 2000: hi + 2000]
        c = np.correlate(seg, ref, mode="valid")
        out["lags"].append(int(np.argmax(c)) - 2000)
    out["lagMs"] = max((abs(x) for x in out["lags"]), default=0) / SR * 1000
    out["ok"] = bool(out["oggSamples"] == out["expectSamples"] and len(out["lags"]) == 2 and all(x == 0 for x in out["lags"]))
    return out


def measure_loudness(path: Path) -> dict:
    p = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-i", str(path), "-af", "loudnorm=print_format=json", "-f", "null", "-"],
                       capture_output=True, text=True, check=True)
    m = re.search(r"\{[^{}]*\"input_i\"[^{}]*\}", p.stderr, re.S)
    d = json.loads(m.group(0)) if m else {}
    return {"lufs": float(d.get("input_i", "nan")), "tp": float(d.get("input_tp", "nan"))}
