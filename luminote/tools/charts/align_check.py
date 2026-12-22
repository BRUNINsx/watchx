#!/usr/bin/env python3
"""Audio <-> chart sanity checks on the shipped files (decoded OGG + .lnchart).

    python3 tools/charts/align_check.py [ids…]     # default: every song in index.json

Per song:
  * onset alignment: spectral-flux onsets of the decoded audio vs the note times of every chart;
    for each note the nearest onset within ±40 ms -> mean / median offset, % within 10 ms,
    % of notes with an onset found (a note with no onset nearby = chart off the grid).
  * listen proxies: sample clipping (|x| >= 0.999), longest near-silence (< -50 dBFS RMS, 50 ms blocks)
    before the fade, time from audio start to the first note, audio length vs song.json.
"""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from scipy import signal as sps

ROOT = Path(__file__).resolve().parent.parent.parent
SONGS = ROOT / "game" / "public" / "songs"
SR = 44100
HOP = 128


def decode(path):
    out = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(path), "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(out, dtype=np.float32).reshape(-1, 2).T.astype(np.float64)


def onsets(mono):
    f, t, Z = sps.stft(mono, SR, nperseg=1024, noverlap=1024 - HOP, boundary=None, padded=False)
    mag = np.log1p(100 * np.abs(Z))
    flux = np.maximum(0, np.diff(mag, axis=1)).sum(axis=0)
    flux = np.concatenate([[0], flux])
    # frame centre time; the flux rises when the onset enters the window -> centre of the window
    times = (np.arange(flux.size) * HOP + 512) / SR
    # adaptive threshold: local median + half the local spread (2 s window), so quiet sections count too
    win = int(2.0 * SR / HOP) | 1
    med = sps.medfilt(flux, 31)
    loc = np.sqrt(np.maximum(sps.convolve((flux - med) ** 2, np.ones(win) / win, mode="same"), 1e-12))
    thr = med + 0.5 * loc
    pk, _ = sps.find_peaks(flux, height=thr, distance=int(0.03 * SR / HOP))
    return times[pk], flux[pk]


def check(sid):
    meta = json.loads((SONGS / sid / "song.json").read_text())
    y = decode(SONGS / sid / meta["audio"])
    mono = y.mean(axis=0)
    on_t, _ = onsets(mono)
    # bias of the detector: measure on the kick-free first onset? use the median over all chart notes instead
    res = {"id": sid}
    offs = []
    found = total = 0
    first_note = 1e9
    for ref in meta["charts"]:
        c = json.loads((SONGS / sid / ref["file"]).read_text())
        bpm = c["timing"]["bpms"][0]["bpm"]
        off = c["timing"]["offsetMs"]
        for n in c["notes"]:
            t = (off + n["beat"] * 60000.0 / bpm) / 1000.0
            first_note = min(first_note, t)
            total += 1
            i = np.searchsorted(on_t, t)
            best = None
            for j in (i - 1, i):
                if 0 <= j < on_t.size and (best is None or abs(on_t[j] - t) < abs(best)):
                    best = on_t[j] - t
            if best is not None and abs(best) <= 0.040:
                found += 1
                offs.append(best * 1000)
    offs = np.array(offs)
    res["notes"] = total
    res["onset_found_pct"] = round(100 * found / total, 1)
    res["mean_ms"] = round(float(offs.mean()), 2)
    res["median_ms"] = round(float(np.median(offs)), 2)
    res["within10ms_pct"] = round(float(np.mean(np.abs(offs - np.median(offs)) <= 10) * 100), 1)
    blk = int(0.05 * SR)
    nb = mono.size // blk
    rms = np.sqrt((mono[: nb * blk].reshape(nb, blk) ** 2).mean(axis=1))
    quiet = 20 * np.log10(rms + 1e-12) < -50
    body = quiet[: max(0, nb - int(4.0 / 0.05))]  # ignore the final fade/tail
    run = best_run = 0
    for q in body:
        run = run + 1 if q else 0
        best_run = max(best_run, run)
    res["longest_silence_s"] = round(best_run * 0.05, 2)
    res["clipped_samples"] = int(np.sum(np.abs(y) >= 0.999))
    res["peak_dbfs"] = round(float(20 * np.log10(np.abs(y).max())), 2)
    res["first_note_s"] = round(first_note, 2)
    res["duration_s"] = round(mono.size / SR, 2)
    res["duration_matches_meta"] = abs(mono.size / SR * 1000 - meta["durationMs"]) < 30
    return res


def main(argv):
    ids = argv or json.loads((SONGS / "index.json").read_text())["songs"]
    bad = False
    for sid in ids:
        r = check(sid)
        print(json.dumps(r, ensure_ascii=False))
        if r["clipped_samples"] or r["longest_silence_s"] > 2.0 or r["first_note_s"] > 4.0 or not r["duration_matches_meta"]:
            bad = True
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main(sys.argv[1:])
