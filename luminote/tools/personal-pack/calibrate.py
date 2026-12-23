#!/usr/bin/env python3
"""Calibrates and checks the onset detectors on the official NoteX songs (synthesized, so every instrument
event time is sample-exact).

Ground truth: the musicgen event export (tools/musicgen/.build/<id>/events.json, per instrument track) when
it exists, else the master chart's note times. Reports
  - per band: median (band flux peak - true event) with LAT = 0  -> onsets.LAT[band]
  - harmonic detector: median (harmonic onset - true pitched event) with LAT_HARM = 0 -> onsets.LAT_HARM
  - merged candidates with the current constants: recall within 10 ms of the chart notes and per instrument
    class, median error, candidates/s vs the master chart's notes/s.

    <venv>/bin/python -I tools/personal-pack/calibrate.py [--fast]   (--fast skips the harmonic detector)

Precision of the note positions (--precision [--json summary.json] [--out candidates.npz]): every candidate of the official songs and
of synthetic stress mixes (an official song plus a sustained layer whose note starts are known exactly: a
sung melody with vibrato and legato, a modulated / beating sub-808 bass with a 1/8 sidechain pump, tremolo
pad and guitar chords) is labelled true when it lies within 10 ms of a real attack. Reports precision and
recall per candidate class (time band x band labels x rise from the pre-attack minimum) per test set, and
the precision / recall of onsets.admit() and of the low-band (kick) label test, per test set.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import numpy as np  # noqa: E402

import audio  # noqa: E402
import onsets as O  # noqa: E402

ROOT = HERE.parent.parent
SONGS = ROOT / "game" / "public" / "songs"
EVENTS = ROOT / "tools" / "musicgen" / ".build"
CLASSES = {"kick": {"kick"}, "snare": {"snare", "clap"}, "hat": {"hat", "ohat"},
           "pitched": {"bass", "lead", "chord", "bell", "arp"}}
BAND_CLASS = {"low": ["kick"], "mid": ["snare", "pitched"], "high": ["hat"], "all": ["kick", "snare", "hat", "pitched"]}


def truth(sid: str, chart: dict) -> dict[str, np.ndarray]:
    bpm = chart["timing"]["bpms"][0]["bpm"]
    off = chart["timing"]["offsetMs"]
    out = {"notes": np.unique(np.array([(off + n["beat"] * 60000.0 / bpm) / 1000 for n in chart["notes"]]))}
    f = EVENTS / sid / "events.json"
    if f.exists():
        ev = json.loads(f.read_text())
        assert abs(ev["bpm"] - bpm) < 1e-6 and abs(ev["offsetMs"] - off) < 1e-6
        for cl, roles in CLASSES.items():
            ts = [(off + e["beat"] * 60000.0 / bpm) / 1000 for tr in ev["tracks"] if tr["role"] in roles for e in tr["events"] if e["vel"] > 0.2]
            out[cl] = np.unique(np.round(np.array(ts), 5))
    return out


def match(det: np.ndarray, gt: np.ndarray, tol: float) -> np.ndarray:
    d = O.nearest(np.sort(det), gt)
    return d[np.abs(d) <= tol]


def main() -> None:
    fast = "--fast" in sys.argv
    lat0, latm = dict(O.LAT), O.LAT_HARM
    raw = {b: [] for b in O.BANDS}
    harm = []
    rec = {"notes": [], "kick": [], "snare": [], "hat": [], "pitched": []}
    rate = []
    for sid in json.loads((SONGS / "index.json").read_text())["songs"]:
        meta = json.loads((SONGS / sid / "song.json").read_text())
        chart = json.loads((SONGS / sid / meta["charts"][-1]["file"]).read_text())
        gt = truth(sid, chart)
        y = audio.decode(SONGS / sid / meta["audio"], channels=1)[0]
        env = O.envelopes(y)
        # raw band peaks with LAT = 0
        for b in O.BANDS:
            db = env[f"db_{b}"]
            pk, _ = O.strict_peaks(env[b], db, float(np.percentile(db, 95)))
            t = O._parabolic(env[b], pk) * O.HOP / O.SR
            for cl in BAND_CLASS[b]:
                if cl in gt:
                    raw[b].append(match(t, gt[cl], 0.025))
        if not fast and "pitched" in gt:
            import analysis

            O.LAT_HARM = 0.0
            h = analysis.harmonic_events(y)
            O.LAT_HARM = latm
            harm.append(match(h["t"], gt["pitched"], 0.040))
        c = O.candidates(env)
        line = f"{sid:<18} cand {c['t'].size / (y.size / O.SR):5.2f}/s  master {len(chart['notes']) / (y.size / O.SR):5.2f} n/s"
        rate.append((c["t"].size, len(chart["notes"]), y.size / O.SR))
        for cl in rec:
            if cl in gt:
                d = O.nearest(c["t"], gt[cl])
                rec[cl].append(d)
                line += f"  {cl} {100 * np.mean(np.abs(d) <= 0.010):5.1f}%"
        print(line)
    print("\nraw band peaks (LAT=0): median (peak - truth) ms, n, |d|<=10ms share among matched")
    for b in O.BANDS:
        a = np.concatenate(raw[b]) * 1000 if raw[b] else np.zeros(0)
        if a.size:
            print(f"  {b:<5} median {np.median(a):6.2f}  mean {a.mean():6.2f}  n {a.size:6d}  (current LAT {lat0[b] * 1000:.1f})")
    if harm:
        a = np.concatenate(harm) * 1000
        print(f"  harm  median {np.median(a):6.2f}  mean {a.mean():6.2f}  n {a.size:6d}  (current LAT_HARM {latm * 1000:.1f})")
    print("\nmerged candidates (current LAT): recall within 10 ms, median signed error of matched (<=10 ms)")
    for cl, ds in rec.items():
        if ds:
            d = np.concatenate(ds)
            m = d[np.abs(d) <= 0.010] * 1000
            print(f"  {cl:<8} recall {100 * np.mean(np.abs(d) <= 0.010):5.1f}%  median {np.median(m):5.2f} ms  n {d.size}")
    nc, nn, du = map(np.array, zip(*rate))
    print(f"  candidates/s {nc.sum() / du.sum():.2f}  vs master notes/s {nn.sum() / du.sum():.2f}  (max ratio {np.max(nc / nn):.2f})")


# ---------------------------------------------------------------------------- precision of note positions

TOL_S = 0.010  # a candidate is a real attack when one lies within 10 ms
TOL_LOW_S = 0.015  # low-band label: a kick or bass-note start within 15 ms
STRESS = {"voice": ("prism-diva", "aurora-bloom"), "bass": ("aurora-bloom", "mare-dourada"),
          "pad": ("hyperlane-2099", "yozakura-signal")}
LOW_ROLES = {"kick", "bass"}


def song_truth(sid: str) -> tuple[np.ndarray, np.ndarray, float, float]:
    """(all attack times, low attack times (kick, bass), seconds per beat, offset s) from the musicgen export."""
    ev = json.loads((EVENTS / sid / "events.json").read_text())
    bpm, off = ev["bpm"], ev["offsetMs"]
    tt = lambda e: (off + e["beat"] * 60000.0 / bpm) / 1000
    allt = np.unique(np.round([tt(e) for tr in ev["tracks"] for e in tr["events"] if e["vel"] > 0.2], 5))
    low = np.unique(np.round([tt(e) for tr in ev["tracks"] if tr["role"] in LOW_ROLES for e in tr["events"] if e["vel"] > 0.2], 5))
    return allt, low, 60.0 / bpm, off / 1000


def _level(layer: np.ndarray, mix: np.ndarray, spans, rel_db: float) -> np.ndarray:
    act = np.concatenate([layer[int(a * O.SR):int(b * O.SR)] for a, b in spans]) if spans else layer
    return layer * (np.sqrt(np.mean(mix ** 2)) / (np.sqrt(np.mean(act ** 2)) + 1e-12) * 10 ** (rel_db / 20))


def stress_voice(mix: np.ndarray, spb: float, off: float, rng) -> tuple[np.ndarray, np.ndarray]:
    """Sung melody: harmonic source, 3 vowel formants, 5.5 Hz +-25 cent vibrato, 15-35 ms attacks, half the
    notes with a consonant burst, ~20 % legato; at mix RMS - 2 dB."""
    from scipy import signal as ss

    sr, n = O.SR, mix.size
    vow = [(800, 1150, 2900), (400, 1700, 2600), (300, 2200, 3000), (500, 900, 2500), (350, 700, 2500)]
    scale = [0, 2, 4, 5, 7, 9, 11, 12, 14]
    out, notes, t, deg = np.zeros(n), [], 5.0, 0
    while t < n / sr - 6:
        d = float(rng.choice([0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0]) * spb * rng.uniform(0.85, 1.0))
        deg = int(np.clip(deg + rng.integers(-2, 3), 0, len(scale) - 1))
        f0 = 196.0 * 2 ** (scale[deg] / 12)
        i0, rel = int(t * sr), int(0.04 * sr)
        m = int(d * sr) + rel
        tt = np.arange(m) / sr
        vib = np.where(tt > 0.15, 25 * np.sin(2 * np.pi * 5.5 * tt), 0) + 8 * np.cumsum(rng.normal(0, 1, m)) / np.sqrt(sr)
        ph = 2 * np.pi * np.cumsum(f0 * 2 ** (vib / 1200)) / sr
        src = sum(np.sin(k * ph) / k for k in range(1, int(5000 / f0)))
        y = np.zeros(m)
        for fc, bw in zip(vow[rng.integers(len(vow))], (90, 110, 150)):
            b, a = ss.iirpeak(fc, fc / bw, fs=sr)
            y += ss.lfilter(b, a, src)
        att = int(rng.uniform(0.015, 0.035) * sr)
        env = np.ones(m)
        env[:att] = 0.5 - 0.5 * np.cos(np.pi * np.arange(att) / att)
        env *= 10 ** (-3 * tt / max(d, 0.1) / 20)
        env[m - rel:] *= np.cos(0.5 * np.pi * np.arange(rel) / rel)
        y *= env
        if rng.random() < 0.5:
            nb = int(0.015 * sr)
            b, a = ss.butter(2, [2500, 7000], "bandpass", fs=sr)
            y[:nb] += 0.3 * ss.lfilter(b, a, rng.normal(0, 1, nb)) * np.hanning(nb)
        e = min(n, i0 + m)
        out[i0:e] += y[:e - i0]
        notes.append((t, t + d))
        t += d + float(rng.choice([0.0, 0.05, 0.1, 0.25, 0.5, 1.0, 2.0]) * rng.uniform(0.7, 1.3))
    return _level(out, mix, notes, -2.0) * 0.9, np.array([a for a, b in notes])


def stress_bass(mix: np.ndarray, spb: float, off: float, rng) -> tuple[np.ndarray, np.ndarray]:
    """Sustained sub / 808 bass (pitch-drop attack, saturated) whose notes beat (two sines 8-30 Hz apart) or
    are amplitude-modulated at 8-30 Hz, the whole layer ducked by a 1/8 sidechain pump; at mix RMS."""
    sr, n = O.SR, mix.size
    out, starts = np.zeros(n), []
    beat = 8.0
    while off + beat * spb < n / sr - 5:
        t0 = off + beat * spb
        d = float(rng.choice([1.0, 1.5, 2.0, 3.0, 4.0])) * spb
        f0 = 41.2 * 2 ** (int(rng.integers(0, 10)) / 12)
        m = int(min(d, n / sr - t0 - 0.1) * sr)
        tt = np.arange(m) / sr
        f = f0 * (1 + 1.0 * np.exp(-tt / 0.03))
        ph = 2 * np.pi * np.cumsum(f) / sr
        fm = rng.uniform(8, 30)
        if rng.random() < 0.5:
            y = np.sin(ph) + 0.7 * np.sin(2 * np.pi * (f0 + fm) * tt)
        else:
            y = np.sin(ph) * (1 - 0.6 * (0.5 - 0.5 * np.cos(2 * np.pi * fm * tt)))
        y = np.tanh(2.5 * y)
        env = np.minimum(1, tt / 0.002) * 10 ** (-4 * tt / max(d, 0.1) / 20)
        env[-int(0.02 * sr):] *= np.linspace(1, 0, int(0.02 * sr))
        i0 = int(t0 * sr)
        out[i0:i0 + m] += y * env
        starts.append(t0)
        beat += d / spb + float(rng.choice([0.0, 0.0, 0.5, 1.0]))
    tt = np.arange(n) / sr
    ph8 = np.mod(tt - off, spb / 2)
    out *= 1 - 0.75 * np.exp(-ph8 / 0.06)  # sidechain pump: duck at every 8th, recover in ~60 ms
    return _level(out, mix, [], 0.0), np.array(starts)


def stress_pad(mix: np.ndarray, spb: float, off: float, rng) -> tuple[np.ndarray, np.ndarray]:
    """Sustained chords with 4-8 Hz tremolo (depth 50-85 %): soft pads (80 ms attack) and strummed guitar
    chords (3 ms attack, long decay), every 2-4 beats, some on off-beats; at mix RMS - 3 dB."""
    sr, n = O.SR, mix.size
    out, starts = np.zeros(n), []
    beat = 4.0
    while off + beat * spb < n / sr - 5:
        t0 = off + beat * spb
        d = float(rng.choice([2.0, 3.0, 4.0])) * spb
        root = 130.8 * 2 ** (int(rng.integers(0, 12)) / 12)
        m = int(min(d + 0.15, n / sr - t0 - 0.1) * sr)
        tt = np.arange(m) / sr
        y = np.zeros(m)
        for iv in (0, 4 if rng.random() < 0.5 else 3, 7, 12):
            f = root * 2 ** (iv / 12)
            y += sum(np.sin(2 * np.pi * k * f * tt + rng.uniform(0, 6.28)) / k ** 1.2 for k in range(1, int(4000 / f)))
        guitar = rng.random() < 0.5
        if guitar:
            env = np.minimum(1, tt / 0.003) * np.exp(-tt / 1.5)
        else:
            env = np.minimum(1, tt / 0.08)
        rel = int(0.15 * sr)
        env[-rel:] *= np.linspace(1, 0, rel)
        trem = 1 - rng.uniform(0.5, 0.85) * (0.5 - 0.5 * np.cos(2 * np.pi * rng.uniform(4, 8) * tt))
        i0 = int(t0 * sr)
        out[i0:i0 + m] += y * env * trem
        starts.append(t0)
        beat += d / spb + float(rng.choice([0.0, 0.0, 0.5]))
    return _level(out, mix, [], -3.0), np.array(starts)


# ---- round 4: high-frequency leads (truth = the body onset) and washes without attacks (truth = host only)


def _bp_noise(rng, n: int, lo: float, hi: float) -> np.ndarray:
    from scipy import signal as ss

    sos = ss.butter(2, [lo, min(hi, O.SR / 2 - 100)], btype="bandpass", fs=O.SR, output="sos")
    return ss.sosfilt(sos, rng.normal(0, 1, n))


def _hp_noise(rng, n: int, lo: float) -> np.ndarray:
    from scipy import signal as ss

    sos = ss.butter(2, lo, btype="highpass", fs=O.SR, output="sos")
    return ss.sosfilt(sos, rng.normal(0, 1, n))


def _rms(x: np.ndarray) -> float:
    return float(np.sqrt(np.mean(x ** 2)) + 1e-12)


def _kick(rng, sr: int) -> np.ndarray:
    m = int(0.25 * sr)
    tt = np.arange(m) / sr
    f = 50 + 110 * np.exp(-tt / 0.03)
    y = np.sin(2 * np.pi * np.cumsum(f) / sr) * np.exp(-tt / 0.12)
    y[:int(0.002 * sr)] += 0.3 * rng.normal(0, 1, int(0.002 * sr))
    return y * np.minimum(1, tt / 0.001)


def _vowel(rng, sr: int, d: float, att: float) -> np.ndarray:
    from scipy import signal as ss

    vow = [(800, 1150, 2900), (400, 1700, 2600), (300, 2200, 3000), (500, 900, 2500), (350, 700, 2500)]
    f0 = 196.0 * 2 ** (int(rng.integers(0, 14)) / 12)
    m = int(d * sr)
    tt = np.arange(m) / sr
    vib = np.where(tt > 0.15, 25 * np.sin(2 * np.pi * 5.5 * tt), 0)
    ph = 2 * np.pi * np.cumsum(f0 * 2 ** (vib / 1200)) / sr
    src = sum(np.sin(k * ph) / k for k in range(1, int(5000 / f0)))
    y = np.zeros(m)
    for fc, bw in zip(vow[rng.integers(len(vow))], (90, 110, 150)):
        b, a = ss.iirpeak(fc, fc / bw, fs=sr)
        y += ss.lfilter(b, a, src)
    env = np.minimum(1, tt / att) * 10 ** (-3 * tt / max(d, 0.1) / 20)
    rel = int(0.04 * sr)
    env[-rel:] *= np.linspace(1, 0, rel)
    return y * env


def _pluck(rng, sr: int, d: float) -> np.ndarray:
    f0 = (55.0 if rng.random() < 0.5 else 146.8) * 2 ** (int(rng.integers(0, 12)) / 12)
    m = int(d * sr)
    tt = np.arange(m) / sr
    y = sum(np.sin(2 * np.pi * k * f0 * tt) * np.exp(-tt * k / (0.6 * d)) / k for k in range(1, int(3000 / f0)))
    return y * np.minimum(1, tt / rng.uniform(0.002, 0.004))


def _snare(rng, sr: int) -> np.ndarray:
    m = int(0.2 * sr)
    tt = np.arange(m) / sr
    return (0.6 * _bp_noise(rng, m, 1000, 5000) / 0.3 + np.sin(2 * np.pi * 185 * tt)) * np.exp(-tt / 0.06) * np.minimum(1, tt / 0.001)


def stress_lead(kind: str, mix: np.ndarray, spb: float, off: float, rng) -> tuple[np.ndarray, np.ndarray]:
    """Sounds whose high-frequency part leads the body by 15-45 ms; truth = the body onset only.
    cons: a sibilant / consonant noise burst (3-9 kHz, 15-45 ms) into a sung vowel; pick: a pick click 15-40 ms
    before a plucked bass or guitar note; flam: a hat (or a soft clap) 25-40 ms before a kick; riser: a noise
    riser (0.3-1 s) into a kick + snare hit. One every 2-4 beats, on beats and 8ths."""
    sr, n = O.SR, mix.size
    out, bodies = np.zeros(n), []
    beat = 6.0
    ref = _rms(mix)
    while off + beat * spb < n / sr - 3:
        tb = off + beat * spb
        ib = int(tb * sr)
        if kind == "cons":
            L = rng.uniform(0.015, 0.045)
            body = _vowel(rng, sr, rng.uniform(0.2, 0.6), rng.uniform(0.005, 0.012))
            body *= ref * 10 ** (-2 / 20) / _rms(body[:int(0.1 * sr)])
            nb = int((L + 0.01) * sr)
            c = _bp_noise(rng, nb, 3000, 9000)
            ce = np.minimum(1, np.arange(nb) / (0.003 * sr))
            ce[-int(0.01 * sr):] *= np.linspace(1, 0, int(0.01 * sr))
            c = c * ce
            lead = c * _rms(body[:int(0.1 * sr)]) * 10 ** (rng.uniform(-6, 0) / 20) / _rms(c)
        elif kind == "pick":
            L = rng.uniform(0.015, 0.040)
            body = _pluck(rng, sr, rng.uniform(0.3, 1.0))
            body *= ref * 10 ** (-3 / 20) / _rms(body[:int(0.1 * sr)])
            nb = int(0.012 * sr)
            c = _hp_noise(rng, nb, 2000) * np.exp(-np.arange(nb) / (0.003 * sr))
            lead = c * _rms(body[:int(0.1 * sr)]) * 10 ** (rng.uniform(-6, 0) / 20) / _rms(c[:int(0.004 * sr)])
        elif kind == "flam":
            L = rng.uniform(0.025, 0.040)
            body = _kick(rng, sr)
            body *= ref * 10 ** (2 / 20) / _rms(body[:int(0.1 * sr)])
            nb = int(0.08 * sr)
            if rng.random() < 0.7:
                c = _hp_noise(rng, nb, 7000) * np.exp(-np.arange(nb) / (rng.uniform(0.02, 0.05) * sr))
                lvl = rng.uniform(-8, -2)
            else:
                c = _bp_noise(rng, nb, 1000, 2500) * np.exp(-np.arange(nb) / (0.03 * sr))
                lvl = rng.uniform(-14, -9)
            lead = c * ref * 10 ** (lvl / 20) / _rms(c[:int(0.01 * sr)])
        else:  # riser
            L = rng.uniform(0.3, 1.0)
            k = _kick(rng, sr)
            k *= ref * 10 ** (2 / 20) / _rms(k[:int(0.1 * sr)])
            sn = _snare(rng, sr)
            body = k.copy()
            body[:sn.size] += sn * ref / _rms(sn[:int(0.1 * sr)])
            nb = int(L * sr)
            c = _hp_noise(rng, nb, 2000)
            c *= 10 ** (-40 * (1 - np.arange(nb) / nb) / 20)
            c[-int(0.005 * sr):] *= np.linspace(1, 0, int(0.005 * sr))
            lead = c * ref * 10 ** (rng.uniform(-6, 0) / 20) / _rms(c[-int(0.05 * sr):])
        i0 = ib - int(L * sr)
        if i0 > 0 and ib + body.size < n:
            out[i0:i0 + lead.size] += lead
            out[ib:ib + body.size] += body
            bodies.append(tb)
        beat += float(rng.choice([2.0, 2.5, 3.0, 3.5, 4.0]))
    return out, np.array(bodies)


def stress_wash(kind: str, mix: np.ndarray, spb: float, off: float, rng) -> tuple[np.ndarray, np.ndarray]:
    """Sustained or modulated material with no attack of its own (truth = the host song only).
    trem: hat / shaker washes (5-14 kHz noise) with 4-16 Hz sine or triangle tremolo (depth 60-95 %);
    swell: cymbal / noise swells rising over 0.5-2 s, fading out; padswell: chords swelling in over 0.3-0.8 s
    with a 2-4 Hz volume LFO; reverb: the host song through a 1.5-3 s diffuse reverb (-6 dB)."""
    from scipy import signal as ss

    sr, n = O.SR, mix.size
    ref = _rms(mix)
    out = np.zeros(n)
    if kind == "reverb":
        m = int(rng.uniform(1.5, 3.0) * sr)
        tt = np.arange(m) / sr
        ir = rng.normal(0, 1, m) * 10 ** (-60 * tt / (m / sr) / 20) * np.minimum(1, tt / 0.01)
        ir[:int(0.02 * sr)] = 0
        out = ss.fftconvolve(mix, ir)[:n]
        return out * ref * 10 ** (-6 / 20) / _rms(out), np.zeros(0)
    t = 4.0
    while t < n / sr - 6:
        d = rng.uniform(2.0, 6.0) if kind != "swell" else rng.uniform(0.5, 2.0)
        m = int(d * sr)
        tt = np.arange(m) / sr
        i0 = int(t * sr)
        if kind == "trem":
            y = _bp_noise(rng, m, 5000, 14000)
            fm, depth = rng.uniform(4, 16), rng.uniform(0.6, 0.95)
            ph = np.mod(fm * tt + rng.uniform(0, 1), 1.0)
            lfo = 0.5 - 0.5 * np.cos(2 * np.pi * ph) if rng.random() < 0.5 else 1 - np.abs(2 * ph - 1)
            env = (1 - depth * lfo) * np.minimum(1, np.minimum(tt, d - tt) / 0.3)
            y = y * env
            y *= ref * 10 ** (rng.uniform(-12, -6) / 20) / _rms(y)
        elif kind == "swell":
            y = _hp_noise(rng, m, rng.uniform(2000, 6000))
            y *= 10 ** (-40 * (1 - tt / d) / 20)
            fade = int(rng.uniform(0.2, 1.0) * sr)
            tail = _hp_noise(rng, fade, 3000)
            tail *= np.linspace(1, 0, fade) * _rms(y[-int(0.05 * sr):]) / _rms(tail)
            y = np.concatenate([y, tail])
            y *= ref * 10 ** (rng.uniform(-6, -1) / 20) / _rms(y[m - int(0.05 * sr):m])
        else:  # padswell
            root = 130.8 * 2 ** (int(rng.integers(0, 12)) / 12)
            y = np.zeros(m)
            for iv in (0, 4 if rng.random() < 0.5 else 3, 7, 12):
                f = root * 2 ** (iv / 12)
                y += sum(np.sin(2 * np.pi * k * f * tt + rng.uniform(0, 6.28)) / k ** 1.2 for k in range(1, int(4000 / f)))
            att = rng.uniform(0.3, 0.8)
            lfo = 1 - rng.uniform(0.3, 0.6) * (0.5 - 0.5 * np.cos(2 * np.pi * rng.uniform(2, 4) * tt))
            env = np.minimum(1, (tt / att) ** 2) * lfo * np.minimum(1, (d - tt) / 0.3)
            y = y * env
            y *= ref * 10 ** (-3 / 20) / _rms(y)
        e = min(n, i0 + y.size)
        out[i0:e] += y[:e - i0]
        t += d + rng.uniform(0.5, 3.0)
    return out, np.zeros(0)


GEN = {"voice": stress_voice, "bass": stress_bass, "pad": stress_pad}
for _k in ("cons", "pick", "flam", "riser"):
    GEN[_k] = (lambda k: lambda mix, spb, off, rng: stress_lead(k, mix, spb, off, rng))(_k)
for _k in ("trem", "swell", "padswell", "reverb"):
    GEN[_k] = (lambda k: lambda mix, spb, off, rng: stress_wash(k, mix, spb, off, rng))(_k)


STRESS4 = {"cons": ("prism-diva", "mare-dourada"), "pick": ("aurora-bloom", "horizon-crown"), "flam": ("hyperlane-2099", "akatsuki-drive"),
           "riser": ("mirage-boss-rush", "yozakura-signal"), "trem": ("prism-diva", "akatsuki-drive"), "swell": ("hoshizora-orbit", "mare-dourada"),
           "padswell": ("horizon-crown", "aurora-bloom"), "reverb": ("yozakura-signal", "hyperlane-2099")}
LEAD_KINDS = ("cons", "pick", "flam", "riser")
PUBLIC_CONFIRM = "--no-confirm" not in sys.argv  # also run the audit's public detectors (charter.confirmations)


def collect_one(job: tuple[str, str]) -> dict:
    kind, sid = job
    meta = json.loads((SONGS / sid / "song.json").read_text())
    y = audio.decode(SONGS / sid / meta["audio"], channels=1)[0].astype(np.float64)
    allt, low, spb, off = song_truth(sid)
    bodies = np.zeros(0)
    if kind != "official":
        layer, starts = GEN[kind](y, spb, off, np.random.default_rng(7))
        y = y + layer
        y /= max(1.0, float(np.abs(y).max()) / 0.98)
        allt = np.unique(np.concatenate([allt, starts]))
        if kind == "bass":
            low = np.unique(np.concatenate([low, starts]))
        if kind in LEAD_KINDS:
            bodies = starts
    env = O.envelopes(y.astype(np.float32))
    c = O.candidates(env)
    f = O.attack_features(y, env, c["t_body"])
    f.update(O.shape_features(env, c, f))
    d = {k: c[k] for k in ("t", "t_body", "body", "body_db", "lead_ms", "low", "mid", "high", "all", "src", "db")}
    d.update(f)
    d["true"] = np.abs(O.nearest(allt, c["t_body"])) <= TOL_S
    d["true_t"] = np.abs(O.nearest(allt, c["t"])) <= TOL_S
    d["true_low"] = np.abs(O.nearest(low, c["t_body"])) <= TOL_LOW_S
    d["admit"] = O.admit(c, f)
    d["admit_r3"] = O.admit_r3(c, f)
    d["low_label"] = O.low_label(c, f)
    dur = y.size / O.SR
    tr = allt[(allt > 1.5) & (allt < dur - 0.3)]
    d["n_truth"] = np.array([tr.size])  # recall: true attacks with a candidate of the kind within 10 ms
    d["recalled"] = np.array([np.sum(np.abs(O.nearest(np.sort(c["t_body"][c["src"] <= 2]), tr)) <= TOL_S)])
    d["recalled_admit"] = np.array([np.sum(np.abs(O.nearest(np.sort(c["t_body"][d["admit"]]), tr)) <= TOL_S)])
    d["recalled_admit_r3"] = np.array([np.sum(np.abs(O.nearest(np.sort(c["t"][d["admit_r3"]]), tr)) <= TOL_S)])
    d["bodies"] = bodies
    d["truth_t"] = allt
    if PUBLIC_CONFIRM:
        import charter

        pub = charter.public_onsets_of(y.astype(np.float32))
        d["confirm"] = charter.confirmations(pub, c["t_body"])
        d.update({f"pub_{m}": v for m, v in pub.items()})
    # fine-level slope latency per band on the official songs (LAT_FINE)
    if kind == "official":
        chart = json.loads((SONGS / sid / meta["charts"][-1]["file"]).read_text())
        gt = truth(sid, chart)
        for b, cls in (("low", ["kick"]), ("mid", ["snare", "pitched"]), ("high", ["hat"])):
            L = env[f"fine_{b}"].astype(np.float64)
            sl = O._slope(L, O.FINE_SLOPE_MS[b])
            from scipy import signal as ss

            pk, _ = ss.find_peaks(sl, height=O.BODY_SLOPE_DB, distance=8)
            tp = np.sort(O._parabolic(sl, pk) / O.FINE_FPS)
            dd = [O.nearest(tp, gt[x]) for x in cls if x in gt]
            dd = np.concatenate(dd) if dd else np.zeros(0)
            d[f"lat_{b}"] = dd[np.abs(dd) <= 0.025]
    print(f"  {kind:<8} {sid:<16} cands {c['t'].size:5d}  moved {int(np.sum(c['lead_ms'] != 0)):4d}", flush=True)
    return {"kind": kind, "song": sid, "dur": dur, **d}


def collect(jobs_n: int = 2) -> list[dict]:
    """Every candidate of every test set with its features and truth -> list of per-set dicts of arrays."""
    from concurrent.futures import ProcessPoolExecutor

    jobs = [("official", sid) for sid in json.loads((SONGS / "index.json").read_text())["songs"]]
    jobs += [(k, sid) for k, ids in STRESS.items() for sid in ids]
    jobs += [(k, sid) for k, ids in STRESS4.items() for sid in ids]
    with ProcessPoolExecutor(jobs_n) as ex:
        return list(ex.map(collect_one, jobs))


LABEL_GROUPS = (("high peak", lambda s: s["high"] > 0), ("low+mid", lambda s: (s["high"] == 0) & (s["low"] > 0) & (s["mid"] > 0)),
                ("mid only", lambda s: (s["high"] == 0) & (s["low"] == 0) & (s["mid"] > 0)),
                ("low only / none", lambda s: (s["high"] == 0) & (s["mid"] == 0)))
RISE_BINS = (-99.0, 3.0, 6.0, 8.0, 12.0, 99.0)


def summarize(sets: list[dict]) -> dict:
    """Precision / recall tables (also returned as a dict for verify.py)."""
    kinds = ("official", "voice", "bass", "pad")
    body = lambda s: s["t"] > 1.5
    out = {"tolMs": TOL_S * 1000, "admit": {"fullHighDb": O.ADMIT_FULL_HIGH_DB, "highDb": O.ADMIT_HIGH_DB, "fullLowMidDb": O.ADMIT_FULL_LOWMID_DB},
           "sets": [], "classes": [], "lowLabel": {}}
    print(f"\nnote positions per test set (true = within {TOL_S * 1000:.0f} ms of a real attack; recall = real attacks with such a candidate)")
    print(f"  {'set':<26} {'precise/s':>9} {'prec %':>7} {'recall %':>8} | {'admitted/s':>10} {'prec %':>7} {'recall %':>8}")
    for s in sets:
        p = (s["src"] <= 2) & body(s)
        a = s["admit"] & body(s)
        row = {"kind": s["kind"], "song": s["song"], "precisePerS": round(p.sum() / s["dur"], 2), "precisePrecision": round(float(s["true"][p].mean()) * 100, 1),
               "preciseRecall": round(float(s["recalled"][0] / max(1, s["n_truth"][0])) * 100, 1), "admittedPerS": round(a.sum() / s["dur"], 2),
               "admittedPrecision": round(float(s["true"][a].mean()) * 100, 1), "admittedRecall": round(float(s["recalled_admit"][0] / max(1, s["n_truth"][0])) * 100, 1)}
        out["sets"].append(row)
        print(f"  {s['kind'] + ' ' + s['song']:<26} {row['precisePerS']:9.2f} {row['precisePrecision']:7.1f} {row['preciseRecall']:8.1f} | "
              f"{row['admittedPerS']:10.2f} {row['admittedPrecision']:7.1f} {row['admittedRecall']:8.1f}")
    print("\nclasses: time band x band peaks x rise of the timing band from its 30 ms pre-attack minimum (dB);"
          " precision % (n) per kind; min = lowest precision of a single test set with >= 10 such candidates")
    for src in (0, 1, 2):
        for gname, g in LABEL_GROUPS:
            for lo, hi in zip(RISE_BINS, RISE_BINS[1:]):
                cells, per = {}, []
                for s in sets:
                    r = np.where(s["src"] == 0, s["rise_all_30"], np.where(s["src"] == 1, s["rise_high_30"], s["rise_mid_30"]))
                    m = (s["src"] == src) & g(s) & (r >= lo) & (r < hi) & body(s)
                    k = cells.setdefault(s["kind"], [0, 0])
                    k[0] += int(s["true"][m].sum())
                    k[1] += int(m.sum())
                    if m.sum() >= 10:
                        per.append(float(s["true"][m].mean()))
                n = sum(v[1] for v in cells.values())
                if n == 0:
                    continue
                row = {"band": O.SRC_NAME[src], "peaks": gname, "riseDb": [lo, hi], "n": n, "minSetPrecision": round(min(per) * 100, 1) if per else None,
                       **{k: (round(100 * cells[k][0] / cells[k][1], 1) if cells.get(k, [0, 0])[1] else None, cells.get(k, [0, 0])[1]) for k in kinds}}
                out["classes"].append(row)
                print(f"  {O.SRC_NAME[src]:<4} {gname:<16} rise [{lo:>5.0f},{hi:>3.0f}): " + "  ".join(
                    f"{k[:4]} {row[k][0] if row[k][0] is not None else '-':>5}({row[k][1]})" for k in kinds) + f"  min {row['minSetPrecision']}")
    lab = {}
    for name, key in (("any low peak within 30 ms", None), ("kick signature (onsets.low_label)", "low_label")):
        t = n = 0
        for s in sets:
            m = (s["low"] > 0) & (s["src"] <= 1) & body(s)
            if key:
                m &= s[key]
            t += int(s["true_low"][m].sum())
            n += int(m.sum())
        lab[name] = {"precision": round(100 * t / max(1, n), 1), "n": n}
    out["lowLabel"] = lab
    print("\nlow-band (kick) label precision (a kick or bass-note start within 15 ms): " + "; ".join(f"{k} {v['precision']} % (n {v['n']})" for k, v in lab.items()))
    out["round4"] = summarize_r4(sets)
    return out


R4_CLASSES = ("body", "weakbody", "hf", "weakhf", "moved")


def summarize_r4(sets: list[dict]) -> dict:
    """Round-4 tables: body-anchored times (t_body vs t), the admit classes of onsets.admit_class and the
    consensus confirmation (charter.CONFIRM_*), true = t_body within TOL_S of a labelled body / attack."""
    body = lambda s: s["t"] > 1.5
    conf_of = lambda s: (s["confirm"] >= 2) if "confirm" in s else np.ones(s["t"].size, bool)
    r4 = {"sets": [], "classes": {}, "latFineMs": {}}
    print("\nround 4: per test set - body recall (lead sets: labelled bodies with a candidate within 10 ms, at t / at t_body),"
          " moved candidates, admitted note positions (classes) without / with the consensus confirmation")
    print(f"  {'set':<26} {'rec t':>6} {'rec tb':>6} | {'moved':>5} {'ok tb':>5} {'ok t':>5} | {'adm/s':>6} {'prec':>6} | {'conf/s':>6} {'prec':>6}")
    for s in sets:
        cls = O.admit_class(s, s)
        a = (cls != "") & body(s)
        ac = a & conf_of(s)
        mv = s["lead_ms"] != 0
        row = {"kind": s["kind"], "song": s["song"], "moved": int(mv.sum()), "movedTrueAtTBody": int(s["true"][mv].sum()),
               "movedTrueAtT": int(s["true_t"][mv].sum()), "admittedPerS": round(a.sum() / s["dur"], 2),
               "admittedPrecision": round(float(s["true"][a].mean()) * 100, 1) if a.any() else None,
               "confirmedPerS": round(ac.sum() / s["dur"], 2), "confirmedPrecision": round(float(s["true"][ac].mean()) * 100, 1) if ac.any() else None}
        if s["kind"] in LEAD_KINDS and "bodies" in s:
            bod = np.sort(s["bodies"])
            p = s["src"] <= 2
            for key, tt in (("bodyRecallT", s["t"][p]), ("bodyRecallTBody", s["t_body"][p])):
                row[key] = round(float(np.mean(np.abs(O.nearest(np.sort(tt), bod)) <= 0.010)) * 100, 1) if bod.size else None
        r4["sets"].append(row)
        print(f"  {s['kind'] + ' ' + s['song']:<26} {row.get('bodyRecallT', '-'):>6} {row.get('bodyRecallTBody', '-'):>6} | {row['moved']:5d} "
              f"{row['movedTrueAtTBody']:5d} {row['movedTrueAtT']:5d} | {row['admittedPerS']:6.2f} {row['admittedPrecision']!s:>6} | "
              f"{row['confirmedPerS']:6.2f} {row['confirmedPrecision']!s:>6}")
    print("\nround 4 classes (confirmed by the public consensus): pooled precision %, n, lowest set with >= 10 (all sets / without the pick-lead sets);"
          " the charts use the round-3 classes + confirmation, the split is reported")
    for c in ("round3 (shipped gate)", "all") + R4_CLASSES:
        tot = n = 0
        per = []
        for s in sets:
            cls = O.admit_class(s, s)
            sel = s["admit_r3"] if c.startswith("round3") else ((cls != "") if c == "all" else (cls == c))
            m = sel & body(s) & conf_of(s)
            tot += int(s["true"][m].sum())
            n += int(m.sum())
            if m.sum() >= 10:
                per.append((round(float(s["true"][m].mean()) * 100, 1), s["kind"] + " " + s["song"], int(m.sum())))
        per.sort()
        nopick = [x for x in per if not x[1].startswith("pick")]
        r4["classes"][c] = {"precision": round(100 * tot / max(1, n), 1), "n": n, "minSet": per[0] if per else None, "minSetNoPick": nopick[0] if nopick else None}
        print(f"  {c:<22} {r4['classes'][c]['precision']:5.1f} % (n {n:6d})  min {per[0] if per else '-'}  without pick sets {nopick[0] if nopick else '-'}")
    for b in ("low", "mid", "high"):
        v = np.concatenate([s.get(f"lat_{b}", np.zeros(0)) for s in sets])
        if v.size:
            r4["latFineMs"][b] = {"medianMs": round(float(np.median(v)) * 1000, 2), "n": int(v.size), "usedMs": O.LAT_FINE[b] * 1000}
    if r4["latFineMs"]:
        print("\nfine-level slope-peak latency on the official charts (median, ms; LAT_FINE in use): " + "; ".join(
            f"{b} {v['medianMs']} (n {v['n']}, used {v['usedMs']:.2f})" for b, v in r4["latFineMs"].items()))
    return r4


def precision_main() -> None:
    out = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else None
    js = sys.argv[sys.argv.index("--json") + 1] if "--json" in sys.argv else None
    sets = collect()
    summ = summarize(sets)
    if js:
        Path(js).write_text(json.dumps(summ, indent=1))
    if out:
        flat = {f"{i}:{k}": v for i, s in enumerate(sets) for k, v in s.items() if isinstance(v, np.ndarray)}
        flat.update({f"{i}:kind": np.array(s["kind"]) for i, s in enumerate(sets)})
        flat.update({f"{i}:song": np.array(s["song"]) for i, s in enumerate(sets)})
        flat.update({f"{i}:dur": np.array(s["dur"]) for i, s in enumerate(sets)})
        np.savez_compressed(out, **flat)


if __name__ == "__main__":
    if "--precision" in sys.argv:
        precision_main()
    else:
        main()
