"""Score model shared by the renderer and the chart generator."""
from __future__ import annotations

from dataclasses import dataclass, field
from typing import Callable

from .dsp import SR
from .theory import Ev


@dataclass
class Section:
    name: str  # e.g. "intro", "verse", "chorus"
    kind: str  # intro | verse | pre | chorus | post | break | build | drop | outro
    bar0: int
    bar1: int  # exclusive
    energy: float  # 0..1, drives chart density


@dataclass
class Track:
    name: str
    inst: Callable
    events: list[Ev] = field(default_factory=list)
    role: str = "other"  # chart role: kick snare clap hat ohat perc bass lead chord pad arp bell pluck fx
    gain_db: float = 0.0
    level: float | None = None  # target loudness (LUFS, K-weighted) while the track plays; None = raw
    pan: float = 0.0
    sends: dict = field(default_factory=dict)  # {"rev": 0.2, "dly": 0.1, "hall": 0.1}
    sidechain: float = 0.0  # duck depth 0..1 (driven by score.sc_triggers)
    sc_release: float = 0.45  # beats
    fx: list = field(default_factory=list)  # callables (buf, ctx) -> buf
    group: str = "music"  # "drums" | "music"
    chart: bool = True  # events usable by the chart generator

    def add(self, evs):
        self.events.extend(evs)
        return self


@dataclass
class Score:
    id: str
    title: str
    bpm: float
    offset_samples: int  # sample index of beat 0
    bars: int
    tail_s: float = 3.0
    fade_s: float = 2.5
    sections: list[Section] = field(default_factory=list)
    tracks: list[Track] = field(default_factory=list)
    returns: dict = field(default_factory=dict)
    sc_triggers: list[float] = field(default_factory=list)  # beats
    master: dict = field(default_factory=dict)
    loop: tuple | None = None  # (file_start_beat, loop_start_beat, loop_end_beat, file_end_beat)
    meta: dict = field(default_factory=dict)
    beats_per_bar: int = 4

    # --- time helpers -----------------------------------------------------
    @property
    def spb(self) -> float:
        return 60.0 / self.bpm

    def beat_to_sample(self, beat: float) -> float:
        return self.offset_samples + beat * self.spb * SR

    def beat_to_ms(self, beat: float) -> float:
        return self.beat_to_sample(beat) / SR * 1000.0

    @property
    def offset_ms(self) -> float:
        return self.offset_samples / SR * 1000.0

    @property
    def total_beats(self) -> float:
        return self.bars * self.beats_per_bar

    def length_samples(self) -> int:
        return int(round(self.beat_to_sample(self.total_beats) + self.tail_s * SR))

    def track(self, name: str, inst, **kw) -> Track:
        t = Track(name, inst, **kw)
        self.tracks.append(t)
        return t

    def get(self, name: str) -> Track:
        for t in self.tracks:
            if t.name == name:
                return t
        raise KeyError(name)

    def section_at(self, beat: float) -> Section | None:
        bar = beat / self.beats_per_bar
        for s in self.sections:
            if s.bar0 <= bar < s.bar1:
                return s
        return None
