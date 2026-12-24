"""Build musical 4K story archives and field music with attack-aligned 3-band
onset analysis, 4-bar section phrasing (quiet/verse/build/chorus), DJMAX/Remilia
4K pattern grammar, anti-trill & anti-denim-loop cleanup, and anti-jack polish.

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

# Style-specific 4K pattern traits scaled for smooth early-to-mid difficulty:
#   max_k: max simultaneous chord size in chorus sections
#   rest_bias: breathing room in quiet/verse phrases
#   ln_bias: musical long-note (롱잡) frequency
#   allow_accent_jack: allow intentional chordjack only on hard kick/snare accents
STYLE_CFG = {
    "stairs":     {"max_k": 2, "rest_bias": 0.42, "ln_bias": 0.14, "allow_accent_jack": False},
    "jumpstream": {"max_k": 2, "rest_bias": 0.36, "ln_bias": 0.14, "allow_accent_jack": False},
    "denim":      {"max_k": 2, "rest_bias": 0.30, "ln_bias": 0.12, "allow_accent_jack": False},
    "swing":      {"max_k": 2, "rest_bias": 0.28, "ln_bias": 0.26, "allow_accent_jack": False},
    "ln_tech":    {"max_k": 2, "rest_bias": 0.24, "ln_bias": 0.44, "allow_accent_jack": False},
    "chordjack":  {"max_k": 3, "rest_bias": 0.22, "ln_bias": 0.12, "allow_accent_jack": True},
    "handstream": {"max_k": 3, "rest_bias": 0.18, "ln_bias": 0.16, "allow_accent_jack": False},
    "inverse":    {"max_k": 3, "rest_bias": 0.14, "ln_bias": 0.48, "allow_accent_jack": False},
    "roll":       {"max_k": 3, "rest_bias": 0.16, "ln_bias": 0.16, "allow_accent_jack": False},
    "delta":      {"max_k": 4, "rest_bias": 0.12, "ln_bias": 0.18, "allow_accent_jack": False},
    "epsilon":    {"max_k": 4, "rest_bias": 0.10, "ln_bias": 0.30, "allow_accent_jack": False},
}


def analyze_audio(ogg_path: Path, sr: int = 22050, n_fft: int = 1024, hop: int = 128) -> dict:
    """Decode audio via ffmpeg and extract attack-aligned 3-band onset prominence:
    - low (30..220Hz): kick & bass
    - mid (220..2400Hz): vocal, piano, snare & chord body
    - high (2400..9500Hz): hi-hat, synth lead & shimmer
    """
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(ogg_path),
        "-ac", "1", "-ar", str(sr), "-f", "f32le", "-",
    ])
    y = np.frombuffer(raw, dtype=np.float32)
    if y.size < n_fft:
        z = np.array([0.5], dtype=np.float32)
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

    low_mask = (freqs >= 30.0) & (freqs < 220.0)
    mid_mask = (freqs >= 220.0) & (freqs < 2400.0)
    high_mask = (freqs >= 2400.0) & (freqs <= 9500.0)

    low_raw = np.sum(pos_diff[:, low_mask], axis=1)
    mid_raw = np.sum(pos_diff[:, mid_mask], axis=1)
    high_raw = np.sum(pos_diff[:, high_mask], axis=1)

    def sharpen(v: np.ndarray, k: int = 17) -> np.ndarray:
        kernel = np.ones(k, dtype=np.float32) / float(k)
        local_avg = np.convolve(v, kernel, mode="same")
        return np.maximum(0.0, v - local_avg * 0.72)

    low_flux = sharpen(low_raw)
    mid_flux = sharpen(mid_raw)
    high_flux = sharpen(high_raw)
    total_flux = low_flux * 1.15 + mid_flux * 1.30 + high_flux * 0.80

    mid_spec = spec[:, mid_mask]
    mid_freqs = freqs[mid_mask]
    centroid = np.sum(mid_spec * mid_freqs[None, :], axis=1) / (np.sum(mid_spec, axis=1) + 1e-9)

    def norm01(v: np.ndarray) -> np.ndarray:
        lo, hi = np.percentile(v, 10), np.percentile(v, 97)
        if hi <= lo + 1e-9:
            return np.full_like(v, 0.25)
        return np.clip((v - lo) / (hi - lo), 0.0, 1.5)

    # Attack-referenced frame time (aligns onset peak to transient attack rather than window center)
    times_ms = (np.arange(n_frames) * hop + n_fft * 0.25) * (1000.0 / sr)
    return {
        "times_ms": times_ms,
        "rms": norm01(rms),
        "flux": norm01(total_flux),
        "low": norm01(low_flux),
        "mid": norm01(mid_flux),
        "high": norm01(high_flux),
        "centroid": np.clip(norm01(centroid), 0.0, 1.0),
    }


def sample_window(feat: dict, t_ms: float, half_win_ms: float = 20.0) -> tuple[float, float, float, float, float, float]:
    """Return (flux, rms, centroid, low, mid, high) tightly around attack timestamp t_ms."""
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
            return round(t + shift)
    return t


def _classify_sections(active_bars: list[int], bar_energies: list[float]) -> dict[int, str]:
    """Classify 4-bar phrases into quiet / verse / build / chorus from relative song dynamics."""
    phrases: list[tuple[list[int], float]] = []
    for idx in range(0, len(active_bars), 4):
        grp = active_bars[idx:idx + 4]
        e = float(np.mean([bar_energies[b] for b in grp]))
        phrases.append((grp, e))
    if not phrases:
        return {}
    vals = np.array([e for _, e in phrases], dtype=np.float32)
    lo = float(np.percentile(vals, 15))
    hi = float(np.percentile(vals, 85))
    span = max(1e-4, hi - lo)
    norm_e = [float(np.clip((e - lo) / span, 0.0, 1.0)) for _, e in phrases]

    labels = []
    for e in norm_e:
        if e < 0.28:
            labels.append("quiet")
        elif e >= 0.62:
            labels.append("chorus")
        else:
            labels.append("verse")
    for p_idx in range(len(labels) - 1):
        if labels[p_idx] == "verse" and labels[p_idx + 1] == "chorus":
            labels[p_idx] = "build"
    if "chorus" not in labels:
        top_i = int(np.argmax(vals))
        labels[top_i] = "chorus"

    out: dict[int, str] = {}
    for (grp, _), lbl in zip(phrases, labels):
        for b in grp:
            out[b] = lbl
    return out


def _pick_pattern_order(style: str, bar: int, i: int, k: int, cursor: int,
                        low: float, mid: float, high: float, section: str, prev_lead: int) -> list[int]:
    """Choose varied, ergonomic 4K lane orderings without robotic 2-lane trill spam."""
    if k == 2:
        # Rotate across all 6 comfortable 2-hand pairs to prevent denim/jump loops
        pairs = ([0, 2, 1, 3], [1, 3, 0, 2], [0, 3, 1, 2], [1, 2, 0, 3], [0, 1, 2, 3], [2, 3, 0, 1])
        if section == "chorus" and low > mid * 1.15:
            idx = (bar * 3 + i // 2) % 4
            return list(pairs[idx])
        if style == "denim":
            return list(pairs[(bar + i // 2 + cursor) % 4])
        if style in ("chordjack", "swing"):
            return list(pairs[(bar * 2 + i // 3 + cursor) % len(pairs)])
        d_stairs = ([0, 1, 2, 3], [1, 2, 0, 3], [2, 3, 1, 0], [0, 3, 1, 2], [1, 3, 0, 2], [0, 2, 3, 1])
        return list(d_stairs[(cursor + bar + i) % len(d_stairs)])

    if k == 1:
        # Diverse melodic contours: wave stairs, zigzag, inverted stairs, wide sweeps
        contours = (
            (0, 1, 2, 3),
            (3, 2, 1, 0),
            (0, 2, 1, 3),
            (3, 1, 2, 0),
            (0, 1, 3, 2),
            (2, 3, 1, 0),
        )
        contour = contours[(bar + (1 if section == "chorus" else 0)) % len(contours)]
        lead = contour[(cursor + i) % 4]
        if lead == prev_lead:
            lead = (lead + 1 + (bar % 2)) % 4
        if style in ("jumpstream", "handstream", "epsilon") and high > mid * 1.35 and (i % 4 == 2):
            lead = (prev_lead + 2) % 4
        return [lead, (lead + 1) % 4, (lead + 3) % 4, (lead + 2) % 4]

    if k == 3:
        skip = (cursor + bar + i) % 4
        return [l for l in range(4) if l != skip] + [skip]

    return [0, 1, 2, 3]


def _break_trills_and_denim(rows_map: dict[int, list[list[int]]], times: list[int],
                            min_gap: int) -> None:
    """Hard post-pass:
    - Cap alternating 2-lane single-note trills at 4 hits max.
    - Cap alternating 2-chord denim loops at 3 chords max.
    """
    single_hist: list[int] = []  # recent single-note lanes
    trill_len = 0
    chord_hist: list[tuple[int, int]] = []
    denim_len = 0
    lane_busy = [-10000] * 4
    lane_counts = [0, 0, 0, 0]

    for t in times:
        row = rows_map[t]
        is_all_tap = all(item[1] <= t for item in row)
        if len(row) == 1 and is_all_tap:
            lane = row[0][0]
            single_hist.append(lane)
            if len(single_hist) >= 3 and single_hist[-1] == single_hist[-3] and single_hist[-1] != single_hist[-2]:
                trill_len = max(3, trill_len + 1)
            else:
                trill_len = 1 if len(single_hist) == 1 else 2

            if trill_len > 4:
                pair = {single_hist[-1], single_hist[-2]}
                alts = [l for l in range(4) if l not in pair and t >= lane_busy[l] + min_gap]
                if not alts:
                    alts = [l for l in range(4) if l != single_hist[-1] and t >= lane_busy[l] + min_gap]
                if alts:
                    alts.sort(key=lambda l: (lane_counts[l], -(t - lane_busy[l])))
                    row[0][0] = alts[0]
                    single_hist[-1] = alts[0]
                    trill_len = 1
            chord_hist.clear()
            denim_len = 0
        elif len(row) == 2 and is_all_tap:
            pair = tuple(sorted((row[0][0], row[1][0])))
            chord_hist.append(pair)
            if len(chord_hist) >= 3 and chord_hist[-1] == chord_hist[-3] and chord_hist[-1] != chord_hist[-2]:
                denim_len = max(3, denim_len + 1)
            else:
                denim_len = 1 if len(chord_hist) == 1 else 2

            if denim_len > 3:
                cur_a, cur_b = row[0][0], row[1][0]
                others = [l for l in range(4) if l not in (cur_a, cur_b) and t >= lane_busy[l] + min_gap]
                if others:
                    others.sort(key=lambda l: lane_counts[l])
                    # Replace one lane to morph into a fresh balanced 2-hand jump
                    row[1][0] = others[0]
                    new_pair = tuple(sorted((row[0][0], row[1][0])))
                    chord_hist[-1] = new_pair
                    denim_len = 1
            single_hist.clear()
            trill_len = 0
        else:
            single_hist.clear()
            trill_len = 0
            chord_hist.clear()
            denim_len = 0

        for lane, tail in row:
            lane_busy[lane] = max(t, tail)
            lane_counts[lane] += 1


def cleanup_chart(notes: list[tuple[int, int, int]], beat_ms: float,
                  allow_accent_jack: bool) -> tuple[list[tuple[int, int, int]], int]:
    """Multi-pass pattern polish:
    1) Remove same-hand LN conflicts (롱잡 중 같은 손 무리배치 제거)
    2) Eliminate awkward minijacks / forced double-taps (억지 따닥이 제거)
    3) Hard-cap alternating 2-lane trills (<=4) and 2-chord denim loops (<=3)
    4) Guarantee strict per-lane non-overlap and clean hand balance.
    """
    if not notes:
        return notes, 0

    rows_map: dict[int, list[list[int]]] = {}
    for t, lane, tail in sorted(notes):
        rows_map.setdefault(t, []).append([lane, tail])
    times = sorted(rows_map.keys())

    jack_thresh = min(145.0, max(98.0, beat_ms * (0.24 if allow_accent_jack else 0.36)))
    min_gap = 28

    for _pass in range(2):
        lane_last_end = [-10000] * 4
        lane_last_start = [-10000] * 4
        lane_hold_until = [-10000] * 4
        lane_counts = [0, 0, 0, 0]

        for t in times:
            row = rows_map[t]
            used = set()
            row.sort(key=lambda item: (0 if item[1] > t else 1, item[0]))

            left_holding = any(lane_hold_until[l] > t for l in (0, 1))
            right_holding = any(lane_hold_until[l] > t for l in (2, 3))

            for item in row:
                lane, tail = item[0], item[1]
                is_ln = tail > t
                needs_move = False

                if lane in used or t < lane_last_end[lane] + min_gap:
                    needs_move = True
                elif not is_ln and ((lane in (0, 1) and left_holding and not right_holding) or
                                    (lane in (2, 3) and right_holding and not left_holding)):
                    needs_move = True
                elif len(row) <= 2 and (t - lane_last_start[lane]) < jack_thresh:
                    needs_move = True

                if needs_move:
                    candidates = [l for l in range(4) if l not in used and t >= lane_last_end[l] + min_gap]
                    if candidates:
                        def score_lane(l: int) -> tuple:
                            same_hand_ln = 1 if (not is_ln and ((l in (0, 1) and left_holding) or (l in (2, 3) and right_holding))) else 0
                            is_jack = 1 if (t - lane_last_start[l]) < jack_thresh else 0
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

    # Hard anti-trill & anti-denim-loop pass
    _break_trills_and_denim(rows_map, times, min_gap)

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


def _build_notes_pass(sid: str, track: dict, bar_slots: list, bar_energies: list[float],
                      active_bars: list[int], sections: dict[int, str],
                      beat: float, start: float, scale_mult: float) -> tuple[list[tuple[int, int, int]], int]:
    rng = random.Random(sid + "_v3")
    style = track["style"]
    cfg = STYLE_CFG[style]
    max_k = cfg["max_k"]
    rest_bias = cfg["rest_bias"]
    ln_bias = cfg["ln_bias"]

    active_span_sec = ((active_bars[-1] - active_bars[0] + 1) * 4.0 * beat) / 1000.0
    total_target_notes = track["nps"] * active_span_sec * scale_mult
    bar_sec = (4.0 * beat) / 1000.0
    max_bar_notes = min(16 * max_k, math.floor(track["peak"] * bar_sec))
    min_bar_notes = max(2, math.floor(track["nps"] * bar_sec * 0.18))

    sec_weight = {"quiet": 0.38, "verse": 0.85, "build": 1.10, "chorus": 1.45}
    raw_weights = [sec_weight[sections.get(b, "verse")] * (0.65 + 0.70 * min(1.2, bar_energies[b])) for b in active_bars]
    w_sum = sum(raw_weights) + 1e-9

    bar_budgets = {}
    for b, w in zip(active_bars, raw_weights):
        sec = sections.get(b, "verse")
        cap = max_bar_notes
        if sec == "quiet":
            cap = min(cap, max(2, round(max_bar_notes * 0.55)))
        elif sec == "verse":
            cap = min(cap, max(3, round(max_bar_notes * 0.82)))
        budget = round(total_target_notes * (w / w_sum))
        bar_budgets[b] = max(min_bar_notes, min(cap, budget))

    notes = []
    busy = [-1000] * 4
    prev_centroid = 0.5
    lane_cursor = 1
    prev_lead = -1

    for bar in active_bars:
        slots = bar_slots[bar]
        budget = bar_budgets[bar]
        bar_e = bar_energies[bar]
        sec = sections.get(bar, "verse")

        sec_max_k = 1 if sec == "quiet" else (min(2, max_k) if sec in ("verse", "build") else max_k)
        # Prioritize musical onset peaks + beat hierarchy cleanly
        scores = []
        for i, (pos, t, flx, rms, cen, low, mid, high) in enumerate(slots):
            if sec == "quiet":
                beat_bonus = 0.45 if (i % 4 == 0) else (0.20 if (i % 2 == 0) else -0.35)
            elif sec == "verse":
                beat_bonus = 0.28 if (i % 4 == 0) else (0.14 if (i % 2 == 0) else -0.05)
            else:
                beat_bonus = 0.24 if (i % 4 == 0) else (0.12 if (i % 2 == 0) else 0.0)
            score = flx * 0.65 + low * 0.55 + mid * 0.68 + high * 0.25 + rms * 0.25 + beat_bonus
            scores.append((score, i))
        scores.sort(reverse=True)

        chord_k = [0] * 16
        if sec == "quiet":
            max_slots = 8 if budget <= 8 else 12
        else:
            max_slots = 16 if budget >= 14 else max(4, round(16 * (1.0 - rest_bias * (1.0 - min(1.0, bar_e)))))
        active_slot_cap = min(16, max(max_slots, math.ceil(budget / max(1, sec_max_k))))

        remaining = budget
        for _, idx in scores[:active_slot_cap]:
            if remaining <= 0:
                break
            chord_k[idx] = 1
            remaining -= 1

        # Stack chords onto the strongest musical transients only
        for cap_k in range(2, sec_max_k + 1):
            if remaining <= 0:
                break
            for _, idx in scores:
                if remaining <= 0:
                    break
                if chord_k[idx] == cap_k - 1:
                    chord_k[idx] = cap_k
                    remaining -= 1

        # Clean 4-lane roll fill on phrase transitions into chorus
        beat4_high = max(slots[12][7], slots[13][7], slots[14][7], slots[15][7])
        do_fill = (
            sec in ("build", "chorus")
            and (bar % 4 == 3)
            and (beat4_high > 0.65)
            and (track["nps"] >= 6.0)
            and (style in ("stairs", "roll", "delta", "epsilon", "handstream", "jumpstream"))
        )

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

            dc = cen - prev_centroid
            if dc > 0.05:
                lane_cursor = (lane_cursor + 1) % 4
            elif dc < -0.05:
                lane_cursor = (lane_cursor - 1) % 4
            elif style in ("stairs", "roll", "delta"):
                lane_cursor = (lane_cursor + (1 if bar % 2 == 0 else -1)) % 4
            prev_centroid = cen

            order = _pick_pattern_order(style, bar, i, k, lane_cursor, low, mid, high, sec, prev_lead)
            lanes = [l for l in order if l in free][:k]
            if not lanes:
                continue
            if len(lanes) == 1:
                prev_lead = lanes[0]

            # Vocal/chord sustain -> musical Long Note (duration >= 1 beat for clarity and >350ms)
            next_rms = slots[i + 1][3] if i + 1 < 16 else bar_e
            next2_rms = slots[i + 2][3] if i + 2 < 16 else bar_e
            sustained = (rms > 0.36) and (mid > 0.28) and (next_rms > rms * 0.72) and (next2_rms > rms * 0.58)
            hold_cnt = 0
            if sustained and (i % 4 == 0) and rng.random() < ln_bias:
                hold_cnt = 2 if (style in ("inverse", "epsilon") and sec == "chorus" and len(lanes) >= 2) else 1

            for j, lane in enumerate(lanes):
                tail = t
                if j < hold_cnt:
                    tail = t + round(beat * (1.0 if hold_cnt == 1 else 0.875))
                notes.append((t, lane, tail))
                busy[lane] = tail + 32

        if do_fill:
            sub = 8 if track["nps"] >= 14.0 else 4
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
                busy[lane] = ft + 28

    return cleanup_chart(notes, beat, cfg["allow_accent_jack"])


def build_notes(sid: str, track: dict, duration: float, feat: dict) -> tuple[list[tuple[int, int, int]], int]:
    beat = 60000.0 / track["bpm"]
    style = track["style"]
    start = track["offset"] + beat * 4.0
    end = duration * 1000.0 - 1600.0
    bars = math.floor((end - start) / (4.0 * beat))
    if bars < 1:
        raise ValueError(f"{sid}: audio too short")

    half_win = min(22.0, beat * 0.08)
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
            flx, rms, cen, low, mid, high = sample_window(feat, t, half_win_ms=half_win)
            slots.append((pos, t, flx, rms, cen, low, mid, high))
            rms_sum += rms
        bar_slots.append(slots)
        bar_energies.append(rms_sum / 16.0)

    active_bars = [b for b, e in enumerate(bar_energies) if e >= 0.04]
    if len(active_bars) < max(4, bars // 4):
        active_bars = list(range(bars))

    # b01 (SCARLET ∞): prologue unwinnable boss chart targeting ~38 NPS with clean spiral streams
    if style == "overjoy":
        rng = random.Random(sid + "_v3")
        notes = []
        busy = [-1000] * 4
        for bar in active_bars:
            if bar % 8 == 7:
                rows = [(i / 4.0, 4) for i in range(16)]
            elif bar % 4 == 1:
                rows = [(i / 8.0, 2 if i % 3 != 2 else 1) for i in range(32)]
            else:
                rows = [(i / 8.0, 2 if i % 4 != 3 else 1) for i in range(32)]
            rot = rng.randrange(4)
            for i, (pos, k) in enumerate(rows):
                t = apply_adjust(round(start + (bar * 4.0 + pos) * beat), track)
                free = [l for l in range(4) if t >= busy[l]]
                stairs = (i + rot) % 4
                order = [(stairs + d) % 4 for d in (0, 2, 1, 3)]
                lanes = [l for l in order if l in free][:k]
                for lane in lanes:
                    notes.append((t, lane, t))
                    busy[lane] = t + 14
        return sorted(notes), 0

    sections = _classify_sections(active_bars, bar_energies)
    target = float(track["nps"])
    scale_mult = 1.0
    notes, jacks = [], 0
    for _ in range(4):
        notes, jacks = _build_notes_pass(sid, track, bar_slots, bar_energies, active_bars, sections, beat, start, scale_mult)
        if not notes or notes[-1][0] <= notes[0][0]:
            break
        actual_nps = len(notes) * 1000.0 / (notes[-1][0] - notes[0][0])
        if abs(actual_nps - target) <= 0.75:
            break
        scale_mult = max(0.35, min(2.4, scale_mult * (target / max(0.5, actual_nps))))
    return notes, jacks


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
