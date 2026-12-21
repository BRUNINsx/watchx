"""Encoding (ffmpeg) and verification: loudness, true peak, beat alignment."""
from __future__ import annotations

import re
import subprocess

import numpy as np
from scipy import signal as sps

from .dsp import SR


def write_wav(path, x):
    from scipy.io import wavfile
    wavfile.write(str(path), SR, np.ascontiguousarray(x.T.astype(np.float32)))


def encode_ogg(wav, ogg, quality=5.0, title=None, artist=None):
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-map_metadata", "-1", "-c:a", "libvorbis",
           "-q:a", str(quality), "-ar", str(SR), "-ac", "2"]
    if title:
        cmd += ["-metadata", f"title={title}"]
    if artist:
        cmd += ["-metadata", f"artist={artist}"]
    cmd += ["-fflags", "+bitexact", "-flags:a", "+bitexact", str(ogg)]
    subprocess.run(cmd, check=True)


def decode(path):
    out = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(path), "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(out, dtype=np.float32).reshape(-1, 2).T.astype(np.float64)


def ffmpeg_loudness(path):
    r = subprocess.run(["ffmpeg", "-nostats", "-hide_banner", "-i", str(path), "-af", "ebur128=peak=true", "-f", "null", "-"],
                       capture_output=True, text=True)
    txt = r.stderr
    summ = txt[txt.rfind("Summary:"):]
    i = float(re.search(r"I:\s+(-?[\d.]+) LUFS", summ).group(1))
    lra = float(re.search(r"LRA:\s+(-?[\d.]+) LU", summ).group(1))
    tp = re.search(r"True peak:\s+Peak:\s+(-?[\d.inf]+) dBFS", summ, re.S)
    return {"lufs": i, "lra": lra, "tp": float(tp.group(1)) if tp else None}


def probe_bitrate(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=bit_rate,duration", "-of", "default=nw=1", str(path)],
                       capture_output=True, text=True).stdout
    d = dict(line.split("=") for line in r.strip().splitlines())
    return int(d.get("bit_rate", 0)), float(d.get("duration", 0))


def alignment_lag(ref, dec, seconds=8.0, at=None):
    """Lag (samples) of decoded vs reference by cross-correlation of a chunk."""
    a = ref.mean(axis=0)
    b = dec.mean(axis=0)
    n = min(a.shape[0], b.shape[0])
    s = int(at * SR) if at is not None else n // 3
    L = int(seconds * SR)
    x = a[s:s + L]
    y = b[s:s + L]
    c = sps.correlate(y, x, mode="full", method="fft")
    mid = L - 1
    w = 2000
    seg = c[mid - w:mid + w + 1]
    return int(np.argmax(seg) - w)


def _parabolic(c, i):
    if 0 < i < len(c) - 1:
        a, b, d = c[i - 1], c[i], c[i + 1]
        den = a - 2 * b + d
        if den != 0:
            return i + 0.5 * (a - d) / den
    return float(i)


def beat_alignment(audio, kick_template, kick_samples, search_ms=6.0, tpl_ms=30.0):
    """Measure where each kick really is in `audio` (mono-summed) relative to
    its grid position.

    Method A (matched filter): normalised cross-correlation of the kick's own
    attack (first `tpl_ms`) against the audio around each expected position;
    peak lag refined with parabolic interpolation.
    Method B (template-free onset): zero-phase low-band energy envelope; onset
    = first crossing of 50% of the local maximum, minus the same detector's
    bias measured on the isolated kick.
    """
    mono = audio.mean(axis=0)
    nt = int(tpl_ms * SR / 1000)
    tpl = kick_template[:nt]
    tpl = tpl - tpl.mean()
    tpl /= np.linalg.norm(tpl) + 1e-12
    W = int(search_ms * SR / 1000)
    errs_a = []
    # method B setup
    sos = sps.butter(4, 160.0, "lowpass", fs=SR, output="sos")
    from scipy.fft import next_fast_len
    lo = sps.sosfiltfilt(sos, mono)
    env_audio = np.abs(sps.hilbert(lo, N=next_fast_len(lo.shape[0])))[: lo.shape[0]]
    tk = np.concatenate([np.zeros(2000), kick_template, np.zeros(2000)])
    tk_env = np.abs(sps.hilbert(sps.sosfiltfilt(sos, tk)))
    pk = np.argmax(tk_env[:2000 + int(0.05 * SR)])
    thr = 0.5 * tk_env[pk]
    on = np.argmax(tk_env[:pk + 1] >= thr)
    bias_b = on - 2000
    errs_b = []
    for p in kick_samples:
        ip = int(round(p))
        frac = p - ip
        a = ip - W
        b = ip + W + nt
        if a < 0 or b >= mono.shape[0]:
            continue
        seg = mono[a:b]
        c = np.correlate(seg, tpl, mode="valid")  # len 2W+1
        # normalise by local energy
        e = np.sqrt(np.convolve(seg ** 2, np.ones(nt), mode="valid")) + 1e-12
        c = c / e
        i = int(np.argmax(c))
        lag = _parabolic(c, i) - W - frac
        errs_a.append(lag / SR * 1000.0)
        # method B
        a2 = ip - int(0.03 * SR)
        b2 = ip + int(0.06 * SR)
        env = env_audio[a2:b2]
        k = int(np.argmax(env))
        th = 0.5 * env[k]
        o = int(np.argmax(env[:k + 1] >= th))
        errs_b.append((a2 + o - bias_b - p) / SR * 1000.0)
    ea = np.array(errs_a)
    eb = np.array(errs_b)

    def st(e):
        if e.size == 0:
            return {"n": 0}
        return {"n": int(e.size), "mean": float(e.mean()), "std": float(e.std()), "maxabs": float(np.max(np.abs(e))),
                "within2ms": float(np.mean(np.abs(e) <= 2.0) * 100)}

    return st(ea), st(eb), ea, eb
