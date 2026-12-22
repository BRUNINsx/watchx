#!/usr/bin/env python3
"""Measures the onset detector latency (onsets.LAT) on the official NoteX songs, whose note times are
sample-exact (synthesized by tools/musicgen). Prints the median (detected onset - note time) per song.

    <venv>/bin/python -I tools/personal-pack/calibrate.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import numpy as np  # noqa: E402

import audio  # noqa: E402
import onsets  # noqa: E402

SONGS = HERE.parent.parent / "game" / "public" / "songs"


def main() -> None:
    onsets.LAT = 0.0
    allv = []
    for sid in json.loads((SONGS / "index.json").read_text())["songs"]:
        meta = json.loads((SONGS / sid / "song.json").read_text())
        y = audio.decode(SONGS / sid / meta["audio"], channels=1)[0]
        env = onsets.envelopes(y)
        t_on, _ = onsets.pick(env["all"])
        c = json.loads((SONGS / sid / meta["charts"][-1]["file"]).read_text())
        bpm = c["timing"]["bpms"][0]["bpm"]
        t = np.array([(c["timing"]["offsetMs"] + n["beat"] * 60000.0 / bpm) / 1000 for n in c["notes"]])
        d = onsets.nearest(t_on, t)
        d = d[np.abs(d) < 0.03] * 1000
        allv.append(d)
        print(f"{sid:<18} n={d.size:4d}  median {np.median(d):6.2f} ms  mean {d.mean():6.2f}  p90|d| {np.percentile(np.abs(d), 90):5.1f}")
    a = np.concatenate(allv)
    print(f"ALL median {np.median(a):.2f} ms  mean {a.mean():.2f} ms")


if __name__ == "__main__":
    main()
