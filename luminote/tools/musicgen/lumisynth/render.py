"""Render a Score to a stereo mix (pre-mastering)."""
from __future__ import annotations

import time
import zlib

import numpy as np

from . import fx
from .dsp import SR, db, to_stereo


def _prepare_glides(track):
    evs = sorted(track.events, key=lambda e: (e.beat, e.pitch))
    prev = None
    for e in evs:
        if e.p.get("glide") and prev is not None:
            e.p["from"] = prev.pitch
        prev = e
    track.events = evs


def note_seed(score, track, ev, k):
    beat = ev.beat
    loop_len = score.meta.get("loop_len_beats")
    if loop_len:
        beat = beat % loop_len
    key = f"{score.id}|{track.name}|{beat:.5f}|{ev.pitch:.3f}|{k}"
    return zlib.crc32(key.encode())


def render_track(score, track, n_total):
    buf = np.zeros((2, n_total))
    _prepare_glides(track)
    spb = score.spb
    seen = {}
    for ev in track.events:
        key = (round(ev.beat, 5), ev.pitch)
        k = seen.get(key, 0)
        seen[key] = k + 1
        rng = np.random.default_rng(note_seed(score, track, ev, k))
        y = track.inst(ev, spb, rng)
        y = to_stereo(y, ev.p.get("pan", 0.0))
        pos = int(round(score.beat_to_sample(ev.beat)))
        a = max(0, pos)
        b = min(n_total, pos + y.shape[1])
        if b > a:
            buf[:, a:b] += y[:, a - pos:b - pos]
    if track.pan:
        from .dsp import pan_gains
        gl, gr = pan_gains(track.pan)
        buf[0] *= gl
        buf[1] *= gr
    return buf


def active_loudness(buf, gate_db=20.0):
    """K-weighted loudness of a track measured only where it plays
    (400 ms blocks within `gate_db` of the loudest block)."""
    from .master import _kweight_sos
    from scipy import signal as sps
    y = sps.sosfilt(_kweight_sos(), buf, axis=-1)
    blk = int(0.4 * SR)
    n = y.shape[1] // blk
    if n == 0:
        return -70.0
    z = (y[:, : n * blk] ** 2).reshape(2, n, blk).mean(axis=2).sum(axis=0)
    lk = -0.691 + 10 * np.log10(np.maximum(z, 1e-15))
    sel = z[lk > lk.max() - gate_db]
    return float(-0.691 + 10 * np.log10(sel.mean()))


def _comp(x, cfg):
    return fx.compress_rel(x, cfg)


def render(score, verbose=True, stems=False):
    t0 = time.time()
    n = score.length_samples()
    ctx = {"score": score, "n": n}
    groups = {"drums": np.zeros((2, n)), "music": np.zeros((2, n))}
    sends = {k: np.zeros((2, n)) for k in score.returns}
    triggers = score.sc_triggers or sorted({e.beat for t in score.tracks if t.role == "kick" for e in t.events})
    trig_samples = [score.beat_to_sample(b) for b in triggers]
    sc_cache = {}
    levels = {}
    stem_out = {}
    for tr in score.tracks:
        if not tr.events:
            continue
        ts = time.time()
        buf = render_track(score, tr, n)
        for f in tr.fx:
            buf = f(buf, ctx)
        if tr.level is not None:
            tr.measured = active_loudness(buf)
            buf *= db(tr.level - tr.measured + tr.gain_db)
        else:
            buf *= db(tr.gain_db)
        if tr.sidechain:
            key = (tr.sidechain, tr.sc_release)
            if key not in sc_cache:
                sc_cache[key] = fx.sidechain_curve(n, trig_samples, tr.sidechain, tr.sc_release * score.spb)
            buf *= sc_cache[key][None, :]
        groups[tr.group] += buf
        for k, amt in tr.sends.items():
            sends[k] += buf * amt
        rms = float(np.sqrt(np.mean(buf ** 2)) + 1e-12)
        levels[tr.name] = tr.level if tr.level is not None else active_loudness(buf)
        if stems:
            stem_out[tr.name] = buf.astype(np.float32)
        if verbose:
            print(f"    {tr.name:<14} {len(tr.events):5d} ev  {levels[tr.name]:6.1f} LUFS(active)  {time.time() - ts:5.1f}s")
    # returns
    wet_total = np.zeros((2, n))
    for k, cfg in score.returns.items():
        src = sends[k]
        if not np.any(src):
            continue
        c = dict(cfg)
        typ = c.pop("type")
        g = db(c.pop("gain_db", 0.0))
        lvl = c.pop("level", None)
        to = c.pop("to", None)
        if typ == "reverb":
            wet = fx.reverb(src, **c)[:, :n]
        elif typ == "delay":
            beats = c.pop("beats")
            wet = fx.delay(src, beats * score.spb, **c)[:, :n]
        else:
            raise ValueError(typ)
        if lvl is not None:
            wet *= db(lvl - active_loudness(wet))
        wet *= g
        if to:
            for k2, amt in to.items():
                sends[k2] += wet * amt
        wet_total += wet
        levels["ret:" + k] = active_loudness(wet)
    m = score.master
    drums = groups["drums"]
    if m.get("drum_glue"):
        drums = _comp(drums, m["drum_glue"])
    music = groups["music"]
    if m.get("music_glue"):
        music = _comp(music, m["music_glue"])
    mix = drums + music + wet_total
    if verbose:
        print(f"    mix rendered in {time.time() - t0:.1f}s")
    return mix, levels, stem_out
