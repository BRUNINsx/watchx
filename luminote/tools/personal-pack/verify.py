"""Sync verification of the personal pack (objective metrics) and click-track renders."""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np

import onsets as O
from analysis import beat_times

WIN_S = 30.0
MATCH_S = 0.050


def grid_windows(analysis: dict, ev: dict, dur_s: float, t_from: float = 0.0, t_to: float | None = None) -> list[dict]:
    """Grid beats vs detected onsets per 30 s window: offset = onset - beat (ms)."""
    t_to = dur_s if t_to is None else t_to
    timing = analysis["timing"]
    beats = beat_times(timing, np.arange(0, analysis.get("lastBeat", 20000) + 1))
    beats = beats[(beats >= max(0.0, t_from)) & (beats <= t_to)]
    on = ev["all_t"]
    d = O.nearest(on, beats)
    out = []
    for w0 in np.arange(0, dur_s, WIN_S):
        sel = (beats >= w0) & (beats < w0 + WIN_S) & (np.abs(d) <= MATCH_S)
        nb = int(((beats >= w0) & (beats < w0 + WIN_S)).sum())
        x = d[sel] * 1000
        if x.size < 6:
            out.append({"t0": float(w0), "beats": nb, "n": int(x.size), "mean": None, "median": None, "p95": None})
            continue
        out.append({"t0": float(w0), "beats": nb, "n": int(x.size), "mean": round(float(x.mean()), 2),
                    "median": round(float(np.median(x)), 2), "p95": round(float(np.percentile(np.abs(x), 95)), 2)})
    return out


def note_onset_hits(chart: dict, on_t: np.ndarray, tol: float = 0.025) -> tuple[float, int]:
    from charter import note_times

    ns = note_times(chart)
    t = np.array([x["t"] for x in ns]) / 1000
    d = O.nearest(on_t, t)
    return float(np.mean(np.abs(d) <= tol) * 100), int(t.size)


def librosa_onsets(path: Path) -> np.ndarray:
    import librosa

    import audio as A

    y = A.decode(path, channels=1).reshape(-1)
    env = librosa.onset.onset_strength(y=y, sr=A.SR, hop_length=128, n_fft=1024)
    # librosa's peak picker with a finer minimum spacing (25 ms) and a low threshold, so that it lists
    # every audible attack (its defaults keep only a few hundred per song)
    fr = librosa.onset.onset_detect(onset_envelope=env, sr=A.SR, hop_length=128, units="frames", normalize=True,
                                    delta=0.02, wait=8, pre_max=4, post_max=4, pre_avg=40, post_avg=4)
    return np.sort(librosa.frames_to_time(fr, sr=A.SR, hop_length=128) - 0.003)


def render_clicks(song_dir: Path, chart: dict, out: Path) -> None:
    """Music + a short click at every chart note (stereo WAV) for listening checks."""
    import soundfile as sf

    import audio as A
    from charter import note_times

    y = A.decode(song_dir / "audio.ogg")  # (2, n)
    sr = A.SR
    n = int(0.012 * sr)
    tt = np.arange(n) / sr
    click = (np.sin(2 * np.pi * 2400 * tt) * np.exp(-tt / 0.003)).astype(np.float32) * 0.6
    mix = y * 0.6
    for x in note_times(chart):
        i = int(round(x["t"] / 1000 * sr))
        if 0 <= i < mix.shape[1] - n:
            mix[:, i:i + n] += click
    sf.write(out, np.clip(mix, -1, 1).T, sr, subtype="PCM_16")


def report(entries: list[dict], work: Path, out: Path, clicks: list[str] | None = None) -> None:
    from charter import DIFFS, nps_of

    rows = []
    for e in entries:
        sid = e["id"]
        sd = out / sid
        if not (sd / "song.json").exists():
            continue
        meta = json.loads((sd / "song.json").read_text())
        an = json.loads((work / sid / "analysis.json").read_text())
        ev = dict(np.load(work / sid / "events.npz"))
        charts = {c["difficulty"]: json.loads((sd / c["file"]).read_text()) for c in meta["charts"]}
        from charter import note_times

        allt = [x["t"] for c in charts.values() for x in note_times(c)]
        t_from, t_to = min(allt) / 1000, max(allt) / 1000
        win = grid_windows(an, ev, an["durationMs"] / 1000, t_from - 1, t_to + 1)
        meds = [w["median"] for w in win if w["median"] is not None]
        hits = {d: note_onset_hits(charts[d], ev["all_t"]) for d in charts}
        # independent check: librosa's own onset detector (not the one the charter snapped to)
        lib_on = librosa_onsets(work / sid / "audio.ogg")
        hits_lib = {d: note_onset_hits(charts[d], lib_on) for d in charts}
        from charter import note_times as _nt

        tm = np.array([x["t"] for x in _nt(charts["master"])]) / 1000
        dm = O.nearest(lib_on, tm) * 1000
        dm = dm[np.abs(dm) <= 50]
        hits10 = {d: note_onset_hits(charts[d], ev["all_t"], 0.010) for d in charts}
        rows.append({
            "id": sid, "title": meta["title"], "artist": meta["artist"], "bpm": meta["bpm"], "bpmDisplay": meta.get("bpmDisplay"),
            "timingPoints": len(charts["master"]["timing"]["bpms"]), "constant": an["constant"],
            "offsetMs": meta["offsetMs"], "durationMs": meta["durationMs"],
            "charts": [{"d": c["difficulty"], "lanes": c["lanes"], "level": c["level"], "notes": c["noteCount"], "stars": c["stars"],
                        "nps": round(nps_of(charts[c["difficulty"]]), 2), "hit25": round(hits[c["difficulty"]][0], 1), "hit10": round(hits10[c["difficulty"]][0], 1),
                        "hit25lib": round(hits_lib[c["difficulty"]][0], 1)} for c in meta["charts"]],
            "masterVsLibrosaMs": {"median": round(float(np.median(dm)), 2), "absP90": round(float(np.percentile(np.abs(dm), 90)), 2)},
            "windows": win, "maxAbsWindowMedian": round(max(abs(m) for m in meds), 2) if meds else None,
            "windowP95Max": max((w["p95"] for w in win if w["p95"] is not None), default=None),
        })
        if clicks and sid in clicks:
            render_clicks(sd, charts["master"], work / sid / "clicks-master.wav")
    (work / "report.json").write_text(json.dumps(rows, indent=1, ensure_ascii=False))
    md = ["# NoteX personal pack — report", "",
          "Sync: grid beats vs detected onsets per 30 s window (median offset, ms; the requirement is |median| <= 10 in every window); "
          "hit25 = % of chart notes within +-25 ms of a detected onset.", "",
          "| Song | Artist | BPM | Points | Offset ms | Duration | Lanes e/n/h/x/m | Notes e/n/h/x/m | Stars e/n/h/x/m | hit25 h/x/m | hit10 h/x/m | hit25 librosa h/x/m | master-vs-librosa median / abs p90 ms | max abs window median ms |",
          "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for r in rows:
        cs = {c["d"]: c for c in r["charts"]}
        dur = r["durationMs"] / 1000
        md.append(f"| {r['title']} | {r['artist']} | {r['bpmDisplay'] or r['bpm']} | {r['timingPoints']} | {r['offsetMs']} | "
                  f"{int(dur // 60)}:{int(dur % 60):02d} | {'/'.join(str(cs[d]['lanes']) for d in DIFFS)} | "
                  f"{'/'.join(str(cs[d]['notes']) for d in DIFFS)} | {'/'.join(str(cs[d]['stars']) for d in DIFFS)} | "
                  f"{cs['hard']['hit25']}/{cs['expert']['hit25']}/{cs['master']['hit25']} | "
                  f"{cs['hard']['hit10']}/{cs['expert']['hit10']}/{cs['master']['hit10']} | "
                  f"{cs['hard']['hit25lib']}/{cs['expert']['hit25lib']}/{cs['master']['hit25lib']} | "
                  f"{r['masterVsLibrosaMs']['median']} / {r['masterVsLibrosaMs']['absP90']} | {r['maxAbsWindowMedian']} |")
    md += ["", "## Window medians (ms) per song", ""]
    for r in rows:
        md.append(f"- **{r['id']}**: " + ", ".join(f"{int(w['t0'])}s {w['median']}" for w in r["windows"] if w["median"] is not None))
    (work / "pack-report.md").write_text("\n".join(md) + "\n")
    for r in rows:
        cs = {c["d"]: c for c in r["charts"]}
        print(f"[verify]    {r['id']:<28} max|win median| {r['maxAbsWindowMedian']:>5} ms  hit25 h/x/m "
              f"{cs['hard']['hit25']}/{cs['expert']['hit25']}/{cs['master']['hit25']} %  hit10 {cs['hard']['hit10']}/{cs['expert']['hit10']}/{cs['master']['hit10']} %  "
              f"librosa hit25 {cs['hard']['hit25lib']}/{cs['expert']['hit25lib']}/{cs['master']['hit25lib']} % med {r['masterVsLibrosaMs']['median']} ms")
