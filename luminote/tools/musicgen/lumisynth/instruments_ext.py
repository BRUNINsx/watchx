"""Extra instrument voices (wave 3): chip, guitars, vocal synth, orchestra and
Brazilian percussion. Same contract as instruments.py: inst(ev, spb, rng)
returns mono (n,) or stereo (2, n) starting exactly at the onset.

Everything is synthesized from oscillators / noise / filters (no samples).
"""
from __future__ import annotations

import math

import numpy as np

from . import dsp
from .dsp import SR, adsr, fade_edges, filt, midi_hz, sos_bp, sos_hp, sos_lp, sos_peak, svf
from .instruments import _glide_freq, _n, _vibrato


def _scoop(f, n, semis, tau):
    """Pitch approach from below (singer / brass)."""
    if not semis:
        return f
    t = np.arange(n) / SR
    return (np.full(n, f) if np.isscalar(f) else f) * 2 ** (-semis * np.exp(-t / tau) / 12.0)


def _pan2(x, p):
    gl, gr = math.cos((p + 1) * math.pi / 4), math.sin((p + 1) * math.pi / 4)
    return np.stack([x * gl, x * gr])


# ---------------------------------------------------------------------------
# Chiptune
# ---------------------------------------------------------------------------

class Chip:
    """Console-style voice: pulse (duty 12.5/25/50 %) or stepped triangle.
    ev.p['arp'] = [0, 4, 7] cycles semitones every frame (50 Hz) like trackers;
    ev.p['duty'] overrides the duty cycle."""

    def __init__(self, wave="pulse", duty=0.25, a=0.002, d=0.09, s=0.65, r=0.03, vib_cents=0.0, vib_rate=6.5,
                 vib_delay=0.16, glide_s=0.03, lp_hz=12000.0, steps=15, frame_hz=50.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb * ev.p.get("gate", 0.88)
        env = adsr(gate, self.a, self.d, self.s, self.r)
        n = env.shape[0]
        f = _glide_freq(ev, n, self.glide_s)
        if self.vib_cents:
            f = _vibrato(f, n, self.vib_rate, self.vib_cents, self.vib_delay)
        arp = ev.p.get("arp")
        if arp:
            fr = max(1, int(SR / self.frame_hz))
            idx = (np.arange(n) // fr) % len(arp)
            f = (np.full(n, f) if np.isscalar(f) else f) * 2 ** (np.asarray(arp, float)[idx] / 12.0)
        if self.wave == "tri":
            x = dsp.tri(f, n, 0.25)
            x = np.round(x * self.steps / 2) / (self.steps / 2)  # 4-bit stepped triangle
            y = filt(x, sos_lp(self.lp_hz)) * 0.5
        else:
            y = dsp.square(f, n, 0.0, ev.p.get("duty", self.duty)) * 0.33
            if self.lp_hz < 20000:
                y = filt(y, sos_lp(self.lp_hz))
        return fade_edges(y * env, 0.0008, 0.004) * ev.vel


class ChipNoise:
    """LFSR-flavoured sample-and-hold noise for chip hats / snares."""

    def __init__(self, rate=22000.0, decay=0.04, hp_hz=3000.0, tone=None, length=None):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        dec = self.decay * ev.p.get("decay_mul", 1.0)
        n = _n(self.length or dec * 6 + 0.01)
        steps = int(n * self.rate / SR) + 2
        vals = rng.choice(np.array([-1.0, 1.0]), size=steps)
        x = vals[(np.arange(n) * self.rate / SR).astype(int)]
        x = filt(x, sos_hp(self.hp_hz))
        t = np.arange(n) / SR
        if self.tone:
            x = x + 0.6 * np.sin(2 * math.pi * self.tone * t) * np.exp(-t / 0.03)
        env = np.exp(-t / dec)
        return fade_edges(x * env * 0.5, 0.0004, 0.004) * ev.vel


# ---------------------------------------------------------------------------
# Guitars (synth-modelled amp + cab)
# ---------------------------------------------------------------------------

def _cab(y, lp=4800.0, mute=False):
    y = filt(y, sos_hp(85.0), sos_peak(110.0, 2.0, 0.8), sos_peak(420.0, -3.5, 1.0), sos_peak(1700.0, 3.0, 1.1),
             sos_lp(lp), sos_lp(lp * 1.15))
    if mute:
        y = filt(y, sos_lp(1900.0))
    return y


class DistGuitar:
    """Distorted rhythm guitar. Event = chord (ev.p['notes']) or single note.
    ev.p['mute'] -> palm mute. Double-tracked (two takes panned L/R)."""

    def __init__(self, drive=10.0, detune=6.0, cab_lp=4800.0, mute_decay=0.075, pick=0.35, double=0.85,
                 release=0.05, sustain=0.75, decay=0.6):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def _take(self, notes, n, gate, mute, rng, det):
        t = np.arange(n) / SR
        x = np.zeros(n)
        r = 2 ** (det / 1200)
        for k, m in enumerate(notes):
            f = float(midi_hz(m))
            x += dsp.saw(f * r, n, rng.random()) + 0.8 * dsp.saw(f / r, n, rng.random())
        x /= max(1, len(notes))
        # string decay before the amp (amp compression turns it into sustain)
        st = np.exp(-t / (self.mute_decay if mute else self.decay))
        st = self.sustain * (st if mute else (0.35 + 0.65 * st))
        pk = filt(rng.standard_normal(n), sos_bp(2500.0, 0.9)) * np.exp(-t / 0.004) * self.pick
        pre = filt(x * st + pk, sos_hp(110.0), sos_peak(850.0, 5.0, 0.8))
        bias = 0.12
        y = np.tanh(self.drive * pre + bias) - math.tanh(bias)
        return _cab(y, self.cab_lp * (0.8 if mute else 1.0), mute)

    def __call__(self, ev, spb, rng):
        notes = ev.p.get("notes") or [ev.pitch]
        mute = bool(ev.p.get("mute"))
        gate = ev.dur * spb * ev.p.get("gate", 0.95)
        env = adsr(gate, 0.0015, 0.2, 1.0, self.release)
        n = env.shape[0]
        a = self._take(notes, n, gate, mute, rng, self.detune)
        b = self._take(notes, n, gate, mute, rng, -self.detune * 1.2) if self.double else a
        y = np.stack([a * 0.9 + b * (1 - self.double) * 0.3, b * 0.9 + a * (1 - self.double) * 0.3]) * env[None, :]
        return fade_edges(y * 0.32, 0.0006, 0.004) * ev.vel


class GuitarLead:
    """Singing lead guitar: saw + sub-octave square through a hot amp, glide, vibrato."""

    def __init__(self, drive=7.0, cab_lp=5200.0, vib_cents=22.0, vib_rate=5.8, vib_delay=0.18, glide_s=0.05,
                 a=0.003, r=0.08):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb * ev.p.get("gate", 0.95)
        env = adsr(gate, self.a, 0.3, 0.85, self.r)
        n = env.shape[0]
        f = _glide_freq(ev, n, self.glide_s)
        f = _vibrato(f, n, self.vib_rate, self.vib_cents * ev.p.get("vib", 1.0), self.vib_delay)
        t = np.arange(n) / SR
        x = dsp.saw(f, n, rng.random()) + 0.35 * dsp.square(np.asarray(f) * 0.5 if not np.isscalar(f) else f * 0.5, n)
        pk = filt(rng.standard_normal(n), sos_bp(3000.0, 0.9)) * np.exp(-t / 0.003) * 0.3
        pre = filt(x * (0.55 + 0.45 * np.exp(-t / 0.9)) + pk, sos_hp(180.0), sos_peak(1000.0, 4.0, 0.8))
        y = np.tanh(self.drive * pre + 0.08) - math.tanh(0.08)
        y = _cab(y, self.cab_lp)
        return fade_edges(y * env * 0.3, 0.0006, 0.004) * ev.vel


# ---------------------------------------------------------------------------
# Vocal synth (wordless "virtual singer" lead) and choir
# ---------------------------------------------------------------------------

_VOWELS = {  # F1..F4 (Hz), amplitudes — female-ish voice
    "a": ((850, 1220, 2810, 3800), (1.0, 0.55, 0.28, 0.12)),
    "i": ((310, 2450, 3050, 4100), (1.0, 0.32, 0.30, 0.14)),
    "u": ((370, 900, 2650, 3600), (1.0, 0.28, 0.10, 0.05)),
    "e": ((480, 2050, 2850, 3900), (1.0, 0.45, 0.30, 0.13)),
    "o": ((520, 920, 2750, 3700), (1.0, 0.40, 0.14, 0.06)),
}


class VocalSynth:
    """Wordless synthetic singer: glottal-ish source through four vowel formants,
    pitch scoop, delayed vibrato, consonant noise at the onset (ev.p['cons'] in
    k t s n r h) and a bit of the raw source on top for the bright synth edge."""

    def __init__(self, vowel="a", vib_cents=24.0, vib_rate=5.9, vib_delay=0.14, scoop=0.7, scoop_s=0.035,
                 breath=0.06, bright=0.22, glide_s=0.055, a=0.01, r=0.07, q=7.0, formant_shift=1.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb * ev.p.get("gate", 0.9)
        env = adsr(gate, self.a, 0.25, 0.82, self.r)
        n = env.shape[0]
        f = _glide_freq(ev, n, self.glide_s)
        if not ev.p.get("glide"):
            f = _scoop(f, n, self.scoop, self.scoop_s)
        f = _vibrato(f, n, self.vib_rate, self.vib_cents, self.vib_delay)
        t = np.arange(n) / SR
        src = dsp.saw(f, n, rng.random()) + 0.35 * dsp.square(f, n, rng.random(), 0.28)
        src = src + self.breath * rng.standard_normal(n)
        fm, am = _VOWELS[ev.p.get("vowel", self.vowel)]
        y = np.zeros(n)
        for fc, a in zip(fm, am):
            y += a * filt(src, sos_bp(fc * self.formant_shift, self.q), sos_bp(fc * self.formant_shift, self.q * 0.5))
        y += self.bright * filt(src, sos_lp(3200.0)) * 0.35
        cons = ev.p.get("cons")
        if cons:
            nz = rng.standard_normal(n)
            if cons == "s":
                c = filt(nz, sos_hp(4500.0)) * np.exp(-t / 0.03) * 0.5
            elif cons == "h":
                c = filt(nz, sos_bp(1500.0, 0.7)) * np.exp(-t / 0.025) * 0.35
            elif cons in ("k", "t"):
                c = filt(nz, sos_bp(3800.0 if cons == "t" else 2200.0, 1.2)) * np.exp(-t / 0.006) * 1.2
            else:  # n / r: short nasal dip handled by a quicker attack of the vowel
                c = filt(nz, sos_bp(300.0, 2.0)) * np.exp(-t / 0.02) * 0.25
            y = y * np.clip(t / 0.018, 0.0, 1.0) + c
        y = filt(y, sos_hp(160.0), sos_peak(3000.0, 2.5, 1.0))
        return fade_edges(y * env * 0.9, 0.0008, 0.004) * ev.vel


class Choir:
    """Wordless choir pad: three detuned formant voices per note, slow attack."""

    def __init__(self, vowel="a", a=0.35, r=0.6, voices=3, detune=9.0, vib_cents=12.0, breath=0.12, q=5.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb
        env = adsr(gate, self.a, 0.6, 0.9, self.r)
        n = env.shape[0]
        f0 = float(midi_hz(ev.pitch))
        fm, am = _VOWELS[ev.p.get("vowel", self.vowel)]
        out = np.zeros((2, n))
        for v in range(self.voices):
            cents = (v - (self.voices - 1) / 2) * self.detune
            f = _vibrato(f0 * 2 ** (cents / 1200), n, 5.0 + 0.4 * v, self.vib_cents, 0.2 + 0.05 * v)
            src = dsp.saw(f, n, rng.random()) + self.breath * rng.standard_normal(n)
            y = np.zeros(n)
            for fc, a in zip(fm, am):
                y += a * filt(src, sos_bp(fc, self.q))
            out += _pan2(y, (v - (self.voices - 1) / 2) * 0.7)
        out = filt(out, sos_hp(140.0), sos_lp(7000.0))
        return fade_edges(out * env[None, :] * 0.5, 0.002, 0.01) * ev.vel


# ---------------------------------------------------------------------------
# Orchestra
# ---------------------------------------------------------------------------

class Strings:
    """String section: detuned saw ensemble with per-voice vibrato and a body EQ.
    Short a/d/s/r gives spiccato; long gives legato pads/lines."""

    def __init__(self, voices=5, detune=11.0, cutoff=3600.0, a=0.12, d=0.3, s=0.85, r=0.35, vib_cents=9.0,
                 vib_rate=5.3, hp_hz=110.0, width=0.8, bow=0.05, cut_env=0.35):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb * ev.p.get("gate", 1.0)
        env = adsr(gate, self.a, self.d, self.s, self.r)
        n = env.shape[0]
        f0 = float(midi_hz(ev.pitch))
        rat = dsp.detune_ratios(self.voices, self.detune)
        out = np.zeros((2, n))
        for i, rt in enumerate(rat):
            f = _vibrato(f0 * rt, n, self.vib_rate * (0.93 + 0.035 * i), self.vib_cents, 0.12 + 0.03 * i)
            x = dsp.saw(f, n, rng.random())
            p = ((i / max(1, self.voices - 1)) * 2 - 1) * self.width
            out += _pan2(x, p)
        out /= self.voices ** 0.5
        t = np.arange(n) / SR
        if self.bow:
            out += self.bow * filt(rng.standard_normal(n), sos_bp(2500.0, 0.8))[None, :] * np.exp(-t / 0.05)[None, :]
        cut = self.cutoff * (1 - self.cut_env + self.cut_env * env) * (0.75 + 0.35 * ev.vel)
        y = svf(out, cut, 0.6)
        y = filt(y, sos_hp(self.hp_hz), sos_peak(450.0, 2.0, 0.9), sos_peak(2600.0, 1.5, 1.2))
        return fade_edges(y * env[None, :] * 0.3, 0.0008, 0.006) * ev.vel


class Brass:
    """Brass section: saws with a swelling filter, scoop, late vibrato, light drive."""

    def __init__(self, voices=3, detune=7.0, cutoff=500.0, env_amt=2800.0, swell=0.07, a=0.025, d=0.25, s=0.85,
                 r=0.14, vib_cents=9.0, drive=1.8, scoop=0.25, hp_hz=90.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb * ev.p.get("gate", 0.95)
        env = adsr(gate, self.a, self.d, self.s, self.r)
        n = env.shape[0]
        notes = ev.p.get("notes") or [ev.pitch]
        t = np.arange(n) / SR
        out = np.zeros((2, n))
        rat = dsp.detune_ratios(self.voices, self.detune)
        for k, m in enumerate(notes):
            f0 = float(midi_hz(m))
            for i, rt in enumerate(rat):
                f = _scoop(f0 * rt, n, self.scoop, 0.03)
                f = _vibrato(f, n, 5.2 + 0.3 * i, self.vib_cents, 0.3)
                p = ((i / max(1, self.voices - 1)) * 2 - 1) * 0.5
                out += _pan2(dsp.saw(f, n, rng.random()), p)
        out /= (len(notes) * self.voices) ** 0.5
        swell = (1 - np.exp(-t / self.swell)) * (0.65 + 0.35 * np.exp(-t / 0.35))
        cut = self.cutoff + self.env_amt * (0.5 + 0.5 * ev.vel) * swell
        y = svf(out, cut, 0.9)
        y = np.tanh(self.drive * y) / math.tanh(self.drive)
        y = filt(y, sos_hp(self.hp_hz), sos_peak(1200.0, 2.0, 1.0))
        return fade_edges(y * env[None, :] * 0.35, 0.0008, 0.005) * ev.vel


class Taiko:
    """Big drum (template-based like Kick, so beat alignment can use it).
    Membrane with pitch drop, second mode, stick slap."""

    def __init__(self, f0=58.0, f_hit=105.0, tau=0.05, decay=0.5, slap=0.5, slap_hz=650.0, length=1.4, drive=1.5,
                 mode2=0.35, seed=4242):
        self.__dict__.update(locals())
        del self.__dict__["self"]
        self._t = None

    def template(self):
        if self._t is not None:
            return self._t
        n = _n(self.length)
        t = np.arange(n) / SR
        f = self.f0 + (self.f_hit - self.f0) * np.exp(-t / self.tau)
        body = np.sin(2 * math.pi * np.cumsum(f) / SR) * np.exp(-t / self.decay)
        body += self.mode2 * np.sin(2 * math.pi * np.cumsum(f * 1.59) / SR) * np.exp(-t / (self.decay * 0.35))
        r = np.random.default_rng(self.seed)
        sl = filt(r.standard_normal(n), sos_bp(self.slap_hz, 1.0), sos_hp(200.0)) * np.exp(-t / 0.018) * self.slap
        y = np.tanh(self.drive * (body + sl)) / math.tanh(self.drive)
        y[: _n(0.0008)] *= np.linspace(0.0, 1.0, _n(0.0008))
        self._t = fade_edges(y, 0.0, 0.03)
        return self._t

    def __call__(self, ev, spb, rng):
        return self.template() * ev.vel


class Timpani:
    def __init__(self, decay=1.1, length=2.2):
        self.decay, self.length = decay, length

    def __call__(self, ev, spb, rng):
        n = _n(min(self.length, ev.dur * spb + 1.2))
        t = np.arange(n) / SR
        f = float(midi_hz(ev.pitch))
        y = np.zeros(n)
        for rt, a, d in ((1.0, 1.0, 1.0), (1.5, 0.45, 0.5), (1.98, 0.25, 0.35), (2.44, 0.12, 0.25)):
            y += a * np.sin(2 * math.pi * f * rt * t * (1 + 0.01 * np.exp(-t / 0.05))) * np.exp(-t / (self.decay * d))
        y += 0.3 * filt(rng.standard_normal(n), sos_bp(500.0, 1.0)) * np.exp(-t / 0.015)
        return fade_edges(np.tanh(1.2 * y) * 0.6, 0.0006, 0.02) * ev.vel


# ---------------------------------------------------------------------------
# Brazilian percussion + flute
# ---------------------------------------------------------------------------

class Surdo:
    """Deep bass drum of the samba school; ev.p['mute'] = hand-muted stroke."""

    def __init__(self, f0=62.0, decay=0.42, mute_decay=0.07):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        mute = ev.p.get("mute")
        dec = self.mute_decay if mute else self.decay
        n = _n(dec * 5 + 0.02)
        t = np.arange(n) / SR
        f0 = self.f0 * ev.p.get("tune", 1.0)
        f = f0 * (1 + 0.35 * np.exp(-t / 0.03))
        y = np.sin(2 * math.pi * np.cumsum(f) / SR) * np.exp(-t / dec)
        y += 0.25 * np.sin(2 * math.pi * np.cumsum(f * 2.3) / SR) * np.exp(-t / (dec * 0.3))
        y += 0.2 * filt(rng.standard_normal(n), sos_bp(900.0, 1.2)) * np.exp(-t / 0.01)
        y[: _n(0.0008)] *= np.linspace(0, 1, _n(0.0008))
        return fade_edges(np.tanh(1.4 * y), 0.0, 0.01) * ev.vel


class Tamborim:
    """Small high frame drum hit with a stick: short pitched ping + crack."""

    def __init__(self, f0=720.0, decay=0.035):
        self.f0, self.decay = f0, decay

    def __call__(self, ev, spb, rng):
        n = _n(self.decay * 6 + 0.01)
        t = np.arange(n) / SR
        f = self.f0 * ev.p.get("tune", 1.0) * (1 + 0.25 * np.exp(-t / 0.004))
        y = np.sin(2 * math.pi * np.cumsum(f) / SR) * np.exp(-t / self.decay)
        y += 0.7 * filt(rng.standard_normal(n), sos_bp(3500.0, 1.0)) * np.exp(-t / 0.003)
        y[: _n(0.0004)] *= np.linspace(0, 1, _n(0.0004))
        return fade_edges(y * 0.6, 0.0, 0.004) * ev.vel


class Flute:
    """Breathy flute / pan-pipe: sine + soft triangle, breath noise, chiff, vibrato."""

    def __init__(self, breath=0.08, chiff=0.25, vib_cents=14.0, a=0.03, r=0.09, glide_s=0.05):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb * ev.p.get("gate", 0.92)
        env = adsr(gate, self.a, 0.2, 0.85, self.r)
        n = env.shape[0]
        f = _glide_freq(ev, n, self.glide_s)
        f = _vibrato(f, n, 5.0, self.vib_cents, 0.22)
        t = np.arange(n) / SR
        x = dsp.sine(f, n) + 0.18 * dsp.tri(np.asarray(f) * 2 if not np.isscalar(f) else f * 2, n)
        fc = float(midi_hz(ev.pitch))
        x += self.breath * filt(rng.standard_normal(n), sos_bp(fc * 2, 2.0))
        x += self.chiff * filt(rng.standard_normal(n), sos_bp(fc * 3, 1.5)) * np.exp(-t / 0.02)
        return fade_edges(x * env * 0.4, 0.0008, 0.004) * ev.vel


# ---------------------------------------------------------------------------
# Future-bass chord
# ---------------------------------------------------------------------------

class FutureChord:
    """Whole chord (ev.p['notes']) of detuned saws with a tempo-synced filter and
    pitch wobble (ev.p['lfo'] = period in beats, 0 = off) and a short pitch rise
    into the note (ev.p['rise'] semitones)."""

    def __init__(self, voices=5, detune=24.0, cutoff=2600.0, lfo_depth=0.7, wobble_cents=18.0, a=0.006, d=0.3,
                 s=0.85, r=0.18, hp_hz=180.0):
        self.__dict__.update(locals())
        del self.__dict__["self"]

    def __call__(self, ev, spb, rng):
        gate = ev.dur * spb * ev.p.get("gate", 0.95)
        env = adsr(gate, self.a, self.d, self.s, self.r)
        n = env.shape[0]
        t = np.arange(n) / SR
        per = ev.p.get("lfo", 0.5) * spb
        lfo = 0.5 - 0.5 * np.cos(2 * math.pi * t / per) if per > 0 else np.ones(n)
        pm = 2 ** ((self.wobble_cents * (lfo - 0.5) - ev.p.get("rise", 0.0) * 100 * np.exp(-t / 0.05)) / 1200.0)
        rat = dsp.detune_ratios(self.voices, self.detune)
        out = np.zeros((2, n))
        notes = ev.p.get("notes") or [ev.pitch]
        for m in notes:
            f0 = float(midi_hz(m))
            for i, rt in enumerate(rat):
                p = ((i / max(1, self.voices - 1)) * 2 - 1) * 0.9
                out += _pan2(dsp.saw(f0 * rt * pm, n, rng.random()), p)
        out /= (len(notes) * self.voices) ** 0.5
        cut = self.cutoff * (1 - self.lfo_depth + self.lfo_depth * lfo) * (0.6 + 0.6 * ev.vel) + 250
        y = svf(out, cut, 1.0)
        y = filt(y, sos_hp(self.hp_hz))
        return fade_edges(y * env[None, :] * 0.32, 0.0008, 0.005) * ev.vel
