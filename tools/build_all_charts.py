"""Build musical 4K story archives, luna_spar.osz, and b13 Noodle LN chapter.

Features:
- 4-band instrument/keysound onset analysis (kick, snare, melody, hi-hat),
  12-bin harmonic chroma, pitch contour, and tonal sustain envelope
- Immediate opening-bar charting synced to first audible music (Bar 0 + engine lead-in)
- Absolute-loudness section classification with tight active-section density bands
  (no sudden mid-song difficulty cliffs; only genuine quiet breaks relax gently)
- Audio-driven musical motif & phrase repetition (exact & horizontally mirrored echoes
  across 1/2/4/8/16/32-bar musical repeats)
- Sustain-synced musical long notes (~18-30% LN on pre-Reta charts, minimal ~0-3% LN
  on Reta/Beta and higher dan tiers, and >=78% dense noodle/가래떡 LN on b13)
- Smooth osu!mania 4K Reform Dan progression (STEP 1 -> GROOVE 3 -> Rlpha -> Repsilon)

Python 3.10+, numpy, ffprobe, ffmpeg.
"""
import argparse
import bisect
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
LN_RELEASE_GAP_MS = 120  # Same finger needs time to lift and press again.
STEP_GROOVE_REPEAT_MS = 170

LUNA_SPAR_DEF = {
    "song": "Backstage Fox",
    "artist": "Original",
    "bpm": 120.0,
    "offset": 110.0,
    "tier": "GROOVE 1",
    "color": "#ff9e58",
    "bg": "arena",
    "style": "swing",
    "nps": 6.8,
    "peak": 11.0,
    "source_music": "market.ogg",
}

# Pattern traits mapped directly to musical feeling & Reform Dan 4K progression:
#   Pre-Reta (b02..b08 + luna_spar): natural audio-driven musical LNs ONLY where the song
#     truly sustains a steady-pitch tonal note (never forced onto staccato/percussive parts!)
#   Reta+ (b09..b12): pure Rice (0 LNs, matching tests/arcade.gd & Reform Dan spec)
#   b13 (noodle_ln): dedicated 가래떡/Noodle LN chapter (>=78% LN with alternating lanes)
STYLE_CFG = {
    "stairs": {
        "max_k": 1, "rest_bias": 0.28, "ln_min_sus": 0.72, "ln_max_cap": 0.24, "ln_mode": "musical",
        "max_ln_k": 1, "min_hold_b": 0.50, "max_hold_b": 2.0, "allow_accent_jack": False,
    },
    "jumpstream": {
        "max_k": 2, "rest_bias": 0.22, "ln_min_sus": 0.76, "ln_max_cap": 0.22, "ln_mode": "musical",
        "max_ln_k": 1, "min_hold_b": 0.50, "max_hold_b": 2.0, "allow_accent_jack": False,
    },
    "denim": {
        "max_k": 2, "rest_bias": 0.18, "ln_min_sus": 0.78, "ln_max_cap": 0.20, "ln_mode": "musical",
        "max_ln_k": 1, "min_hold_b": 0.50, "max_hold_b": 1.75, "allow_accent_jack": False,
    },
    "swing": {
        "max_k": 2, "rest_bias": 0.16, "ln_min_sus": 0.74, "ln_max_cap": 0.22, "ln_mode": "musical",
        "max_ln_k": 1, "min_hold_b": 0.50, "max_hold_b": 2.0, "allow_accent_jack": False,
    },
    "ln_tech": {
        "max_k": 2, "rest_bias": 0.15, "ln_min_sus": 0.64, "ln_max_cap": 0.28, "ln_mode": "tech",
        "max_ln_k": 2, "min_hold_b": 0.50, "max_hold_b": 2.25, "allow_accent_jack": False,
    },
    "chordjack": {
        "max_k": 3, "rest_bias": 0.14, "ln_min_sus": 0.80, "ln_max_cap": 0.18, "ln_mode": "musical",
        "max_ln_k": 1, "min_hold_b": 0.50, "max_hold_b": 1.50, "allow_accent_jack": True,
    },
    # Reform Dan 4K progression (b08 Rlpha -> b12 Repsilon)
    # Rlpha is pre-Reta: natural hybrid Rice + musical LN only on true sustains
    "dan_alpha": {
        "max_k": 3, "rest_bias": 0.12, "ln_min_sus": 0.84, "ln_max_cap": 0.16, "ln_mode": "musical",
        "max_ln_k": 1, "min_hold_b": 0.50, "max_hold_b": 1.50, "allow_accent_jack": True,
    },
    # Reta (Beta) and above: pure Rice (0 LNs, matching tests/arcade.gd & Reform Dan spec)
    "dan_beta": {
        "max_k": 3, "rest_bias": 0.10, "ln_min_sus": 999.0, "ln_max_cap": 0.0, "ln_mode": "none",
        "max_ln_k": 0, "min_hold_b": 0.75, "max_hold_b": 1.50, "allow_accent_jack": True,
    },
    "dan_gamma": {
        "max_k": 3, "rest_bias": 0.09, "ln_min_sus": 999.0, "ln_max_cap": 0.0, "ln_mode": "none",
        "max_ln_k": 0, "min_hold_b": 0.75, "max_hold_b": 1.50, "allow_accent_jack": True,
    },
    "dan_delta": {
        "max_k": 4, "rest_bias": 0.08, "ln_min_sus": 999.0, "ln_max_cap": 0.0, "ln_mode": "none",
        "max_ln_k": 0, "min_hold_b": 0.75, "max_hold_b": 1.50, "allow_accent_jack": True,
    },
    "dan_epsilon": {
        "max_k": 4, "rest_bias": 0.06, "ln_min_sus": 999.0, "ln_max_cap": 0.0, "ln_mode": "none",
        "max_ln_k": 0, "min_hold_b": 0.75, "max_hold_b": 1.50, "allow_accent_jack": True,
    },
    # Dedicated Noodle / 가래떡 LN-heavy chapter (b13)
    "noodle_ln": {
        "max_k": 3, "rest_bias": 0.10, "ln_min_sus": 0.0, "ln_max_cap": 0.88, "ln_mode": "noodle",
        "max_ln_k": 3, "min_hold_b": 0.38, "max_hold_b": 1.50, "allow_accent_jack": False,
    },
}


def analyze_audio(ogg_path: Path, sr: int = 22050, n_fft: int = 1024, hop: int = 128, *, isolate_lead: bool = False) -> dict:
    """Decode audio via ffmpeg and extract:
    - 4-band onset flux: kick (30..140Hz), snare (140..450Hz), melody (450..3200Hz), hihat (3200..10000Hz)
    - Raw unnormalized abs_rms + p90 reference (true loudness without artificial stretching)
    - Sustained harmonic body envelopes: bass_body (40..250Hz), mel_body (250..2800Hz), tonality
    - 12-bin pitch-class chroma for musical motif/chorus self-similarity detection
    - Dominant melody pitch contour [0..1] for natural lane mapping
    """
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(ogg_path),
        "-ac", "1", "-ar", str(sr), "-f", "f32le", "-",
    ])
    y = np.frombuffer(raw, dtype=np.float32)
    if y.size < n_fft:
        z = np.array([0.5], dtype=np.float32)
        return {
            "times_ms": np.array([0.0]),
            "abs_rms": z, "rms_p90": 0.5, "rms": z, "flux": z,
            "kick": z, "snare": z, "melody": z, "hihat": z, "pitch": z,
            "bass_body": z, "mel_body": z, "tonality": z,
            "chroma": np.ones((1, 12), dtype=np.float32) / 12.0,
        }

    n_frames = 1 + (y.size - n_fft) // hop
    idx = np.arange(n_fft)[None, :] + np.arange(n_frames)[:, None] * hop
    frames = y[idx]
    window = np.hanning(n_fft).astype(np.float32)
    abs_rms = np.sqrt(np.mean(frames * frames, axis=1) + 1e-12)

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

    def smooth(v: np.ndarray, k: int = 11) -> np.ndarray:
        kernel = np.ones(k, dtype=np.float32) / float(k)
        return np.convolve(v, kernel, mode="same")

    kick_f = sharpen(np.sum(pos_diff[:, kick_m], axis=1))
    snare_f = sharpen(np.sum(pos_diff[:, snare_m], axis=1))
    mel_f = sharpen(np.sum(pos_diff[:, mel_m], axis=1))
    hat_f = sharpen(np.sum(pos_diff[:, hat_m], axis=1))
    total_f = kick_f * 1.15 + snare_f * 1.25 + mel_f * 1.40 + hat_f * 0.75

    # Sustained harmonic body energies (smoothed spectral magnitude, NOT onset flux!)
    bass_body_m = (freqs >= 40.0) & (freqs < 250.0)
    mel_body_m = (freqs >= 250.0) & (freqs < 2800.0)
    tonal_m = (freqs >= 200.0) & (freqs < 3500.0)
    bass_body_raw = smooth(np.sqrt(np.mean(spec[:, bass_body_m] ** 2, axis=1) + 1e-12), k=13)
    mel_body_raw = smooth(np.sqrt(np.mean(spec[:, mel_body_m] ** 2, axis=1) + 1e-12), k=11)

    # Tonality = 1 - spectral_flatness in 200..3500Hz (high for vocals/pads/piano, low for drums/noise)
    t_pow = spec[:, tonal_m] ** 2 + 1e-10
    geo_mean = np.exp(np.mean(np.log(t_pow), axis=1))
    arith_mean = np.mean(t_pow, axis=1)
    flatness = np.clip(geo_mean / np.maximum(arith_mean, 1e-10), 0.0, 1.0)
    tonality = np.clip(smooth(1.0 - flatness, k=9), 0.0, 1.0)

    # 12-bin pitch-class chroma for musical motif & chorus detection
    chroma_map = np.zeros((freqs.size, 12), dtype=np.float32)
    valid_c = (freqs >= 65.0) & (freqs <= 4000.0)
    midi = np.round(69.0 + 12.0 * np.log2(np.maximum(freqs[valid_c], 1.0) / 440.0)).astype(int) % 12
    for fi, pc in zip(np.where(valid_c)[0], midi):
        chroma_map[fi, pc] = 1.0
    chroma = (spec @ chroma_map).astype(np.float32)

    # Dominant melody pitch bin -> normalized pitch contour [0..1]
    mel_spec = spec[:, mel_m]
    if isolate_lead:
        # Pitched instruments and sung lines persist across frames, whereas
        # drum transients spread across neighbouring frequency bins.
        span = max(1, round(0.035 * sr / hop))
        padded = np.pad(mel_spec, ((span, span), (0, 0)), mode="edge")
        harmonic = np.median([padded[:-2 * span], mel_spec, padded[2 * span:]], axis=0)
        padded = np.pad(mel_spec, ((0, 0), (2, 2)), mode="edge")
        percussive = np.median([padded[:, :-4], mel_spec, padded[:, 4:]], axis=0)
        mask = harmonic ** 2 / (harmonic ** 2 + percussive ** 2 + 1e-10)
        mel_spec = mel_spec * mask
        mel_f = sharpen(np.sum(pos_diff[:, mel_m] * mask, axis=1))
    mel_freqs = freqs[mel_m]
    dom_freq = mel_freqs[np.argmax(mel_spec, axis=1)]
    log_pitch = np.log2(np.clip(dom_freq, 450.0, 3200.0))

    def norm01(v: np.ndarray) -> np.ndarray:
        lo, hi = np.percentile(v, 10), np.percentile(v, 97)
        if hi <= lo + 1e-9:
            return np.full_like(v, 0.25)
        return np.clip((v - lo) / (hi - lo), 0.0, 1.5)

    rms_p90 = float(max(1e-6, np.percentile(abs_rms, 90)))
    times_ms = (np.arange(n_frames) * hop + n_fft * 0.25) * (1000.0 / sr)
    return {
        "times_ms": times_ms,
        "abs_rms": abs_rms,
        "rms_p90": rms_p90,
        "rms": np.clip(abs_rms / rms_p90, 0.0, 1.5),
        "flux": norm01(total_f),
        "kick": norm01(kick_f),
        "snare": norm01(snare_f),
        "melody": norm01(mel_f),
        "hihat": norm01(hat_f),
        "pitch": np.clip(norm01(log_pitch), 0.0, 1.0),
        "bass_body": norm01(bass_body_raw),
        "mel_body": norm01(mel_body_raw),
        "tonality": tonality,
        "chroma": chroma,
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
        float(np.mean(feat["bass_body"][lo:hi])),
        float(np.mean(feat["mel_body"][lo:hi])),
        float(np.mean(feat["tonality"][lo:hi])),
        np.mean(feat["chroma"][lo:hi], axis=0),
    )


def apply_adjust(t: int, track: dict) -> int:
    for begin, stop, shift in track.get("adjust_ms", []):
        if begin <= t < stop:
            return max(20, round(t + shift))
    return max(20, t)


def _classify_sections(
    active_bars: list[int],
    bar_rel_rms: list[float],
    bar_rel_flux: list[float],
) -> dict[int, str]:
    """Classify bars using ABSOLUTE relative loudness (relative to song p90 RMS)
    so active verses/intros are NEVER falsely demoted to 'rest'.

    Only genuinely quiet musical breakdowns/interludes (bar_rel_rms < 0.24 and
    low onset activity) become 'rest'. Opening active intros stay 'verse' or 'chorus'.
    """
    if not active_bars:
        return {}

    # Group contiguous active bars into 4-bar musical phrases
    phrases: list[list[int]] = []
    for idx in range(0, len(active_bars), 4):
        phrases.append(active_bars[idx:idx + 4])

    phrase_rels = [float(np.mean([bar_rel_rms[b] for b in grp])) for grp in phrases]
    active_p_rels = [r for r in phrase_rels if r >= 0.24]
    chorus_thresh = max(0.76, float(np.percentile(active_p_rels, 65))) if active_p_rels else 0.76

    phrase_labels: list[str] = []
    for p_idx, (grp, p_rel) in enumerate(zip(phrases, phrase_rels)):
        p_flux = float(np.mean([bar_rel_flux[b] for b in grp]))
        # Opening phrase gets a slightly stricter rest threshold so intros engage immediately
        rest_cut = 0.18 if p_idx == 0 else 0.24
        if p_rel < rest_cut and p_flux < 0.35:
            phrase_labels.append("rest")
        elif p_rel >= chorus_thresh:
            phrase_labels.append("chorus")
        else:
            phrase_labels.append("verse")

    # Label active phrase immediately preceding a chorus as 'build'
    for p_idx in range(len(phrase_labels) - 1):
        if phrase_labels[p_idx] == "verse" and phrase_labels[p_idx + 1] == "chorus":
            phrase_labels[p_idx] = "build"

    if "chorus" not in phrase_labels:
        phrase_labels[int(np.argmax(phrase_rels))] = "chorus"

    out: dict[int, str] = {}
    for grp, lbl in zip(phrases, phrase_labels):
        for b in grp:
            # Bar-level override: if a single bar inside a rest phrase bursts into
            # active music (e.g. intro drop on bar 2 or 3), promote it immediately!
            if lbl == "rest" and (bar_rel_rms[b] >= 0.28 or bar_rel_flux[b] >= 0.42):
                out[b] = "verse"
            elif lbl != "rest" and bar_rel_rms[b] < 0.16 and bar_rel_flux[b] < 0.22:
                out[b] = "rest"
            else:
                out[b] = lbl
    return out


def _detect_bar_motifs(
    bar_slots: list,
    active_bars: list[int],
    sections: dict[int, str],
) -> dict[int, tuple[int, bool]]:
    """Detect repeated musical motifs/riffs/choruses via mean-centered Pearson
    correlation combining:
    - Fine 16-slot (12-chroma + 4-band onset) descriptors
    - Coarse 4-beat harmonic + rhythmic descriptors (robust to swing / minor fills)

    Returns mapping: bar -> (root_source_bar, mirrored_flag).
    """
    if len(active_bars) < 2:
        return {}

    fine_vecs = {}
    beat_vecs = {}
    for b in active_bars:
        fine_parts = []
        beat_parts = []
        for beat_idx in range(4):
            ch_b = np.zeros(12, dtype=np.float32)
            ons_b = np.zeros(4, dtype=np.float32)
            for sub in range(4):
                slot = bar_slots[b][beat_idx * 4 + sub]
                kick, snare, mel, hat = slot[5], slot[6], slot[7], slot[8]
                ch = slot[12]
                ch_n = ch / (float(np.linalg.norm(ch)) + 1e-6)
                ons = np.array([kick, snare, mel, hat], dtype=np.float32)
                ons_n = ons / (float(np.linalg.norm(ons)) + 1e-6)
                fine_parts.append(np.concatenate([ch_n * 0.85, ons_n * 0.65]))
                ch_b += ch
                ons_b += ons
            ch_bn = ch_b / (float(np.linalg.norm(ch_b)) + 1e-6)
            ons_bn = ons_b / (float(np.linalg.norm(ons_b)) + 1e-6)
            beat_parts.append(np.concatenate([ch_bn * 0.90, ons_bn * 0.60]))
        fine_vecs[b] = np.concatenate(fine_parts).astype(np.float32)
        beat_vecs[b] = np.concatenate(beat_parts).astype(np.float32)

    def make_sim(vec_map: dict[int, np.ndarray]) -> np.ndarray:
        mat = np.stack([vec_map[b] for b in active_bars], axis=0)
        centered = mat - np.mean(mat, axis=0, keepdims=True)
        normed = centered / (np.linalg.norm(centered, axis=1, keepdims=True) + 1e-6)
        return normed @ normed.T

    sim_fine = make_sim(fine_vecs)
    sim_beat = make_sim(beat_vecs)
    sim_mat = 0.55 * sim_fine + 0.45 * sim_beat
    b2i = {b: idx for idx, b in enumerate(active_bars)}

    def corr(b1: int, b2: int) -> float:
        i1, i2 = b2i.get(b1), b2i.get(b2)
        if i1 is None or i2 is None:
            return -1.0
        return float(sim_mat[i1, i2])

    def compat(b1: int, b2: int) -> bool:
        s1, s2 = sections.get(b1, "verse"), sections.get(b2, "verse")
        return (s1 == "rest") == (s2 == "rest")

    # direct link: bar -> (src_bar, flip_mirror)
    links: dict[int, tuple[int, bool]] = {}
    phrase_repeat_count: dict[int, int] = {}

    # Pass 1: 4-bar phrase repeats against ANY earlier 4-bar phrase (handles chorus returns
    # even after 2-bar/6-bar intros or irregular bridges)
    active_set = set(active_bars)
    phrase_starts = [b for b in active_bars if b % 4 == 0 and all((b + k) in active_set for k in range(4))]
    for idx_p, b in enumerate(phrase_starts):
        best_src = None
        best_score = 0.0
        for src0 in phrase_starts[:idx_p]:
            if not all(compat(b + k, src0 + k) for k in range(4)):
                continue
            cs = [corr(b + k, src0 + k) for k in range(4)]
            avg_c = sum(cs) / 4.0
            good_bars = sum(1 for c in cs if c >= 0.20)
            # Small musical preference for power-of-2 lags (4, 8, 16, 32)
            lag_bonus = 0.04 if (b - src0) in (4, 8, 16, 32) else 0.0
            if avg_c >= 0.26 and good_bars >= 3 and (avg_c + lag_bonus) > best_score:
                best_score = avg_c + lag_bonus
                best_src = src0
        if best_src is not None:
            root0 = best_src
            while root0 in links:
                root0 = links[root0][0]
            cnt = phrase_repeat_count.get(root0, 0) + 1
            phrase_repeat_count[root0] = cnt
            # Alternate exact repeat and horizontal mirror across returns
            flip = (cnt % 2 == 0)
            for k in range(4):
                if (b + k) not in links:
                    links[b + k] = (best_src + k, flip)

    # Pass 2: 2-bar riff echoes, 4-bar unaligned echoes, and 1-bar ostinato echoes
    for b in active_bars:
        if b in links:
            continue
        best_src = None
        best_c = 0.0
        best_flip = False
        for lg, thresh in ((2, 0.28), (4, 0.28), (8, 0.30), (1, 0.35)):
            src = b - lg
            if src in active_set and compat(b, src):
                c = corr(b, src)
                if c >= thresh and c > best_c:
                    best_c = c
                    best_src = src
                    if lg == 1:
                        best_flip = True
                    elif lg == 2:
                        best_flip = (b % 4 >= 2) and (c < 0.55)
                    else:
                        best_flip = ((b // lg) % 2 == 0) and (c < 0.52)
        if best_src is not None:
            links[b] = (best_src, best_flip)

    # Flatten transitive links to root source bar + accumulated mirror parity
    resolved: dict[int, tuple[int, bool]] = {}
    for b in active_bars:
        if b not in links:
            continue
        cur = b
        mirror = False
        visited = {b}
        while cur in links:
            nxt, flip = links[cur]
            if nxt in visited:
                break
            visited.add(nxt)
            mirror = mirror ^ flip
            cur = nxt
        if cur != b:
            resolved[b] = (cur, mirror)
    return resolved


def _compute_sustain_map(bar_slots: list, cfg: dict, beat: float) -> tuple[list[list[float]], list[list[int]]]:
    """Compute per-slot sustain score and natural musical hold length (in 16th-note steps).
    Only marks slots where the song genuinely sustains a steady-pitch tonal note
    (high chroma cosine continuity + harmonic body + tonality, rejecting staccato/percussive hits).
    """
    n_bars = len(bar_slots)
    total_slots = n_bars * 16
    if total_slots == 0:
        return [], []

    body = np.zeros(total_slots, dtype=np.float32)
    tonal = np.zeros(total_slots, dtype=np.float32)
    mel_flux = np.zeros(total_slots, dtype=np.float32)
    perc_arr = np.zeros(total_slots, dtype=np.float32)
    rms_arr = np.zeros(total_slots, dtype=np.float32)
    aud_arr = np.zeros(total_slots, dtype=bool)
    chroma = np.zeros((total_slots, 12), dtype=np.float32)

    for b in range(n_bars):
        for i in range(16):
            idx = b * 16 + i
            slot = bar_slots[b][i]
            rms_arr[idx] = slot[3]
            perc_arr[idx] = slot[8] + 0.70 * slot[5] + 0.70 * slot[6]  # hat + kick + snare
            mel_flux[idx] = slot[7]
            body[idx] = 0.65 * slot[10] + 0.35 * slot[9]  # mel_body + bass_body
            tonal[idx] = slot[11]
            ch = np.asarray(slot[12], dtype=np.float32)
            cn = float(np.linalg.norm(ch))
            if cn > 1e-6:
                chroma[idx] = ch / cn
            aud_arr[idx] = slot[13]

    min_steps = max(2, round(cfg["min_hold_b"] * 4.0))
    max_steps = max(min_steps, min(12, round(cfg["max_hold_b"] * 4.0)))
    # Quantize hold lengths to musical grid durations (in 16th notes)
    valid_lens = [d for d in (2, 3, 4, 6, 8, 10, 12) if min_steps <= d <= max_steps]
    if not valid_lens:
        valid_lens = [min_steps]

    sus_scores = [[0.0] * 16 for _ in range(n_bars)]
    sus_steps = [[0] * 16 for _ in range(n_bars)]

    for b in range(n_bars):
        for i in range(16):
            idx = b * 16 + i
            if not aud_arr[idx] or rms_arr[idx] < 0.16 or body[idx] < 0.22 or tonal[idx] < 0.44:
                continue
            # Reject dry percussive / staccato hits where drums dominate tonal sustain
            if perc_arr[idx] > (body[idx] * 2.1 + tonal[idx] * 1.05) and tonal[idx] < 0.68:
                continue
            ref_body = float(body[idx])
            ref_ch = chroma[idx]
            held = 0
            sims = []
            for s in range(1, max_steps + 1):
                nxt = idx + s
                if nxt >= total_slots or not aud_arr[nxt]:
                    break
                # Stop if harmonic body decays significantly
                if body[nxt] < ref_body * 0.54 or rms_arr[nxt] < 0.12:
                    break
                # Stop if pitch/chord changes (staccato arpeggio / moving melody -> tap notes!)
                sim = float(np.dot(ref_ch, chroma[nxt]))
                if sim < 0.78:
                    if s >= min_steps:
                        held = s
                    break
                # Natural release-to-tap: stop cleanly if a fresh melodic attack hits on a beat/8th
                if s >= min_steps and (s % 2 == 0) and mel_flux[nxt] > 0.66 and body[nxt] > ref_body * 1.06:
                    held = s
                    sims.append(sim)
                    break
                sims.append(sim)
                held = s

            # Snap held length to nearest valid musical duration <= held
            chosen_len = 0
            for d in valid_lens:
                if d <= held:
                    chosen_len = d
            if chosen_len < min_steps or not sims:
                continue

            # Mean tonality, chroma stability, and sustain body across the held window
            win_ton = float(np.mean(tonal[idx:idx + chosen_len + 1]))
            win_body = float(np.mean(body[idx:idx + chosen_len + 1]))
            win_sim = float(np.mean(sims[:min(len(sims), chosen_len)]))
            if win_ton < 0.46 or win_body < 0.24 or win_sim < 0.82:
                continue
            beat_pref = 1.22 if (i % 4 == 0) else (1.06 if (i % 2 == 0) else 0.84)
            phrase_boost = 1.12 if (i in (0, 8, 12) and chosen_len >= 4) else 1.0
            score = (
                win_body * 0.42
                + win_ton * 0.30
                + max(0.0, (win_sim - 0.70) / 0.30) * 0.28
                + min(1.0, chosen_len / 8.0) * 0.32
                + min(1.0, float(rms_arr[idx])) * 0.12
            ) * beat_pref * phrase_boost

            sus_scores[b][i] = float(score)
            sus_steps[b][i] = chosen_len

    return sus_scores, sus_steps


def _pitch_to_lane(pitch: float, prev_lane: int, bar: int) -> int:
    """Map melody pitch contour naturally across lanes 0 (low) .. 3 (high)."""
    raw = int(np.clip(round(pitch * 3.0), 0, 3))
    if raw == prev_lane:
        return (raw + (1 if bar % 2 == 0 else 3)) % 4
    return raw


def _pick_pattern_order(
    style: str, bar: int, i: int, k: int, cursor: int,
    pitch: float, kick: float, snare: float, mel: float, hat: float,
    section: str, prev_lead: int,
    left_holding: bool = False, right_holding: bool = False,
) -> list[int]:
    if k == 2:
        pairs = ([0, 2, 1, 3], [1, 3, 0, 2], [0, 3, 1, 2], [1, 2, 0, 3], [0, 1, 2, 3], [2, 3, 0, 1])
        # Coherent phrase-anchored pair choice (uses slot & instrument role rather than bar scrambling)
        if snare > kick * 1.15:
            base = pairs[(i // 4 + cursor) % 4]
        elif mel > max(kick, snare) * 1.1:
            base = pairs[(int(round(pitch * 3.0)) + (i // 4)) % 4]
        else:
            base = pairs[((i // 2) + cursor) % len(pairs)]
        order = list(base)
    elif k == 1:
        lead = _pitch_to_lane(pitch, prev_lead, bar) if mel >= max(kick, hat) * 0.65 else (cursor + (i % 4)) % 4
        if style in ("dan_alpha", "dan_beta", "dan_gamma", "dan_delta", "dan_epsilon") and hat > mel * 1.3 and (i % 4 == 2):
            lead = (prev_lead + 2) % 4
        if lead == prev_lead:
            lead = (lead + 1 + (bar % 2)) % 4
        order = [lead, (lead + 1) % 4, (lead + 3) % 4, (lead + 2) % 4]
    elif k == 3:
        skip = (cursor + (i // 2)) % 4
        order = [l for l in range(4) if l != skip] + [skip]
    else:
        order = [0, 1, 2, 3]

    # Prefer opposite-hand lanes when one hand is actively holding a long note
    if left_holding and not right_holding:
        order = [l for l in order if l in (2, 3)] + [l for l in order if l in (0, 1)]
    elif right_holding and not left_holding:
        order = [l for l in order if l in (0, 1)] + [l for l in order if l in (2, 3)]
    return order


def _break_trills_and_denim(rows_map: dict[int, list[list[int]]], times: list[int], min_gap: int) -> None:
    """Break only excessive mindless trills (>6) and denim (>4) so intentional musical motifs survive."""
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
            if trill_len > 6:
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
            if denim_len > 4:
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


def cleanup_chart(
    notes: list[tuple[int, int, int]],
    beat_ms: float,
    allow_accent_jack: bool,
    ln_mode: str,
) -> tuple[list[tuple[int, int, int]], int]:
    """Enforce zero same-lane overlaps, valid LN lengths, and clean hand playability
    while preserving intentional repeated/mirrored motifs wherever playable.
    """
    if not notes:
        return notes, 0

    min_ln_ms = 80 if ln_mode == "noodle" else max(105, round(beat_ms * 0.36))
    min_gap = 22 if ln_mode == "noodle" else 28
    jack_thresh = min(122.0, max(82.0, beat_ms * (0.20 if allow_accent_jack else 0.30)))

    # First sanitize any negative/too-short LN tails
    sanitized = []
    for t, lane, tail in sorted(notes):
        t = max(20, int(t))
        tail = int(tail)
        if tail > t and (tail - t) < min_ln_ms:
            tail = t
        elif tail < t:
            tail = t
        sanitized.append((t, lane, tail))

    rows_map: dict[int, list[list[int]]] = {}
    for t, lane, tail in sanitized:
        rows_map.setdefault(t, []).append([lane, tail])
    times = sorted(rows_map.keys())

    # Trim any previous LN tail that would collide with an upcoming note on the same lane
    # BEFORE moving lanes, so motif lane positions stay intact!
    last_item_on_lane: list[tuple[int, list[int]] | None] = [None, None, None, None]
    for t in times:
        for item in rows_map[t]:
            lane = item[0]
            prev = last_item_on_lane[lane]
            if prev is not None:
                prev_t, prev_item = prev
                if prev_item[1] > prev_t and prev_item[1] + min_gap > t:
                    new_tail = t - min_gap
                    if new_tail - prev_t >= min_ln_ms:
                        prev_item[1] = new_tail
                    else:
                        prev_item[1] = prev_t
            last_item_on_lane[lane] = (t, item)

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
                elif ln_mode not in ("noodle", "tech") and not is_ln and (
                    (lane in (0, 1) and left_holding and not right_holding)
                    or (lane in (2, 3) and right_holding and not left_holding)
                ):
                    needs_move = True
                elif len(row) <= 2 and not allow_accent_jack and (t - lane_last_start[lane]) < jack_thresh:
                    needs_move = True
                elif len(row) == 1 and allow_accent_jack and (t - lane_last_start[lane]) < (jack_thresh * 0.85):
                    needs_move = True

                if needs_move:
                    candidates = [l for l in range(4) if l not in used and t >= lane_last_end[l] + min_gap]
                    if candidates:
                        def score_lane(l: int):
                            same_hand_ln = 1 if (ln_mode not in ("noodle", "tech") and not is_ln and (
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

    # Anti-consecutive same-lane LN pass (with exact lookahead collision check):
    # Prevent another LN from immediately following an LN on the exact same lane.
    if ln_mode != "none":
        lane_times = [[t for t in times if any(it[0] == l for it in rows_map[t])] for l in range(4)]

        def _next_on_lane(l: int, after_t: int) -> int:
            arr = lane_times[l]
            pos = bisect.bisect_right(arr, after_t)
            return arr[pos] if pos < len(arr) else 10**9

        def _move_time(old_l: int, new_l: int, at_t: int) -> None:
            p = bisect.bisect_left(lane_times[old_l], at_t)
            if p < len(lane_times[old_l]) and lane_times[old_l][p] == at_t:
                lane_times[old_l].pop(p)
            bisect.insort(lane_times[new_l], at_t)

        ln_cd = max(260, round(beat_ms * 0.85)) if ln_mode == "noodle" else max(700, round(beat_ms * 2.0))
        hard_demote_cd = max(560, round(beat_ms * 1.5))
        lane_last_end = [-10000] * 4
        lane_last_was_ln = [False] * 4
        lane_last_ln_end = [-10000] * 4
        lane_ln_counts = [0, 0, 0, 0]

        for t in times:
            row = rows_map[t]
            used_now = {it[0] for it in row}
            # Process LNs first so they get first pick of non-recent-LN lanes
            for item in row:
                lane, tail = item[0], item[1]
                if tail <= t:
                    continue
                is_consec = lane_last_was_ln[lane]
                too_soon = (t - lane_last_ln_end[lane]) < ln_cd
                if is_consec or too_soon:
                    # 1) Try moving this LN to an unused, collision-free lane that wasn't just an LN
                    cands = []
                    for c in range(4):
                        if c in used_now or t < lane_last_end[c] + min_gap:
                            continue
                        if _next_on_lane(c, t) < tail + LN_RELEASE_GAP_MS:
                            continue
                        c_consec = 1 if lane_last_was_ln[c] else 0
                        c_soon = 1 if (t - lane_last_ln_end[c]) < ln_cd else 0
                        if ln_mode == "noodle":
                            # On noodle charts, any lane with better cooldown / not consecutive is an improvement
                            if c_consec < (1 if is_consec else 0) or (t - lane_last_ln_end[c]) > (t - lane_last_ln_end[lane]) + 90:
                                cands.append((c_consec, c_soon, -(t - lane_last_ln_end[c]), lane_ln_counts[c], c))
                        elif c_consec == 0:
                            cands.append((c_soon, -(t - lane_last_ln_end[c]), lane_ln_counts[c], c))
                    if cands:
                        cands.sort()
                        new_l = cands[0][-1]
                        used_now.discard(lane)
                        used_now.add(new_l)
                        _move_time(lane, new_l, t)
                        item[0] = new_l
                        lane = new_l
                    elif ln_mode != "noodle":
                        # 2) Try transferring LN status to a tap note on another lane in the same chord row
                        swapped = False
                        for other in row:
                            ol, otail = other[0], other[1]
                            if ol == lane or otail > t or lane_last_was_ln[ol]:
                                continue
                            if (t - lane_last_ln_end[ol]) >= hard_demote_cd and _next_on_lane(ol, t) >= tail + LN_RELEASE_GAP_MS:
                                other[1] = tail
                                item[1] = t
                                swapped = True
                                break
                        # 3) If still an immediate same-lane LN->LN, convert cleanly to a tap note!
                        if not swapped and (is_consec or (t - lane_last_ln_end[lane]) < hard_demote_cd):
                            item[1] = t

            for lane, tail in row:
                is_ln = tail > t
                lane_last_end[lane] = max(t, tail)
                lane_last_was_ln[lane] = is_ln
                if is_ln:
                    lane_last_ln_end[lane] = tail
                    lane_ln_counts[lane] += 1

    # Final strict guarantee: zero overlaps, valid tails, strictly sorted
    cleaned = []
    lane_busy = [-10000] * 4
    lane_prev_t = [-10000] * 4
    residual_jacks = 0
    for t in times:
        seen = set()
        for lane, tail in rows_map[t]:
            if lane in seen or t <= lane_busy[lane] + 18:
                continue
            # After lane swaps, shorten only the tail, keeping the next attack on beat.
            if tail > t:
                tail = min(tail, _next_on_lane(lane, t) - LN_RELEASE_GAP_MS)
            if tail - t < min_ln_ms:
                tail = t
            seen.add(lane)
            if t - lane_prev_t[lane] < 105:
                residual_jacks += 1
            cleaned.append((t, lane, tail))
            lane_prev_t[lane] = t
            lane_busy[lane] = max(t, tail)
    return sorted(cleaned), residual_jacks


def _build_noodle_notes(
    sid: str, track: dict, bar_slots: list, bar_rel_rms: list[float],
    active_bars: list[int], sections: dict[int, str],
    motifs: dict[int, tuple[int, bool]],
    beat: float, start: float, scale_mult: float,
):
    """Build 가래떡 / Noodle LN-heavy chart (target >=78% long notes, ~14.5 NPS),
    with consistent active difficulty, immediate opening bars, motif-repeating ribbon phrases,
    and alternating-lane weaving so consecutive LNs avoid stacking on the same finger.
    """
    rng = random.Random(sid + "_noodle_v5")
    bar_sec = (4.0 * beat) / 1000.0
    target_nps = float(track["nps"]) * scale_mult
    gap_ms = max(28, round(beat * 0.08))
    step_ms = beat / 4.0

    # Template per bar: list of (slot_i, lanes_tuple, ln_steps_tuple)
    templates: dict[int, list[tuple[int, tuple[int, ...], tuple[int, ...]]]] = {}
    notes: list[tuple[int, int, int]] = []
    busy = [-1000] * 4
    last_was_ln = [False] * 4
    last_ln_end = [-10000] * 4
    cursor = 0

    for bar in active_bars:
        sec = sections.get(bar, "verse")
        slots = bar_slots[bar]
        aud_slots = [i for i in range(16) if slots[i][13]]
        if not aud_slots:
            continue
        aud_frac = len(aud_slots) / 16.0

        # Check motif reuse for cohesive repeating 가래떡 ribbon patterns!
        if bar in motifs and motifs[bar][0] in templates and templates[motifs[bar][0]]:
            src_b, mirror = motifs[bar]
            bar_tmpl = []
            for slot_i, src_lanes, src_lens in templates[src_b]:
                if not slots[slot_i][13]:
                    continue
                t = slots[slot_i][1]
                out_lanes = []
                out_lens = []
                for l, ln_st in zip(src_lanes, src_lens):
                    nl = (3 - l) if mirror else l
                    if t < busy[nl] or (ln_st > 0 and last_was_ln[nl]):
                        free = [c for c in range(4) if t >= busy[c] and c not in out_lanes]
                        if not free:
                            continue
                        free.sort(key=lambda c: (1 if (ln_st > 0 and last_was_ln[c]) else 0, last_ln_end[c], 0 if c == nl else 1))
                        nl = free[0]
                    if ln_st > 0:
                        tail = t + max(86, round(ln_st * step_ms) - gap_ms - 4)
                    else:
                        tail = t
                    notes.append((t, nl, tail))
                    busy[nl] = tail + (LN_RELEASE_GAP_MS if tail > t else gap_ms)
                    last_was_ln[nl] = tail > t
                    if tail > t:
                        last_ln_end[nl] = tail
                    out_lanes.append(nl)
                    out_lens.append(ln_st)
                if out_lanes:
                    bar_tmpl.append((slot_i, tuple(out_lanes), tuple(out_lens)))
            templates[bar] = bar_tmpl
            continue

        # Target notes in this bar (tight band around target_nps, gentle drop only on true rest)
        sec_mult = 0.76 if sec == "rest" else (1.10 if sec == "chorus" else (1.03 if sec == "build" else 0.96))
        bar_budget = max(10, round(target_nps * bar_sec * sec_mult * aud_frac))
        bar_budget = min(int(track["peak"] * bar_sec * 1.15), bar_budget)

        step_slots = [i for i in range(16) if slots[i][13]]
        slot_scores = []
        for i in step_slots:
            flx, rms, pitch, kick, snare, mel, hat = slots[i][2:9]
            pulse = 0.42 if (i % 4 == 0) else (0.28 if (i % 2 == 0) else 0.12)
            slot_scores.append((flx * 0.5 + kick * 0.55 + snare * 0.55 + mel * 0.75 + pulse, i))
        slot_scores.sort(reverse=True)

        slot_k = [0] * 16
        rem = bar_budget
        for _, idx in slot_scores:
            if rem <= 0:
                break
            slot_k[idx] = 1
            rem -= 1
        for cap_k in (2, 3):
            if rem <= 0:
                break
            for _, idx in slot_scores:
                if rem <= 0:
                    break
                if slot_k[idx] == cap_k - 1 and (cap_k == 2 or idx % 2 == 0):
                    slot_k[idx] = cap_k
                    rem -= 1

        bar_tmpl = []
        for i in step_slots:
            k = slot_k[i]
            if k <= 0:
                continue
            t = slots[i][1]
            pitch = slots[i][4]
            free = [l for l in range(4) if t >= busy[l]]
            if not free:
                continue
            base_l = _pitch_to_lane(pitch, cursor, bar)
            pref_order = [base_l, (base_l + 2) % 4, (base_l + 1) % 4, (base_l + 3) % 4]
            # Strongly prefer lanes that did NOT just end an LN (weaving alternating ribbons!)
            free.sort(key=lambda l: (1 if last_was_ln[l] else 0, last_ln_end[l], pref_order.index(l)))
            chosen = free[:k]
            out_lanes = []
            out_lens = []
            for l in chosen:
                cursor = l
                # Insert a short crisp tap when a lane just finished an LN and we have room,
                # while keeping overall noodle LN ratio comfortably >=78%
                want_ln = (rng.random() < (0.76 if last_was_ln[l] else 0.95))
                if want_ln:
                    ln_st = 3 if (sec == "rest" or (i % 8 == 0 and k <= 2)) else 2
                    tail = t + max(86, round(ln_st * step_ms) - gap_ms - 4)
                else:
                    ln_st = 0
                    tail = t
                notes.append((t, l, tail))
                busy[l] = tail + (LN_RELEASE_GAP_MS if tail > t else gap_ms)
                last_was_ln[l] = tail > t
                if tail > t:
                    last_ln_end[l] = tail
                out_lanes.append(l)
                out_lens.append(ln_st)
            if out_lanes:
                bar_tmpl.append((i, tuple(out_lanes), tuple(out_lens)))
        templates[bar] = bar_tmpl

    return cleanup_chart(notes, beat, True, "noodle")


def _build_step_groove(
    sid: str, track: dict, bar_slots: list, budgets: dict[int, int],
    sections: dict[int, str], motifs: dict[int, tuple[int, bool]],
    sus_scores: list[list[float]], sus_steps: list[list[int]], ln_thresh: float,
):
    """Keep a readable pulse, then spend part of the bar on two-hand accents."""
    style = track["style"]
    beat = 60000 / track["bpm"]
    step = track["tier"].startswith("STEP")
    jump_gap = math.floor(beat) if step else STEP_GROOVE_REPEAT_MS
    min_length = 2 if sid == "b05" else 3
    notes = []
    patterns = {}
    last_start = [-10000] * 4
    release = [-20000] * 4
    counts = [0] * 4
    lead = -1
    last_time = last_double = -10000
    recent_singles = deque(maxlen=4)

    for bar, budget in budgets.items():
        slots = bar_slots[bar]
        section = sections[bar]
        bar_end = round(track["offset"] + (bar + 1) * 4 * beat)
        src, mirror = motifs.get(bar, (-1, False))
        echo = patterns.get(src, {})
        patterns[bar] = {}
        # STEP 1 stays on eighths. Introduce jumps on strong beats before
        # adding short runs. Golden Market has a triplet groove.
        jumps = {"stairs": 0, "jumpstream": bar % 2, "denim": 1,
                 "swing": 3, "ln_tech": 3, "chordjack": 4}[style]
        if section == "chorus" and style != "stairs":
            jumps += 1
        if section == "rest" or bar == 0:
            jumps = 0
        scores = {}
        for i, slot in enumerate(slots):
            if not slot[13] or (style == "stairs" and i % 2) or (style == "chordjack" and i % 4 == 2):
                continue
            flux, _, _, kick, snare, mel, hat = slot[2:9]
            pulse = 1.2 if i % 4 == 0 else (0.6 if i % 2 == 0 else 0.0)
            # Keep the pulse underneath the lead and let a quiet offbeat breathe.
            if i == 0 and max(kick, snare, mel, flux) >= 0.5:
                pulse += 1.0
            if i % 4 and max(flux, kick, snare, mel, hat) < 0.36:
                continue
            scores[i] = flux + 0.6 * kick + 0.7 * snare + 1.4 * mel + 0.25 * hat + pulse + (0.65 if i in echo else 0)
        if bar == 0 and scores:
            scores[min(scores)] = math.inf  # Preserve the opening attack.
        ranked = sorted(scores, key=scores.get, reverse=True)
        # Shorten runs at the end of a four-bar phrase.
        limit = 12 if style == "chordjack" else 14
        if bar % 4 == 3:
            limit -= 1
        chosen = sorted(ranked[:min(limit, max(1, budget - jumps))])
        # Keep the quick side of a swung pair single, including across a bar line.
        times = [last_time] + [slots[i][1] for i in chosen] + [bar_end]
        quick = {i for j, i in enumerate(chosen, 1)
                 if min(times[j] - times[j - 1], times[j + 1] - times[j]) < 100}
        doubles = set()
        if jumps:
            # A chord represents two coincident parts, e.g. kick and lead.
            def accent(i):
                kick, snare, mel, hat = slots[i][5:9]
                return scores[i] + 2 * min(max(kick, snare), max(mel, hat))

            accents = sorted(chosen, key=accent, reverse=True)
            for i in accents:
                if len(doubles) >= budget - len(chosen):
                    break
                t = slots[i][1]
                if i in quick or t - last_double < jump_gap:
                    continue
                if all(abs(t - slots[k][1]) >= jump_gap for k in doubles):
                    doubles.add(i)

        for j, i in enumerate(chosen):
            t = slots[i][1]
            # Echo the fingering of a returning phrase, mirroring the answer.
            preferred = echo.get(i, ())
            if mirror:
                preferred = tuple(3 - l for l in preferred)
            if not preferred:
                if style == "stairs":
                    lane = (0, 1, 2, 3, 2, 1)[j % 6]
                    preferred = (3 - lane if bar % 2 else lane,)
                else:
                    preferred = (round(slots[i][4] * 3),)

            # Lane l ^ 1 is the other finger of the same hand.
            free = [l for l in range(4) if t - last_start[l] >= STEP_GROOVE_REPEAT_MS
                    and t - max(release[l], release[l ^ 1]) >= LN_RELEASE_GAP_MS]
            if not free:
                continue
            # Leave room on the tapping hand during a hold.
            if i % 4 and t - last_time < 150 and all(l // 2 == lead // 2 for l in free):
                continue

            # Resolve a four-note trill into a different finger on the next hit.
            if t - last_time > 270:
                recent_singles.clear()
            trill = (len(recent_singles) == 4 and recent_singles[0] == recent_singles[2]
                     and recent_singles[1] == recent_singles[3])

            def priority(l):
                same_hand = l // 2 == lead // 2 and t - last_time <= 220
                repeat = t - last_start[l] < 230 or (trill and l == recent_singles[0])
                return (l == lead, same_hand, repeat, counts[l] - 6 * (l in preferred), last_start[l])

            free.sort(key=priority)
            lanes = [free[0]]
            if i in doubles:
                other = [l for l in free if l // 2 != lanes[0] // 2]
                if other:
                    lanes.append(other[0])
                    last_double = t
            patterns[bar][i] = tuple(lanes)
            lead = lanes[0] if len(lanes) == 1 else -1
            if len(lanes) == 1:
                recent_singles.append(lead)
            else:
                recent_singles.clear()

            # Keep releases on the song grid. Don't hold across a two-hand accent.
            length = min(sus_steps[bar][i], 6 if step else 4, 16 - i)
            end = i + length
            hold = (length >= min_length and sus_scores[bar][i] >= ln_thresh
                    and t - max(release) >= LN_RELEASE_GAP_MS
                    and (not step or (len(lanes) == 1 and i % 2 == 0))
                    and (style != "stairs" or (i % 4 == 0 and length >= 4))
                    and (style != "chordjack" or end % 4 != 2)
                    and not any(i <= k < end for k in quick)
                    and not any(i < k < end for k in doubles)
                    and sum(i < k < end for k in chosen) <= (1 if style == "stairs" else 2))
            for l in lanes:
                tail = t
                if hold and release[l] < last_start[l] and t - release[l] >= 2 * beat:
                    tail = slots[end][1] if end < 16 else bar_end
                    release[l] = tail
                    hold = False
                notes.append((t, l, tail))
                last_start[l] = t
                counts[l] += 1
            last_time = t
    return sorted(notes), 0  # The per-lane cooldown excludes jacks by construction.


def _build_notes_pass(
    sid: str, track: dict, bar_slots: list,
    bar_rel_rms: list[float], bar_rel_flux: list[float],
    active_bars: list[int], sections: dict[int, str],
    motifs: dict[int, tuple[int, bool]],
    sus_scores: list[list[float]], sus_steps: list[list[int]],
    beat: float, start: float, scale_mult: float, ln_thresh: float,
):
    style = track["style"]
    if style == "noodle_ln":
        return _build_noodle_notes(
            sid, track, bar_slots, bar_rel_rms, active_bars, sections, motifs, beat, start, scale_mult
        )

    cfg = STYLE_CFG[style]
    max_k = cfg["max_k"]
    rest_bias = cfg["rest_bias"]
    ln_mode = cfg["ln_mode"]
    max_ln_k = cfg["max_ln_k"]
    step_ms = beat / 4.0
    release_trim = max(44, round(beat * 0.16))
    min_ln_ms = max(110, round(beat * 0.36))
    same_lane_ln_cd = max(700, round(beat * 2.0))

    bar_sec = (4.0 * beat) / 1000.0
    target_nps = float(track["nps"])
    max_bar_notes = min(16 * max_k, max(4, math.floor(track["peak"] * bar_sec)))

    # Smooth, tight per-bar density budgets (NO sudden cliffs!)
    aud_fracs = {
        b: max(0.125, sum(1 for sl in bar_slots[b] if sl[13]) / 16.0)
        for b in active_bars
    }
    raw_weights = []
    for b in active_bars:
        sec = sections.get(b, "verse")
        rel = bar_rel_rms[b]
        if sec == "rest":
            w = 0.62 + 0.16 * min(1.0, rel / 0.24)
        elif sec == "chorus":
            w = 1.06 + 0.12 * min(1.0, max(0.0, (rel - 0.50) / 0.50))
        elif sec == "build":
            w = 1.00 + 0.07 * min(1.0, rel)
        else:
            w = 0.90 + 0.10 * min(1.0, max(0.0, (rel - 0.24) / 0.56))
        raw_weights.append(w * aud_fracs[b])

    eff_span_sec = sum(aud_fracs[b] for b in active_bars) * bar_sec
    total_target_notes = target_nps * eff_span_sec * scale_mult
    w_sum = sum(raw_weights) + 1e-9

    bar_budgets: dict[int, int] = {}
    for b, w in zip(active_bars, raw_weights):
        sec = sections.get(b, "verse")
        af = aud_fracs[b]
        budget = round(total_target_notes * (w / w_sum))
        if sec == "rest":
            lo_b = max(2, round(target_nps * bar_sec * 0.62 * af))
            hi_b = min(max_bar_notes, max(lo_b, round(target_nps * bar_sec * 0.86 * af)))
        else:
            lo_b = max(3, round(target_nps * bar_sec * 0.84 * af))
            hi_b = min(max_bar_notes, max(lo_b, round(target_nps * bar_sec * 1.22 * af)))
        bar_budgets[b] = max(lo_b, min(hi_b, budget))

    if track["tier"].startswith(("STEP", "GROOVE")):
        return _build_step_groove(
            sid, track, bar_slots, bar_budgets, sections, motifs, sus_scores, sus_steps, ln_thresh,
        )

    # Store generated template per bar for faithful musical motif & phrase repetition:
    # template[bar] = list of (slot_i, lanes_tuple, ln_steps_tuple)
    templates: dict[int, list[tuple[int, tuple[int, ...], tuple[int, ...]]]] = {}
    notes: list[tuple[int, int, int]] = []
    busy = [-1000] * 4
    hold_until = [-1000] * 4
    last_was_ln = [False] * 4
    last_ln_end = [-10000] * 4
    prev_pitch = 0.5
    lane_cursor = 1
    prev_lead = -1

    def calc_tail(bar_idx: int, slot_i: int, t: int, ln_st: int) -> int:
        if ln_st <= 0:
            return t
        # Release cleanly before bar boundary if sustain ends right at bar end
        # (classic release-to-downbeat phrasing!)
        raw_end = t + round(ln_st * step_ms) - release_trim
        # Cap at bar end + 2 steps max so cross-bar holds don't lock lanes across phrases
        bar_end_t = bar_slots[bar_idx][15][1] + round(step_ms)
        if slot_i + ln_st <= 16:
            tail = min(raw_end, bar_end_t - release_trim)
        else:
            tail = min(raw_end, bar_end_t + round(2.0 * step_ms) - release_trim)
        if tail - t < min_ln_ms:
            return t
        return tail

    for bar in active_bars:
        slots = bar_slots[bar]
        budget = bar_budgets[bar]
        rel_e = bar_rel_rms[bar]
        sec = sections.get(bar, "verse")
        sec_max_k = 1 if sec == "rest" else (min(2, max_k) if sec == "verse" and max_k <= 2 else max_k)
        if sec == "verse" and max_k == 4:
            sec_max_k = 3

        beat4_hat = max(slots[12][8], slots[13][8], slots[14][8], slots[15][8])
        do_fill = (
            sec in ("build", "chorus")
            and (bar % 4 == 3)
            and (beat4_hat > 0.64)
            and (track["nps"] >= 7.0)
            and all(slots[k][13] for k in range(12, 16))
        )

        # ---- Branch A: Repeat / Mirror musical motif from matching earlier bar ----
        if bar in motifs and motifs[bar][0] in templates and templates[motifs[bar][0]]:
            src_b, mirror = motifs[bar]
            src_tmpl = templates[src_b]

            # Filter to audible slots and optionally leave beat 4 for drum fill
            working = []
            for slot_i, src_lanes, src_lens in src_tmpl:
                if do_fill and slot_i >= 12:
                    continue
                if not slots[slot_i][13]:
                    continue
                m_lanes = tuple((3 - l) if mirror else l for l in src_lanes)
                working.append([slot_i, list(m_lanes), list(src_lens)])

            cur_cnt = sum(len(x[1]) for x in working)
            target_cnt = budget if not do_fill else max(3, budget - (8 if track["nps"] >= 14.0 else 4))
            delta = target_cnt - cur_cnt

            # Only gently adjust if target density shifted noticeably (e.g. final chorus thicker than verse)
            if delta > 2:
                used_slots = {x[0] for x in working}
                extra_cands = []
                for i in range(16):
                    if (do_fill and i >= 12) or (not slots[i][13]):
                        continue
                    flx, rms, pitch, kick, snare, mel, hat = slots[i][2:9]
                    sc = flx * 0.55 + kick * 0.65 + snare * 0.68 + mel * 0.85 + hat * 0.32
                    extra_cands.append((sc, i))
                extra_cands.sort(reverse=True)
                for _, i in extra_cands:
                    if delta <= 0:
                        break
                    if i not in used_slots:
                        l = _pitch_to_lane(slots[i][4], prev_lead, bar)
                        working.append([i, [l], [0]])
                        used_slots.add(i)
                        delta -= 1
                if delta > 0:
                    # Upgrade strongest existing single notes to jumps
                    working_by_i = {x[0]: x for x in working}
                    for _, i in extra_cands:
                        if delta <= 0:
                            break
                        if i in working_by_i and len(working_by_i[i][1]) < sec_max_k:
                            ex = working_by_i[i]
                            cand_l = (ex[1][0] + 2) % 4
                            if cand_l not in ex[1]:
                                ex[1].append(cand_l)
                                ex[2].append(0)
                                delta -= 1
                working.sort(key=lambda x: x[0])
            elif delta < -2:
                # Trim lowest-scoring non-LN extra notes while keeping core motif rhythm
                removable = []
                for idx_w, (slot_i, ls, lns) in enumerate(working):
                    flx, rms, pitch, kick, snare, mel, hat = slots[slot_i][2:9]
                    sc = flx * 0.55 + kick * 0.65 + snare * 0.68 + mel * 0.85
                    if len(ls) > 1:
                        removable.append((sc - 0.3, idx_w, "chord"))
                    elif lns[0] == 0 and (slot_i % 4 != 0):
                        removable.append((sc, idx_w, "single"))
                removable.sort()
                drop_rows = set()
                for _, idx_w, kind in removable:
                    if delta >= 0:
                        break
                    if kind == "chord" and len(working[idx_w][1]) > 1:
                        # Remove a non-LN chord note if possible
                        rem_pos = len(working[idx_w][1]) - 1
                        for p in range(len(working[idx_w][1]) - 1, -1, -1):
                            if working[idx_w][2][p] == 0:
                                rem_pos = p
                                break
                        working[idx_w][1].pop(rem_pos)
                        working[idx_w][2].pop(rem_pos)
                        delta += 1
                    elif kind == "single":
                        drop_rows.add(idx_w)
                        delta += 1
                working = [w for idx_w, w in enumerate(working) if idx_w not in drop_rows]

            bar_tmpl = []
            for slot_i, m_lanes, m_lens in working:
                t = slots[slot_i][1]
                out_lanes = []
                out_lens = []
                for lane, ln_st in zip(m_lanes, m_lens):
                    # Verify this bar's audio actually sustains here before repeating an LN
                    eff_st = ln_st if (ln_st > 0 and ln_mode != "none" and sus_scores[bar][slot_i] >= ln_thresh * 0.85) else 0
                    want_ln = eff_st > 0
                    bad_same_ln = want_ln and (last_was_ln[lane] or (t - last_ln_end[lane]) < same_lane_ln_cd)
                    if t < busy[lane] or bad_same_ln:
                        free = [l for l in range(4) if t >= busy[l] and l not in out_lanes]
                        if not free:
                            if t < busy[lane]:
                                continue
                        else:
                            if want_ln:
                                free.sort(key=lambda l: (1 if last_was_ln[l] else 0, 1 if (t - last_ln_end[l]) < same_lane_ln_cd else 0, last_ln_end[l], 0 if l == lane else 1))
                            lane = free[0]
                    if want_ln and (last_was_ln[lane] or (t - last_ln_end[lane]) < same_lane_ln_cd):
                        eff_st = 0
                    tail = calc_tail(bar, slot_i, t, eff_st) if (eff_st > 0 and ln_mode != "none") else t
                    actual_st = eff_st if tail > t else 0
                    notes.append((t, lane, tail))
                    busy[lane] = tail + 28
                    last_was_ln[lane] = tail > t
                    if tail > t:
                        hold_until[lane] = tail + 16
                        last_ln_end[lane] = tail
                    out_lanes.append(lane)
                    out_lens.append(actual_st)
                if out_lanes:
                    if len(out_lanes) == 1:
                        prev_lead = out_lanes[0]
                    bar_tmpl.append((slot_i, tuple(out_lanes), tuple(out_lens)))
            templates[bar] = bar_tmpl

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
                    last_was_ln[lane] = False
            continue

        # ---- Branch B: Generate original bar from audio onsets, pitch, and sustain ----
        scores = []
        for i in range(16):
            slot = slots[i]
            if not slot[13]:
                continue
            pos, t, flx, rms, pitch, kick, snare, mel, hat = slot[:9]
            if sec == "rest":
                beat_bonus = 0.45 if (i % 4 == 0) else (0.20 if (i % 2 == 0) else -0.20)
            elif style in ("dan_gamma", "dan_delta", "dan_epsilon"):
                beat_bonus = 0.28 if (i % 4 == 0) else (0.16 if (i % 2 == 0) else 0.05)
            else:
                beat_bonus = 0.28 if (i % 4 == 0) else (0.14 if (i % 2 == 0) else 0.0)
            # Small bonus for sustained musical starts so LNs align with vocal/synth attacks
            sus_bonus = 0.14 if (ln_mode != "none" and sus_scores[bar][i] >= ln_thresh) else 0.0
            score = flx * 0.55 + kick * 0.65 + snare * 0.68 + mel * 0.85 + hat * 0.32 + rms * 0.20 + beat_bonus + sus_bonus
            scores.append((score, i))
        scores.sort(reverse=True)
        if not scores:
            continue

        chord_k = [0] * 16
        avail_slots = len(scores)
        if sec == "rest":
            max_slots = min(avail_slots, max(4, budget))
        else:
            max_slots = avail_slots if budget >= 11 else max(
                min(avail_slots, 5),
                round(avail_slots * (1.0 - rest_bias * (1.0 - min(1.0, rel_e)))),
            )
        active_slot_cap = min(avail_slots, max(max_slots, math.ceil(budget / max(1, sec_max_k))))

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

        bar_tmpl = []
        for i in range(16):
            if do_fill and i >= 12:
                continue
            k = chord_k[i]
            if k <= 0:
                continue
            pos, t, flx, rms, pitch, kick, snare, mel, hat = slots[i][:9]
            free = [l for l in range(4) if t >= busy[l]]
            if not free:
                continue

            dp = pitch - prev_pitch
            if dp > 0.04:
                lane_cursor = (lane_cursor + 1) % 4
            elif dp < -0.04:
                lane_cursor = (lane_cursor - 1) % 4
            prev_pitch = pitch

            left_holding = any(hold_until[l] > t for l in (0, 1))
            right_holding = any(hold_until[l] > t for l in (2, 3))

            order = _pick_pattern_order(
                style, bar, i, k, lane_cursor, pitch, kick, snare, mel, hat, sec, prev_lead,
                left_holding=left_holding, right_holding=right_holding,
            )

            # Decide musical LN holds from audio sustain score BEFORE finalizing lane picks!
            hold_cnt = 0
            ln_st = 0
            if ln_mode != "none" and max_ln_k > 0 and sus_scores[bar][i] >= ln_thresh and sus_steps[bar][i] > 0:
                # Avoid locking too many lanes simultaneously on high-NPS charts
                active_holds = sum(1 for l in range(4) if hold_until[l] > t)
                max_concurrent = 2 if (ln_mode == "tech" or (ln_mode == "musical" and target_nps >= 8.0)) else 1
                if active_holds < max_concurrent:
                    ln_st = sus_steps[bar][i]
                    if target_nps >= 10.0:
                        ln_st = min(ln_st, 4)
                    if style == "stairs":
                        ln_st = min(ln_st, 6)
                    if ln_mode == "tech" and k == 2 and sus_scores[bar][i] >= ln_thresh * 1.15 and active_holds == 0:
                        next_busy = any(chord_k[j] > 0 for j in range(i + 1, min(16, i + 3)))
                        hold_cnt = 2 if not next_busy else 1
                    elif ln_mode == "musical" and target_nps >= 10.0 and k >= 2 and sus_scores[bar][i] >= ln_thresh * 1.25 and active_holds == 0:
                        hold_cnt = 2
                    else:
                        hold_cnt = 1

            avail_ordered = [l for l in order if l in free]
            if hold_cnt > 0 and avail_ordered:
                # Place LN(s) on lanes that were NOT just LNs and cleared cooldown!
                avail_ordered.sort(key=lambda l: (
                    1 if last_was_ln[l] else 0,
                    1 if (t - last_ln_end[l]) < same_lane_ln_cd else 0,
                    order.index(l),
                ))
            lanes = avail_ordered[:k]
            if not lanes:
                continue
            if len(lanes) == 1:
                prev_lead = lanes[0]

            out_lanes = []
            out_lens = []
            for j, lane in enumerate(lanes):
                want_ln = (j < hold_cnt) and (not last_was_ln[lane]) and ((t - last_ln_end[lane]) >= same_lane_ln_cd)
                tail = calc_tail(bar, i, t, ln_st) if want_ln else t
                actual_st = ln_st if tail > t else 0
                notes.append((t, lane, tail))
                busy[lane] = tail + 28
                last_was_ln[lane] = tail > t
                if tail > t:
                    hold_until[lane] = tail + 16
                    last_ln_end[lane] = tail
                out_lanes.append(lane)
                out_lens.append(actual_st)
            if out_lanes:
                bar_tmpl.append((i, tuple(out_lanes), tuple(out_lens)))

        templates[bar] = bar_tmpl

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
                last_was_ln[lane] = False

    return cleanup_chart(notes, beat, cfg["allow_accent_jack"], ln_mode)


def build_notes(sid: str, track: dict, duration: float, feat: dict):
    beat = 60000.0 / track["bpm"]
    style = track["style"]
    # Start right at Bar 0 (offset)! RhythmPlayfield already provides 2000ms lead_in_ms before t=0.
    start = float(track["offset"])
    end = duration * 1000.0 - 1100.0
    bars = math.floor((end - start) / (4.0 * beat))
    if bars < 1:
        raise ValueError(f"{sid}: audio too short")

    # Find first genuinely audible frame in the song
    aud_mask = (feat["rms"] >= 0.07) | (feat["flux"] >= 0.28)
    aud_idxs = np.where(aud_mask)[0]
    first_audible_ms = float(feat["times_ms"][aud_idxs[0]]) if aud_idxs.size > 0 else 0.0

    half_win = min(22.0, beat * 0.08)
    bar_slots = []
    bar_rms_raw = []
    bar_flux_raw = []
    for bar in range(bars):
        slots = []
        rms_sum = 0.0
        flux_sum = 0.0
        for i in range(16):
            pos = i / 4.0
            # Showtime swings both halves of every beat. Golden Market uses
            # the two triplet subdivisions. Backstage Fox has straight eighths.
            if sid == "b05" and i % 2:
                pos += 1.0 / 12.0
            elif style == "chordjack" and i % 2:
                pos += (1 if i % 4 == 1 else -1) / 12.0
            t = apply_adjust(round(start + (bar * 4.0 + pos) * beat), track)
            flx, rms, pitch, kick, snare, mel, hat, bass_b, mel_b, tonal, ch = sample_window(
                feat, t, half_win_ms=half_win
            )
            # Slot is audible once the song has started (with 70ms snap tolerance to catch downbeat!)
            if t < first_audible_ms - 70.0:
                audible = False
            else:
                audible = True
            slots.append((pos, t, flx, rms, pitch, kick, snare, mel, hat, bass_b, mel_b, tonal, ch, audible))
            rms_sum += rms
            flux_sum += flx
        bar_slots.append(slots)
        bar_rms_raw.append(rms_sum / 16.0)
        bar_flux_raw.append(flux_sum / 16.0)

    p90_rms = float(max(1e-6, np.percentile(bar_rms_raw, 90)))
    p90_flux = float(max(1e-6, np.percentile(bar_flux_raw, 90)))
    bar_rel_rms = [r / p90_rms for r in bar_rms_raw]
    bar_rel_flux = [f / p90_flux for f in bar_flux_raw]

    active_bars = [
        b for b in range(bars)
        if any(sl[13] for sl in bar_slots[b]) and (bar_rel_rms[b] >= 0.06 or bar_rel_flux[b] >= 0.10)
    ]
    if len(active_bars) < max(4, bars // 4):
        active_bars = [b for b in range(bars) if any(sl[13] for sl in bar_slots[b])] or list(range(bars))

    if style == "overjoy":
        rng = random.Random(sid + "_v5")
        notes = []
        busy = [-1000] * 4
        for bar in active_bars:
            if bar % 8 == 7:
                rows = [(i / 4.0, 4) for i in range(16)]
            elif bar % 4 == 1:
                rows = [(i / 8.0, 2 if i % 3 != 2 else 1) for i in range(32)]
            else:
                rows = [(i / 8.0, 2 if i % 4 != 3 else 1) for i in range(32)]
            # Coherent 4-bar rotation motif for overjoy too
            rot = (bar % 4) if (bar // 4) % 2 == 0 else (3 - (bar % 4))
            for i, (pos, k) in enumerate(rows):
                t = apply_adjust(round(start + (bar * 4.0 + pos) * beat), track)
                if t < first_audible_ms - 70.0:
                    continue
                free = [l for l in range(4) if t >= busy[l]]
                stairs = (i + rot) % 4
                order = [(stairs + d) % 4 for d in (0, 2, 1, 3)]
                lanes = [l for l in order if l in free][:k]
                for lane in lanes:
                    notes.append((t, lane, t))
                    busy[lane] = t + 14
        return sorted(notes), 0

    cfg = STYLE_CFG[style]
    sections = _classify_sections(active_bars, bar_rel_rms, bar_rel_flux)
    motifs = _detect_bar_motifs(bar_slots, active_bars, sections)
    sus_scores, sus_steps = _compute_sustain_map(bar_slots, cfg, beat)

    # Natural audio-driven sustain threshold: NEVER lower below ln_min_sus to force
    # artificial LNs onto staccato/percussive passages! Only raise above ln_min_sus
    # if a very ambient song would exceed the style's soft upper cap (ln_max_cap).
    ln_min_sus = float(cfg["ln_min_sus"])
    ln_max_cap = float(cfg["ln_max_cap"])
    if cfg["ln_mode"] in ("none", "noodle") or ln_max_cap <= 0.0:
        ln_thresh = 999.0
    else:
        ln_thresh = ln_min_sus

    target = float(track["nps"])
    scale_mult = 1.0
    notes, jacks = [], 0
    for _it in range(9):
        notes, jacks = _build_notes_pass(
            sid, track, bar_slots, bar_rel_rms, bar_rel_flux,
            active_bars, sections, motifs, sus_scores, sus_steps,
            beat, start, scale_mult, ln_thresh,
        )
        if not notes or notes[-1][0] <= notes[0][0]:
            break
        actual_nps = len(notes) * 1000.0 / (notes[-1][0] - notes[0][0])
        actual_ln = sum(1 for t, _, tail in notes if tail > t) / float(len(notes))

        nps_ok = abs(actual_nps - target) <= 0.45
        if cfg["ln_mode"] in ("none", "noodle"):
            ln_ok = True
        else:
            # Never force LNs up if the song naturally has fewer sustained passages;
            # only cap if an unusually drone-heavy track exceeds ln_max_cap.
            ln_ok = actual_ln <= ln_max_cap

        if nps_ok and ln_ok:
            break

        if not nps_ok:
            scale_mult = max(0.45, min(2.5, scale_mult * (target / max(0.5, actual_nps))))

        if not ln_ok:
            ln_thresh *= min(1.28, 1.0 + min(0.28, (actual_ln - ln_max_cap) * 2.2))

    return notes, jacks


def osu_text(sid, tr, notes):
    tier = tr["tier"]
    lines = [
        "osu file format v14", "", "[General]", "AudioFilename: audio.ogg",
        "Mode: 3", "", "[Metadata]", "Title:" + tr["song"], "TitleUnicode:" + tr["song"],
        "Artist:" + tr["artist"], "Creator:Show to the Remilia", f"Version:4K {tier}",
        "", "[Difficulty]", "HPDrainRate:8", "CircleSize:4", "OverallDifficulty:9",
        "ApproachRate:10", "", "[TimingPoints]",
        f"{tr['offset']},{60000/tr['bpm']:.9f},4,1,0,100,1,0", "", "[HitObjects]",
    ]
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
        subprocess.run([
            "ffmpeg", "-v", "error", "-y", "-i", path, "-vn", "-map_metadata", "-1",
            "-ar", "44100", "-ac", "2", "-c:a", "libvorbis", "-q:a", "5", out,
        ], check=True)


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
    duration = float(subprocess.check_output([
        "ffprobe", "-v", "error", "-show_entries",
        "format=duration", "-of", "csv=p=0", ogg,
    ]))
    feat = analyze_audio(ogg, isolate_lead=tr["tier"].startswith(("STEP", "GROOVE")))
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
    print(
        f"{sid:9s} {tr['song']:15s} [{tr['tier']:9s}] {len(notes):4d} notes, "
        f"{avg:4.1f} NPS (tgt {tr['nps']:4.1f}), peak {peak:2d}, "
        f"LN={ln_pct:4.1f}%, L={bal:2.0f}%, 1st={notes[0][0]:4d}ms, jacks={jacks}"
    )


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
                    continue  # keep normalized music/showtime.ogg intact
                src = find_audio(args.raw, name)
                if src:
                    temp = Path(work) / (name + ".ogg")
                    convert(src, temp)
                    temp.replace(args.out / "music" / temp.name)


if __name__ == "__main__":
    main()
