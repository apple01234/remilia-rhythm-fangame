"""Build musical 4K story archives, luna_spar.osz, and b13 Noodle LN chapter
with 4-band instrument/keysound onset analysis (kick, snare, melody contour, hi-hat),
clear rest/active section phrasing, consistent tier-appropriate active difficulty,
osu!mania 4K Reform Dan progression (Rlpha~Repsilon, pure Rice on b09~b12),
and noodle/가래떡 LN-heavy charting on b13 (>=75% LN).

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

LUNA_SPAR_DEF = {
    "song": "Backstage Fox",
    "artist": "Original",
    "bpm": 132.0,
    "offset": 100.0,
    "tier": "GROOVE 1",
    "color": "#ff9e58",
    "bg": "arena",
    "style": "swing",
    "nps": 6.8,
    "peak": 11.0,
    "source_music": "market.ogg",
}

# Pattern traits mapped directly to musical feeling & Reform Dan 4K progression:
#   ln_mode: "none" (0% pure rice), "light", "tech", "noodle" (>=75% LN)
STYLE_CFG = {
    "stairs":      {"max_k": 1, "rest_bias": 0.45, "ln_bias": 0.08, "ln_mode": "light",  "allow_accent_jack": False},
    "jumpstream":  {"max_k": 2, "rest_bias": 0.36, "ln_bias": 0.10, "ln_mode": "light",  "allow_accent_jack": False},
    "denim":       {"max_k": 2, "rest_bias": 0.30, "ln_bias": 0.08, "ln_mode": "light",  "allow_accent_jack": False},
    "swing":       {"max_k": 2, "rest_bias": 0.28, "ln_bias": 0.16, "ln_mode": "light",  "allow_accent_jack": False},
    "ln_tech":     {"max_k": 2, "rest_bias": 0.24, "ln_bias": 0.34, "ln_mode": "tech",   "allow_accent_jack": False},
    "chordjack":   {"max_k": 3, "rest_bias": 0.20, "ln_bias": 0.08, "ln_mode": "light",  "allow_accent_jack": True},
    # Reform Dan 4K progression (b08 Alpha -> b12 Epsilon)
    "dan_alpha":   {"max_k": 3, "rest_bias": 0.16, "ln_bias": 0.05, "ln_mode": "light",  "allow_accent_jack": True},
    "dan_beta":    {"max_k": 3, "rest_bias": 0.14, "ln_bias": 0.0,  "ln_mode": "none",   "allow_accent_jack": True},
    "dan_gamma":   {"max_k": 3, "rest_bias": 0.12, "ln_bias": 0.0,  "ln_mode": "none",   "allow_accent_jack": True},
    "dan_delta":   {"max_k": 4, "rest_bias": 0.10, "ln_bias": 0.0,  "ln_mode": "none",   "allow_accent_jack": True},
    "dan_epsilon": {"max_k": 4, "rest_bias": 0.08, "ln_bias": 0.0,  "ln_mode": "none",   "allow_accent_jack": True},
    # Noodle / 가래떡 LN-heavy theme chapter (b13)
    "noodle_ln":   {"max_k": 3, "rest_bias": 0.14, "ln_bias": 0.92, "ln_mode": "noodle", "allow_accent_jack": False},
}


def analyze_audio(ogg_path: Path, sr: int = 22050, n_fft: int = 1024, hop: int = 128) -> dict:
    """Decode audio via ffmpeg and extract 4-band instrument/keysound onsets:
    - kick   (30..140Hz): kick drum / sub-bass hits
    - snare  (140..450Hz): snare body / low-mid punch
    - melody (450..3200Hz): vocal, piano, lead guitar/synth + pitch contour
    - hihat  (3200..10000Hz): hi-hats, cymbals, bright synth transients
    """
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(ogg_path),
        "-ac", "1", "-ar", str(sr), "-f", "f32le", "-",
    ])
    y = np.frombuffer(raw, dtype=np.float32)
    if y.size < n_fft:
        z = np.array([0.5], dtype=np.float32)
        return {"times_ms": np.array([0.0]), "rms": z, "flux": z, "kick": z, "snare": z, "melody": z, "hihat": z, "pitch": z}

    n_frames = 1 + (y.size - n_fft) // hop
    idx = np.arange(n_fft)[None, :] + np.arange(n_frames)[:, None] * hop
    frames = y[idx]
    window = np.hanning(n_fft).astype(np.float32)
    rms = np.sqrt(np.mean(frames * frames, axis=1) + 1e-12)

    spec = np.abs(np.fft.rfft(frames * window[None, :], axis=1))
    freqs = np.fft.rfftfreq(n_fft, d=1.0 / sr)
    log_spec = np.log1p(spec * 12.0)
    pos_diff = np.maximum(0.0, np.diff(log_spec, axis=0, prepend=log_spec[:1]))

    kick_m = (freqs >= 30.0) & (freqs < 140.0)
    snare_m = (freqs >= 140.0) & (freqs < 450.0)
    mel_m = (freqs >= 450.0) & (freqs < 3200.0)
    hat_m = (freqs >= 3200.0) & (freqs <= 10000.0)

    def sharpen(v: np.ndarray, k: int = 17) -> np.ndarray:
        kernel = np.ones(k, dtype=np.float32) / float(k)
        local_avg = np.convolve(v, kernel, mode="same")
        return np.maximum(0.0, v - local_avg * 0.70)

    kick_f = sharpen(np.sum(pos_diff[:, kick_m], axis=1))
    snare_f = sharpen(np.sum(pos_diff[:, snare_m], axis=1))
    mel_f = sharpen(np.sum(pos_diff[:, mel_m], axis=1))
    hat_f = sharpen(np.sum(pos_diff[:, hat_m], axis=1))
    total_f = kick_f * 1.15 + snare_f * 1.25 + mel_f * 1.40 + hat_f * 0.75

    # Dominant melody pitch bin -> normalized pitch contour [0..1] for lane mapping
    mel_spec = spec[:, mel_m]
    mel_freqs = freqs[mel_m]
    dom_freq = mel_freqs[np.argmax(mel_spec, axis=1)]
    log_pitch = np.log2(np.clip(dom_freq, 450.0, 3200.0))

    def norm01(v: np.ndarray) -> np.ndarray:
        lo, hi = np.percentile(v, 10), np.percentile(v, 97)
        if hi <= lo + 1e-9:
            return np.full_like(v, 0.25)
        return np.clip((v - lo) / (hi - lo), 0.0, 1.5)

    times_ms = (np.arange(n_frames) * hop + n_fft * 0.25) * (1000.0 / sr)
    return {
        "times_ms": times_ms,
        "rms": norm01(rms),
        "flux": norm01(total_f),
        "kick": norm01(kick_f),
        "snare": norm01(snare_f),
        "melody": norm01(mel_f),
        "hihat": norm01(hat_f),
        "pitch": np.clip(norm01(log_pitch), 0.0, 1.0),
    }


def sample_window(feat: dict, t_ms: float, half_win_ms: float = 20.0):
    times = feat["times_ms"]
    lo = int(np.searchsorted(times, t_ms - half_win_ms, side="left"))
    hi = int(np.searchsorted(times, t_ms + half_win_ms, side="right"))
    lo = max(0, min(lo, times.size - 1))
    hi = max(lo + 1, min(hi, times.size))
    return (
        float(np.max(feat["flux"][lo:hi])),
        float(np.mean(feat["rms"][lo:hi])),
        float(np.mean(feat["pitch"][lo:hi])),
        float(np.max(feat["kick"][lo:hi])),
        float(np.max(feat["snare"][lo:hi])),
        float(np.max(feat["melody"][lo:hi])),
        float(np.max(feat["hihat"][lo:hi])),
    )


def apply_adjust(t: int, track: dict) -> int:
    for begin, stop, shift in track.get("adjust_ms", []):
        if begin <= t < stop:
            return round(t + shift)
    return t


def _classify_sections(active_bars: list[int], bar_energies: list[float]) -> dict[int, str]:
    """Clearly separate quiet/rest phrases from consistent active (verse/build/chorus) phrases."""
    phrases = []
    for idx in range(0, len(active_bars), 4):
        grp = active_bars[idx:idx + 4]
        e = float(np.mean([bar_energies[b] for b in grp]))
        phrases.append((grp, e))
    if not phrases:
        return {}
    vals = np.array([e for _, e in phrases], dtype=np.float32)
    lo = float(np.percentile(vals, 18))
    hi = float(np.percentile(vals, 82))
    span = max(1e-4, hi - lo)
    norm_e = [float(np.clip((e - lo) / span, 0.0, 1.0)) for _, e in phrases]

    labels = []
    for e in norm_e:
        if e < 0.25:
            labels.append("rest")
        elif e >= 0.65:
            labels.append("chorus")
        else:
            labels.append("verse")
    for p_idx in range(len(labels) - 1):
        if labels[p_idx] == "verse" and labels[p_idx + 1] == "chorus":
            labels[p_idx] = "build"
    if "chorus" not in labels:
        labels[int(np.argmax(vals))] = "chorus"

    out = {}
    for (grp, _), lbl in zip(phrases, labels):
        for b in grp:
            out[b] = lbl
    return out


def _pitch_to_lane(pitch: float, prev_lane: int, bar: int) -> int:
    """Map melody pitch contour naturally across lanes 0 (low) .. 3 (high)."""
    raw = int(np.clip(round(pitch * 3.0), 0, 3))
    if raw == prev_lane:
        return (raw + (1 if bar % 2 == 0 else 3)) % 4
    return raw


def _pick_pattern_order(style: str, bar: int, i: int, k: int, cursor: int,
                        pitch: float, kick: float, snare: float, mel: float, hat: float,
                        section: str, prev_lead: int) -> list[int]:
    if k == 2:
        pairs = ([0, 2, 1, 3], [1, 3, 0, 2], [0, 3, 1, 2], [1, 2, 0, 3], [0, 1, 2, 3], [2, 3, 0, 1])
        if snare > kick * 1.1:
            return list(pairs[(bar + i // 2 + cursor) % 4])
        return list(pairs[(bar * 2 + i + cursor) % len(pairs)])
    if k == 1:
        lead = _pitch_to_lane(pitch, prev_lead, bar) if mel >= max(kick, hat) * 0.7 else (cursor + i + bar) % 4
        if style in ("dan_alpha", "dan_beta", "dan_gamma", "dan_delta", "dan_epsilon") and hat > mel * 1.3 and (i % 4 == 2):
            lead = (prev_lead + 2) % 4
        if lead == prev_lead:
            lead = (lead + 1 + (bar % 2)) % 4
        return [lead, (lead + 1) % 4, (lead + 3) % 4, (lead + 2) % 4]
    if k == 3:
        skip = (cursor + bar + i) % 4
        return [l for l in range(4) if l != skip] + [skip]
    return [0, 1, 2, 3]


def _break_trills_and_denim(rows_map: dict[int, list[list[int]]], times: list[int], min_gap: int) -> None:
    single_hist = []
    trill_len = 0
    chord_hist = []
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
                    row[1][0] = others[0]
                    chord_hist[-1] = tuple(sorted((row[0][0], row[1][0])))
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
                  allow_accent_jack: bool, ln_mode: str) -> tuple[list[tuple[int, int, int]], int]:
    if not notes:
        return notes, 0
    rows_map: dict[int, list[list[int]]] = {}
    for t, lane, tail in sorted(notes):
        rows_map.setdefault(t, []).append([lane, tail])
    times = sorted(rows_map.keys())
    jack_thresh = min(130.0, max(88.0, beat_ms * (0.22 if allow_accent_jack else 0.34)))
    min_gap = 26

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
                elif ln_mode != "noodle" and not is_ln and (
                    (lane in (0, 1) and left_holding and not right_holding) or
                    (lane in (2, 3) and right_holding and not left_holding)
                ):
                    needs_move = True
                elif len(row) <= 2 and (t - lane_last_start[lane]) < jack_thresh:
                    needs_move = True
                if needs_move:
                    candidates = [l for l in range(4) if l not in used and t >= lane_last_end[l] + min_gap]
                    if candidates:
                        def score_lane(l: int):
                            same_hand_ln = 1 if (ln_mode != "noodle" and not is_ln and (
                                (l in (0, 1) and left_holding) or (l in (2, 3) and right_holding)
                            )) else 0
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

    _break_trills_and_denim(rows_map, times, min_gap)

    cleaned = []
    lane_busy = [-10000] * 4
    lane_prev_t = [-10000] * 4
    residual_jacks = 0
    for t in times:
        seen = set()
        for lane, tail in rows_map[t]:
            if lane in seen or t <= lane_busy[lane] + 18:
                continue
            seen.add(lane)
            if t - lane_prev_t[lane] < 110:
                residual_jacks += 1
            cleaned.append((t, lane, tail))
            lane_prev_t[lane] = t
            lane_busy[lane] = max(t, tail)
    return sorted(cleaned), residual_jacks


def _build_noodle_notes(sid: str, track: dict, bar_slots: list, bar_energies: list[float],
                        active_bars: list[int], sections: dict[int, str],
                        beat: float, start: float, scale_mult: float):
    """Build 가래떡 / Noodle LN-heavy chart (target >=75% long notes, ~14 NPS)."""
    rng = random.Random(sid + "_noodle_v2")
    notes = []
    busy = [-1000] * 4
    gap_ms = max(20, round(beat * 0.08))
    cursor = 0
    for bar in active_bars:
        sec = sections.get(bar, "verse")
        slots = bar_slots[bar]
        if sec == "rest":
            for i in (0, 8):
                t0 = slots[i][1]
                tail0 = t0 + round(beat * 1.5)
                pair = (0, 3) if (bar + i) % 2 == 0 else (1, 2)
                for l in pair:
                    if t0 >= busy[l]:
                        notes.append((t0, l, tail0))
                        busy[l] = tail0 + gap_ms
            continue

        # Dense layered 가래떡 ribbons: staggered 8th/16th LNs across all 4 lanes (LN >= 75%, ~14 NPS)
        step_slots = range(0, 16, 1) if sec in ("chorus", "build") else range(0, 16, 2)
        for i in step_slots:
            pos, t, flx, rms, pitch, kick, snare, mel, hat = slots[i]
            free = [l for l in range(4) if t >= busy[l]]
            if not free:
                continue
            if sec == "chorus":
                chord_sz = 3 if (i % 4 == 0) else (2 if (i % 2 == 0 or mel > 0.45 or kick > 0.45) else 2)
            elif sec == "build":
                chord_sz = 2 if (i % 2 == 0) else 1
            else:
                chord_sz = 2 if (i % 2 == 0) else 1
            base_l = _pitch_to_lane(pitch, cursor, bar)
            order = [base_l, (base_l + 2) % 4, (base_l + 1) % 4, (base_l + 3) % 4]
            chosen = [l for l in order if l in free][:chord_sz]
            for l in chosen:
                cursor = l
                if rng.random() < 0.84:
                    beats_len = 0.42 if sec == "chorus" else (0.55 if sec == "build" else 0.65)
                    tail = t + max(85, round(beat * beats_len))
                else:
                    tail = t
                notes.append((t, l, tail))
                busy[l] = tail + gap_ms
    return cleanup_chart(notes, beat, True, "noodle")


def _build_notes_pass(sid: str, track: dict, bar_slots: list, bar_energies: list[float],
                      active_bars: list[int], sections: dict[int, str],
                      beat: float, start: float, scale_mult: float):
    style = track["style"]
    if style == "noodle_ln":
        return _build_noodle_notes(sid, track, bar_slots, bar_energies, active_bars, sections, beat, start, scale_mult)

    rng = random.Random(sid + "_v4")
    cfg = STYLE_CFG[style]
    max_k = cfg["max_k"]
    rest_bias = cfg["rest_bias"]
    ln_bias = cfg["ln_bias"]
    ln_mode = cfg["ln_mode"]

    active_span_sec = ((active_bars[-1] - active_bars[0] + 1) * 4.0 * beat) / 1000.0
    total_target_notes = track["nps"] * active_span_sec * scale_mult
    bar_sec = (4.0 * beat) / 1000.0
    max_bar_notes = min(16 * max_k, max(4, math.floor(track["peak"] * bar_sec)))
    # Consistent active difficulty: tighten variance between verse/build/chorus
    sec_weight = {"rest": 0.30, "verse": 0.92, "build": 1.06, "chorus": 1.24}
    raw_weights = [sec_weight[sections.get(b, "verse")] * (0.85 + 0.30 * min(1.0, bar_energies[b])) for b in active_bars]
    w_sum = sum(raw_weights) + 1e-9

    bar_budgets = {}
    for b, w in zip(active_bars, raw_weights):
        sec = sections.get(b, "verse")
        budget = round(total_target_notes * (w / w_sum))
        if sec == "rest":
            bar_budgets[b] = max(2, min(round(track["nps"] * bar_sec * 0.42), budget))
        else:
            lo_b = max(3, round(track["nps"] * bar_sec * 0.72))
            hi_b = min(max_bar_notes, max(lo_b, round(track["nps"] * bar_sec * 1.28)))
            bar_budgets[b] = max(lo_b, min(hi_b, budget))

    notes = []
    busy = [-1000] * 4
    prev_pitch = 0.5
    lane_cursor = 1
    prev_lead = -1

    for bar in active_bars:
        slots = bar_slots[bar]
        budget = bar_budgets[bar]
        bar_e = bar_energies[bar]
        sec = sections.get(bar, "verse")
        sec_max_k = 1 if sec == "rest" else (min(2, max_k) if sec == "verse" else max_k)

        scores = []
        for i, (pos, t, flx, rms, pitch, kick, snare, mel, hat) in enumerate(slots):
            if sec == "rest":
                beat_bonus = 0.55 if (i % 4 == 0) else (0.15 if (i % 2 == 0) else -0.45)
            elif style in ("dan_gamma", "dan_delta", "dan_epsilon"):
                # High-tier Dan charts emphasize crisp 16th stream + kick/snare chordjacks
                beat_bonus = 0.30 if (i % 4 == 0) else (0.16 if (i % 2 == 0) else 0.05)
            else:
                beat_bonus = 0.28 if (i % 4 == 0) else (0.14 if (i % 2 == 0) else 0.0)
            score = flx * 0.55 + kick * 0.65 + snare * 0.68 + mel * 0.85 + hat * 0.32 + rms * 0.20 + beat_bonus
            scores.append((score, i))
        scores.sort(reverse=True)

        chord_k = [0] * 16
        if sec == "rest":
            max_slots = min(6, budget)
        else:
            max_slots = 16 if budget >= 12 else max(5, round(16 * (1.0 - rest_bias * (1.0 - min(1.0, bar_e)))))
        active_slot_cap = min(16, max(max_slots, math.ceil(budget / max(1, sec_max_k))))

        remaining = budget
        for _, idx in scores[:active_slot_cap]:
            if remaining <= 0:
                break
            chord_k[idx] = 1
            remaining -= 1
        for cap_k in range(2, sec_max_k + 1):
            if remaining <= 0:
                break
            for _, idx in scores:
                if remaining <= 0:
                    break
                if chord_k[idx] == cap_k - 1:
                    chord_k[idx] = cap_k
                    remaining -= 1

        beat4_hat = max(slots[12][8], slots[13][8], slots[14][8], slots[15][8])
        do_fill = (
            sec in ("build", "chorus")
            and (bar % 4 == 3)
            and (beat4_hat > 0.60)
            and (track["nps"] >= 6.5)
        )

        for i in range(16):
            if do_fill and i >= 12:
                continue
            k = chord_k[i]
            if k <= 0:
                continue
            pos, t, flx, rms, pitch, kick, snare, mel, hat = slots[i]
            free = [l for l in range(4) if t >= busy[l]]
            if not free:
                continue

            dp = pitch - prev_pitch
            if dp > 0.04:
                lane_cursor = (lane_cursor + 1) % 4
            elif dp < -0.04:
                lane_cursor = (lane_cursor - 1) % 4
            prev_pitch = pitch

            order = _pick_pattern_order(style, bar, i, k, lane_cursor, pitch, kick, snare, mel, hat, sec, prev_lead)
            lanes = [l for l in order if l in free][:k]
            if not lanes:
                continue
            if len(lanes) == 1:
                prev_lead = lanes[0]

            # Pure Rice on b09..b12 (ln_mode == "none")!
            hold_cnt = 0
            if ln_mode != "none" and ln_bias > 0.0 and sec != "rest":
                next_rms = slots[i + 1][3] if i + 1 < 16 else bar_e
                next2_rms = slots[i + 2][3] if i + 2 < 16 else bar_e
                sustained = (rms > 0.38) and (mel > 0.25) and (next_rms > rms * 0.72) and (next2_rms > rms * 0.56)
                if sustained and (i % 4 == 0) and rng.random() < ln_bias:
                    hold_cnt = 1

            for j, lane in enumerate(lanes):
                tail = t + round(beat * 0.95) if j < hold_cnt else t
                notes.append((t, lane, tail))
                busy[lane] = tail + 28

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
                busy[lane] = ft + 26

    return cleanup_chart(notes, beat, cfg["allow_accent_jack"], ln_mode)


def build_notes(sid: str, track: dict, duration: float, feat: dict):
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
            flx, rms, pitch, kick, snare, mel, hat = sample_window(feat, t, half_win_ms=half_win)
            slots.append((pos, t, flx, rms, pitch, kick, snare, mel, hat))
            rms_sum += rms
        bar_slots.append(slots)
        bar_energies.append(rms_sum / 16.0)

    active_bars = [b for b, e in enumerate(bar_energies) if e >= 0.04]
    if len(active_bars) < max(4, bars // 4):
        active_bars = list(range(bars))

    if style == "overjoy":
        rng = random.Random(sid + "_v4")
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
    for _ in range(5):
        notes, jacks = _build_notes_pass(sid, track, bar_slots, bar_energies, active_bars, sections, beat, start, scale_mult)
        if not notes or notes[-1][0] <= notes[0][0]:
            break
        actual_nps = len(notes) * 1000.0 / (notes[-1][0] - notes[0][0])
        if abs(actual_nps - target) <= 0.65:
            break
        scale_mult = max(0.35, min(2.6, scale_mult * (target / max(0.5, actual_nps))))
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
    if sid == "b05" and (out / "music/showtime.ogg").exists():
        # Preserve loudness-normalized Showtime audio
        shutil.copyfile(out / "music/showtime.ogg", ogg)
    elif tr.get("source_music"):
        shutil.copyfile(out / "music" / tr["source_music"], ogg)
    else:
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
    window = deque()
    peak = 0
    left_n = sum(1 for _, l, _ in notes if l < 2)
    ln_n = sum(1 for t, _, tail in notes if tail > t)
    for t, _, _ in notes:
        while window and t - window[0] >= 1000:
            window.popleft()
        window.append(t)
        peak = max(peak, len(window))
    avg = len(notes) * 1000 / max(1, (notes[-1][0] - notes[0][0]))
    bal = left_n * 100.0 / max(1, len(notes))
    ln_pct = ln_n * 100.0 / max(1, len(notes))
    print(f"{sid:9s} {tr['song']:15s} [{tr['tier']:9s}] {len(notes):4d} notes, {avg:4.1f} NPS (tgt {tr['nps']:4.1f}), peak {peak:2d}, LN={ln_pct:4.1f}%, L={bal:2.0f}%, jacks={jacks}")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--raw", type=Path, default=ROOT / "raw_audio")
    cli.add_argument("--out", type=Path, default=ROOT)
    cli.add_argument("--only", choices=list(TRACKS) + ["luna_spar"])
    args = cli.parse_args()
    for folder in ("songs/story", "music"):
        (args.out / folder).mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=args.out) as work:
        for sid, tr in TRACKS.items():
            if args.only is None or args.only == sid:
                build(sid, tr, args.raw, args.out, Path(work))
        if args.only is None or args.only == "luna_spar":
            build("luna_spar", LUNA_SPAR_DEF, args.raw, args.out, Path(work))
        if not args.only:
            for name in FIELD:
                if name == "showtime":
                    continue # keep normalized music/showtime.ogg intact
                src = find_audio(args.raw, name)
                if src:
                    temp = Path(work) / (name + ".ogg")
                    convert(src, temp)
                    temp.replace(args.out / "music" / temp.name)


if __name__ == "__main__":
    main()
