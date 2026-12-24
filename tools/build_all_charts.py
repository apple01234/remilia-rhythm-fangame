"""Build musical 4K story archives and field music with 3-band stem analysis,
DJMAX/Remilia 4K pattern grammar (stairs, trills, denim, LN-catch, zure),
and multi-pass anti-jack / anti-handstretch cleanup.

Python 3.10+, numpy, ffprobe, ffmpeg.
"""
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

# Style-specific 4K pattern traits:
#   max_k: max simultaneous chord size
#   rest_bias: breathing room in quiet phrases
#   ln_bias: musical long-note (롱잡) frequency
#   allow_accent_jack: allow intentional chordjack only on hard kick/snare accents
STYLE_CFG = {
    "stairs":     {"max_k": 2, "rest_bias": 0.30, "ln_bias": 0.08, "allow_accent_jack": False},
    "jumpstream": {"max_k": 2, "rest_bias": 0.24, "ln_bias": 0.08, "allow_accent_jack": False},
    "denim":      {"max_k": 3, "rest_bias": 0.20, "ln_bias": 0.10, "allow_accent_jack": False},
    "swing":      {"max_k": 2, "rest_bias": 0.22, "ln_bias": 0.26, "allow_accent_jack": False},
    "ln_tech":    {"max_k": 3, "rest_bias": 0.18, "ln_bias": 0.44, "allow_accent_jack": False},
    "chordjack":  {"max_k": 3, "rest_bias": 0.16, "ln_bias": 0.10, "allow_accent_jack": True},
    "handstream": {"max_k": 3, "rest_bias": 0.14, "ln_bias": 0.14, "allow_accent_jack": False},
    "inverse":    {"max_k": 3, "rest_bias": 0.10, "ln_bias": 0.50, "allow_accent_jack": False},
    "roll":       {"max_k": 3, "rest_bias": 0.12, "ln_bias": 0.14, "allow_accent_jack": False},
    "delta":      {"max_k": 4, "rest_bias": 0.10, "ln_bias": 0.18, "allow_accent_jack": False},
    "epsilon":    {"max_k": 4, "rest_bias": 0.08, "ln_bias": 0.32, "allow_accent_jack": False},
}


def analyze_audio(ogg_path: Path, sr: int = 22050, n_fft: int = 1024, hop: int = 256) -> dict:
    """Decode audio via ffmpeg and separate 3 musical bands:
    - low (20..220Hz): kick & bass
    - mid (220..2400Hz): vocal, piano, snare & chord body
    - high (2400..9500Hz): hi-hat, synth lead & shimmer
    """
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(ogg_path),
        "-ac", "1", "-ar", str(sr), "-f", "f32le", "-",
    ])
    y = np.frombuffer(raw, dtype=np.float32)
    if y.size < n_fft:
        z = np.array([0.5])
        return {"times_ms": np.array([0.0]), "rms": z, "flux": z, "low": z, "mid": z, "high": z, "centroid": z}

    n_frames = 1 + (y.size - n_fft) // hop
    idx = np.arange(n_fft)[None, :] + np.arange(n_frames)[:, None] * hop
    frames = y[idx]
    window = np.hanning(n_fft).astype(np.float32)
    rms = np.sqrt(np.mean(frames * frames, axis=1) + 1e-12)

    spec = np.abs(np.fft.rfft(frames * window[None, :], axis=1))
    freqs = np.fft.rfftfreq(n_fft, d=1.0 / sr)
    log_spec = np.log1p(spec * 12.0)
    pos_diff = np.maximum(0.0, np.diff(log_spec, axis=0, prepend=log_spec[:1]))

    low_mask = (freqs >= 20.0) & (freqs < 220.0)
    mid_mask = (freqs >= 220.0) & (freqs < 2400.0)
    high_mask = (freqs >= 2400.0) & (freqs <= 9500.0)

    low_flux = np.sum(pos_diff[:, low_mask], axis=1)
    mid_flux = np.sum(pos_diff[:, mid_mask], axis=1)
    high_flux = np.sum(pos_diff[:, high_mask], axis=1)
    total_flux = low_flux * 1.1 + mid_flux * 1.25 + high_flux * 0.85

    mid_spec = spec[:, mid_mask]
    mid_freqs = freqs[mid_mask]
    centroid = np.sum(mid_spec * mid_freqs[None, :], axis=1) / (np.sum(mid_spec, axis=1) + 1e-9)

    def norm01(v: np.ndarray) -> np.ndarray:
        lo, hi = np.percentile(v, 5), np.percentile(v, 95)
        if hi <= lo + 1e-9:
            return np.full_like(v, 0.5)
        return np.clip((v - lo) / (hi - lo), 0.0, 1.5)

    times_ms = (np.arange(n_frames) * hop + n_fft / 2.0) * (1000.0 / sr)
    return {
        "times_ms": times_ms,
        "rms": norm01(rms),
        "flux": norm01(total_flux),
        "low": norm01(low_flux),
        "mid": norm01(mid_flux),
        "high": norm01(high_flux),
        "centroid": np.clip(norm01(centroid), 0.0, 1.0),
    }


def sample_window(feat: dict, t_ms: float, half_win_ms: float = 28.0) -> tuple[float, float, float, float, float, float]:
    """Return (flux, rms, centroid, low, mid, high) around timestamp t_ms."""
    times = feat["times_ms"]
    lo = int(np.searchsorted(times, t_ms - half_win_ms, side="left"))
    hi = int(np.searchsorted(times, t_ms + half_win_ms, side="right"))
    lo = max(0, min(lo, times.size - 1))
    hi = max(lo + 1, min(hi, times.size))
    return (
        float(np.max(feat["flux"][lo:hi])),
        float(np.mean(feat["rms"][lo:hi])),
        float(np.mean(feat["centroid"][lo:hi])),
        float(np.max(feat["low"][lo:hi])),
        float(np.max(feat["mid"][lo:hi])),
        float(np.max(feat["high"][lo:hi])),
    )


def apply_adjust(t: int, track: dict) -> int:
    for begin, stop, shift in track.get("adjust_ms", []):
        if begin <= t < stop:
            return t + shift
    return t


def _pick_pattern_order(style: str, bar: int, i: int, k: int, cursor: int, low: float, mid: float, high: float) -> list[int]:
    """Choose clean, ergonomic 4K lane orderings matching DJMAX/Remilia pattern aesthetics."""
    # Alternate hand-friendly 2K jump pairs (02, 13, 03, 12) instead of awkward same-hand spams
    if k == 2:
        if style == "denim":
            return [0, 2, 1, 3] if (i % 2 == 0) else [1, 3, 0, 2]
        if style in ("chordjack", "swing"):
            pairs = ([0, 2, 1, 3], [1, 3, 0, 2], [0, 3, 1, 2], [1, 2, 0, 3])
            return list(pairs[(bar + i // 2) % len(pairs)])
        if low > mid * 1.15:
            # Kick accent: wide balanced 2-hand jump (0+3 or 0+2 / 1+3)
            return [0, 3, 1, 2] if (i % 4 == 0) else ([0, 2, 1, 3] if (i % 2 == 0) else [1, 3, 0, 2])
        # Double-stair (겹계단) 01 -> 12 -> 23 -> 12
        d_stairs = ([0, 1, 2, 3], [1, 2, 0, 3], [2, 3, 1, 0], [1, 2, 3, 0])
        return list(d_stairs[(cursor + i) % 4])

    if k == 1:
        # Vocal/melody stairs (계단 / 되돌이 계단) or crisp trill (트릴)
        if style in ("stairs", "roll", "delta", "ln_tech"):
            seq = (0, 1, 2, 3, 2, 1) if (bar % 2 == 1) else (0, 1, 2, 3)
            lead = seq[(cursor + i) % len(seq)]
            return [lead, (lead + 2) % 4, (lead + 1) % 4, (lead + 3) % 4]
        if high > mid * 1.25 and style in ("jumpstream", "handstream", "epsilon"):
            # Crisp alternating trill on high-hat / synth lead
            trill_pair = (0, 2) if (bar % 2 == 0) else (1, 3)
            lead = trill_pair[i % 2]
            return [lead, trill_pair[1 - (i % 2)], (lead + 1) % 4, (lead + 3) % 4]
        lead = cursor % 4
        return [lead, (lead + 2) % 4, (lead + 1) % 4, (lead + 3) % 4]

    if k == 3:
        # Handstream: rotate the missing finger smoothly across beats (no stagnant 3-finger jack)
        skip = (cursor + i) % 4
        return [l for l in range(4) if l != skip] + [skip]

    return [0, 1, 2, 3]


def cleanup_chart(notes: list[tuple[int, int, int]], beat_ms: float, allow_accent_jack: bool) -> tuple[list[tuple[int, int, int]], int]:
    """Multi-pass pattern polish:
    1) Remove same-hand LN conflicts (롱잡 중 같은 손 무리배치 제거)
    2) Eliminate awkward minijacks / forced double-taps (억지 따닥이 2회 패스 제거)
    3) Guarantee strict per-lane non-overlap and clean hand balance.
    """
    if not notes:
        return notes, 0

    # Group by timestamp into rows: t -> list of [lane, tail]
    rows_map: dict[int, list[list[int]]] = {}
    for t, lane, tail in sorted(notes):
        rows_map.setdefault(t, []).append([lane, tail])
    times = sorted(rows_map.keys())

    # Threshold below which same-lane repeats feel like forced "억지 따닥이"
    jack_thresh = min(135.0, max(95.0, beat_ms * (0.24 if allow_accent_jack else 0.36)))
    min_gap = 26

    # Run 2 cleanup passes to eliminate consecutive forced minijacks & LN hand clashes
    for _pass in range(2):
        lane_last_end = [-10000] * 4
        lane_last_start = [-10000] * 4
        lane_hold_until = [-10000] * 4
        lane_counts = [0, 0, 0, 0]

        for t in times:
            row = rows_map[t]
            used = set()
            # Keep LNs anchored first, then adjust taps around active LNs
            row.sort(key=lambda item: (0 if item[1] > t else 1, item[0]))

            # Detect which hand currently holds an active LN
            left_holding = any(lane_hold_until[l] > t for l in (0, 1))
            right_holding = any(lane_hold_until[l] > t for l in (2, 3))

            for item in row:
                lane, tail = item[0], item[1]
                is_ln = tail > t
                needs_move = False

                # Collision with existing lane note/LN
                if lane in used or t < lane_last_end[lane] + min_gap:
                    needs_move = True
                # Same-hand LN clash: holding LN on left hand and trying to play tap on same hand
                elif not is_ln and ((lane in (0, 1) and left_holding and not right_holding) or
                                    (lane in (2, 3) and right_holding and not left_holding)):
                    needs_move = True
                # Forced minijack (억지 따닥이) on non-quad/non-hand rows
                elif len(row) <= 2 and (t - lane_last_start[lane]) < jack_thresh:
                    needs_move = True

                if needs_move:
                    candidates = [l for l in range(4) if l not in used and t >= lane_last_end[l] + min_gap]
                    if candidates:
                        def score_lane(l: int) -> tuple:
                            same_hand_ln = 1 if (not is_ln and ((l in (0, 1) and left_holding) or (l in (2, 3) and right_holding))) else 0
                            is_jack = 1 if (t - lane_last_start[l]) < jack_thresh else 0
                            # Prefer opposite hand during LN, avoid jacks, balance overall hand usage
                            return (same_hand_ln, is_jack, -(t - lane_last_start[l]), lane_counts[l])
                        candidates.sort(key=score_lane)
                        lane = candidates[0]
                        item[0] = lane

                used.add(lane)
                lane_last_start[lane] = t
                lane_last_end[lane] = max(t, tail)
                if is_ln:
                    lane_hold_until[lane] = tail + 16
                lane_counts[lane] += 1

    # Flatten & strictly drop any residual impossible overlaps
    cleaned: list[tuple[int, int, int]] = []
    lane_busy = [-10000] * 4
    lane_prev_t = [-10000] * 4
    residual_jacks = 0
    for t in times:
        seen = set()
        for lane, tail in rows_map[t]:
            if lane in seen or t <= lane_busy[lane] + 18:
                continue
            seen.add(lane)
            if t - lane_prev_t[lane] < 115:
                residual_jacks += 1
            cleaned.append((t, lane, tail))
            lane_prev_t[lane] = t
            lane_busy[lane] = max(t, tail)
    return sorted(cleaned), residual_jacks


def build_notes(sid: str, track: dict, duration: float, feat: dict) -> tuple[list[tuple[int, int, int]], int]:
    rng = random.Random(sid + "_v2")
    beat = 60000.0 / track["bpm"]
    style = track["style"]
    start = track["offset"] + beat * 4.0
    end = duration * 1000.0 - 1600.0
    bars = math.floor((end - start) / (4.0 * beat))
    if bars < 1:
        raise ValueError(f"{sid}: audio too short")

    bar_slots = []
    bar_energies = []
    for bar in range(bars):
        slots = []
        rms_sum = 0.0
        for i in range(16):
            pos = i / 4.0
            # Subtle groove/zure (즈레) on swing/ln_tech offbeats
            if style == "swing" and (bar % 2 == 1) and (i % 2 == 1):
                pos += 1.0 / 12.0
            t = apply_adjust(round(start + (bar * 4.0 + pos) * beat), track)
            flx, rms, cen, low, mid, high = sample_window(feat, t, half_win_ms=max(20.0, beat * 0.14))
            slots.append((pos, t, flx, rms, cen, low, mid, high))
            rms_sum += rms
        bar_slots.append(slots)
        bar_energies.append(rms_sum / 16.0)

    active_bars = [b for b, e in enumerate(bar_energies) if e >= 0.045]
    if len(active_bars) < max(4, bars // 4):
        active_bars = list(range(bars))

    # b01 (SCARLET ∞): prologue unwinnable boss pattern, still visually clean stairs/streams
    if style == "overjoy":
        notes = []
        busy = [-1000] * 4
        for bar in active_bars:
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
        return sorted(notes), 0

    cfg = STYLE_CFG[style]
    max_k = cfg["max_k"]
    rest_bias = cfg["rest_bias"]
    ln_bias = cfg["ln_bias"]

    active_span_sec = ((active_bars[-1] - active_bars[0] + 1) * 4.0 * beat) / 1000.0
    hold_comp = 1.12 if style == "inverse" else (1.06 if style == "epsilon" else 1.02)
    total_target_notes = track["nps"] * active_span_sec * hold_comp
    bar_sec = (4.0 * beat) / 1000.0
    max_bar_notes = min(16 * max_k, math.floor(track["peak"] * bar_sec))
    min_bar_notes = max(4, math.floor(track["nps"] * bar_sec * 0.42))

    raw_weights = [0.45 + 0.90 * min(1.2, bar_energies[b]) for b in active_bars]
    w_sum = sum(raw_weights) + 1e-9
    bar_budgets = {}
    for b, w in zip(active_bars, raw_weights):
        budget = round(total_target_notes * (w / w_sum))
        bar_budgets[b] = max(min_bar_notes, min(max_bar_notes, budget))

    notes = []
    busy = [-1000] * 4
    prev_centroid = 0.5
    lane_cursor = 1

    for bar in active_bars:
        slots = bar_slots[bar]
        budget = bar_budgets[bar]
        bar_e = bar_energies[bar]

        # Score slots using 3-band onset weights (vocal/mid + kick/low + hi-hat/high)
        scores = []
        for i, (pos, t, flx, rms, cen, low, mid, high) in enumerate(slots):
            beat_bonus = 0.24 if (i % 4 == 0) else (0.11 if (i % 2 == 0) else 0.0)
            score = low * 0.50 + mid * 0.65 + high * 0.28 + rms * 0.38 + beat_bonus
            scores.append((score, i))
        scores.sort(reverse=True)

        chord_k = [0] * 16
        active_slot_cap = 16 if budget >= 16 else max(6, round(16 * (1.0 - rest_bias * (1.0 - min(1.0, bar_e)))))
        active_slot_cap = min(16, max(active_slot_cap, math.ceil(budget / max_k)))
        remaining = budget
        for _, idx in scores[:active_slot_cap]:
            if remaining <= 0:
                break
            chord_k[idx] = 1
            remaining -= 1

        # Stack chords on strong kick/snare/vocal transients only
        for cap in range(2, max_k + 1):
            if remaining <= 0:
                break
            for _, idx in scores:
                if remaining <= 0:
                    break
                if chord_k[idx] == cap - 1:
                    chord_k[idx] = cap
                    remaining -= 1

        beat4_high = max(slots[12][7], slots[13][7], slots[14][7], slots[15][7])
        do_fill = (bar % 4 == 3) and (beat4_high > 0.72) and (style in ("stairs", "roll", "delta", "epsilon", "handstream"))

        for i in range(16):
            if do_fill and i >= 12:
                continue
            k = chord_k[i]
            if k <= 0:
                continue
            pos, t, flx, rms, cen, low, mid, high = slots[i]
            free = [l for l in range(4) if t >= busy[l]]
            if not free:
                continue

            # Melody contour drives stair direction smoothly
            dc = cen - prev_centroid
            if dc > 0.06:
                lane_cursor = (lane_cursor + 1) % 4
            elif dc < -0.06:
                lane_cursor = (lane_cursor - 1) % 4
            elif style in ("stairs", "roll", "delta"):
                lane_cursor = (lane_cursor + (1 if bar % 2 == 0 else -1)) % 4
            prev_centroid = cen

            order = _pick_pattern_order(style, bar, i, k, lane_cursor, low, mid, high)
            lanes = [l for l in order if l in free][:k]
            if not lanes:
                continue

            # Vocal/chord sustain -> musical Long Note (롱잡: 1 hand holds while other plays)
            next_rms = slots[i + 1][3] if i + 1 < 16 else bar_e
            next2_rms = slots[i + 2][3] if i + 2 < 16 else bar_e
            sustained = (rms > 0.44) and (mid > 0.35) and (next_rms > rms * 0.78) and (next2_rms > rms * 0.65)
            hold_cnt = 0
            if sustained and (i % 4 == 0) and rng.random() < ln_bias:
                hold_cnt = 2 if (style in ("inverse", "epsilon") and len(lanes) >= 2) else 1

            for j, lane in enumerate(lanes):
                tail = t
                if j < hold_cnt:
                    tail = t + round(beat * (0.75 if hold_cnt == 1 else 0.875))
                notes.append((t, lane, tail))
                busy[lane] = tail + 28

        if do_fill:
            # Clean 4-lane roll / spiral stair fill (never repeated same-lane mash)
            sub = 8 if style in ("stairs", "roll", "delta", "epsilon") else 6
            seq = (0, 1, 2, 3, 2, 1, 0, 1) if (bar % 2 == 0) else (3, 2, 1, 0, 1, 2, 3, 2)
            for fi in range(sub):
                f_pos = 3.0 + fi / float(sub)
                ft = apply_adjust(round(start + (bar * 4.0 + f_pos) * beat), track)
                free = [l for l in range(4) if ft >= busy[l]]
                if not free:
                    continue
                lane = seq[fi % len(seq)]
                if lane not in free:
                    lane = free[0]
                notes.append((ft, lane, ft))
                busy[lane] = ft + 24

    return cleanup_chart(notes, beat, cfg["allow_accent_jack"])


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
    notes, jacks = build_notes(sid, tr, duration, feat)
    archive = tmp / (sid + ".osz")
    with zipfile.ZipFile(archive, "w") as z:
        z.writestr(zipfile.ZipInfo("audio.ogg"), ogg.read_bytes())
        z.writestr(zipfile.ZipInfo(sid + " [4K].osu"), osu_text(sid, tr, notes), zipfile.ZIP_DEFLATED)
    archive.replace(path)
    if sid == "b05":
        shutil.copyfile(ogg, out / "music/showtime.ogg")
    window = deque()
    peak = 0
    left_n = sum(1 for _, l, _ in notes if l < 2)
    for t, _, _ in notes:
        while window and t - window[0] >= 1000:
            window.popleft()
        window.append(t)
        peak = max(peak, len(window))
    avg = len(notes) * 1000 / max(1, (notes[-1][0] - notes[0][0]))
    bal = left_n * 100.0 / max(1, len(notes))
    print(f"{sid} {tr['song']} [{tr['tier']}] {len(notes)} notes, {avg:.1f} NPS (target {tr['nps']}), peak {peak}, L={bal:.0f}%, fast_jacks={jacks}")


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
