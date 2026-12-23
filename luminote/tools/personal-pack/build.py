#!/usr/bin/env python3
"""NoteX personal pack builder.

Turns a folder of audio files the player owns into a bundled, fully charted song pack that the game
loads from `game/public/songs-personal/` (merged into "Minhas músicas", category "personal").
The pack folder is git-ignored: it is for the player's own device/APK and is never committed.

    python3 -m venv /tmp/pp-venv && /tmp/pp-venv/bin/pip install -r tools/personal-pack/requirements.txt
    /tmp/pp-venv/bin/python -I tools/personal-pack/build.py <audio-folder> [options]

Options:
    --out DIR         pack folder (default: game/public/songs-personal)
    --work DIR        intermediate files: decoded audio, analysis cache, reports (default: $TMPDIR/notex-pack)
    --meta FILE       optional JSON {"<file name>": {id,title,artist,genre,scene,tags,description,master6,
                      settings: {barPhase, attackShiftMs, rubato}}} (settings: see analysis.analyze)
    --only ID ...     process only these song ids (the index always lists every built song)
    --steps LIST      comma list of transcode,analyze,chart,cover,index,verify (default: all)
    --jobs N          parallel workers for transcode/analysis (default: 3)
    --quality Q       Vorbis quality (default 4.0)
    --clicks ID ...   also render <work>/<id>/clicks-master.wav (music + a click on every master note)

Steps (per song):
  transcode  ffmpeg: trim leading/trailing digital silence > 1 s (sample-exact: resample first, then cut),
             two-pass loudness to -14 LUFS integrated (true peak <= -1 dBTP), OGG Vorbis 44.1 kHz stereo;
             the OGG is checked against the source (length to the sample, cross-correlation lag 0 near
             the start and near the end).
  analyze    attack candidates (band spectral flux, strict peak picking, per-band latency calibrated on the
             official songs' exact times; each with a body-anchored time t_body, the rise of the sound's
             low/mid body), madmom RNN+DBN beats (librosa fallback), beats refined on the 2.9 ms full-band
             envelope, tempo octave (80-190 BPM), a continuous timing map fitted to the body-anchored attacks
             next to the grid (attack classes normalized against the kick/snare attacks; refined beats only
             where attacks are sparse; bar-line knots only where a block's residual is significant, kept only
             when they lower the local p90 by >= 1 ms and a block needs them; spans of clear pulse the map
             misses get knots too; edits = phase steps confirmed on the attacks, half-beat steps decided by the
             beat activation and checked on the kick/snare attacks, placed by a +-16-beat scan, plus a phase
             guard on the activation; short tempo stretches that hide a phase step become edits; rubato songs:
             a smoothing spline with a vertex per beat, no edits), bar phase by downbeat vote; the map must
             pass a guard or the song fails (analysis-failed.json). Harmonic onsets with sustain, loudness per beat,
             preview window. Per-song attackShiftMs moves every measured time (map and notes together).
  chart      5 difficulties (easy..master; master on 6 lanes for fast/dense songs): a note only on a precise
             attack candidate, on a clean tick (1/1..1/12) when one is within +-8 ms, else on the exact
             attack (fractional beat); no notes in silent bars,
             chords only on strong attacks, holds from the note's own sustain; density aims just above the
             official floor and stays at the music's natural density when the attacks run out
             (DENSITY-LIMITED, never filled); ladder >= 1.15 x; validated by tools/charts/validate.mjs.
  cover      1024x1024 WebP from a NoteX scene + title typography (tools/personal-pack/covers.mjs).
  index      song.json per song + index.json.
  verify     builder-side consistency report (alignment, map fit, candidates, notes vs candidates, density,
             ladder, holds) -> <work>/pack-report.md and report.json. Not independent sync evidence.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unicodedata
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))  # sibling modules (this script runs with python -I)
ROOT = HERE.parent.parent  # luminote/
GAME = ROOT / "game"
DEFAULT_OUT = GAME / "public" / "songs-personal"

AUDIO_EXT = {".mp3", ".m4a", ".aac", ".ogg", ".oga", ".opus", ".wav", ".flac", ".webm"}
GENRES = ["anime-op", "anime-ed", "jpop", "vocaloid", "pop", "pop-br", "rock", "electronic", "edm", "instrumental", "orchestral"]
STEPS = ["transcode", "analyze", "chart", "cover", "index", "verify"]

PERSONAL_LICENSE = {
    "type": "personal",
    "verified": True,
    "holder": "Arquivo pessoal do usuário",
    "terms": "Uso pessoal neste aparelho; não é exportado nem redistribuído.",
}

# scene -> palette (primary, secondary, accent)
SCENE_PALETTE = {
    "neon-city": ("#FF4FA3", "#3CF2FF", "#FFC46B"),
    "cyber-grid": ("#3CF2FF", "#8B5CFF", "#B6FF3C"),
    "cosmos": ("#8B5CFF", "#2EE6C8", "#FFD36B"),
    "aurora-peaks": ("#5CE1FF", "#B46CFF", "#FFC46B"),
    "fuji-dawn": ("#FF5A4F", "#FFB347", "#5CC8FF"),
    "sahara-dusk": ("#FF8A3C", "#FFD166", "#7A5CFF"),
    "aurora-fjord": ("#5CFFB8", "#B46CFF", "#FF9ED8"),
    "rio-bay": ("#FFC93C", "#21D4A6", "#FF5E7E"),
    "alpine-lake": ("#7FD1FF", "#B8F0FF", "#FFB86B"),
    "aegean-coast": ("#3CE0FF", "#FF7AD9", "#FFF36B"),
    "savanna-sunset": ("#FFB13C", "#E0523C", "#7FD1FF"),
    "amazon-mist": ("#5CFF9D", "#2EB8A0", "#FFD36B"),
}
GENRE_SCENE = {"anime-op": "fuji-dawn", "anime-ed": "aurora-fjord", "jpop": "neon-city", "vocaloid": "cyber-grid", "pop": "aegean-coast",
               "pop-br": "rio-bay", "rock": "sahara-dusk", "electronic": "cyber-grid", "edm": "cyber-grid", "instrumental": "savanna-sunset",
               "orchestral": "alpine-lake"}


# ---------------------------------------------------------------------------- metadata

NOISE = [r"mp3_?\d+k", r"official\s*(music\s*)?video", r"music\s*video", r"official\s*audio", r"audio\s*track", r"\baudio\b",
         r"lyrics?(\s*eng\s*trans)?", r"\bamv\b", r"\bfull\b", r"\bhd\b", r"\bhq\b", r"\b4k\b", r"\bmv\b", r"soundtrack"]


def clean_name(stem: str) -> tuple[str, str]:
    """('Artist', 'Title') guessed from a file name like '1a2b3c4d-Artist_-_Title_Official_VideoMP3_320K'."""
    s = re.sub(r"^[0-9a-f]{8}-", "", stem)
    for pat in NOISE:
        s = re.sub(pat, " ", s, flags=re.I)
    s = s.replace("_", " ")
    s = re.sub(r"\s+", " ", s).strip(" -_.")
    if " - " in s:
        a, t = s.split(" - ", 1)
        return a.strip(), t.strip()
    return "", s


def slugify(s: str) -> str:
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode()
    s = re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")
    return s[:48].strip("-") or "musica"


def song_entries(src_dir: Path, overrides: dict) -> list[dict]:
    from audio import probe_tags

    files = sorted(p for p in src_dir.iterdir() if p.is_file() and p.suffix.lower() in AUDIO_EXT)
    out, taken = [], set()
    for f in files:
        ov = overrides.get(f.name) or overrides.get(f.stem) or {}
        tags = probe_tags(f)
        fa, ft = clean_name(f.stem)
        title = ov.get("title") or tags["title"] or ft
        artist = ov.get("artist") or tags["artist"] or fa or "Artista desconhecido"
        sid = ov.get("id") or slugify(title)
        base, k = sid, 2
        while sid in taken:
            sid = f"{base}-{k}"
            k += 1
        taken.add(sid)
        genre = ov.get("genre") if ov.get("genre") in GENRES else "pop"
        scene = ov.get("scene") or GENRE_SCENE[genre]
        out.append({"id": sid, "src": str(f), "title": title, "artist": artist, "genre": genre, "scene": scene,
                    "tags": ov.get("tags", []), "description": ov.get("description"), "master6": ov.get("master6"),
                    "settings": ov.get("settings", {})})
    return out


# ---------------------------------------------------------------------------- steps


def step_transcode(e: dict, work: Path, quality: float) -> dict:
    import audio

    wd = work / e["id"]
    wd.mkdir(parents=True, exist_ok=True)
    ogg = wd / "audio.ogg"
    rep = audio.transcode(Path(e["src"]), ogg, quality=quality)
    loud = audio.measure_loudness(ogg)
    head = 0.0
    for _ in range(4):
        if loud["tp"] <= -1.0:
            break
        # inter-sample / encoder overshoot: same loudness, limiter with more headroom
        head += loud["tp"] + 1.0 + 0.3
        rep = audio.transcode(Path(e["src"]), ogg, quality=quality, extra_headroom_db=head)
        loud = audio.measure_loudness(ogg)
    al = audio.check_alignment(Path(e["src"]), ogg, rep["trimStartS"], rep["trimEndS"])
    rep.update({"lagMs": al["lagMs"], "lags": al["lags"], "oggSamples": al["oggSamples"]})
    if not al["ok"]:  # the OGG must be the trimmed source, sample for sample in length and position
        raise RuntimeError(f"{e['id']}: alignment check failed {al}")
    rep.update({"outLufs": loud["lufs"], "outTp": loud["tp"], "bytes": ogg.stat().st_size})
    (wd / "transcode.json").write_text(json.dumps(rep, indent=1))
    return rep


def step_analyze(e: dict, work: Path) -> dict:
    import analysis

    wd = work / e["id"]
    res = analysis.analyze(wd / "audio.ogg", wd, e.get("settings"))
    return res


def run_parallel(fn, items, jobs, *args):
    if jobs <= 1:
        return [fn(it, *args) for it in items]
    with ProcessPoolExecutor(max_workers=jobs) as ex:
        futs = [ex.submit(fn, it, *args) for it in items]
        return [f.result() for f in futs]


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("src", type=Path)
    ap.add_argument("--out", type=Path, default=DEFAULT_OUT)
    ap.add_argument("--work", type=Path, default=Path(tempfile.gettempdir()) / "notex-pack")
    ap.add_argument("--meta", type=Path)
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--steps", default=",".join(STEPS))
    ap.add_argument("--jobs", type=int, default=3)
    ap.add_argument("--quality", type=float, default=4.0)
    ap.add_argument("--clicks", nargs="*", default=[])
    a = ap.parse_args(argv)
    steps = [s.strip() for s in a.steps.split(",") if s.strip()]
    for s in steps:
        if s not in STEPS:
            ap.error(f"unknown step {s}")
    overrides = json.loads(a.meta.read_text()) if a.meta else {}
    entries = song_entries(a.src, overrides)
    if not entries:
        print("no audio files found", file=sys.stderr)
        return 1
    a.work.mkdir(parents=True, exist_ok=True)
    (a.work / "entries.json").write_text(json.dumps(entries, indent=1, ensure_ascii=False))
    todo = [e for e in entries if not a.only or e["id"] in a.only]

    if "transcode" in steps:
        for e, r in zip(todo, run_parallel(step_transcode, todo, a.jobs, a.work, a.quality)):
            print(f"[transcode] {e['id']:<28} {r['bytes'] / 1e6:5.2f} MB  {r['outLufs']:6.2f} LUFS  TP {r['outTp']:5.2f}  "
                  f"trim {r['trimStartS']:.2f}-{r['trimEndS']:.2f}s  lag {r['lagMs']:.2f} ms  ({r['mode']})")
    if "analyze" in steps:
        for e, r in zip(todo, run_parallel(step_analyze, todo, a.jobs, a.work)):
            print(f"[analyze]   {e['id']:<28} bpm {r['bpm']:<8} points {len(r['timing']['bpms']):<3} offset {r['timing']['offsetMs']:8.1f} ms  "
                  f"beats p95 {r['fit']['p95Ms']} ms (anchored {r['fit']['p95AnchoredMs']})  edits {len(r['fit']['edits'])}  ({r['tracker']})")
    if "chart" in steps:
        import charter

        for e in todo:
            r = charter.build_song(e, a.work, a.out)
            print(f"[chart]     {e['id']:<28} " + "  ".join(f"{c['difficulty'][:2]} {c['lanes']}K {c['noteCount']:4d}n {c['stars']:4.1f}*" for c in r["charts"]))
    if "cover" in steps:
        ids = [e["id"] for e in todo]
        subprocess.run(["node", str(HERE / "covers.mjs"), str(a.out), *ids], check=True)
    if "index" in steps:
        import charter

        charter.write_index(a.out, entries)
    if "verify" in steps:
        import verify

        verify.report(entries, a.work, a.out, clicks=a.clicks)
    return 0


if __name__ == "__main__":
    sys.exit(main())
