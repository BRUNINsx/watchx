"""Instrument voices. Each instrument renders ONE event to a mono (n,) or
stereo (2, n) array starting exactly at the event's onset (sample 0 = the
musical attack, so the grid stays exact).

Call signature: inst(ev, spb, rng) where spb = seconds per beat.
"""
from __future__ import annotations

import math

import numpy as np

from . import dsp
from .dsp import SR, adsr, fade_edges, filt, midi_hz, perc_env, sos_bp, sos_hp, sos_lp, sos_peak, svf


def _n(sec):
    return max(1, int(round(sec * SR)))


# ---------------------------------------------------------------------------
# Drums
# ---------------------------------------------------------------------------

class Kick:
    def __init__(self, f_start=170.0, f_end=52.0, pitch_tau=0.032, hold=0.04, decay=0.22, length=0.55,
                 click=0.5, click_hz=3500.0, drive=1.6, sub=0.0, tone_lp=None):
        self.__dict__.update(locals())
        del self.__dict__["self"]
        self._cache = {}

    def template(self):
        if "t" in self._cache:
            return self._cache["t"]
        n = _n(self.length)
        t = np.arange(n) / SR
        f = self.f_end + (self.f_start - self.f_end) * np.exp(-t / self.pitch_tau)
        ph = np.cumsum(f) / SR
        env = np.where(t < self.hold, 1.0, np.exp(-(t - self.hold) / self.decay))
        body = np.sin(2 * math.pi * ph) * env
        if self.sub:
            body += self.sub * np.sin(2 * math.pi * self.f_end * t) * env * (1 - np.exp(-t / 0.02))
        r = np.random.default_rng(1234)
        clk = filt(r.standard_normal(n), sos_hp(self.click_hz * 0.6), sos_lp(self.click_hz * 3)) * np.exp(-t / 0.0018)
        clk += 0.6 * np.sin(2 * math.pi * self.click_hz * t) * np.exp(-t / 0.0012)
        y = body + self.click * clk
        y = np.tanh(self.drive * y) / math.tanh(self.drive)
        if self.tone_lp:
            y = filt(y, sos_lp(self.tone_lp))
        y[: _n(0.0008)] *= np.linspace(0.0, 1.0, _n(0.0008))
        y = fade_edges(y, 0.0, 0.01)
        self._cache["t"] = y
        return y

    def __call__(self, ev, spb, rng):
        return self.template() * ev.vel


class Snare:
    def __init__(self, tone_hz=(190.0, 330.0), tone_decay=0.07, noise_decay=0.16, noise_lp=9000.0, noise_hp=1200.0,
                 tone_amt=0.7, noise_amt=0.8, length=0.45, snap=0.4):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        n = _n(self.length)
        t = np.arange(n) / SR
        tone = np.zeros(n)
        for i, f in enumerate(self.tone_hz):
            fe = f * (1 + 0.5 * np.exp(-t / 0.01))
            tone += np.sin(2 * math.pi * np.cumsum(fe) / SR) * np.exp(-t / (self.tone_decay * (1 - 0.3 * i)))
        noise = filt(rng.standard_normal(n), sos_hp(self.noise_hp), sos_lp(self.noise_lp), sos_peak(4500, 4, 0.8))
        noise *= np.exp(-t / self.noise_decay) * (1 + self.snap * np.exp(-t / 0.006))
        y = self.tone_amt * tone * 0.5 + self.noise_amt * noise * 0.6
        y[: _n(0.0006)] *= np.linspace(0.0, 1.0, _n(0.0006))
        return fade_edges(y, 0.0, 0.01) * ev.vel


class Clap:
    def __init__(self, fc=1300.0, q=1.1, bursts=(0.0, 0.009, 0.019), tail=0.14, length=0.5, hp_hz=700.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        n = _n(self.length)
        t = np.arange(n) / SR
        env = np.zeros(n)
        for i, b in enumerate(self.bursts):
            tt = t - b
            env += np.where(tt >= 0, np.exp(-np.maximum(tt, 0) / 0.0045), 0.0) * (0.75 + 0.25 * i / len(self.bursts))
        last = self.bursts[-1]
        env += np.where(t >= last, 0.55 * np.exp(-np.maximum(t - last, 0) / self.tail), 0.0)
        noise = filt(rng.standard_normal(n), sos_bp(self.fc, self.q), sos_hp(self.hp_hz), sos_peak(2600, 3, 1.0))
        y = noise * env
        y[: _n(0.0005)] *= np.linspace(0.0, 1.0, _n(0.0005))
        return fade_edges(y, 0.0, 0.01) * ev.vel * 1.4


_HAT_RATIOS = (1.0, 1.4831, 1.8006, 2.5466, 2.6303, 3.8971)


class Hat:
    def __init__(self, base=320.0, decay=0.045, open_decay=0.32, hp_hz=7000.0, metal=0.6, noise=0.5, bright=11000.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        dec = self.open_decay if ev.p.get("open") else self.decay
        dec *= ev.p.get("decay_mul", 1.0)
        n = _n(dec * 6 + 0.01)
        t = np.arange(n) / SR
        m = np.zeros(n)
        for r in _HAT_RATIOS:
            m += np.sign(np.sin(2 * math.pi * self.base * r * t + rng.random() * 6.28))
        m = filt(m, sos_bp(self.bright, 0.9))
        x = self.metal * m * 0.25 + self.noise * rng.standard_normal(n) * 0.5
        x = filt(x, sos_hp(self.hp_hz), sos_hp(self.hp_hz * 0.9))
        env = np.exp(-t / dec)
        env[: _n(0.0004)] *= np.linspace(0, 1, _n(0.0004))
        return fade_edges(x * env, 0.0, 0.005) * ev.vel


class Crash:
    def __init__(self, decay=1.6, hp_hz=3500.0, length=3.0, reverse=False):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def _one(self, n, rng, dec):
        t = np.arange(n) / SR
        m = np.zeros(n)
        for r in (1.0, 1.37, 1.79, 2.21, 2.93, 3.61, 4.12, 5.03):
            m += np.sign(np.sin(2 * math.pi * 410 * r * t + rng.random() * 6.28))
        x = rng.standard_normal(n) * 0.8 + m * 0.12
        x = filt(x, sos_hp(self.hp_hz), sos_peak(7000, 3, 0.7), sos_lp(14000))
        env = np.exp(-t / dec) * (1 - np.exp(-t / 0.002))
        return x * env

    def __call__(self, ev, spb, rng):
        if self.reverse:
            n = _n(ev.dur * spb)
            y = np.stack([self._one(n, rng, n / SR / 3.2), self._one(n, rng, n / SR / 3.2)])[:, ::-1].copy()
            y *= np.linspace(0.2, 1.0, n) ** 2
            return fade_edges(y, 0.01, 0.002) * ev.vel
        n = _n(self.length)
        y = np.stack([self._one(n, rng, self.decay), self._one(n, rng, self.decay)])
        return fade_edges(y, 0.0, 0.05) * ev.vel


class Rim:
    def __init__(self, f=1750.0, decay=0.022, body=520.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        n = _n(0.12)
        t = np.arange(n) / SR
        y = np.sin(2 * math.pi * self.f * t) * np.exp(-t / self.decay)
        y += 0.8 * np.sin(2 * math.pi * self.body * t) * np.exp(-t / (self.decay * 1.6))
        y += 0.5 * filt(rng.standard_normal(n), sos_bp(3500, 1.5)) * np.exp(-t / 0.004)
        return fade_edges(y, 0.0003, 0.005) * ev.vel * 0.7


class Shaker:
    def __init__(self, fc=7500.0, attack=0.012, decay=0.05):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        n = _n(self.attack + self.decay * 5)
        t = np.arange(n) / SR
        env = np.where(t < self.attack, (t / self.attack) ** 2, np.exp(-(t - self.attack) / self.decay))
        y = filt(rng.standard_normal(n), sos_bp(self.fc, 1.2), sos_hp(4000))
        return fade_edges(y * env, 0.0, 0.004) * ev.vel


class Tom:
    def __init__(self, decay=0.25):
        self.decay = decay

    def __call__(self, ev, spb, rng):
        n = _n(self.decay * 4)
        t = np.arange(n) / SR
        f0 = midi_hz(ev.pitch)
        f = f0 * (1 + 0.6 * np.exp(-t / 0.03))
        y = np.sin(2 * math.pi * np.cumsum(f) / SR) * np.exp(-t / self.decay)
        y += 0.15 * filt(rng.standard_normal(n), sos_bp(2500, 1)) * np.exp(-t / 0.01)
        return fade_edges(np.tanh(1.5 * y), 0.0005, 0.01) * ev.vel


# ---------------------------------------------------------------------------
# Tonal voices
# ---------------------------------------------------------------------------

def _glide_freq(ev, n, glide_s=0.045):
    f1 = float(midi_hz(ev.pitch))
    src = ev.p.get("from")
    if ev.p.get("glide") and src is not None:
        f0 = float(midi_hz(src))
        ng = min(n, _n(glide_s))
        f = np.full(n, f1)
        f[:ng] = f0 * (f1 / f0) ** (np.linspace(0, 1, ng) ** 0.7)
        return f
    return f1


def _vibrato(f, n, rate=5.5, cents=12.0, delay=0.18):
    t = np.arange(n) / SR
    depth = np.clip((t - delay) / 0.25, 0, 1) * cents
    mod = 2 ** (depth * np.sin(2 * math.pi * rate * t) / 1200.0)
    return (np.full(n, f) if np.isscalar(f) else f) * mod


class FunkBass:
    """Plucky, slap-flavoured synth bass: saw+square through an enveloped SVF,
    a sine sub and a bright 'pop' transient on accented notes."""

    def __init__(self, cutoff=380.0, env_amt=2600.0, env_decay=0.09, q=1.4, sub=0.6, release=0.05, slap=0.5, drive=1.3):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb * ev.p.get("gate", 0.92)
        env = adsr(gate, 0.002, 0.25, 0.55, self.release)
        n = env.shape[0]
        f = _glide_freq(ev, n, 0.06)
        x = 0.6 * dsp.saw(f, n) + 0.4 * dsp.square(f, n, pw=0.4)
        t = np.arange(n) / SR
        acc = ev.vel
        cut = self.cutoff + self.env_amt * acc * np.exp(-t / self.env_decay)
        y = svf(x, cut, self.q)
        y += self.sub * dsp.sine(f, n)
        if ev.p.get("slap") or ev.vel > 0.95:
            pop = dsp.sine(np.asarray(f) * 2 if not np.isscalar(f) else f * 2, n) * np.exp(-t / 0.035)
            pop += 0.5 * filt(rng.standard_normal(n), sos_bp(2400, 1.2)) * np.exp(-t / 0.006)
            y += self.slap * pop
        y = np.tanh(self.drive * y) / math.tanh(self.drive)
        return fade_edges(y * env, 0.0008, 0.004) * ev.vel


class SubBass:
    def __init__(self, release=0.04, drive=1.2, harm=0.15):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb * ev.p.get("gate", 0.95)
        env = adsr(gate, 0.004, 0.2, 0.9, self.release)
        n = env.shape[0]
        f = _glide_freq(ev, n, 0.05)
        y = dsp.sine(f, n) + self.harm * dsp.tri(f, n)
        y = np.tanh(self.drive * y) / math.tanh(self.drive)
        return fade_edges(y * env, 0.002, 0.004) * ev.vel


class ReeseBass:
    """Mid bass: detuned saws, filtered and driven."""

    def __init__(self, cutoff=900.0, detune=14.0, drive=2.0, release=0.04, env_amt=1200.0, env_decay=0.12, q=1.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb * ev.p.get("gate", 0.9)
        env = adsr(gate, 0.003, 0.2, 0.8, self.release)
        n = env.shape[0]
        f = _glide_freq(ev, n, 0.05)
        r = 2 ** (self.detune / 1200)
        x = dsp.saw(np.asarray(f) * r if not np.isscalar(f) else f * r, n, rng.random())
        x += dsp.saw(np.asarray(f) / r if not np.isscalar(f) else f / r, n, rng.random())
        t = np.arange(n) / SR
        y = svf(x * 0.5, self.cutoff + self.env_amt * np.exp(-t / self.env_decay), self.q)
        y = np.tanh(self.drive * y) / math.tanh(self.drive)
        y = filt(y, sos_hp(70.0))
        return fade_edges(y * env, 0.002, 0.004) * ev.vel


class SuperSaw:
    """Detuned 7-voice saw stack, stereo, with filter envelope. Good for pads,
    stabs and EDM chords (sidechain applied at track level)."""

    def __init__(self, voices=7, detune=28.0, cutoff=4500.0, q=0.8, env_amt=0.0, env_decay=0.3, a=0.01, d=0.3, s=0.8,
                 r=0.25, width=0.9, center_mix=0.35, hp_hz=120.0, sub_osc=0.0, gate_frac=1.0, bright_vel=0.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb * self.gate_frac * ev.p.get("gate", 1.0)
        env = adsr(gate, self.a, self.d, self.s, self.r)
        n = env.shape[0]
        f = float(midi_hz(ev.pitch))
        ratios = dsp.detune_ratios(self.voices, self.detune)
        L = np.zeros(n)
        R = np.zeros(n)
        mid = self.voices // 2
        for i, rt in enumerate(ratios):
            v = dsp.saw(f * rt, n, rng.random())
            amp = self.center_mix if i == mid else (1 - self.center_mix) / max(1, self.voices - 1) * 2.2
            p = (i - mid) / max(1, mid) * self.width
            gl, gr = math.cos((p + 1) * math.pi / 4), math.sin((p + 1) * math.pi / 4)
            L += v * amp * gl
            R += v * amp * gr
        if self.sub_osc:
            s = dsp.square(f / 2, n) * self.sub_osc
            L += s
            R += s
        t = np.arange(n) / SR
        cut = self.cutoff * (1 + self.bright_vel * (ev.vel - 0.8))
        if self.env_amt:
            cut = cut + self.env_amt * np.exp(-t / self.env_decay)
        y = svf(np.stack([L, R]), cut, self.q)
        if self.hp_hz:
            y = filt(y, sos_hp(self.hp_hz))
        return fade_edges(y * env * 0.35, 0.001, 0.004) * ev.vel


class ChordStab:
    """A whole chord in one event (ev.p['notes']): 'chopped sample' feel —
    saw + square layers, enveloped low-pass, tiny pitch wobble, stereo."""

    def __init__(self, cutoff=2400.0, env_amt=3000.0, env_decay=0.08, q=1.1, release=0.06, detune=9.0, epiano=0.5,
                 hp_hz=200.0, gate_frac=0.85):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = max(0.03, ev.dur * spb * ev.p.get("gate", self.gate_frac))
        env = adsr(gate, 0.002, 0.18, 0.7, self.release)
        n = env.shape[0]
        t = np.arange(n) / SR
        L = np.zeros(n)
        R = np.zeros(n)
        r = 2 ** (self.detune / 1200)
        for k, m in enumerate(ev.p["notes"]):
            f = float(midi_hz(m))
            a = dsp.saw(f * r, n, rng.random())
            b = dsp.saw(f / r, n, rng.random())
            sq = dsp.square(f, n, rng.random(), 0.35)
            ep = dsp.fm_op(f, n, 1.0, 1.6 * np.exp(-t / 0.25))
            L += 0.4 * a + 0.25 * sq + self.epiano * ep
            R += 0.4 * b + 0.25 * sq + self.epiano * ep
        cut = self.cutoff * ev.p.get("cut_mul", 1.0) + self.env_amt * ev.vel * np.exp(-t / self.env_decay)
        y = svf(np.stack([L, R]), cut, self.q)
        y = filt(y, sos_hp(self.hp_hz))
        return fade_edges(y * env * 0.22, 0.0008, 0.003) * ev.vel


class EPiano:
    """FM electric piano (tine-ish): 1:1 operator with decaying index + a high
    'tine' partial, slight stereo tremolo."""

    def __init__(self, decay=1.4, index=1.8, tine=0.25, tremolo=0.25, trem_hz=4.0, release=0.25, bright=1.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb
        n = _n(gate + self.release)
        t = np.arange(n) / SR
        f = float(midi_hz(ev.pitch))
        idx = self.index * self.bright * (0.6 + 0.6 * ev.vel) * np.exp(-t / 0.35) + 0.25
        body = dsp.fm_op(f, n, 1.0, idx, rng.random())
        tine = dsp.fm_op(f, n, 14.0, 0.8 * np.exp(-t / 0.03)) * np.exp(-t / 0.05)
        amp = np.exp(-t / self.decay)
        ng = _n(gate)
        if ng < n:
            amp[ng:] *= np.exp(-np.arange(n - ng) / SR / (self.release / 4))
        x = (body + self.tine * tine) * amp
        ph = 2 * math.pi * self.trem_hz * t
        L = x * (1 - self.tremolo * 0.5 * (1 + np.sin(ph)))
        R = x * (1 - self.tremolo * 0.5 * (1 - np.sin(ph)))
        return fade_edges(np.stack([L, R]) * 0.5, 0.0008, 0.006) * ev.vel


class Lead:
    """Bright mono lead: detuned saw pair + square, glide, delayed vibrato,
    filter envelope."""

    def __init__(self, cutoff=3200.0, env_amt=3500.0, env_decay=0.18, q=1.0, a=0.004, d=0.25, s=0.75, r=0.12,
                 detune=8.0, square_amt=0.5, vib_cents=14.0, vib_rate=5.6, vib_delay=0.2, glide_s=0.06, octave_amt=0.0,
                 noise=0.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb * ev.p.get("gate", 0.95)
        env = adsr(gate, self.a, self.d, self.s, self.r)
        n = env.shape[0]
        f = _glide_freq(ev, n, self.glide_s)
        f = _vibrato(f, n, self.vib_rate, self.vib_cents, self.vib_delay)
        r = 2 ** (self.detune / 1200)
        x = 0.5 * dsp.saw(f * r, n, rng.random()) + 0.5 * dsp.saw(f / r, n, rng.random())
        x += self.square_amt * dsp.square(f, n, rng.random(), 0.5)
        if self.octave_amt:
            x += self.octave_amt * dsp.saw(f * 2, n, rng.random())
        if self.noise:
            x += self.noise * rng.standard_normal(n) * np.exp(-np.arange(n) / SR / 0.03)
        t = np.arange(n) / SR
        y = svf(x, self.cutoff + self.env_amt * ev.vel * np.exp(-t / self.env_decay), self.q)
        return fade_edges(y * env * 0.4, 0.0008, 0.004) * ev.vel


class Bell:
    """FM bell / glass: inharmonic ratio, decaying index, long tail."""

    def __init__(self, ratio=3.5, index=3.0, decay=1.4, idx_decay=0.4, second=0.35, ratio2=1.0, release=0.3,
                 click=0.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb
        n = _n(min(gate + self.release, self.decay * 4) + 0.02)
        t = np.arange(n) / SR
        f = float(midi_hz(ev.pitch))
        y = dsp.fm_op(f, n, self.ratio, self.index * np.exp(-t / self.idx_decay), rng.random())
        y += self.second * dsp.fm_op(f, n, self.ratio2, 0.8 * np.exp(-t / 0.2), rng.random())
        amp = np.exp(-t / self.decay)
        ng = _n(gate)
        if ng < n:
            amp[ng:] *= np.exp(-np.arange(n - ng) / SR / (self.release / 4))
        if self.click:
            y += self.click * filt(rng.standard_normal(n), sos_hp(5000)) * np.exp(-t / 0.002)
        return fade_edges(y * amp * 0.45, 0.0006, 0.01) * ev.vel


class Pluck:
    """Karplus-Strong pluck with a gentle body EQ."""

    def __init__(self, decay=0.996, bright=0.55, exc_lp=7000.0, body_hz=900.0, length=1.6, mix_sine=0.15):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        f = float(midi_hz(ev.pitch))
        n = _n(min(self.length, ev.dur * spb + 0.9))
        y = dsp.karplus(f, n, rng, self.decay, self.bright, exc_lp=self.exc_lp * (0.6 + 0.5 * ev.vel))
        y /= max(1e-6, np.max(np.abs(y[: _n(0.05)])))
        t = np.arange(n) / SR
        y += self.mix_sine * np.sin(2 * math.pi * f * t) * np.exp(-t / 0.4)
        y = filt(y, sos_peak(self.body_hz, 3, 0.9), sos_hp(90))
        return fade_edges(y * 0.4, 0.0005, 0.02) * ev.vel


class SynthPluck:
    """Square/saw pluck for arps: very short filter envelope."""

    def __init__(self, cutoff=500.0, env_amt=5000.0, env_decay=0.07, q=1.6, decay=0.25, wave="saw", pw=0.5,
                 detune=0.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        n = _n(min(ev.dur * spb + self.decay * 3, self.decay * 6))
        t = np.arange(n) / SR
        f = float(midi_hz(ev.pitch))
        if self.wave == "square":
            x = dsp.square(f, n, rng.random(), self.pw)
        else:
            x = dsp.saw(f, n, rng.random())
        if self.detune:
            x = 0.6 * x + 0.4 * dsp.saw(f * 2 ** (self.detune / 1200), n, rng.random())
        y = svf(x, self.cutoff + self.env_amt * ev.vel * np.exp(-t / self.env_decay), self.q)
        env = np.exp(-t / self.decay)
        ng = _n(ev.dur * spb)
        if ng < n:
            env[ng:] *= np.exp(-np.arange(n - ng) / SR / 0.03)
        return fade_edges(y * env * 0.4, 0.0005, 0.005) * ev.vel


class WarmPad:
    """Slow pad: supersaw + triangle layer, low-passed, slow attack."""

    def __init__(self, detune=18.0, cutoff=1800.0, a=0.6, r=1.2, tri=0.5, voices=5, q=0.7, s=0.9, d=0.8):
        self.__dict__.update(locals())
        del self.__dict__["self"]
        self.ss = SuperSaw(voices=voices, detune=detune, cutoff=cutoff, q=q, a=a, d=d, s=s, r=r, width=1.0, hp_hz=90)

    def __call__(self, ev, spb, rng):
        y = self.ss(ev, spb, rng)
        n = y.shape[1]
        f = float(midi_hz(ev.pitch))
        env = adsr(ev.dur * spb, self.a, self.d, self.s, self.r)[:n]
        tr = dsp.tri(f, n, rng.random()) * env * self.tri * 0.25 * ev.vel
        y[0, : tr.shape[0]] += tr
        y[1, : tr.shape[0]] += tr
        return y


class VoxChop:
    """Formant 'vocal' chop (no samples): glottal-ish saw + breath noise
    through three vowel formants."""

    VOWELS = {
        "a": ((800, 1150, 2900), (1.0, 0.5, 0.25)),
        "o": ((450, 800, 2830), (1.0, 0.35, 0.15)),
        "e": ((400, 1900, 2600), (1.0, 0.45, 0.3)),
        "i": ((300, 2200, 3000), (1.0, 0.35, 0.3)),
        "u": ((330, 700, 2500), (1.0, 0.25, 0.1)),
    }

    def __init__(self, vowel="a", vib_cents=18.0, breath=0.12, release=0.08):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb * ev.p.get("gate", 0.9)
        env = adsr(gate, 0.012, 0.2, 0.8, self.release)
        n = env.shape[0]
        f = _glide_freq(ev, n, 0.07)
        f = _vibrato(f, n, 5.2, self.vib_cents, 0.12)
        src = dsp.saw(f, n, rng.random()) + self.breath * rng.standard_normal(n)
        fmts, amps = self.VOWELS[ev.p.get("vowel", self.vowel)]
        y = np.zeros(n)
        for fc, a in zip(fmts, amps):
            y += a * filt(src, sos_bp(fc, 6.0), sos_bp(fc, 3.0))
        y = filt(y, sos_hp(180))
        return fade_edges(y * env * 1.4, 0.001, 0.004) * ev.vel


# ---------------------------------------------------------------------------
# FX voices
# ---------------------------------------------------------------------------

class Riser:
    """Noise sweep (band-pass rising) + optional pitch-rising saw, length = event duration."""

    def __init__(self, f0=300.0, f1=9000.0, q=1.6, saw=0.3, saw_from=48, saw_to=84):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        n = _n(ev.dur * spb)
        x = np.linspace(0, 1, n)
        cut = self.f0 * (self.f1 / self.f0) ** (x ** 1.5)
        noise = np.stack([rng.standard_normal(n), rng.standard_normal(n)])
        y = svf(noise, cut, self.q, "bp")
        if self.saw:
            pf = midi_hz(self.saw_from + (self.saw_to - self.saw_from) * x ** 1.3)
            s = dsp.saw(pf, n) + dsp.saw(pf * 1.007, n, 0.3)
            s = svf(s, cut * 0.8, 0.9)
            y += self.saw * np.stack([s, s]) * 0.5
        y *= (x ** 2.2)[None, :]
        return fade_edges(y * 0.7, 0.01, 0.003) * ev.vel


class Impact:
    """Downbeat impact: sub drop + noise burst."""

    def __init__(self, f0=90.0, f1=32.0, decay=0.9, noise=0.4):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        n = _n(self.decay * 3)
        t = np.arange(n) / SR
        f = self.f1 + (self.f0 - self.f1) * np.exp(-t / 0.25)
        sub = np.sin(2 * math.pi * np.cumsum(f) / SR) * np.exp(-t / self.decay)
        nz = filt(rng.standard_normal(n), sos_lp(3000), sos_hp(80)) * np.exp(-t / 0.12) * self.noise
        y = np.tanh(1.3 * (sub + nz))
        y[: _n(0.001)] *= np.linspace(0, 1, _n(0.001))
        return fade_edges(y, 0.0, 0.05) * ev.vel


class Sweep:
    """Down-lifter: filtered noise falling."""

    def __init__(self, f0=8000.0, f1=200.0):
        self.f0, self.f1 = f0, f1

    def __call__(self, ev, spb, rng):
        n = _n(ev.dur * spb)
        x = np.linspace(0, 1, n)
        cut = self.f0 * (self.f1 / self.f0) ** x
        y = svf(np.stack([rng.standard_normal(n), rng.standard_normal(n)]), cut, 1.4, "bp")
        y *= ((1 - x) ** 1.5)[None, :]
        return fade_edges(y * 0.6, 0.002, 0.01) * ev.vel
