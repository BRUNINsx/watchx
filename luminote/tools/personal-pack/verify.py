"""Builder-side sanity report of the personal pack, plus click-track renders.

These numbers check the builder against its own intermediate data (alignment of the OGG to the source,
fit of the timing map to the builder's tracked beats and strong attacks, verified-attack density, which
difficulties ship, ladder, density vs loudness, holds). They are consistency checks, not independent
evidence that the charts are in sync: judge that by ear (clicks-<difficulty>.wav) or with an independent
audit. "Notes on a candidate" is 100 % by construction (every note is made from one) and says nothing about
sync. The precision of the note-position classes on ground truth comes from calibrate.py --precision
(--json <work>/precision.json), shown when that file exists.
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np

import onsets as O
from analysis import beat_times

SNAP_MS = 3.0  # charter.SNAP_S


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


def note_checks(chart: dict, ev: dict, an: dict, gated_bars: list[int]) -> dict:
    """Notes vs the candidates they were made from (by construction) and vs silent bars."""
    from charter import note_times

    ns = note_times(chart)
    t = np.array([x["t"] for x in ns]) / 1000
    prec = ev["cand_src"] <= 2
    d = np.abs(O.nearest(ev["cand_t"][prec], t)) * 1000 if prec.any() else np.full(t.size, np.inf)
    bpb = an["beatsPerBar"]
    bars = np.array([int(n["beat"] // bpb) for n in chart["notes"]])
    return {"onCandidateByConstruction": round(float(np.mean(d <= SNAP_MS + 0.5)) * 100, 2), "candidateDistMsP95": round(float(np.percentile(d, 95)), 2),
            "notesInSilentBars": int(np.isin(bars, gated_bars).sum())}


def report(entries: list[dict], work: Path, out: Path, clicks: list[str] | None = None) -> None:
    from charter import DIFFS, PERSONAL_FLOOR

    rows = []
    for e in entries:
        sid = e["id"]
        sd = out / sid
        if not (work / sid / "chart-stats.json").exists():
            continue
        st = json.loads((work / sid / "chart-stats.json").read_text())
        an = json.loads((work / sid / "analysis.json").read_text())
        ev = dict(np.load(work / sid / "events.npz"))
        tr = json.loads((work / sid / "transcode.json").read_text()) if (work / sid / "transcode.json").exists() else {}
        meta = json.loads((sd / "song.json").read_text()) if (sd / "song.json").exists() else {"charts": [], "title": e.get("title", sid), "artist": e.get("artist", ""),
                                                                                                   "bpm": an["bpm"], "durationMs": an["durationMs"], "offsetMs": an["timing"]["offsetMs"]}
        listed = {c["difficulty"]: c for c in meta["charts"]}
        fit = an["fit"]
        blocks = fit.get("blocks", [])
        cs = []
        prev = None
        for d in DIFFS:
            info = st["charts"][d]
            row = {"d": d, "ship": d in listed, "lanes": info["lanes"], "nps": info["nps"], "floor": PERSONAL_FLOOR[d], "stars": info["stars"],
                   "limitReason": None if d in listed else info.get("limitReason"), "relaxed": info.get("relaxed", False),
                   "rhoBar": info.get("rhoBar"), "rho8": info.get("rho8"), "chordShare": info["chordShare"], "holds": info["holds"],
                   "onTick": info["onTick"], "exactAttack": info["exactAttack"], "ladder": None}
            if d in listed:
                chart = json.loads((sd / listed[d]["file"]).read_text())
                row.update(note_checks(chart, ev, an, st["slots"]["gatedBars"]))
                row["ladder"] = None if prev is None else round(info["nps"] / prev, 3)
                prev = info["nps"]
            cs.append(row)
        sl = st["slots"]
        rows.append({
            "id": sid, "title": meta["title"], "artist": meta["artist"], "bpm": meta["bpm"], "bpmDisplay": meta.get("bpmDisplay"),
            "durationMs": meta["durationMs"], "offsetMs": meta["offsetMs"], "shipped": [c["d"] for c in cs if c["ship"]],
            "audio": {"expectSamples": tr.get("expectSamples"), "oggSamples": tr.get("oggSamples"), "lagsSamples": tr.get("lags"),
                      "aligned": tr.get("expectSamples") == tr.get("oggSamples") and tr.get("lags") == [0, 0],
                      "lufs": tr.get("outLufs"), "tp": tr.get("outTp"), "mb": round(tr.get("bytes", 0) / 1e6, 2)},
            "map": {"points": len(an["timing"]["bpms"]), "edits": fit.get("edits", []), "trackedBeatP95Ms": fit.get("p95Ms"),
                    "anchoredP95Ms": fit.get("p95AnchoredMs"), "medianMs": fit.get("medianMs"), "outlierShare": fit.get("outlierShare"),
                    "blocks": len(blocks), "blocksOver3Ms": sum(1 for b in blocks if abs(b[1]) > 3.0),
                    "maxBlockMs": fit.get("maxBlockMs"), "unanchoredLoose": len(fit.get("unanchoredLoose", []))},
            "candidates": {k: sl.get(k) for k in ("candidatesPerS", "preciseCandidatesPerS", "admittedPerS", "verifiedPerS", "verifiedSlotsPerS",
                                                  "gatedQuietAttacks", "strongOff8to30Share", "tickedSlots", "verifiedPerBarByLoudness")},
            "offsetBlocks": sl["offsetBlocks"], "silentBars": len(sl["gatedBars"]),
            "charts": cs,
        })
        if clicks and sid in clicks and listed:
            top = [d for d in DIFFS if d in listed][-1]
            render_clicks(sd, json.loads((sd / listed[top]["file"]).read_text()), work / sid / f"clicks-{top}.wav")
    (work / "report.json").write_text(json.dumps(rows, indent=1, ensure_ascii=False))
    md = ["# NoteX personal pack — builder report", "",
          "Builder-side consistency checks, not independent sync evidence. Every note is a verified attack: a candidate of a class with",
          ">= 95 % precision on every ground-truth test set (onsets.admit; table below), loud enough after the attack (per-note gate).",
          "A difficulty ships (is listed in song.json) only when its density meets the personal-pack floor of validate.mjs",
          f"({', '.join(f'{d} {PERSONAL_FLOOR[d]}' for d in DIFFS)} notes/s) with verified attacks; the ladder (>= 1.15 x) holds among the shipped ones.",
          "Limit of a chart that does not ship: 'verified attacks' (fewer verified positions per second than the floor) or 'spacing rules'.",
          "R = built with the below-floor fallback (salience filters waived; one grid step finer in beats: easy 1/2, normal and hard 1/4; the ms gaps stay).",
          "rho = Spearman of notes per bar vs the bar's loudness rank (density follows loudness when >= 0).", "",
          "| Song | BPM | Map p95 / anchored ms | Precise/s | Verified/s | Verified per bar quiet/mid/loud | Ships | nps e/n/h/x/m (* = ships, R = relaxed) | Limits | rho (shipped) | Master lanes |",
          "|---|---|---|---|---|---|---|---|---|---|---|"]
    for r in rows:
        c = {x["d"]: x for x in r["charts"]}
        nps = "/".join(f"{c[d]['nps']:.2f}{'*' if c[d]['ship'] else ''}{'R' if c[d]['relaxed'] else ''}" for d in DIFFS)
        lim = ", ".join(f"{d}: {c[d]['limitReason']}" for d in DIFFS if not c[d]["ship"]) or "-"
        rho = ", ".join(f"{d[:2]} {c[d]['rhoBar']}" for d in DIFFS if c[d]["ship"]) or "-"
        vb = r["candidates"]["verifiedPerBarByLoudness"]
        md.append(f"| {r['title']} | {r['bpmDisplay'] or r['bpm']} | {r['map']['trackedBeatP95Ms']} / {r['map']['anchoredP95Ms']} | "
                  f"{r['candidates']['preciseCandidatesPerS']} | {r['candidates']['verifiedPerS']} | {'/'.join(str(x) for x in vb) if vb else '-'} | "
                  f"{','.join(d[0] for d in r['shipped']) or 'NONE'} | {nps} | {lim} | {rho} | {c['master']['lanes']}K |")
    pj = work / "precision.json"
    if pj.exists():
        pr = json.loads(pj.read_text())
        md += ["", f"## Precision of the note positions on ground truth (within {pr['tolMs']:.0f} ms of a real attack)", "",
               "| Test set | Precise cand/s | Precision % | Recall % | Admitted/s | Precision % | Recall % |", "|---|---|---|---|---|---|---|"]
        for x in pr["sets"]:
            md.append(f"| {x['kind']} {x['song']} | {x['precisePerS']} | {x['precisePrecision']} | {x['preciseRecall']} | {x['admittedPerS']} | {x['admittedPrecision']} | {x['admittedRecall']} |")
        md += ["", "Low-band (kick) label: " + "; ".join(f"{k} {v['precision']} %" for k, v in pr["lowLabel"].items()) + " (labels steer lanes and salience only)."]
    md += ["", "## Map check: 16-beat blocks where >= 50 % of the strong candidates sit 8..30 ms off their tick on one side", ""]
    for r in rows:
        if r["offsetBlocks"]:
            md.append(f"- **{r['id']}**: " + ", ".join(f"beat {b['beat']} ({b['late']} late / {b['early']} early of {b['strong']}, median {b['medianOffMs']} ms)" for b in r["offsetBlocks"]))
    (work / "pack-report.md").write_text("\n".join(md) + "\n")
    for r in rows:
        c = {x["d"]: x for x in r["charts"]}
        print(f"[verify]    {r['id']:<28} verified {r['candidates']['verifiedPerS']}/s  ships {','.join(d[0] for d in r['shipped']) or 'NONE'}  "
              f"nps {'/'.join(str(c[d]['nps']) for d in DIFFS)}  silent-bar notes {sum(x.get('notesInSilentBars', 0) for x in r['charts'])}")
