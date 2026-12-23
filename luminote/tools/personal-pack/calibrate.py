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


GEN = {"voice": stress_voice, "bass": stress_bass, "pad": stress_pad}


def collect() -> list[dict]:
    """Every candidate of every test set with its features and truth -> list of per-set dicts of arrays."""
    sets = []
    jobs = [("official", sid) for sid in json.loads((SONGS / "index.json").read_text())["songs"]]
    jobs += [(k, sid) for k, ids in STRESS.items() for sid in ids]
    for kind, sid in jobs:
        meta = json.loads((SONGS / sid / "song.json").read_text())
        y = audio.decode(SONGS / sid / meta["audio"], channels=1)[0].astype(np.float64)
        allt, low, spb, off = song_truth(sid)
        if kind != "official":
            layer, starts = GEN[kind](y, spb, off, np.random.default_rng(7))
            y = y + layer
            y /= max(1.0, float(np.abs(y).max()) / 0.98)
            allt = np.unique(np.concatenate([allt, starts]))
            if kind == "bass":
                low = np.unique(np.concatenate([low, starts]))
        env = O.envelopes(y.astype(np.float32))
        c = O.candidates(env)
        f = O.attack_features(y, env, c["t"])
        d = {k: c[k] for k in ("t", "low", "mid", "high", "all", "src", "db")}
        d.update(f)
        d["true"] = np.abs(O.nearest(allt, c["t"])) <= TOL_S
        d["true_low"] = np.abs(O.nearest(low, c["t"])) <= TOL_LOW_S
        d["admit"] = O.admit(c, f)
        d["low_label"] = O.low_label(c, f)
        dur = y.size / O.SR
        tr = allt[(allt > 1.5) & (allt < dur - 0.3)]
        d["n_truth"] = np.array([tr.size])  # recall: true attacks with a candidate of the kind within 10 ms
        d["recalled"] = np.array([np.sum(np.abs(O.nearest(np.sort(c["t"][c["src"] <= 2]), tr)) <= TOL_S)])
        d["recalled_admit"] = np.array([np.sum(np.abs(O.nearest(np.sort(c["t"][d["admit"]]), tr)) <= TOL_S)])
        sets.append({"kind": kind, "song": sid, "dur": dur, **d})
        print(f"  {kind:<8} {sid:<16} cands {c['t'].size:5d}", flush=True)
    return sets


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
    return out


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
