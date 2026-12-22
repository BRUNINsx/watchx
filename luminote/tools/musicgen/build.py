#!/usr/bin/env python3
"""NoteX Sound Lab — build pipeline.

    python3 build.py                 # all songs + menu theme
    python3 build.py yozakura-signal # one id (or several)

For each song: compose -> render -> master -> WAV (.build/) -> OGG (public/songs/<id>/audio.ogg)
-> decode back -> verify loudness / true peak / beat alignment -> write .build/<id>/events.json
(note events used by tools/charts/generate.py) and .build/<id>/report.json.
"""
from __future__ import annotations

import json
import math
import sys
import time
from pathlib import Path

import numpy as np
from scipy import signal as sps

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from lumisynth import analysis, master as M  # noqa: E402
from lumisynth.dsp import SR  # noqa: E402
from lumisynth.render import render  # noqa: E402
import songs  # noqa: E402

ROOT = HERE.parent.parent  # luminote/
PUBLIC = ROOT / "game" / "public" / "songs"
BUILD = HERE / ".build"
ARTIST = "NoteX Sound Lab"
TP_LIMIT = -1.0


def band_report(x):
    """Energy share (%) per band of the mono sum + per-band level in dB."""
    m = x.mean(axis=0)
    f, p = sps.welch(m, SR, nperseg=8192)
    bands = {"sub<60": (20, 60), "bass60-150": (60, 150), "lowmid150-500": (150, 500), "mid500-2k": (500, 2000),
             "himid2k-6k": (2000, 6000), "air6k+": (6000, 20000)}
    tot = p[(f >= 20) & (f < 20000)].sum()
    return {k: round(100 * p[(f >= a) & (f < b)].sum() / tot, 1) for k, (a, b) in bands.items()}


def section_loudness(score, y):
    out = []
    for s in score.sections:
        a = int(score.beat_to_sample(s.bar0 * 4))
        b = int(score.beat_to_sample(s.bar1 * 4))
        out.append({"name": s.name, "bars": [s.bar0, s.bar1], "lufs": round(M.loudness(y[:, a:b]), 1)})
    return out


def export_events(score, path):
    tracks = []
    for t in score.tracks:
        evs = [{"beat": round(e.beat, 5), "dur": round(e.dur, 5), "pitch": float(e.pitch), "vel": round(e.vel, 3),
                **({"n": len(e.p["notes"])} if "notes" in e.p else {})} for e in sorted(t.events, key=lambda e: e.beat)]
        tracks.append({"name": t.name, "role": t.role, "chart": t.chart, "events": evs})
    data = {
        "id": score.id, "bpm": score.bpm, "offsetMs": score.offset_ms, "bars": score.bars,
        "sections": [{"name": s.name, "kind": s.kind, "bar0": s.bar0, "bar1": s.bar1, "energy": s.energy}
                     for s in score.sections],
        "tracks": tracks,
    }
    path.write_text(json.dumps(data))


def kick_template(score):
    for t in score.tracks:
        if t.role == "kick":
            return t.inst.template(), [score.beat_to_sample(e.beat) for e in t.events]
    return None, []


def verify(score, wav_y, ogg_path, kick_tpl, kick_pos):
    dec = analysis.decode(ogg_path)
    lag = analysis.alignment_lag(wav_y, dec, seconds=6.0)
    ff = analysis.ffmpeg_loudness(ogg_path)
    rep = {"decoded_samples": int(dec.shape[1]), "wav_samples": int(wav_y.shape[1]),
           "xcorr_lag_samples": lag, "ogg_lufs": ff["lufs"], "ogg_tp": ff["tp"], "ogg_lra": ff["lra"],
           "dc": [float(dec[0].mean()), float(dec[1].mean())]}
    if kick_tpl is not None and kick_pos:
        # downbeats only (bar starts) that carry a kick
        spbar = score.spb * 4 * SR
        down = [p for p in kick_pos if abs(((p - score.offset_samples) / spbar) - round((p - score.offset_samples) / spbar)) < 1e-6]
        a, b, ea, eb = analysis.beat_alignment(dec, kick_tpl, down)
        rep["downbeat_align_matched"] = a
        rep["downbeat_align_onset"] = b
    return rep, dec


def click_check(y):
    """Click detector: a discontinuity shows up as an isolated spike above
    10 kHz. Count 5 ms blocks whose HF crest factor is > 12 and peak above
    -50 dBFS (hat/snare onsets stay well below that crest)."""
    m = y.mean(axis=0)
    h = sps.sosfilt(sps.butter(4, 10000, "highpass", fs=SR, output="sos"), m)
    blk = int(0.005 * SR)
    n = h.shape[0] // blk
    z = h[: n * blk].reshape(n, blk)
    pk = np.abs(z).max(axis=1)
    rms = np.sqrt((z ** 2).mean(axis=1)) + 1e-12
    bad = (pk / rms > 12) & (pk > 10 ** (-50 / 20))
    return {"suspect_blocks": int(bad.sum()), "first_s": [round(i * blk / SR, 3) for i in np.nonzero(bad)[0][:5]]}


def build_song(sid):
    t0 = time.time()
    mod = songs.load(sid)
    score = mod.compose()
    meta = mod.META
    print(f"== {sid}: {score.bars} bars @ {score.bpm} BPM, offset {score.offset_ms:.1f} ms")
    bdir = BUILD / sid
    bdir.mkdir(parents=True, exist_ok=True)
    export_events(score, bdir / "events.json")
    is_loop = score.loop is not None
    mix, levels, _ = render(score)
    m = score.master
    target = m.get("target_lufs", -14.0)
    ceiling = m.get("ceiling_db", -1.6)
    for attempt in range(8):
        y, st = M.master(mix, target, ceiling, glue=m.get("glue"), tilt=m.get("tilt"), verbose=False)
        if is_loop:
            fs, ls, le, fe = score.loop
            a = int(round(score.beat_to_sample(fs)))
            b = int(round(score.beat_to_sample(fe)))
            y = y[:, a:b].copy()
        else:
            end = int(round(score.beat_to_sample(score.total_beats) + score.tail_s * SR))
            y = y[:, :end]
            M.apply_fade(y, y.shape[1] - int(score.fade_s * SR), int(score.fade_s * SR))
            nz = int(0.002 * SR)
            y[:, :nz] *= np.linspace(0, 1, nz)[None, :]
        wav = bdir / "master.wav"
        analysis.write_wav(wav, y)
        if is_loop:
            out = PUBLIC / "menu" / "theme.ogg"
        else:
            out = PUBLIC / sid / "audio.ogg"
        out.parent.mkdir(parents=True, exist_ok=True)
        analysis.encode_ogg(wav, out, meta.get("ogg_q", 5.0), title=meta["title"], artist=ARTIST)
        tpl, kpos = kick_template(score)
        if is_loop:
            kpos = [p - score.beat_to_sample(score.loop[0]) for p in kpos]
            kpos = [p for p in kpos if 0 < p < y.shape[1] - SR]
        rep, dec = verify(score, y, out, tpl, kpos)
        if rep["ogg_tp"] is not None and rep["ogg_tp"] > TP_LIMIT - 0.15 and attempt < 7:
            ceiling -= (rep["ogg_tp"] - TP_LIMIT) + 0.3
            print(f"    true peak {rep['ogg_tp']:.2f} dBTP after encoding -> ceiling {ceiling:.2f}, retry")
            continue
        break
    size = out.stat().st_size
    br, dur = analysis.probe_bitrate(out)
    report = {
        "id": sid, "bpm": score.bpm, "offsetMs": round(score.offset_ms, 3), "bars": score.bars,
        "durationMs": int(round(dec.shape[1] / SR * 1000)) if not is_loop else int(round(y.shape[1] / SR * 1000)),
        "master": {k: round(v, 2) for k, v in st.items()}, "ceiling_db": round(ceiling, 2),
        "file": str(out.relative_to(ROOT)), "bytes": size, "kbps": round(br / 1000, 1),
        "bands_pct": band_report(y), "sections": section_loudness(score, y) if not is_loop else [],
        "clicks": click_check(dec), "levels": {k: round(v, 1) for k, v in levels.items()},
        **rep,
    }
    if is_loop:
        fs, ls, le, fe = score.loop
        base = score.beat_to_ms(fs)
        report["loopStartMs"] = round(score.beat_to_ms(ls) - base, 3)
        report["loopEndMs"] = round(score.beat_to_ms(le) - base, 3)
        # the file starts on a downbeat (beat fs), so beat 0 of the file grid is at 0 ms
        report["offsetMs"] = round((score.beat_to_ms(fs) - base) % (score.spb * 4000), 3)
        # seam: compare the jump at the loop point with typical sample jumps
        a = int(round(report["loopStartMs"] * SR / 1000))
        b = int(round(report["loopEndMs"] * SR / 1000))
        seam = np.abs(dec[:, a] - dec[:, b - 1]).max() if b <= dec.shape[1] else None
        typ = np.percentile(np.abs(np.diff(dec, axis=1)), 99.9)
        report["seam_jump"] = float(seam) if seam is not None else None
        report["typical_jump_p999"] = float(typ)
        # waveform continuity of the decoded loop: the end must continue into the loop start
        n = 4096
        if b <= dec.shape[1]:
            report["seam_corr"] = float(np.corrcoef(dec[0, b - n:b], y[0, b - n:b])[0, 1])
    else:
        pv = meta.get("preview_bar", 0)
        report["previewStartMs"] = int(round(score.beat_to_ms(pv * 4)))
    report["build_s"] = round(time.time() - t0, 1)
    (bdir / "report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False))
    print(json.dumps({k: report[k] for k in report if k not in ("levels",)}, indent=1, ensure_ascii=False))
    return report


def main(argv):
    ids = argv or songs.SONG_IDS + [songs.MENU_ID]
    for sid in ids:
        build_song(sid)


if __name__ == "__main__":
    main(sys.argv[1:])
