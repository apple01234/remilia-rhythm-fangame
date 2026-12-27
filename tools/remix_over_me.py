# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy", "scipy", "soundfile", "torch", "torchaudio", "demucs"]
# ///
"""Remix "Over Me" (SSOMbo) into the final boss song "RE; OVER ME" at 200 BPM.

The original recording is split into stems, stretched from 160 to 200 BPM and
rearranged under new hardcore drums, bass, pipe organ, harpsichord and supersaws.
Every new part is written on a 16th grid, so the same events are also saved as
the rhythm score that tools/build_all_charts.py turns into the 4K chart.

    uv run tools/remix_over_me.py "raw_audio/Over Me - SSOMbo.wav"

Writes raw_audio/b12.wav and tools/scores/{b01,b12}.json.
Needs ffmpeg built with librubberband. Stems are cached under ~/.cache/remix.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

import numpy as np
from scipy.ndimage import maximum_filter1d
from scipy.signal import butter, fftconvolve, lfilter, sosfilt, sosfiltfilt
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
SR = 44100
SRC_START = 0.0628  # first downbeat of the original recording
SRC_BEAT = 0.3750102
BEAT = 0.3
BAR = BEAT * 4
STEP = BEAT / 4
PAD = 0.060  # silence before bar 0
# Delay the time-stretcher adds to each version, measured on the drum stem.
STRETCH_LAG = {"f0": 0.0046, "f2": 0.0020, "h0": -0.006, "h12": -0.006}
RNG = np.random.default_rng(1212)

CHORDS = {
    "Fm": (5, 8, 0), "Ab": (8, 0, 3), "Bbm": (10, 1, 5), "Bb": (10, 2, 5), "C": (0, 4, 7),
    "Cm": (0, 3, 7), "Db": (1, 5, 8), "Eb": (3, 7, 10), "Go": (7, 10, 1),
}
# Two chords per original bar, read from the separated stems.
SRC_CHORDS = {
    18: "Fm Fm", 19: "Fm Eb", 20: "Fm Fm", 21: "Db Eb", 22: "Fm Fm", 23: "Fm Eb", 24: "Fm Fm", 25: "Db C",
    26: "Fm Fm", 27: "Fm Fm", 28: "Fm Fm", 29: "Fm Ab", 30: "Fm Fm", 31: "Fm Fm", 32: "Fm Fm", 33: "Fm Bbm",
    34: "Bbm Bbm", 35: "Bbm Bbm", 36: "Ab Eb", 37: "Fm Fm", 38: "Bbm Bbm", 39: "Bbm Bbm", 40: "Eb Eb", 41: "C C",
    42: "Fm Fm", 43: "Fm Eb", 44: "Fm Fm", 45: "Db Ab", 46: "Fm Fm", 47: "Fm Eb", 48: "Db Db", 49: "C Ab",
    50: "Fm Fm", 51: "Fm Eb", 52: "Fm Fm", 53: "Db Ab", 54: "Fm Fm", 55: "Fm Eb", 56: "Db Db", 57: "Eb Eb",
    58: "Fm Fm", 59: "Fm Fm", 60: "Fm Eb", 61: "Db Bbm", 62: "Fm Fm", 63: "Ab Ab", 64: "Bb Bb", 65: "C C",
    82: "Fm Fm", 83: "Fm Ab", 84: "Fm Fm", 85: "Db Eb", 86: "Fm Fm", 87: "Fm Eb", 88: "Fm Fm", 89: "Db Eb",
}
for _b in range(66, 82):
    SRC_CHORDS[_b] = SRC_CHORDS[_b - 24]

# Chorus vocal line (16th slot, length, midi), doubled by the lead synth.
CHORUS_LINE = [
    [(0, 4, 77), (4, 6, 77), (14, 2, 79)],
    [(0, 5, 80), (6, 5, 75), (12, 4, 77)],
    [(0, 4, 77), (4, 5, 77), (10, 3, 77)],
    [(0, 3, 80), (3, 6, 79), (9, 3, 79), (12, 2, 77), (14, 2, 75)],
    [(0, 4, 77), (4, 5, 77), (10, 3, 72), (14, 2, 79)],
    [(0, 5, 80), (6, 5, 75), (12, 4, 77)],
    [(2, 4, 72), (6, 8, 73), (14, 2, 72)],
    [(0, 4, 72), (5, 7, 72)],
    [(0, 4, 77), (4, 6, 77), (10, 3, 72), (14, 2, 79)],
    [(0, 4, 80), (4, 2, 79), (6, 5, 75), (12, 4, 77)],
    [(0, 4, 77), (4, 5, 77), (14, 2, 80)],
    [(0, 4, 80), (4, 4, 79), (8, 2, 80), (10, 2, 79), (12, 2, 77), (14, 2, 75)],
    [(0, 4, 77), (4, 4, 77), (8, 4, 77), (14, 2, 79)],
    [(0, 4, 80), (4, 7, 75), (12, 4, 77)],
    [(2, 10, 73), (13, 3, 75)],
    [(0, 8, 75), (8, 4, 80), (12, 1, 79), (13, 1, 77), (14, 2, 75)],
]


def hz(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def filt(x, lo=None, hi=None, order=2):
    if lo and hi:
        sos = butter(order, [lo, hi], "band", fs=SR, output="sos")
    elif lo:
        sos = butter(order, lo, "high", fs=SR, output="sos")
    else:
        sos = butter(order, hi, "low", fs=SR, output="sos")
    return sosfilt(sos, x, axis=0).astype(np.float32)


def fade(x, a=0.002, r=0.01):
    x = x.copy()
    na, nr = max(1, int(a * SR)), max(1, int(r * SR))
    env = np.ones(len(x), np.float32)
    env[:na] = np.linspace(0, 1, na)
    env[-nr:] *= np.linspace(1, 0, nr)
    return x * (env[:, None] if x.ndim == 2 else env)


def stereo(x, pan=0.0):
    return np.stack([x * np.cos((pan + 1) * np.pi / 4), x * np.sin((pan + 1) * np.pi / 4)], 1) * 1.414


# ---------------------------------------------------------------- source stems

def separate(path: Path) -> dict:
    key = hashlib.sha1(path.read_bytes()).hexdigest()[:12]
    cache = Path.home() / ".cache/remix/stems" / key
    names = ("drums", "bass", "other", "vocals")
    if not all((cache / f"{n}.wav").exists() for n in names):
        import torch
        from demucs.apply import apply_model
        from demucs.pretrained import get_model

        cache.mkdir(parents=True, exist_ok=True)
        wav, sr = sf.read(path, dtype="float32", always_2d=True)
        if sr != SR:
            raise SystemExit(f"{path}: 44.1kHz 음원이 필요합니다 (현재 {sr}Hz)")
        model = get_model("htdemucs").eval()
        x = torch.from_numpy(wav.T.copy())
        ref = x.mean(0)
        mu, sd = ref.mean(), ref.std()
        with torch.no_grad():
            out = apply_model(model, ((x - mu) / sd)[None], device="cpu", split=True, overlap=0.25)[0]
        for name, stem in zip(model.sources, out):
            sf.write(cache / f"{name}.wav", (stem * sd + mu).numpy().T, SR, subtype="FLOAT")
    return {n: cache / f"{n}.wav" for n in names}


def stretch(path: Path, tempo: float, semis: float, tag: str) -> np.ndarray:
    """Time-stretch a stem so that original bar 0 lands on sample 0."""
    out = path.with_name(f"{path.stem}_{tag}.wav")
    if not out.exists():
        voice = path.stem == "vocals"
        opts = f"tempo={tempo:.8f}:pitch={2 ** (semis / 12):.8f}:pitchq=quality:channels=together"
        opts += ":transients=mixed:formant=preserved" if voice else ":transients=crisp:detector=compound"
        subprocess.run([
            "ffmpeg", "-v", "error", "-y", "-i", path,
            "-af", f"atrim=start={SRC_START},asetpts=PTS-STARTPTS,rubberband={opts}",
            "-c:a", "pcm_f32le", out,
        ], check=True)
    x = sf.read(out, dtype="float32", always_2d=True)[0]
    lag = int(STRETCH_LAG[tag] * SR)
    return x[lag:] if lag > 0 else np.pad(x, ((-lag, 0), (0, 0)))


# ---------------------------------------------------------------- instruments

def saw(freq, n, phase=0.0):
    dt = freq / SR
    p = (phase + np.arange(n) * dt) % 1.0
    y = 2 * p - 1
    a = p < dt
    q = p[a] / dt
    y[a] -= q + q - q * q - 1
    b = p > 1 - dt
    q = (p[b] - 1) / dt
    y[b] -= q * q + q + q + 1
    return y.astype(np.float32)


_cache: dict = {}


def cached(fn):
    def wrap(*args):
        key = (fn.__name__, args)
        if key not in _cache:
            _cache[key] = fn(*args)
        return _cache[key]
    return wrap


@cached
def kick(root):
    n = int(0.30 * SR)
    t = np.arange(n) / SR
    f = root + 210 * np.exp(-t * 32) + 900 * np.exp(-t * 260)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR)
    env = np.exp(-t * 5.2) * np.clip((0.285 - t) / 0.05, 0, 1)
    y = np.tanh(4.2 * body * env) * 0.86 + 0.14 * np.tanh(14 * body * env)
    click = filt(RNG.standard_normal(n).astype(np.float32), 2500) * np.exp(-t * 700) * 0.55
    return stereo(fade(filt((y + click).astype(np.float32), 32), 0.0004, 0.01))


@cached
def snare(kind):
    n = int(0.24 * SR)
    t = np.arange(n) / SR
    tone = np.sin(2 * np.pi * (190 * t + 5 * (1 - np.exp(-t * 60)))) * np.exp(-t * 26)
    noise = np.stack([filt(RNG.standard_normal(n).astype(np.float32), 1300, 11000) for _ in range(2)], 1)
    decay = 17 if kind == "main" else 40
    y = noise * np.exp(-t * decay)[:, None] * 0.62 + stereo(tone.astype(np.float32)) * 0.75
    if kind == "main":
        for d in (0.009, 0.019):
            k = int(d * SR)
            y[k:] += noise[:-k] * np.exp(-t[:-k] * 60)[:, None] * 0.35
    return fade(np.tanh(1.7 * y).astype(np.float32), 0.0004)


@cached
def hat(kind):
    dur, dec = {"c": (0.05, 95), "o": (0.13, 24), "r": (0.30, 13)}[kind]
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = np.stack([filt(RNG.standard_normal(n).astype(np.float32), 7200) for _ in range(2)], 1)
    if kind == "r":
        ring = sum(np.sin(2 * np.pi * f * t) for f in (5240, 6830, 8110, 9470)) * 0.16
        y = y * 0.5 + ring[:, None].astype(np.float32)
    return fade((y * np.exp(-t * dec)[:, None]).astype(np.float32), 0.0004)


@cached
def crash(dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = np.stack([filt(RNG.standard_normal(n).astype(np.float32), 3600) for _ in range(2)], 1)
    ring = sum(np.sin(2 * np.pi * f * t + f) for f in (3170, 4210, 5330, 6790, 8350)) * 0.10
    return fade(((y + ring[:, None]) * np.exp(-t * 3.0 / dur)[:, None]).astype(np.float32), 0.0006, 0.2)


@cached
def bass(m, dur):
    n = int(dur * SR)
    f = hz(m)
    y = saw(f * 1.004, n) + saw(f * 0.996, n, 0.4) + 0.9 * np.sin(2 * np.pi * f * np.arange(n) / SR)
    y = filt(np.tanh(1.8 * y).astype(np.float32), None, 2600)
    return stereo(fade(y * np.exp(-np.arange(n) / SR * 3.5), 0.002, 0.012).astype(np.float32))


@cached
def supersaw(notes, dur, bright):
    n = int(dur * SR)
    out = np.zeros((n, 2), np.float32)
    for m in notes:
        for i, det in enumerate((-17, -11, -5, 0, 5, 11, 17)):
            v = saw(hz(m + det / 100), n, float(RNG.random()))
            out += stereo(v, (i - 3) / 3 * (1 if m % 2 else -1) * 0.85) * (0.9 if det else 1.2)
    out = filt(filt(out, 210), None, bright)
    return fade(out / (7 * len(notes)) ** 0.5 * 0.55, 0.004, 0.03)


@cached
def lead(m, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.004 * np.sin(2 * np.pi * 6 * t) * np.clip((t - 0.12) * 8, 0, 1)
    ph = np.cumsum(hz(m) * vib) / SR
    sq = np.tanh(6 * np.sin(2 * np.pi * ph))
    out = stereo((0.45 * sq).astype(np.float32))
    for det, pan in ((-9, -0.7), (9, 0.7), (-4, 0.3), (4, -0.3)):
        out += stereo(saw(hz(m + det / 100), n, 0.3), pan) * 0.45
    return fade(filt(filt(out, 350), None, 7500), 0.004, 0.03)


@cached
def harpsi(m):
    n = int(0.55 * SR)
    out = np.zeros(n, np.float32)
    for mm, g in ((m, 1.0), (m + 12, 0.45)):
        p = max(4, int(round(SR / hz(mm) - 0.5)))
        burst = np.zeros(n, np.float32)
        burst[:p] = RNG.uniform(-1, 1, p)
        a = np.zeros(p + 2)
        a[0], a[p], a[p + 1] = 1, -0.4965, -0.4965
        y = lfilter([1.0], a, burst).astype(np.float32)
        corr = hz(mm) * (p + 0.5) / SR
        idx = np.arange(n) * corr
        out += g * np.interp(idx, np.arange(n), y).astype(np.float32)
    out = filt(out, 380) * np.exp(-np.arange(n) / SR * 5)
    return fade((out / np.abs(out).max()).astype(np.float32), 0.0006, 0.05)


@cached
def organ(m, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros((n, 2), np.float32)
    for mul, g in ((0.5, 0.75), (1, 1.0), (1.5, 0.35), (2, 0.8), (3, 0.42), (4, 0.5), (6, 0.16), (8, 0.22)):
        f = hz(m) * mul
        if f > 9000:
            continue
        for side, det in ((0, -1.6), (1, 1.6)):
            out[:, side] += g * np.sin(2 * np.pi * f * 2 ** (det / 1200) * t + mul * side).astype(np.float32)
    return fade(out * 0.24, 0.006, 0.07)


@cached
def riser(dur):
    n = int(dur * SR)
    x = np.linspace(0, 1, n)
    out = np.zeros((n, 2), np.float32)
    bands = ((300, 900), (900, 2400), (2400, 6000), (6000, 14000))
    for i, (lo, hi) in enumerate(bands):
        w = np.clip(1 - np.abs(x * 3.4 - i) / 1.2, 0, 1)
        noise = np.stack([filt(RNG.standard_normal(n).astype(np.float32), lo, hi) for _ in range(2)], 1)
        out += (noise / noise.std() * 0.2) * w[:, None]
    f = 180 * 2 ** (x * 3)
    out += stereo((np.tanh(3 * np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.10).astype(np.float32))
    return fade((out * (x ** 1.7)[:, None]).astype(np.float32), 0.01, 0.004)


@cached
def downlift(dur):
    return fade(filt(riser(dur)[::-1], None, 5200) * 0.9, 0.002, 0.05)


@cached
def boom(root):
    n = int(1.6 * SR)
    t = np.arange(n) / SR
    f = root + 90 * np.exp(-t * 9)
    y = np.tanh(2.2 * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 2.6))
    return stereo(fade(y.astype(np.float32), 0.001, 0.2))


# ---------------------------------------------------------------- arrangement

class Song:
    def __init__(self, bars):
        self.n = int((PAD + bars * BAR + 2.5) * SR)
        self.bars = bars
        self.bus = {k: np.zeros((self.n, 2), np.float32) for k in ("drums", "bass", "music", "vocal", "fx", "room")}
        self.kicks: list[float] = []
        self.gaps: list[tuple[float, float]] = []
        self.score = [{"sec": "", "pitch": [0] * 32} for _ in range(bars)]

    @staticmethod
    def at(bar, slot=0.0):
        return PAD + bar * BAR + slot * STEP

    def add(self, bus, t, x, gain=1.0, send=0.0):
        a = int(round(t * SR))
        if a < 0:
            x, a = x[-a:], 0
        e = min(self.n, a + len(x))
        if e <= a:
            return
        self.bus[bus][a:e] += x[:e - a] * gain
        if send:
            self.bus["room"][a:e] += x[:e - a] * gain * send

    def mark(self, layer, bar, slot, strength=9, pitch=0):
        i = int(round(slot * 2))
        bar += i // 32
        i %= 32
        if not 0 <= bar < self.bars:
            return
        row = self.score[bar].setdefault(layer, [0] * 32)
        row[i] = max(row[i], int(strength))
        if pitch and pitch > self.score[bar]["pitch"][i]:
            self.score[bar]["pitch"][i] = int(pitch)

    def turn(self, bar, gain=1.0, down=2.0):
        """Reverse crash into a section, then an impact and a falling sweep."""
        rev = crash(1.9)[::-1]
        self.add("fx", self.at(bar) - 1.9, fade(rev, 0.3, 0.003), 0.16 * gain, 0.2)
        self.add("fx", self.at(bar), boom(43.65), 0.42 * gain, 0.35)
        if down:
            self.add("fx", self.at(bar), downlift(down), 0.45 * gain, 0.3)

    # drums
    def kick(self, bar, slot, root, gain=1.0):
        t = self.at(bar, slot)
        self.kicks.append(t)
        self.add("drums", t, kick(root), 0.46 * gain)
        self.mark("kick", bar, slot, 9 * gain)

    def snare(self, bar, slot, gain=1.0, kind="main"):
        self.add("drums", self.at(bar, slot), snare(kind), 0.42 * gain, 0.12)
        self.mark("snare", bar, slot, 9 * gain)

    def hat(self, bar, slot, kind="c", gain=1.0):
        self.add("drums", self.at(bar, slot), hat(kind), {"c": 0.075, "o": 0.13, "r": 0.11}[kind] * gain)
        self.mark("hat", bar, slot, (6 if kind != "c" else 3) * gain)

    def crash(self, bar, slot=0, gain=1.0):
        self.add("drums", self.at(bar, slot), crash(1.9), 0.19 * gain, 0.2)
        self.mark("crash", bar, slot, 9)


def voicing(name, key=0, low=60):
    out = []
    for pc in CHORDS[name]:
        m = low + (pc + key - low) % 12
        out.append(m)
    return tuple(sorted(out))


def root_midi(name, key, low):
    return low + (CHORDS[name][0] + key - low) % 12


def kick_root(name, key):
    return round(hz(root_midi(name, key, 28)), 3)  # E1..D#2


def chord_at(names, slot):
    return names.split()[0 if slot < 8 else 1]


ARPS = {
    "up": (0, 1, 2, 3, 4, 5, 4, 3, 2, 3, 4, 5, 6, 5, 4, 3),
    "toccata": (6, 3, 5, 3, 4, 3, 5, 3, 6, 4, 5, 4, 3, 2, 1, 2),
    "gallop": (3, 5, 4, 5, 6, 5, 4, 5, 3, 5, 4, 5, 7, 6, 5, 4),
}


def arp_note(name, key, idx, low):
    v = voicing(name, key, low)
    return v[idx % 3] + 12 * (idx // 3)


def arpeggio(s, bar, names, key, pattern, gain, low=65, slots=range(16)):
    for i in slots:
        m = arp_note(chord_at(names, i), key, ARPS[pattern][i], low)
        g = gain * (1.0 if i % 4 == 0 else 0.78)
        s.add("music", s.at(bar, i), stereo(harpsi(m), 0.35 if i % 2 else -0.35), g, 0.18)
        s.mark("arp", bar, i, 7 if i % 4 == 0 else 5, m)


def chords(s, bar, names, key, gain, rhythm, bright=6500, low=60):
    """rhythm: list of (slot, length) stabs."""
    for slot, ln in rhythm:
        name = chord_at(names, slot)
        v = voicing(name, key, low)
        notes = tuple(sorted(v + (v[0] + 12,)))
        s.add("music", s.at(bar, slot), supersaw(notes, round(ln * STEP - 0.004, 4), bright), gain, 0.12)
        s.mark("stab", bar, slot, 6 if ln >= 2 else 4)


def organ_chord(s, bar, names, key, gain, rhythm=((0, 8), (8, 8)), send=0.5):
    for slot, ln in rhythm:
        name = chord_at(names, slot)
        notes = voicing(name, key, 60) + (root_midi(name, key, 41), root_midi(name, key, 41) - 12)
        for m in notes:
            s.add("music", s.at(bar, slot), organ(m, round(ln * STEP, 4)), gain * 0.6, send)
        s.mark("stab", bar, slot, 7)


def organ_line(s, bar, notes, gain=0.75, octaves=(0, -12)):
    for slot, ln, m in notes:
        for o in octaves:
            s.add("music", s.at(bar, slot), organ(m + o, round(ln * STEP, 4)), gain, 0.55)
        s.mark("lead", bar, slot, 9, m)


def lead_line(s, bar, notes, key, gain):
    for slot, ln, m in notes:
        s.add("music", s.at(bar, slot), lead(m + key, round(ln * STEP * 0.96, 4)), gain, 0.22)
        s.mark("lead", bar, slot, 8, m + key)


def rolling_bass(s, bar, names, key, gain=0.36, slots=(2, 3)):
    for beat in range(4):
        for k in slots:
            i = beat * 4 + k
            s.add("bass", s.at(bar, i), bass(root_midi(chord_at(names, i), key, 40), 0.074), gain)
            s.mark("bass", bar, i, 4)


def four_floor(s, bar, names, key, extra=(), snares=(4, 12), ride=False, gain=1.0):
    for i in sorted({0, 4, 8, 12, *extra}):
        s.kick(bar, i, kick_root(chord_at(names, i), key), gain if i % 4 == 0 else gain * 0.86)
    for i in snares:
        s.snare(bar, i)
    for i in range(16):
        s.hat(bar, i, "c", 1.0 if i % 2 == 0 else 0.7)
        if i % 4 == 2:
            s.hat(bar, i, "r" if ride else "o")


def breakbeat(s, bar, names, key, var=0, gain=1.0):
    pats = (
        ((0, 2, 10), (4, 12), (7, 9, 15)),
        ((0, 2, 11), (4, 13), (7, 9, 15)),
        ((0, 3, 10, 11), (4, 12), (7, 9)),
        ((0, 2, 8, 10), (4, 12, 14), (7, 11, 13, 15)),
    )
    kicks, mains, ghosts = pats[var % 4]
    for i in kicks:
        s.kick(bar, i, kick_root(chord_at(names, i), key), 0.92 * gain)
    for i in mains:
        s.snare(bar, i, gain)
    for i in ghosts:
        s.snare(bar, i, 0.42 * gain, "ghost")
    for i in range(0, 16, 2):
        s.hat(bar, i, "o" if i % 8 == 6 else "c", 1.0)


def snare_roll(s, bar, start, steps, g0=0.35, g1=1.0):
    slots = [start + i * steps for i in range(int(round((16 - start) / steps)))]
    for j, i in enumerate(slots):
        s.snare(bar, i, g0 + (g1 - g0) * j / max(1, len(slots) - 1), "ghost")


def build_song(stems: dict) -> Song:
    fast = SRC_BEAT / BEAT
    v0, o0, d0 = (stretch(stems[k], fast, 0, "f0") for k in ("vocals", "other", "drums"))
    v2, o2, d2 = (stretch(stems[k], fast, 2, "f2") for k in ("vocals", "other", "drums"))
    slow = stretch(stems["vocals"], fast / 2, 0, "h0")
    slow_low = stretch(stems["vocals"], fast / 2, -12, "h12")
    voc = {0: filt(v0, 140), 2: filt(v2, 140)}
    # The new kick and bass own the low end.
    oth = {0: filt(o0, 190, order=3), 2: filt(o2, 190, order=3)}
    pluck = {0: filt(d0, 420, order=3), 2: filt(d2, 420, order=3)}

    def cut(x, bar, slot=0.0, length=16.0, bar_len=BAR, tail=0.0):
        a = max(0, int((bar * bar_len + slot * bar_len / 16) * SR))
        e = a + int((length * bar_len / 16 + tail) * SR)
        return fade(x[a:e], 0.003, max(0.006, tail))

    s = Song(105)

    def source(dst, src, n, key=0, v=1.0, o=1.0, d=0.55, vtail=0.25):
        if v:
            x = cut(voc[key], src, 0, 16 * n, tail=vtail)
            s.add("vocal", s.at(dst), x, v, 0.20)
        if o:
            s.add("music", s.at(dst), cut(oth[key], src, 0, 16 * n), o, 0.05)
        if d:
            s.add("music", s.at(dst), cut(pluck[key], src, 0, 16 * n), d)
        for k in range(n):
            s.score[dst + k]["src"] = [src + k, key, bool(v), bool(o)]

    def section(name, a, b):
        for k in range(a, b):
            s.score[k]["sec"] = name

    # 0-1  pipe organ toccata
    section("intro", 0, 10)
    organ_line(s, 0, [(0, 1, 84), (1, 1, 82), (2, 8, 84), (10, 1, 82), (11, 1, 80), (12, 1, 79), (13, 1, 77), (14, 2, 76)], 0.8)
    organ_line(s, 1, [(0, 8, 77)], 0.8)
    organ_line(s, 1, [(8 + i, 1, m) for i, m in enumerate((65, 67, 68, 70, 72, 73, 76, 79))], 0.7)
    s.add("fx", s.at(0), boom(43.65), 0.7, 0.3)
    s.crash(0, 0, 0.8)
    # 2-9  the original chorus over organ
    source(2, 42, 8, v=0.95, o=0.35, d=0.25)
    for k in range(8):
        names = SRC_CHORDS[42 + k]
        organ_chord(s, 2 + k, names, 0, 0.42)
        arpeggio(s, 2 + k, names, 0, "toccata", 0.26, slots=range(0, 16, 2) if k < 4 else range(16))
        if k >= 4:
            for i in (0, 8) if k < 6 else (0, 4, 8, 12):
                s.kick(2 + k, i, kick_root(chord_at(names, i), 0), 0.8)
    s.crash(2)
    s.crash(6, 0, 0.7)

    # 10-13  stutter build, shout, silence
    section("build", 10, 14)
    chop = cut(voc[0], 42, 0, 4)
    for b in range(10, 13):
        names = "Fm Fm" if b < 12 else "C C"
        rate = {10: 4, 11: 2, 12: 1}[b]
        for i in np.arange(0, 16, rate):
            piece = fade(chop[:int(rate * STEP * SR)], 0.002, 0.008)
            s.add("vocal", s.at(b, i), piece, 0.75, 0.25)
            s.mark("voc", b, i, 8, 77)
        for i in range(0, 16, 4 if b == 10 else 2):
            s.kick(b, i, kick_root(chord_at(names, i), 0), 0.85)
        organ_chord(s, b, names, 0, 0.34, ((0, 16),))
    snare_roll(s, 11, 0, 2, 0.3, 0.6)
    snare_roll(s, 12, 0, 1, 0.45, 1.0)
    s.add("fx", s.at(10), riser(round(3 * BAR, 4)), 0.8)
    s.add("vocal", s.at(13), cut(voc[0], 8, 0, 15, tail=0.05), 1.15, 0.45)
    s.score[13]["src"] = [8, 0, True, False]
    s.kick(13, 0, 43.65)
    s.crash(13, 0, 0.9)
    snare_roll(s, 13, 12, 1, 0.6, 1.0)
    for i in (12, 13, 14, 15):
        s.kick(13, i, 43.65, 0.9)
    s.turn(14, 1.2)
    s.turn(46, 1.1)

    # 14-29  drop: the original riff on a hardcore kick
    section("drop", 14, 30)
    for rep in range(2):
        source(14 + rep * 8, 18, 8, v=0, o=1.25, d=0.8)
        for k in range(8):
            b = 14 + rep * 8 + k
            names = SRC_CHORDS[18 + k]
            fill = k % 4 == 3
            four_floor(s, b, names, 0, extra=(10, 14) if fill else ((14,) if k % 2 else ()), snares=(4, 12))
            rolling_bass(s, b, names, 0)
            chords(s, b, names, 0, 0.20 if rep == 0 else 0.27, ((0, 3), (3, 3), (6, 2), (8, 3), (11, 3), (14, 2)))
            if rep:
                arpeggio(s, b, names, 0, "gallop", 0.22)
                lead_line(s, b, CHORUS_LINE[k % 4 if k < 4 else 8 + k], 0, 0.15)
                for i in (0, 3, 6) if k % 2 == 0 else (0, 2, 4, 6, 7):
                    s.add("vocal", s.at(b, i), fade(chop[:int((2 if i < 6 else 1) * STEP * SR)], 0.002, 0.01), 0.7, 0.25)
                    s.mark("voc", b, i, 7, 77)
            if fill:
                snare_roll(s, b, 12, 0.5 if k == 7 else 1, 0.5, 0.9)
        s.crash(14 + rep * 8)
        s.crash(18 + rep * 8, 0, 0.7)
    s.add("vocal", s.at(21, 0), cut(voc[0], 17, 0, 14, tail=0.1), 0.85, 0.3)
    for b, slots in ((17, (8, 10, 12, 13, 14, 15)), (25, (8, 9, 10, 12, 14, 15))):
        for i in slots:
            s.add("vocal", s.at(b, i), fade(chop[:int(STEP * SR)], 0.002, 0.008), 0.6, 0.2)
            s.mark("voc", b, i, 7, 77)

    # 30-45  verse on breakbeats, then the pre-chorus climbs
    section("verse", 30, 38)
    source(30, 26, 16, v=1.5, o=1.0, d=0.55)
    for k in range(8):
        b, names = 30 + k, SRC_CHORDS[26 + k]
        breakbeat(s, b, names, 0, k)
        for i in (0, 3, 6, 8, 11, 14):
            s.add("bass", s.at(b, i), bass(root_midi(chord_at(names, i), 0, 40), 0.15), 0.36)
            s.mark("bass", b, i, 4)
        if k >= 4:
            organ_chord(s, b, names, 0, 0.18, ((0, 2), (6, 2), (12, 2)), 0.35)
    s.crash(30)
    s.turn(30)
    s.gaps.append((s.at(29, 14), s.at(30)))
    section("pre", 38, 46)
    for k in range(8):
        b, names = 38 + k, SRC_CHORDS[34 + k]
        organ_chord(s, b, names, 0, 0.24, ((0, 8), (8, 8)), 0.4)
        if k < 4:
            breakbeat(s, b, names, 0, k + 1, 0.95)
        elif k < 7:
            four_floor(s, b, names, 0, extra=(2, 6, 10, 14) if k == 6 else (), snares=())
            snare_roll(s, b, 0, 4 if k == 4 else 2 if k == 5 else 1, 0.35, 0.8)
        arpeggio(s, b, names, 0, "up", 0.16 + 0.02 * k, slots=range(0, 16, 2) if k < 4 else range(16 if k < 7 else 8))
        if k < 7:
            rolling_bass(s, b, names, 0, 0.32)
    s.crash(38, 0, 0.8)
    s.add("fx", s.at(42), riser(round(3.5 * BAR, 4)), 0.65)
    s.kick(45, 0, kick_root("C", 0))
    s.crash(45, 0, 0.7)
    for i in (8, 10, 12, 13, 14, 15):
        s.kick(45, i, kick_root("C", 0), 0.95)
        s.snare(45, i, 0.6 + 0.05 * (i - 8), "ghost")

    # 46-61 chorus, 78-93 final chorus a whole tone up
    for start, src, key in ((46, 42, 0), (78, 66, 2)):
        final = key != 0
        section("final" if final else "chorus", start, start + 16)
        source(start, src, 16, key, v=1.45 if final else 1.35, o=0.9, d=0.5, vtail=0.4)
        for k in range(16):
            b, names = start + k, SRC_CHORDS[src + k]
            fill = k % 4 == 3
            extra = {14, 15} if fill else ({14} if k % 2 else set())
            if final:
                extra |= {6} if k % 2 else {10}
            four_floor(s, b, names, key, extra=extra, ride=final)
            rolling_bass(s, b, names, key, 0.34)
            chords(s, b, names, key, 0.25 if final else 0.23, ((0, 2), (2, 2), (4, 2), (6, 2), (8, 2), (10, 2), (12, 2), (14, 2)), 5200)
            lead_line(s, b, CHORUS_LINE[k], key, 0.13)
            if final or k >= 8:
                arpeggio(s, b, names, key, "toccata" if k % 8 < 4 else "gallop", 0.24 if final else 0.18)
            if final:
                organ_chord(s, b, names, key, 0.17, ((0, 8), (8, 8)), 0.3)
            if fill:
                snare_roll(s, b, 12, 0.5 if k % 8 == 7 else 1, 0.5, 0.95)
            if k % 4 == 0:
                s.crash(b, 0, 1.0 if k % 8 == 0 else 0.75)

    # 62-69  solo with harpsichord on double-time kicks
    section("solo", 62, 70)
    source(62, 58, 8, v=0.9, o=1.3, d=0.85)
    for k in range(8):
        b, names = 62 + k, SRC_CHORDS[58 + k]
        extra = (2, 6, 10, 14) if k >= 4 else (6, 14)
        four_floor(s, b, names, 0, extra=extra if k < 7 else (2, 6, 8, 10, 12, 13, 14, 15))
        rolling_bass(s, b, names, 0, 0.36, (3,) if k >= 4 else (2, 3))
        chords(s, b, names, 0, 0.18, ((0, 3), (3, 3), (6, 2), (8, 3), (11, 3), (14, 2)))
        arpeggio(s, b, names, 0, ("toccata", "up", "gallop", "up")[k % 4], 0.33, low=65 if k < 6 else 72)
        if k in (3, 7):
            snare_roll(s, b, 12 if k == 3 else 8, 1 if k == 3 else 0.5, 0.5, 1.0)
    s.crash(62)
    s.turn(62, 0.8)
    s.crash(66, 0, 0.8)

    # 70-77  half-time gothic breakdown, then the lift into the new key
    section("break", 70, 78)
    x = cut(filt(slow, 150), 42, 0, 16 * 3, bar_len=BAR * 2, tail=0.5)
    s.add("vocal", s.at(70), x, 1.0, 0.65)
    s.add("vocal", s.at(70), cut(filt(slow_low, 90), 42, 0, 16 * 3, bar_len=BAR * 2, tail=0.5), 0.42, 0.5)
    for b, rate in ((76, 4), (77, 2)):
        for i in range(0, 14, rate):
            piece = fade(chop[:int(min(rate, 3) * STEP * SR)], 0.002, 0.01)
            s.add("vocal", s.at(b, i), piece, 0.7 + 0.1 * (b - 76), 0.3)
            s.mark("voc", b, i, 7, 77)
    slow_chords = ("Fm Fm", "Fm Fm", "Fm Fm", "Eb Eb", "Fm Fm", "Fm Fm", "Bbm Bbm", "Bb C")
    for k in range(8):
        b, names = 70 + k, slow_chords[k]
        s.score[b]["slow"] = 42 + k / 2
        organ_chord(s, b, names, 0, 0.42, ((0, 8), (8, 8)), 0.6)
        if k < 6:
            s.kick(b, 0, kick_root(chord_at(names, 0), 0))
            s.kick(b, 6 if k % 2 else 10, kick_root(chord_at(names, 8), 0), 0.8)
            s.snare(b, 8, 1.0)
            s.hat(b, 4, "o")
            s.hat(b, 12, "o")
        arpeggio(s, b, names, 0, "toccata", 0.22, slots=range(0, 16, 2) if k < 4 else range(16))
    s.turn(70, 1.5, 3.0)
    s.gaps.append((s.at(69, 14), s.at(70)))
    s.gaps.append((s.at(77, 14), s.at(78)))
    s.turn(78, 1.2)
    s.crash(70)
    s.crash(74, 0, 0.8)
    s.add("fx", s.at(74), riser(round(4 * BAR - 0.15, 4)), 0.85)
    for i in range(0, 16, 2):
        s.kick(76, i, kick_root("Bbm", 0), 0.85)
    snare_roll(s, 76, 0, 2, 0.4, 0.7)
    for i in range(0, 14):
        s.kick(77, i, kick_root(chord_at("Bb C", i), 0), 0.9)
    snare_roll(s, 77, 0, 1, 0.5, 1.0)

    # 94-101  outro riff at full speed, 102 last cadence
    section("outro", 94, 105)
    source(94, 82, 8, 2, v=0.9, o=1.3, d=0.85)
    for k in range(8):
        b, names = 94 + k, SRC_CHORDS[82 + k]
        extra = (2, 6, 10, 14) if k >= 4 else ((6, 14) if k % 2 else (10,))
        four_floor(s, b, names, 2, extra=extra, ride=True)
        rolling_bass(s, b, names, 2, 0.38, (3,) if k >= 4 else (2, 3))
        chords(s, b, names, 2, 0.24, ((0, 3), (3, 3), (6, 2), (8, 3), (11, 3), (14, 2)))
        arpeggio(s, b, names, 2, "gallop" if k % 2 else "toccata", 0.30)
        if k in (3, 7):
            snare_roll(s, b, 8 if k == 7 else 12, 0.5 if k == 7 else 1, 0.5, 1.0)
    s.crash(94)
    s.turn(94, 1.0)
    s.crash(98, 0, 0.8)
    s.turn(102, 1.4, 2.4)
    organ_line(s, 102, [(0, 1, 86), (1, 1, 84), (2, 8, 86), (10, 1, 84), (11, 1, 82), (12, 1, 81), (13, 1, 79), (14, 2, 78)], 0.85)
    s.kick(102, 0, kick_root("Fm", 2))
    s.kick(102, 2, kick_root("Fm", 2))
    s.crash(102)
    snare_roll(s, 102, 10, 1, 0.5, 1.0)
    organ_line(s, 103, [(0, 14, 79)], 0.85)
    organ_chord(s, 103, "Fm Fm", 2, 0.55, ((0, 14),), 0.7)
    s.kick(103, 0, kick_root("Fm", 2))
    s.crash(103)
    s.add("fx", s.at(103), boom(49.0), 0.9, 0.5)
    return s


# ---------------------------------------------------------------- mixdown

def reverb(x, seconds=1.9):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    out = np.zeros_like(x)
    for ch in range(2):
        ir = filt(RNG.standard_normal(n).astype(np.float32), 320, 7000) * np.exp(-t * 6.9 / seconds)
        ir[:int(0.014 * SR)] = 0
        ir /= np.sqrt(np.sum(ir ** 2))
        out[:, ch] = fftconvolve(x[:, ch], ir)[:len(x)]
    return out


def limit(x, ceiling=0.93, look=0.004):
    k = int(look * SR)
    peak = maximum_filter1d(np.abs(x).max(1), 2 * k + 1)
    gain = np.minimum(1.0, ceiling / np.maximum(peak, 1e-9))
    win = np.hanning(2 * k + 1)
    return x * np.convolve(gain, win / win.sum(), "same")[:, None].astype(np.float32)


def mixdown(s: Song) -> np.ndarray:
    duck = np.zeros(s.n, np.float32)
    n = int(0.26 * SR)
    shape = np.exp(-np.arange(n) / SR * 13) * np.clip((0.26 - np.arange(n) / SR) / 0.08, 0, 1)
    for t in s.kicks:
        a = int(t * SR)
        duck[a:a + n] = np.maximum(duck[a:a + n], shape[:max(0, s.n - a)])
    # Eighth-note echo widens the voice without blurring consonants.
    v = s.bus["vocal"]
    e = int(BEAT * SR)
    echo = np.zeros_like(v)
    echo[e:] = filt(v, 500, 5000)[:-e][:, ::-1] * 0.16
    v = v + echo
    room = reverb(s.bus["room"])
    music = s.bus["music"]
    for a, e in s.gaps:
        i, j = int(a * SR), int(e * SR)
        for bus in (music, s.bus["bass"], v):
            bus[i:j] *= np.linspace(1, 0, j - i)[:, None] ** 4
    # Open a pocket for the voice in the synths, and calm the 3-7kHz pile-up.
    level = np.abs(v).max(1)
    level = maximum_filter1d(level, int(0.05 * SR))
    win = np.hanning(int(0.08 * SR))
    level = np.convolve(level, win / win.sum(), "same")
    level = np.clip(level / np.percentile(level[level > 0.02], 75), 0, 1).astype(np.float32)
    voice_band = sosfiltfilt(butter(1, [900, 4800], "band", fs=SR, output="sos"), music, axis=0).astype(np.float32)
    music = music - voice_band * (0.58 * level)[:, None]
    harsh = sosfiltfilt(butter(1, [3200, 7000], "band", fs=SR, output="sos"), music, axis=0).astype(np.float32)
    music = music - harsh * 0.32
    presence = sosfiltfilt(butter(1, [2000, 5200], "band", fs=SR, output="sos"), v, axis=0).astype(np.float32)
    v = v + presence * 0.22
    mix = s.bus["drums"].copy()
    mix += s.bus["bass"] * (1 - 0.9 * duck)[:, None]
    mix += music * (1 - 0.55 * duck)[:, None]
    mix += v * (1 - 0.15 * duck)[:, None]
    mix += s.bus["fx"]
    mix += room * (1 - 0.5 * duck)[:, None] * 0.5
    mix = filt(mix, 34, order=4)
    mix = mix / np.percentile(np.abs(mix), 99.5) * 0.92
    mix = limit(np.tanh(mix * 0.9) / 0.9, 0.89)
    end = int(s.at(s.bars) * SR)
    mix[end:] *= np.linspace(1, 0, len(mix) - end)[:, None] ** 2
    return mix


# ---------------------------------------------------------------- rhythm score

def onsets(x, start, step, count, lo, hi):
    """Attack strength of each grid slot (0..9), relative to the loud slots."""
    mono = x.mean(1) if x.ndim == 2 else x
    y = sosfiltfilt(butter(3, [lo, hi], "band", fs=SR, output="sos"), mono) ** 2
    hop = 88
    k = np.hanning(400)
    env = np.sqrt(np.convolve(y, k / k.sum(), "same")[::hop] + 1e-10)
    floor = np.percentile(env, 92) * 0.05
    grid = (start + np.arange(count) * step) * SR / hop
    out = np.zeros(count)
    for i, g in enumerate(grid):
        a = int(g)
        before = env[max(0, a - 12):max(1, a - 2)]
        after = env[a:a + 14]
        if len(after) and len(before):
            out[i] = max(0.0, np.log((after.max() + floor) / (before.min() + floor))) * min(1.0, after.max() / floor / 6)
    ref = np.percentile(out[out > 0.05], 90) if np.any(out > 0.05) else 1.0
    return np.clip(np.round(out / ref * 8), 0, 9).astype(int)


def encode(rows):
    return "".join(str(int(v)) for v in rows)


def score_original(stems: dict) -> dict:
    raw = {k: sf.read(p, dtype="float32", always_2d=True)[0] for k, p in stems.items()}
    bars = 91
    step = SRC_BEAT / 8
    n = bars * 32
    layers = {
        "kick": onsets(raw["drums"], SRC_START, step, n, 35, 130),
        "snare": onsets(raw["drums"], SRC_START, step, n, 1200, 5000),
        "hat": onsets(raw["drums"], SRC_START, step, n, 7000, 15000),
        "riff": onsets(raw["other"], SRC_START, step, n, 300, 6000),
        "voc": onsets(raw["vocals"], SRC_START, step, n, 250, 5000),
    }
    pitch = contour(raw["other"] + raw["vocals"], SRC_START, step, n)
    mix = sum(raw.values())
    bounds = [int((SRC_START + b * 32 * step) * SR) for b in range(bars + 1)]
    loud = [float(np.sqrt(np.mean(mix[a:e] ** 2))) for a, e in zip(bounds, bounds[1:])]
    peak_loud = max(loud)
    out = []
    for b in range(bars):
        row = {"sec": original_section(b), "loud": round(loud[b] / peak_loud, 2)}
        row.update({k: encode(v[b * 32:b * 32 + 32]) for k, v in layers.items() if v[b * 32:b * 32 + 32].any()})
        row["pitch"] = [int(p) for p in pitch[b * 32:b * 32 + 32]]
        out.append(row)
    return {"offset": round(SRC_START * 1000 + 1), "bpm": 160, "bars": out}


def original_section(b):
    for name, a, e in (("intro", 0, 8), ("shout", 8, 9), ("drop", 9, 17), ("shout", 17, 18), ("drop", 18, 26),
                       ("verse", 26, 34), ("pre", 34, 42), ("chorus", 42, 58), ("solo", 58, 66),
                       ("chorus", 66, 82), ("outro", 82, 91)):
        if a <= b < e:
            return name
    return "outro"


def contour(x, start, step, count):
    """Brightest tonal peak (midi) near each slot; 0 when silent."""
    mono = filt(x.mean(1), 220)
    size = 4096
    win = np.hanning(size)
    f = np.fft.rfftfreq(size, 1 / SR)
    keep = (f > 230) & (f < 2200)
    out = np.zeros(count, int)
    for i in range(count):
        a = int((start + i * step) * SR)
        seg = mono[a:a + size]
        if len(seg) < size:
            break
        mag = np.abs(np.fft.rfft(seg * win))[keep] / np.sqrt(f[keep])
        if mag.max() > 0.02:
            out[i] = int(round(69 + 12 * np.log2(f[keep][mag.argmax()] / 440)))
    return out


def score_remix(s: Song, stems: dict) -> dict:
    fast = SRC_BEAT / BEAT
    v = {0: stretch(stems["vocals"], fast, 0, "f0")}
    o = {0: stretch(stems["other"], fast, 0, "f0")}
    n = 95 * 32
    voc = onsets(v[0], 0, STEP / 2, n, 250, 5000)
    riff = onsets(o[0], 0, STEP / 2, n, 300, 6000)
    pitch = contour(o[0] + v[0], 0, STEP / 2, n)
    out = []
    for row in s.score:
        src = row.pop("src", None)
        row.pop("slow", None)
        if src:
            sb, key, has_v, has_o = src
            rng = slice(sb * 32, sb * 32 + 32)
            if has_v:
                row["voc"] = list(np.maximum(row.get("voc", [0] * 32), voc[rng]))
            if has_o:
                row["riff"] = list(riff[rng])
            row["pitch"] = [int(p) or (int(q) + key if q else 0) for p, q in zip(row["pitch"], pitch[rng])]
        out.append({k: (encode(v) if isinstance(v, list) and k != "pitch" else v) for k, v in row.items()})
    return {"offset": round(PAD * 1000), "bpm": 200, "bars": out}


def dump(path: Path, data: dict):
    head = {k: v for k, v in data.items() if k != "bars"}
    lines = ",\n".join("  " + json.dumps(b, ensure_ascii=False, separators=(",", ":")) for b in data["bars"])
    path.write_text(json.dumps(head, ensure_ascii=False)[:-1] + ',\n "bars": [\n' + lines + "\n]}\n", encoding="utf-8")


def main():
    cli = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    cli.add_argument("source", type=Path, nargs="?", default=ROOT / "raw_audio/Over Me - SSOMbo.wav")
    cli.add_argument("--out", type=Path, default=ROOT / "raw_audio/b12.wav")
    args = cli.parse_args()
    stems = separate(args.source)
    song = build_song(stems)
    mix = mixdown(song)
    sf.write(args.out, mix, SR, subtype="PCM_16")
    scores = ROOT / "tools/scores"
    scores.mkdir(exist_ok=True)
    dump(scores / "b01.json", score_original(stems))
    dump(scores / "b12.json", score_remix(song, stems))
    print(f"{args.out}: {len(mix) / SR:.1f}s, {song.bars} bars, {len(song.kicks)} kicks")


if __name__ == "__main__":
    main()
