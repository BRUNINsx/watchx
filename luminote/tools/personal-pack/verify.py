"""Builder-side sanity report of the personal pack, plus click-track renders.

These numbers check the builder against its own intermediate data (alignment of the OGG to the source,
fit of the timing map to the builder's tracked beats and strong attacks, verified-attack density, which
difficulties ship, ladder, density vs loudness, holds). They are consistency checks, not independent
evidence that the charts are in sync: judge that by ear (clicks-<difficulty>.wav) or with an independent
audit. "Notes on a candidate" is 100 % by construction (every note is made from one) and says nothing about
sync. The precision of the note-position classes on ground truth comes from calibrate.py --precision
(--json <work>/precision.json), shown when that file exists. The public-detector checks use the same three
public detectors of audit.py that the charter's consensus confirmation uses, so they are not independent either.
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


def public_checks(t: np.ndarray, pub: dict) -> dict:
    """Notes (s) vs the public onset detectors (charter.public_onsets; sign = note - onset, as the audit): share
    confirmed by >= CONFIRM_MIN of them within CONFIRM_S (100 % by construction), per-detector signed median of the
    errors within 15 ms, and median |error| to the consensus onset (>= 2 detectors within 10 ms, median time)."""
    from charter import CONFIRM_MIN, PUBLIC, confirmations

    out = {"confirmedShare": round(float(np.mean(confirmations(pub, t) >= CONFIRM_MIN)) * 100, 2) if t.size else None, "signedMedianMs": {}}
    near = {m: -O.nearest(pub[m], t) for m in PUBLIC}
    for m in PUBLIC:
        e = near[m][np.abs(near[m]) <= 0.015]
        out["signedMedianMs"][m] = round(float(np.median(e)) * 1000, 2) if e.size else None
    E = np.stack([near[m] for m in PUBLIC])
    ok = np.abs(E) <= 0.010
    cons = np.array([np.median(E[ok[:, i], i]) if ok[:, i].sum() >= 2 else np.nan for i in range(t.size)])
    v = np.abs(cons[np.isfinite(cons)])
    out["consensusMedianAbsMs"] = round(float(np.median(v)) * 1000, 2) if v.size else None
    return out


def note_checks(chart: dict, ev: dict, an: dict, gated_bars: list[int], pub: dict | None = None) -> dict:
    """Notes vs the candidates they were made from (by construction), vs silent bars and vs the public detectors."""
    from charter import note_times

    ns = note_times(chart)
    t = np.array([x["t"] for x in ns]) / 1000
    prec = ev["cand_src"] <= 2
    d = np.abs(O.nearest(ev["cand_t"][prec], t)) * 1000 if prec.any() else np.full(t.size, np.inf)
    if "cand_t_body" in ev:
        db = np.abs(O.nearest(np.sort(ev["cand_t_body"][prec]), t)) * 1000 if prec.any() else d
        d = np.minimum(d, db)
    bpb = an["beatsPerBar"]
    bars = np.array([int(n["beat"] // bpb) for n in chart["notes"]])
    out = {"onCandidateByConstruction": round(float(np.mean(d <= SNAP_MS + 0.5)) * 100, 2), "candidateDistMsP95": round(float(np.percentile(d, 95)), 2),
           "notesInSilentBars": int(np.isin(bars, gated_bars).sum())}
    if pub is not None:
        out["public"] = public_checks(np.unique(t), pub)
    return out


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
        from charter import public_onsets

        pub = public_onsets(work / sid) if listed else None
        fit = an["fit"]
        blocks = fit.get("blocks", [])
        cs = []
        prev = None
        for d in DIFFS:
            info = st["charts"][d]
            row = {"d": d, "ship": d in listed, "lanes": info["lanes"], "nps": info["nps"], "floor": PERSONAL_FLOOR[d], "stars": info["stars"],
                   "limitReason": None if d in listed else info.get("limitReason"), "relaxed": info.get("relaxed", False),
                   "rhoBar": info.get("rhoBar"), "rho8": info.get("rho8"), "chordShare": info["chordShare"], "holds": info["holds"],
                   "onTick": info["onTick"], "exactAttack": info["exactAttack"], "ladder": None,
                   "rhoSection": info.get("rhoSection"), "rawRhoSection": info.get("rawRhoSection"),
                   "filterDropsNotes": info.get("filterDropsNotes"), "unfilteredNotes": info.get("unfilteredNotes"),
                   "easyFallback": info.get("easyFallback", False), "belowFloor": info.get("belowFloor", False),
                   "densityInverseReason": info.get("densityInverseReason")}
            if d in listed:
                chart = json.loads((sd / listed[d]["file"]).read_text())
                row.update(note_checks(chart, ev, an, st["slots"]["gatedBars"], pub))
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
                                                  "gatedQuietAttacks", "strongOff8to30Share", "tickedSlots", "verifiedPerBarByLoudness",
                                                  "classMix", "movedAdmitted", "unconfirmedAttacks", "unconfirmedPerS", "slotsBeforeConfirmPerS",
                                                  "rawCandidateRhoSection")},
            "offsetBlocks": sl["offsetBlocks"], "silentBars": len(sl["gatedBars"]),
            "charts": cs,
        })
        if clicks and sid in clicks and listed:
            top = [d for d in DIFFS if d in listed][-1]
            render_clicks(sd, json.loads((sd / listed[top]["file"]).read_text()), work / sid / f"clicks-{top}.wav")
    (work / "report.json").write_text(json.dumps(rows, indent=1, ensure_ascii=False))
    md = ["# NoteX personal pack — builder report", "",
          "Builder-side consistency checks, not independent sync evidence. Every note is a verified attack: a candidate of the round-3",
          "classes (onsets.admit_r3) at its body-anchored time (onsets.body_times), loud enough after the attack (per-note gate), and",
          "confirmed by >= 2 of the 3 public onset detectors of audit.py within 12 ms of the note time (charter.CONFIRM_*; a note that",
          "fails is dropped, never moved). The round-4 class split (onsets.admit_class) is reported per chart and in the precision tables.",
          "A difficulty ships (is listed in song.json) only when its density meets the personal-pack floor of validate.mjs",
          f"({', '.join(f'{d} {PERSONAL_FLOOR[d]}' for d in DIFFS)} notes/s) with verified attacks; the ladder (>= 1.15 x) holds among the shipped ones.",
          "Limit of a chart that does not ship: 'verified attacks' (fewer verified positions per second than the floor) or 'spacing rules'.",
          "R = built with the below-floor fallback (salience filters waived; one grid step finer in beats: easy 1/2, normal and hard 1/4; the ms gaps stay).",
          "< = easy below its floor, shipped at its real density so that every song stays playable;",
          "I = density against loudness (rho < charter.RHO_MIN) listed in settings.densityInverseOk.",
          "rho = Spearman of notes per 16-beat section vs the section's loudness, as the audit's G5 (density follows loudness when >= 0);",
          "raw rho = the same for all the song's attack candidates. Dropped = notes of the same chart built without the confirmation",
          "that it would drop. Public = signed median (note - onset, ms) of O1/O2/O3 and median |error| to their consensus.", "",
          "| Song | BPM | Map p95 / anchored ms | Verified/s (before confirmation) | Classes body/weakbody/hf/weakhf/moved | Ships | nps e/n/h/x/m (* = ships, R = relaxed) | Limits | rho (shipped) / raw | Dropped by confirmation (shipped) | Public signed O1/O2/O3, consensus |e| (top shipped) | Master lanes |",
          "|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for r in rows:
        c = {x["d"]: x for x in r["charts"]}
        nps = "/".join(f"{c[d]['nps']:.2f}{'*' if c[d]['ship'] else ''}{'R' if c[d]['relaxed'] else ''}"
                       f"{'<' if c[d]['belowFloor'] else ''}{'I' if c[d]['densityInverseReason'] else ''}" for d in DIFFS)
        lim = ", ".join(f"{d}: {c[d]['limitReason']}" for d in DIFFS if not c[d]["ship"]) or "-"
        rho = ", ".join(f"{d[:2]} {c[d]['rhoSection']}" for d in DIFFS if c[d]["ship"]) or "-"
        cm = r["candidates"].get("classMix") or {}
        cls = "/".join(str(cm.get(k, 0)) for k in ("body", "weakbody", "hf", "weakhf", "moved"))
        drops = ", ".join(f"{d[:2]} {c[d]['filterDropsNotes']}/{c[d]['unfilteredNotes']}" for d in DIFFS if c[d]["ship"] and c[d].get("unfilteredNotes")) or "-"
        top = [d for d in DIFFS if c[d]["ship"]]
        pb = c[top[-1]].get("public") if top else None
        pubs = (f"{'/'.join(str(v) for v in pb['signedMedianMs'].values())}, {pb['consensusMedianAbsMs']}" if pb else "-")
        md.append(f"| {r['title']} | {r['bpmDisplay'] or r['bpm']} | {r['map']['trackedBeatP95Ms']} / {r['map']['anchoredP95Ms']} | "
                  f"{r['candidates']['verifiedSlotsPerS']} ({r['candidates'].get('slotsBeforeConfirmPerS')}) | {cls} | "
                  f"{','.join(d[0] for d in r['shipped']) or 'NONE'} | {nps} | {lim} | {rho} / {r['candidates'].get('rawCandidateRhoSection')} | {drops} | {pubs} | {c['master']['lanes']}K |")
    pj = work / "precision.json"
    if pj.exists():
        pr = json.loads(pj.read_text())
        md += ["", f"## Precision of the note positions on ground truth (within {pr['tolMs']:.0f} ms of a real attack)", "",
               "| Test set | Precise cand/s | Precision % | Recall % | Admitted/s | Precision % | Recall % |", "|---|---|---|---|---|---|---|"]
        for x in pr["sets"]:
            md.append(f"| {x['kind']} {x['song']} | {x['precisePerS']} | {x['precisePrecision']} | {x['preciseRecall']} | {x['admittedPerS']} | {x['admittedPrecision']} | {x['admittedRecall']} |")
        md += ["", "Low-band (kick) label: " + "; ".join(f"{k} {v['precision']} %" for k, v in pr["lowLabel"].items()) + " (labels steer lanes and salience only)."]
        r4 = pr.get("round4")
        if r4:
            md += ["", "### Round-4 classes, confirmed by the public consensus (precision %, n, lowest test set with >= 10)", "",
                   "| Class | Precision % | n | Lowest set | Lowest set without the pick-lead sets |", "|---|---|---|---|---|"]
            for k, v in r4["classes"].items():
                md.append(f"| {k} | {v['precision']} | {v['n']} | {v['minSet']} | {v['minSetNoPick']} |")
            md += ["", "| Test set | Body recall at t / t_body % | Moved (true at t_body / at t) | Admitted/s | Precision % | Confirmed/s | Precision % |",
                   "|---|---|---|---|---|---|---|"]
            for x in r4["sets"]:
                md.append(f"| {x['kind']} {x['song']} | {x.get('bodyRecallT', '-')} / {x.get('bodyRecallTBody', '-')} | {x['moved']} ({x['movedTrueAtTBody']} / {x['movedTrueAtT']}) | "
                          f"{x['admittedPerS']} | {x['admittedPrecision']} | {x['confirmedPerS']} | {x['confirmedPrecision']} |")
    md += ["", "## Map check: 16-beat blocks where >= 50 % of the strong candidates sit 8..30 ms off their tick on one side", ""]
    for r in rows:
        if r["offsetBlocks"]:
            md.append(f"- **{r['id']}**: " + ", ".join(f"beat {b['beat']} ({b['late']} late / {b['early']} early of {b['strong']}, median {b['medianOffMs']} ms)" for b in r["offsetBlocks"]))
    (work / "pack-report.md").write_text("\n".join(md) + "\n")
    for r in rows:
        c = {x["d"]: x for x in r["charts"]}
        print(f"[verify]    {r['id']:<28} verified {r['candidates']['verifiedPerS']}/s  ships {','.join(d[0] for d in r['shipped']) or 'NONE'}  "
              f"nps {'/'.join(str(c[d]['nps']) for d in DIFFS)}  silent-bar notes {sum(x.get('notesInSilentBars', 0) for x in r['charts'])}")
