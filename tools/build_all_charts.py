"""Build audio-synced 4K story archives and field music. Python 3.10+, numpy, ffprobe, ffmpeg."""
import argparse
from collections import deque
import json
import math
from pathlib import Path
import random
import shutil
import subprocess
import tempfile
import zipfile

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
TRACKS = json.loads((ROOT / "data/story_tracks.json").read_text(encoding="utf-8"))
FIELD = "title town mine highway lake market snow cave tower castle showtime".split()
AUDIO = (".ogg", ".wav", ".mp3", ".flac", ".m4a", ".mp4")

# Style-specific lane & chord traits (max chord size, allows_rest, ln_rate)
STYLE_CFG = {
    "stairs":     {"max_k": 2, "rest_bias": 0.30, "ln_bias": 0.05},
    "jumpstream": {"max_k": 2, "rest_bias": 0.24, "ln_bias": 0.05},
    "denim":      {"max_k": 3, "rest_bias": 0.20, "ln_bias": 0.05},
    "swing":      {"max_k": 2, "rest_bias": 0.22, "ln_bias": 0.28},
    "ln_tech":    {"max_k": 3, "rest_bias": 0.18, "ln_bias": 0.45},
    "chordjack":  {"max_k": 3, "rest_bias": 0.16, "ln_bias": 0.08},
    "handstream": {"max_k": 3, "rest_bias": 0.14, "ln_bias": 0.12},
    "inverse":    {"max_k": 3, "rest_bias": 0.10, "ln_bias": 0.55},
    "roll":       {"max_k": 3, "rest_bias": 0.12, "ln_bias": 0.10},
    "delta":      {"max_k": 4, "rest_bias": 0.10, "ln_bias": 0.15},
    "epsilon":    {"max_k": 4, "rest_bias": 0.08, "ln_bias": 0.35},
}


def analyze_audio(ogg_path: Path, sr: int = 22050, n_fft: int = 1024, hop: int = 256) -> dict:
    """Decode audio via ffmpeg and extract RMS energy, spectral flux (onsets), and spectral centroid."""
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(ogg_path),
        "-ac", "1", "-ar", str(sr), "-f", "f32le", "-",
    ])
    y = np.frombuffer(raw, dtype=np.float32)
    if y.size < n_fft:
        return {"times_ms": np.array([0.0]), "rms": np.array([1.0]), "flux": np.array([1.0]), "centroid": np.array([0.5])}

    n_frames = 1 + (y.size - n_fft) // hop
    idx = np.arange(n_fft)[None, :] + np.arange(n_frames)[:, None] * hop
    frames = y[idx]
    window = np.hanning(n_fft).astype(np.float32)
    rms = np.sqrt(np.mean(frames * frames, axis=1) + 1e-12)

    spec = np.abs(np.fft.rfft(frames * window[None, :], axis=1))
    # Log-compressed magnitude makes drum hits & melodic attacks equally clear
    log_spec = np.log1p(spec * 12.0)
    diff = np.diff(log_spec, axis=0, prepend=log_spec[:1])
    flux = np.sum(np.maximum(0.0, diff), axis=1)

    freqs = np.fft.rfftfreq(n_fft, d=1.0 / sr)
    spec_sum = np.sum(spec, axis=1) + 1e-9
    centroid = np.sum(spec * freqs[None, :], axis=1) / spec_sum

    # Normalize robustly with percentiles (5th..95th)
    def norm01(v: np.ndarray) -> np.ndarray:
        lo, hi = np.percentile(v, 5), np.percentile(v, 95)
        if hi <= lo + 1e-9:
            return np.full_like(v, 0.5)
        return np.clip((v - lo) / (hi - lo), 0.0, 1.5)

    times_ms = (np.arange(n_frames) * hop + n_fft / 2.0) * (1000.0 / sr)
    return {
        "times_ms": times_ms,
        "rms": norm01(rms),
        "flux": norm01(flux),
        "centroid": np.clip(norm01(centroid), 0.0, 1.0),
    }


def sample_window(feat: dict, t_ms: float, half_win_ms: float = 28.0) -> tuple[float, float, float]:
    """Return (peak_flux, mean_rms, mean_centroid) around timestamp t_ms."""
    times = feat["times_ms"]
    lo = int(np.searchsorted(times, t_ms - half_win_ms, side="left"))
    hi = int(np.searchsorted(times, t_ms + half_win_ms, side="right"))
    lo = max(0, min(lo, times.size - 1))
    hi = max(lo + 1, min(hi, times.size))
    return (
        float(np.max(feat["flux"][lo:hi])),
        float(np.mean(feat["rms"][lo:hi])),
        float(np.mean(feat["centroid"][lo:hi])),
    )


def apply_adjust(t: int, track: dict) -> int:
    for begin, stop, shift in track.get("adjust_ms", []):
        if begin <= t < stop:
            return t + shift
    return t


def build_notes(sid: str, track: dict, duration: float, feat: dict) -> list[tuple[int, int, int]]:
    rng = random.Random(sid)
    beat = 60000.0 / track["bpm"]
    style = track["style"]
    start = track["offset"] + beat * 4.0
    end = duration * 1000.0 - 1600.0
    bars = math.floor((end - start) / (4.0 * beat))
    if bars < 1:
        raise ValueError(f"{sid}: audio too short")

    # Pre-sample audio features for every bar (16 sixteenth-note slots per bar)
    bar_slots = []
    bar_energies = []
    for bar in range(bars):
        slots = []
        rms_sum = 0.0
        for i in range(16):
            pos = i / 4.0
            if style == "swing" and (bar % 2 == 1) and (i % 2 == 1):
                pos += 1.0 / 12.0
            t = apply_adjust(round(start + (bar * 4.0 + pos) * beat), track)
            flx, rms, cen = sample_window(feat, t, half_win_ms=max(20.0, beat * 0.14))
            slots.append((pos, t, flx, rms, cen))
            rms_sum += rms
        bar_slots.append(slots)
        bar_energies.append(rms_sum / 16.0)

    # Identify active (non-silent) musical bars
    active_bars = [b for b, e in enumerate(bar_energies) if e >= 0.045]
    if len(active_bars) < max(4, bars // 4):
        active_bars = list(range(bars))

    # Overjoy (b01): keep boss-tier impossible density while honoring audio energy & drops
    if style == "overjoy":
        notes = []
        busy = [-1000] * 4
        for bar in active_bars:
            e = bar_energies[bar]
            if bar % 8 == 7:
                rows = [(i / 8.0, 4) for i in range(32)]
            elif bar % 4 == 1:
                rows = [(i / 16.0, 2 if i % 8 == 0 else 1) for i in range(64)]
            else:
                rows = [(i / 8.0, 2) for i in range(32)]
            rot = rng.randrange(4)
            for i, (pos, k) in enumerate(rows):
                t = apply_adjust(round(start + (bar * 4.0 + pos) * beat), track)
                free = [l for l in range(4) if t >= busy[l]]
                stairs = (i + rot) % 4
                order = [(stairs + d) % 4 for d in (0, 2, 1, 3)]
                lanes = [l for l in order if l in free][:k]
                for lane in lanes:
                    notes.append((t, lane, t))
                    busy[lane] = t + 12
        return sorted(notes)

    cfg = STYLE_CFG[style]
    max_k = cfg["max_k"]
    rest_bias = cfg["rest_bias"]
    ln_bias = cfg["ln_bias"]

    # Map normalized bar energy -> per-bar note budget so quiet parts are sparse, drops are dense,
    # and the overall average NPS matches track["nps"] closely.
    active_span_sec = ((active_bars[-1] - active_bars[0] + 1) * 4.0 * beat) / 1000.0
    hold_comp = 1.14 if style == "inverse" else (1.08 if style == "epsilon" else 1.02)
    total_target_notes = track["nps"] * active_span_sec * hold_comp
    bar_sec = (4.0 * beat) / 1000.0
    max_bar_notes = min(16 * max_k, math.floor(track["peak"] * bar_sec))
    min_bar_notes = max(4, math.floor(track["nps"] * bar_sec * 0.42))

    # Raw energy weights (0.45 in quiet sections .. 1.35 in loud drops)
    raw_weights = [0.45 + 0.90 * min(1.2, bar_energies[b]) for b in active_bars]
    w_sum = sum(raw_weights) + 1e-9
    bar_budgets = {}
    for b, w in zip(active_bars, raw_weights):
        budget = round(total_target_notes * (w / w_sum))
        bar_budgets[b] = max(min_bar_notes, min(max_bar_notes, budget))

    notes = []
    busy = [-1000] * 4
    last_lanes = [0]
    prev_centroid = 0.5
    lane_cursor = 1

    for bar in active_bars:
        slots = bar_slots[bar]
        budget = bar_budgets[bar]
        bar_e = bar_energies[bar]

        # Score each 16th-note slot by real audio onset (flux) + energy + subtle beat anchor
        scores = []
        for i, (pos, t, flx, rms, cen) in enumerate(slots):
            beat_bonus = 0.22 if (i % 4 == 0) else (0.10 if (i % 2 == 0) else 0.0)
            score = flx * 1.15 + rms * 0.45 + beat_bonus
            scores.append((score, i))
        scores.sort(reverse=True)

        # Allocate chord sizes (0..max_k) strictly favoring the strongest musical onsets
        chord_k = [0] * 16
        # First pass: place single notes on top musical onsets (allowing real rests on quiet slots)
        active_slot_cap = 16 if budget >= 16 else max(6, round(16 * (1.0 - rest_bias * (1.0 - min(1.0, bar_e)))))
        active_slot_cap = min(16, max(active_slot_cap, math.ceil(budget / max_k)))
        remaining = budget
        for _, idx in scores[:active_slot_cap]:
            if remaining <= 0:
                break
            chord_k[idx] = 1
            remaining -= 1

        # Subsequent passes: stack chords (jumps/hands/quads) on the strongest transient peaks
        for cap in range(2, max_k + 1):
            if remaining <= 0:
                break
            for _, idx in scores:
                if remaining <= 0:
                    break
                if chord_k[idx] == cap - 1:
                    chord_k[idx] = cap
                    remaining -= 1

        # Optional 32nd/24th-note vocal/drum fill on beat 4 when beat 4 has a huge onset peak
        beat4_flux = max(slots[12][2], slots[13][2], slots[14][2], slots[15][2])
        do_fill = (bar % 4 == 3) and (beat4_flux > 0.72) and (style in ("stairs", "roll", "delta", "epsilon", "handstream"))

        for i in range(16):
            if do_fill and i >= 12:
                continue
            k = chord_k[i]
            if k <= 0:
                continue
            pos, t, flx, rms, cen = slots[i]
            free = [l for l in range(4) if t >= busy[l]]
            if not free:
                continue

            # Pitch/centroid contour guides melodic lane direction!
            dc = cen - prev_centroid
            if dc > 0.07:
                lane_cursor = (lane_cursor + 1) % 4
            elif dc < -0.07:
                lane_cursor = (lane_cursor - 1) % 4
            elif style in ("stairs", "roll", "delta"):
                lane_cursor = (lane_cursor + (1 if bar % 2 == 0 else -1)) % 4
            prev_centroid = cen

            if style == "denim":
                order = [0, 2, 1, 3] if i % 2 == 0 else [1, 3, 0, 2]
            elif style in ("chordjack", "swing", "epsilon") and k >= 2:
                order = [0, 2, 3, 1] if (i % 4 < 2) else [1, 3, 0, 2]
            elif style in ("stairs", "ln_tech", "roll", "delta"):
                order = [(lane_cursor + d) % 4 for d in (0, 2, 1, 3)]
            else:
                order = [(lane_cursor + d) % 4 for d in (0, 1, 2, 3)]
                # Avoid unintentional minijacks unless onset is a strong accent
                if flx < 0.85:
                    order.sort(key=lambda l: l in last_lanes)

            lanes = [l for l in order if l in free][:k]
            if not lanes:
                continue

            # Detect sustained audio energy after this slot to place musical Long Notes (LN)
            next_rms = slots[i + 1][3] if i + 1 < 16 else bar_e
            next2_rms = slots[i + 2][3] if i + 2 < 16 else bar_e
            sustained = (rms > 0.45) and (next_rms > rms * 0.78) and (next2_rms > rms * 0.65)
            hold_cnt = 0
            if sustained and (i % 4 == 0) and rng.random() < ln_bias:
                hold_cnt = 2 if (style in ("inverse", "epsilon") and len(lanes) >= 2) else 1

            for j, lane in enumerate(lanes):
                tail = t
                if j < hold_cnt:
                    tail = t + round(beat * (0.75 if hold_cnt == 1 else 0.875))
                notes.append((t, lane, tail))
                busy[lane] = tail + 28
            last_lanes = lanes

        if do_fill:
            sub = 8 if style in ("stairs", "roll", "delta", "epsilon") else 6
            for fi in range(sub):
                f_pos = 3.0 + fi / float(sub)
                ft = apply_adjust(round(start + (bar * 4.0 + f_pos) * beat), track)
                free = [l for l in range(4) if ft >= busy[l]]
                if not free:
                    continue
                lane = (lane_cursor + fi) % 4
                if lane not in free:
                    lane = free[0]
                notes.append((ft, lane, ft))
                busy[lane] = ft + 24

    return sorted(notes)


def osu_text(sid, tr, notes):
    tier = tr["tier"]
    lines = ["osu file format v14", "", "[General]", "AudioFilename: audio.ogg",
             "Mode: 3", "", "[Metadata]", "Title:" + tr["song"], "TitleUnicode:" + tr["song"],
             "Artist:" + tr["artist"], "Creator:Show to the Remilia", f"Version:4K {tier}",
             "", "[Difficulty]", "HPDrainRate:8", "CircleSize:4", "OverallDifficulty:9",
             "ApproachRate:10", "", "[TimingPoints]",
             f"{tr['offset']},{60000/tr['bpm']:.9f},4,1,0,100,1,0", "", "[HitObjects]"]
    for t, lane, tail in notes:
        kind = f"128,0,{tail}:" if tail > t else "1,0,"
        lines.append(f"{64 + 128 * lane},192,{t},{kind}0:0:0:0:")
    return "\n".join(lines) + "\n"


def find_audio(raw, sid):
    files = [p for p in sorted(raw.glob("*")) if p.is_file() and p.suffix.lower() in AUDIO]
    for path in files:
        if path.stem.lower() == sid:
            return path
    for path in files:
        name = path.stem.lower()
        if sid == "b01" and name == "over me - ssombo":
            return path
        if sid == "b05" and "showtime" in name:
            return path
    return None


def convert(path, out):
    if path.suffix.lower() == ".ogg":
        shutil.copyfile(path, out)
    else:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-vn", "-map_metadata", "-1",
                        "-ar", "44100", "-ac", "2", "-c:a", "libvorbis", "-q:a", "5", out], check=True)


def build(sid, tr, raw, out, tmp):
    path = out / "songs/story" / (sid + ".osz")
    ogg = tmp / "audio.ogg"
    source = find_audio(raw, sid)
    if source:
        convert(source, ogg)
    else:
        with zipfile.ZipFile(path) as z:
            ogg.write_bytes(z.read("audio.ogg"))
    duration = float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries",
                     "format=duration", "-of", "csv=p=0", ogg]))
    feat = analyze_audio(ogg)
    notes = build_notes(sid, tr, duration, feat)
    archive = tmp / (sid + ".osz")
    with zipfile.ZipFile(archive, "w") as z:
        z.writestr(zipfile.ZipInfo("audio.ogg"), ogg.read_bytes())
        z.writestr(zipfile.ZipInfo(sid + " [4K].osu"), osu_text(sid, tr, notes), zipfile.ZIP_DEFLATED)
    archive.replace(path)
    if sid == "b05":
        shutil.copyfile(ogg, out / "music/showtime.ogg")
    window = deque()
    peak = 0
    for t, _, _ in notes:
        while window and t - window[0] >= 1000:
            window.popleft()
        window.append(t)
        peak = max(peak, len(window))
    avg = len(notes) * 1000 / max(1, (notes[-1][0] - notes[0][0]))
    print(f"{sid} {tr['song']} [{tr['tier']}] {len(notes)} notes, {avg:.1f} NPS (target {tr['nps']}), peak {peak}")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--raw", type=Path, default=ROOT / "raw_audio")
    cli.add_argument("--out", type=Path, default=ROOT)
    cli.add_argument("--only", choices=TRACKS)
    args = cli.parse_args()
    for folder in ("songs/story", "music"):
        (args.out / folder).mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=args.out) as work:
        for sid, tr in TRACKS.items():
            if args.only is None or args.only == sid:
                build(sid, tr, args.raw, args.out, Path(work))
        if not args.only:
            for name in FIELD:
                src = find_audio(args.raw, name)
                if src:
                    temp = Path(work) / (name + ".ogg")
                    convert(src, temp)
                    temp.replace(args.out / "music" / temp.name)


if __name__ == "__main__":
    main()
