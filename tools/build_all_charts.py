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

from chart_over_me import build_over_me_chart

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
        "max_k": 1, "rest_bias": 0.28, "ln_min_sus": 0.56, "ln_target": (0.10, 0.14), "ln_max_cap": 0.15, "ln_mode": "musical",
        "max_ln_k": 1, "min_hold_b": 0.75, "max_hold_b": 2.0, "allow_accent_jack": False,
    },
    "jumpstream": {
        "max_k": 2, "rest_bias": 0.22, "ln_min_sus": 0.62, "ln_target": (0.09, 0.14), "ln_max_cap": 0.16, "ln_mode": "musical",
        "max_ln_k": 1, "min_hold_b": 0.50, "max_hold_b": 1.75, "allow_accent_jack": False,
    },
    "denim": {
        "max_k": 2, "rest_bias": 0.18, "ln_min_sus": 0.58, "ln_target": (0.10, 0.16), "ln_max_cap": 0.17, "ln_mode": "musical",
        "max_ln_k": 1, "min_hold_b": 0.50, "max_hold_b": 1.75, "allow_accent_jack": False,
    },
    "swing": {
        "max_k": 2, "rest_bias": 0.16, "ln_min_sus": 0.56, "ln_target": (0.10, 0.16), "ln_max_cap": 0.17, "ln_mode": "musical",
        "max_ln_k": 1, "min_hold_b": 0.50, "max_hold_b": 1.75, "allow_accent_jack": False,
    },
    "ln_tech": {
        "max_k": 2, "rest_bias": 0.15, "ln_min_sus": 0.34, "ln_target": (0.20, 0.26), "ln_max_cap": 0.27, "ln_mode": "tech",
        "max_ln_k": 1, "min_hold_b": 0.75, "max_hold_b": 2.0, "allow_accent_jack": False,
    },
    "chordjack": {
        "max_k": 2, "rest_bias": 0.14, "ln_min_sus": 0.60, "ln_target": (0.06, 0.12), "ln_max_cap": 0.13, "ln_mode": "musical",
        "max_ln_k": 1, "min_hold_b": 0.50, "max_hold_b": 1.50, "allow_accent_jack": True,
    },
    # Reform Dan 4K progression (b08 Rlpha -> b12 Repsilon)
    # Rlpha is pre-Reta: natural hybrid Rice + musical LN (8-12%, 0 same-hand hold conflicts)
    "dan_alpha": {
        "max_k": 3, "rest_bias": 0.12, "ln_min_sus": 0.50, "ln_target": (0.08, 0.12), "ln_max_cap": 0.13, "ln_mode": "musical",
        "max_ln_k": 1, "min_hold_b": 0.50, "max_hold_b": 1.25, "allow_accent_jack": True,
    },
    # Reta (Beta) and above: pure Rice (0 LNs, matching tests/arcade.gd & Reform Dan spec)
    "dan_beta": {
        "max_k": 3, "rest_bias": 0.10, "ln_min_sus": 999.0, "ln_target": (0.0, 0.0), "ln_max_cap": 0.0, "ln_mode": "none",
        "max_ln_k": 0, "min_hold_b": 0.75, "max_hold_b": 1.50, "allow_accent_jack": True,
    },
    "dan_gamma": {
        "max_k": 3, "rest_bias": 0.09, "ln_min_sus": 999.0, "ln_target": (0.0, 0.0), "ln_max_cap": 0.0, "ln_mode": "none",
        "max_ln_k": 0, "min_hold_b": 0.75, "max_hold_b": 1.50, "allow_accent_jack": True,
    },
    "dan_delta": {
        "max_k": 4, "rest_bias": 0.08, "ln_min_sus": 999.0, "ln_target": (0.0, 0.0), "ln_max_cap": 0.0, "ln_mode": "none",
        "max_ln_k": 0, "min_hold_b": 0.75, "max_hold_b": 1.50, "allow_accent_jack": True,
    },
    "dan_epsilon": {
        "max_k": 4, "rest_bias": 0.06, "ln_min_sus": 999.0, "ln_target": (0.0, 0.0), "ln_max_cap": 0.0, "ln_mode": "none",
        "max_ln_k": 0, "min_hold_b": 0.75, "max_hold_b": 1.50, "allow_accent_jack": True,
    },
    # Dedicated Noodle / 가래떡 LN-heavy chapter (b13)
    "noodle_ln": {
        "max_k": 3, "rest_bias": 0.10, "ln_min_sus": 0.0, "ln_target": (0.80, 0.88), "ln_max_cap": 0.88, "ln_mode": "noodle",
        "max_ln_k": 3, "min_hold_b": 0.50, "max_hold_b": 1.50, "allow_accent_jack": False,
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
    style: str = "",
) -> dict[int, tuple[int, bool, str]]:
    """Detect repeated musical motifs/riffs/choruses via mean-centered Pearson
    correlation combining:
    - Fine 16-slot (12-chroma + 4-band onset) descriptors
    - Coarse 4-beat harmonic + rhythmic descriptors (robust to swing / minor fills)

    Returns 3-tier phrase motif mapping:
        bar -> (root_source_bar, mirrored_flag, role)
    where role is one of:
        "mirror"   : horizontally mirrored echo of the anchor phrase
        "echo"     : same-orientation echo with beat-4 turnaround variation
        "escalate" : late/final-chorus escalation (thickened accents, never verbatim)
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
        if (s1 == "rest") != (s2 == "rest"):
            return False
        return (s1 == "chorus") == (s2 == "chorus")

    is_dan = style.startswith("dan_")
    late_cut = active_bars[int(len(active_bars) * 0.64)]

    # direct link: bar -> (src_bar, flip_mirror, role, score, pass_id)
    links: dict[int, tuple[int, bool, str, float, int]] = {}
    phrase_repeat_count: dict[int, int] = {}

    # Pass 1: 4-bar phrase repeats (locked chorus hooks & verse phrases)
    active_set = set(active_bars)
    phrase_starts = [b for b in active_bars if b % 4 == 0 and all((b + k) in active_set for k in range(4))]
    for idx_p, b in enumerate(phrase_starts):
        is_chorus_p = sections.get(b, "verse") == "chorus"
        best_src = None
        best_score = -9.0
        min_avg = 0.10 if is_chorus_p else 0.22
        min_good = 2 if is_chorus_p else 3
        for src0 in phrase_starts[:idx_p]:
            if not all(compat(b + k, src0 + k) for k in range(4)):
                continue
            cs = [corr(b + k, src0 + k) for k in range(4)]
            avg_c = sum(cs) / 4.0
            good_bars = sum(1 for c in cs if c >= (0.05 if is_chorus_p else 0.16))
            lag_bonus = 0.05 if (b - src0) in (4, 8, 16, 32) else 0.0
            if avg_c >= min_avg and good_bars >= min_good and (avg_c + lag_bonus) > best_score:
                best_score = avg_c + lag_bonus
                best_src = src0
        if best_src is not None:
            root0 = best_src
            while root0 in links:
                root0 = links[root0][0]
            cnt = phrase_repeat_count.get(root0, 0) + 1
            phrase_repeat_count[root0] = cnt
            # 3-tier progression: Anchor -> Mirrored echo -> Echo/variation -> Final-chorus escalation
            if is_chorus_p and b >= late_cut and cnt >= 2:
                role = "escalate"
                flip = (cnt % 2 == 1)
            elif cnt % 2 == 1:
                role = "mirror"
                flip = True
            else:
                role = "echo"
                flip = False
            for k in range(4):
                if (b + k) not in links:
                    links[b + k] = (root0 + k, flip, role, best_score, 1)

    # Pass 2: 2-bar call-and-response echoes & 4/8-bar riff echoes
    # (Avoid lag-1 verbatim ostinato cloning on Dan charts so Exact% stays healthy!)
    if is_dan:
        pass2_lags = ((4, 0.30), (8, 0.30), (2, 0.34))
    elif style == "swing":
        pass2_lags = ((2, 0.06), (4, 0.10), (8, 0.12))
    elif style in ("stairs", "denim", "noodle_ln"):
        pass2_lags = ((2, 0.16), (4, 0.22), (8, 0.24))
    else:
        pass2_lags = ((2, 0.22), (4, 0.24), (8, 0.26))
    for b in active_bars:
        if b in links:
            continue
        best_src = None
        best_c = 0.0
        best_flip = True
        best_role = "mirror"
        for lg, thresh in pass2_lags:
            src = b - lg
            if src in active_set and compat(b, src):
                c = corr(b, src)
                if c >= thresh and c > best_c:
                    best_c = c
                    best_src = src
                    # Default 2-bar call-and-response to mirrored echo so it's musical, not cloned
                    if lg == 2:
                        best_flip = True
                        best_role = "mirror"
                    else:
                        best_flip = ((b // lg) % 2 == 1)
                        best_role = "escalate" if (sections.get(b) == "chorus" and b >= late_cut) else ("mirror" if best_flip else "echo")
        if best_src is not None:
            root = best_src
            acc_flip = best_flip
            visited = {b}
            while root in links:
                nxt, f2, _, _, _ = links[root]
                if nxt in visited:
                    break
                visited.add(nxt)
                acc_flip = acc_flip ^ f2
                root = nxt
            if root != b:
                links[b] = (root, acc_flip, best_role, best_c, 2)

    # Cap total linked bars so ultra-repetitive audio doesn't exceed healthy Motif% (~25%-60%)
    max_frac = 0.48 if is_dan else 0.56
    max_linked = max(4, int(round(len(active_bars) * max_frac)))
    if len(links) > max_linked:
        # Prune lowest-scoring Pass 2 links first, then lowest-scoring Pass 1 non-chorus links
        removable = sorted(
            links.keys(),
            key=lambda b: (
                0 if links[b][4] == 2 else 1,
                1 if sections.get(b) == "chorus" else 0,
                links[b][3],
            ),
        )
        for b in removable[: len(links) - max_linked]:
            del links[b]

    # Flatten to root source bar + mirror + role
    resolved: dict[int, tuple[int, bool, str]] = {}
    for b in active_bars:
        if b not in links:
            continue
        root, flip, role, _, _ = links[b]
        if root != b:
            resolved[b] = (root, flip, role)
    return resolved


def _compute_sustain_map(bar_slots: list, cfg: dict, beat: float) -> tuple[list[list[float]], list[list[int]]]:
    """Compute per-slot sustain score and natural musical hold length (in 16th-note steps).
    Marks sustained tonal notes with strong chroma continuity & harmonic body,
    with style-appropriate sensitivity (richer sustain pool for ln_tech so adaptive
    threshold picks the top 20-26% most genuinely sustained vocal/synth holds).
    """
    n_bars = len(bar_slots)
    total_slots = n_bars * 16
    if total_slots == 0:
        return [], []

    ln_mode = cfg.get("ln_mode", "musical")
    is_tech = (ln_mode == "tech")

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
    valid_lens = [d for d in (2, 3, 4, 6, 8, 10, 12) if min_steps <= d <= max_steps]
    if not valid_lens:
        valid_lens = [min_steps]

    min_body = 0.14 if is_tech else 0.18
    min_tonal = 0.30 if is_tech else 0.38
    step_sim_cut = 0.68 if is_tech else 0.75
    win_sim_cut = 0.72 if is_tech else 0.78
    body_decay = 0.44 if is_tech else 0.50

    sus_scores = [[0.0] * 16 for _ in range(n_bars)]
    sus_steps = [[0] * 16 for _ in range(n_bars)]

    for b in range(n_bars):
        for i in range(16):
            idx = b * 16 + i
            if not aud_arr[idx] or rms_arr[idx] < 0.14 or body[idx] < min_body or tonal[idx] < min_tonal:
                continue
            if not is_tech and perc_arr[idx] > (body[idx] * 2.2 + tonal[idx] * 1.1) and tonal[idx] < 0.64:
                continue
            ref_body = float(body[idx])
            ref_ch = chroma[idx]
            held = 0
            sims = []
            for s in range(1, max_steps + 1):
                nxt = idx + s
                if nxt >= total_slots or not aud_arr[nxt]:
                    break
                if body[nxt] < ref_body * body_decay or rms_arr[nxt] < 0.10:
                    break
                sim = float(np.dot(ref_ch, chroma[nxt]))
                if sim < step_sim_cut:
                    if s >= min_steps:
                        held = s
                    break
                if not is_tech and s >= min_steps and (s % 2 == 0) and mel_flux[nxt] > 0.70 and body[nxt] > ref_body * 1.08:
                    held = s
                    sims.append(sim)
                    break
                sims.append(sim)
                held = s

            chosen_len = 0
            for d in valid_lens:
                if d <= held:
                    chosen_len = d
            if chosen_len < min_steps or not sims:
                continue

            win_ton = float(np.mean(tonal[idx:idx + chosen_len + 1]))
            win_body = float(np.mean(body[idx:idx + chosen_len + 1]))
            win_sim = float(np.mean(sims[:min(len(sims), chosen_len)]))
            if win_ton < min_tonal or win_body < min_body or win_sim < win_sim_cut:
                continue
            beat_pref = 1.24 if (i % 4 == 0) else (1.08 if (i % 2 == 0) else 0.82)
            phrase_boost = 1.14 if (i in (0, 8, 12) and chosen_len >= 4) else 1.0
            score = (
                win_body * 0.42
                + win_ton * 0.30
                + max(0.0, (win_sim - 0.65) / 0.35) * 0.28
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
        if style == "dan_delta":
            # Split-hand chordjack variety with clean transitions
            base = pairs[(bar + i // 2 + cursor) % 4]
        elif snare > kick * 1.15:
            base = pairs[(i // 4 + cursor) % 4]
        elif mel > max(kick, snare) * 1.1:
            base = pairs[(int(round(pitch * 3.0)) + (i // 4)) % 4]
        else:
            base = pairs[((i // 2) + cursor) % len(pairs)]
        order = list(base)
    elif k == 1:
        if style == "dan_beta" and prev_lead >= 0:
            # Flowing 16th melodic streams & rolled stairs
            sweep_dir = 1 if ((bar + i // 4) % 2 == 0) else -1
            if mel > 0.55:
                target_l = int(np.clip(round(pitch * 3.0), 0, 3))
                if target_l != prev_lead:
                    step = 1 if target_l > prev_lead else -1
                    lead = max(0, min(3, prev_lead + step))
                else:
                    lead = (prev_lead + sweep_dir) % 4
            else:
                lead = (prev_lead + sweep_dir) % 4
            order = [lead, (lead + sweep_dir) % 4, (lead + 2) % 4, (lead - sweep_dir) % 4]
        else:
            lead = _pitch_to_lane(pitch, prev_lead, bar) if mel >= max(kick, hat) * 0.65 else (cursor + (i % 4)) % 4
            if style in ("dan_alpha", "dan_beta", "dan_gamma", "dan_delta", "dan_epsilon") and hat > mel * 1.3 and (i % 4 == 2):
                lead = (prev_lead + 2) % 4
            if lead == prev_lead:
                lead = (lead + 1 + (bar % 2)) % 4
            order = [lead, (lead + 1) % 4, (lead + 3) % 4, (lead + 2) % 4]
    elif k == 3:
        skip = (cursor + (i // 2) + bar) % 4
        order = [l for l in range(4) if l != skip] + [skip]
    else:
        order = [0, 1, 2, 3]

    # Prefer opposite-hand lanes when one hand is actively holding a long note
    if left_holding and not right_holding:
        order = [l for l in order if l in (2, 3)] + [l for l in order if l in (0, 1)]
    elif right_holding and not left_holding:
        order = [l for l in order if l in (0, 1)] + [l for l in order if l in (2, 3)]
    return order


def _break_trills_and_denim(
    rows_map: dict[int, list[list[int]]],
    times: list[int],
    min_gap: int,
    min_same_lane: int = 28,
    protect_hold_hand: bool = False,
) -> None:
    """Break only excessive mindless trills (>6) and denim (>4) so intentional musical motifs survive."""
    single_hist = []
    trill_len = 0
    chord_hist = []
    denim_len = 0
    lane_busy = [-10000] * 4
    lane_last_start = [-10000] * 4
    lane_hold_until = [-10000] * 4
    lane_counts = [0, 0, 0, 0]

    def can_use(l: int, t: int) -> bool:
        if t < lane_busy[l] + min_gap or t - lane_last_start[l] < min_same_lane:
            return False
        if protect_hold_hand and lane_hold_until[l ^ 1] > t:
            return False
        return True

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
                alts = [l for l in range(4) if l not in pair and can_use(l, t)]
                if not alts:
                    alts = [l for l in range(4) if l != single_hist[-1] and can_use(l, t)]
                if alts:
                    alts.sort(key=lambda l: (lane_counts[l], -(t - lane_last_start[l])))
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
                others = [l for l in range(4) if l not in (cur_a, cur_b) and can_use(l, t)]
                if others:
                    others.sort(key=lambda l: (lane_counts[l], -(t - lane_last_start[l])))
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
            lane_last_start[lane] = t
            lane_busy[lane] = max(t, tail)
            if tail > t:
                lane_hold_until[lane] = max(lane_hold_until[lane], tail + 16)
            lane_counts[lane] += 1


def _enforce_peak_cap(
    notes: list[tuple[int, int, int]],
    peak_cap: float,
    bpm: float,
    offset: float,
    *,
    is_noodle: bool = False,
    anti_consec_ln: bool = True,
) -> list[tuple[int, int, int]]:
    """Surgical 1-second sliding-window peak limiter guaranteeing peak <= floor(peak_cap)
    while preserving song start, strong downbeats, LNs, and anti-consecutive LN integrity.
    """
    cap = int(math.floor(float(peak_cap)))
    if not notes or cap <= 0:
        return notes
    items = [[t, l, tail] for t, l, tail in sorted(notes)]
    beat_ms = 60000.0 / max(1.0, float(bpm))
    bar_ms = 4.0 * beat_ms
    step_ms = beat_ms / 4.0

    # Iteratively prune lowest-priority note inside any 1000ms window exceeding cap
    max_iters = len(items)
    for _ in range(max_iters):
        win = deque()
        overflow_win = None
        for idx, it in enumerate(items):
            t = it[0]
            while win and t - items[win[0]][0] >= 1000:
                win.popleft()
            win.append(idx)
            if len(win) > cap:
                overflow_win = list(win)
                break
        if overflow_win is None:
            break

        row_cnt: dict[int, int] = {}
        for idx in overflow_win:
            t = items[idx][0]
            row_cnt[t] = row_cnt.get(t, 0) + 1

        best_idx = -1
        best_drop_score = -1e9
        for idx in overflow_win:
            if idx == 0:
                continue  # Never drop the opening attack!
            t, lane, tail = items[idx]
            is_ln = tail > t
            rel = (t - offset) % bar_ms
            slot = int(round(rel / step_ms)) % 16
            rc = row_cnt[t]

            sc = 0.0
            if rc >= 2:
                sc += 65.0 if not is_ln else (35.0 if is_noodle else -15.0)
                if rc == 4 and slot == 0:
                    sc -= 80.0  # Protect major 4K crash downbeats
            else:
                sc += 45.0 if not is_ln else (10.0 if is_noodle else -40.0)

            if slot == 0:
                sc -= 60.0
            elif slot % 4 == 0:
                sc -= 25.0
            elif slot % 2 == 0:
                sc += 10.0
            else:
                sc += 35.0  # Prefer pruning weak 16th offbeats

            # Avoid breaking anti-consecutive same-lane LN->LN by dropping the sole tap between two LNs
            if anti_consec_ln and not is_ln:
                prev_ln = False
                for p in range(idx - 1, -1, -1):
                    if items[p][1] == lane:
                        prev_ln = items[p][2] > items[p][0]
                        break
                next_ln = False
                for q in range(idx + 1, len(items)):
                    if items[q][1] == lane:
                        next_ln = items[q][2] > items[q][0]
                        break
                if prev_ln and next_ln:
                    sc -= 150.0

            if sc > best_drop_score:
                best_drop_score = sc
                best_idx = idx

        if best_idx < 0:
            best_idx = overflow_win[-1]
        items.pop(best_idx)

    # Safety check: if anti-consecutive LN->LN was ever exposed, convert the second LN to tap
    if anti_consec_ln:
        last_was_ln = [False] * 4
        for it in items:
            t, lane, tail = it
            is_ln = tail > t
            if is_ln and last_was_ln[lane]:
                it[2] = t
                is_ln = False
            last_was_ln[lane] = is_ln

    return [(it[0], it[1], it[2]) for it in items]


def cleanup_chart(
    notes: list[tuple[int, int, int]],
    beat_ms: float,
    allow_accent_jack: bool,
    ln_mode: str,
    *,
    style: str = "",
    bpm: float = 160.0,
    offset: float = 0.0,
    peak_cap: float = 99.0,
) -> tuple[list[tuple[int, int, int]], int]:
    """Enforce zero same-lane overlaps, valid LN lengths, hard >=115ms physical floor
    on Dan charts (b08-b11), strict SHHld==0 on b08/musical charts, 1s sliding-window
    peak cap, and clean hand playability while preserving repeated/mirrored motifs.
    """
    if not notes:
        return notes, 0

    is_dan = style.startswith("dan_")
    strict_shh = (ln_mode == "musical")  # b08 dan_alpha & musical charts enforce SHHld == 0
    min_ln_ms = 85 if ln_mode == "noodle" else max(105, round(beat_ms * 0.36))
    min_gap = 22 if ln_mode == "noodle" else 28
    # Hard physical floor on Dan charts: >= 115ms unintentional, >= 135ms intentional chordjacks
    hard_same_lane = 115 if is_dan else (80 if ln_mode == "noodle" else 135)
    soft_jack_thresh = 135.0 if is_dan else min(135.0, max(95.0, beat_ms * (0.24 if allow_accent_jack else 0.34)))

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
                if prev_item[1] > prev_t and prev_item[1] + LN_RELEASE_GAP_MS > t:
                    new_tail = t - LN_RELEASE_GAP_MS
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
            kept_row = []
            for item in row:
                lane, tail = item[0], item[1]
                is_ln = tail > t
                needs_move = False
                if lane in used or t < lane_last_end[lane] + min_gap:
                    needs_move = True
                elif is_dan and (t - lane_last_start[lane]) < hard_same_lane:
                    needs_move = True
                elif strict_shh and (
                    (lane in (0, 1) and left_holding)
                    or (lane in (2, 3) and right_holding)
                ):
                    needs_move = True
                elif len(row) == 1 and (t - lane_last_start[lane]) < soft_jack_thresh:
                    needs_move = True
                elif len(row) <= 2 and not allow_accent_jack and (t - lane_last_start[lane]) < soft_jack_thresh:
                    needs_move = True

                if needs_move:
                    candidates = [
                        l for l in range(4)
                        if l not in used
                        and t >= lane_last_end[l] + min_gap
                        and (not is_dan or (t - lane_last_start[l]) >= hard_same_lane)
                    ]
                    if candidates:
                        def score_lane(l: int):
                            same_hand_ln = 1 if (strict_shh and (
                                (l in (0, 1) and left_holding) or (l in (2, 3) and right_holding)
                            )) else 0
                            is_jack = 1 if (t - lane_last_start[l]) < soft_jack_thresh else 0
                            return (same_hand_ln, is_jack, -(t - lane_last_start[l]), lane_counts[l])
                        candidates.sort(key=score_lane)
                        lane = candidates[0]
                        item[0] = lane
                    elif is_dan and (lane in used or t < lane_last_end[lane] + min_gap or (t - lane_last_start[lane]) < hard_same_lane):
                        # Hard physical floor: drop colliding extra chord note rather than emit a sub-115ms jack
                        continue

                used.add(lane)
                lane_last_start[lane] = t
                lane_last_end[lane] = max(t, tail)
                if is_ln:
                    lane_hold_until[lane] = tail + 16
                lane_counts[lane] += 1
                kept_row.append(item)
            rows_map[t] = kept_row

    _break_trills_and_denim(
        rows_map, times, min_gap,
        min_same_lane=hard_same_lane if is_dan else min_gap,
        protect_hold_hand=strict_shh,
    )

    # Anti-consecutive same-lane LN pass (with exact lookahead collision check):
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

    if ln_mode != "none":
        ln_cd = max(240, round(beat_ms * 0.75)) if ln_mode == "noodle" else max(600, round(beat_ms * 1.6))
        hard_demote_cd = max(480, round(beat_ms * 1.25))
        lane_last_end = [-10000] * 4
        lane_last_start = [-10000] * 4
        lane_last_was_ln = [False] * 4
        lane_last_ln_end = [-10000] * 4
        lane_ln_counts = [0, 0, 0, 0]

        for t in times:
            row = rows_map[t]
            used_now = {it[0] for it in row}
            for item in row:
                lane, tail = item[0], item[1]
                if tail <= t:
                    continue
                is_consec = lane_last_was_ln[lane]
                too_soon = (t - lane_last_ln_end[lane]) < ln_cd
                if ln_mode == "noodle":
                    # Preserve noodle mirrored motifs! Only move if physically colliding with release gap.
                    if t < lane_last_end[lane] + LN_RELEASE_GAP_MS:
                        cands = []
                        for c in range(4):
                            if c in used_now or t < lane_last_end[c] + LN_RELEASE_GAP_MS:
                                continue
                            if _next_on_lane(c, t) < tail + LN_RELEASE_GAP_MS:
                                continue
                            cands.append((1 if lane_last_was_ln[c] else 0, lane_last_end[c], c))
                        if cands:
                            cands.sort()
                            new_l = cands[0][-1]
                            used_now.discard(lane)
                            used_now.add(new_l)
                            _move_time(lane, new_l, t)
                            item[0] = new_l
                            lane = new_l
                    continue

                if is_consec or too_soon:
                    cands = []
                    for c in range(4):
                        if c in used_now or t < lane_last_end[c] + min_gap:
                            continue
                        if is_dan and (t - lane_last_start[c]) < hard_same_lane:
                            continue
                        if _next_on_lane(c, t) < tail + LN_RELEASE_GAP_MS:
                            continue
                        if not lane_last_was_ln[c]:
                            c_soon = 1 if (t - lane_last_ln_end[c]) < ln_cd else 0
                            cands.append((c_soon, -(t - lane_last_ln_end[c]), lane_ln_counts[c], c))
                    if cands:
                        cands.sort()
                        new_l = cands[0][-1]
                        used_now.discard(lane)
                        used_now.add(new_l)
                        _move_time(lane, new_l, t)
                        item[0] = new_l
                        lane = new_l
                    else:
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
                        if not swapped and (is_consec or (t - lane_last_ln_end[lane]) < hard_demote_cd):
                            item[1] = t

            for lane, tail in row:
                is_ln = tail > t
                lane_last_start[lane] = t
                lane_last_end[lane] = max(t, tail)
                lane_last_was_ln[lane] = is_ln
                if is_ln:
                    lane_last_ln_end[lane] = tail
                    lane_ln_counts[lane] += 1

    # Strict SHHld == 0 guarantee on b08 (dan_alpha) and musical LN charts:
    # No note on lane l may press while the same hand's other lane (l ^ 1) is holding an LN.
    if strict_shh:
        active_ln: list[tuple[int, list[int]] | None] = [None, None, None, None]
        lane_last_end = [-10000] * 4
        lane_last_start = [-10000] * 4
        for t in times:
            row = rows_map[t]
            used_now = {it[0] for it in row}
            # Clear expired LNs
            for l in range(4):
                if active_ln[l] is not None and active_ln[l][1][1] <= t:
                    active_ln[l] = None
            for item in row:
                lane, tail = item[0], item[1]
                other = lane ^ 1
                if active_ln[other] is not None and active_ln[other][1][1] > t:
                    moved = False
                    # If 1K tap, try moving to a free opposite-hand lane first!
                    if len(row) == 1 and tail <= t:
                        opp_lanes = (2, 3) if lane in (0, 1) else (0, 1)
                        cands = [
                            c for c in opp_lanes
                            if c not in used_now
                            and active_ln[c ^ 1] is None
                            and active_ln[c] is None
                            and t >= lane_last_end[c] + min_gap
                            and (not is_dan or (t - lane_last_start[c]) >= hard_same_lane)
                        ]
                        if cands:
                            cands.sort(key=lambda c: -(t - lane_last_start[c]))
                            new_l = cands[0]
                            used_now.discard(lane)
                            used_now.add(new_l)
                            _move_time(lane, new_l, t)
                            item[0] = new_l
                            lane = new_l
                            moved = True
                    if not moved:
                        # Cleanly trim the holding LN on `other` BEFORE time `t`!
                        prev_t, prev_item = active_ln[other]
                        new_tail = t - 20
                        if new_tail - prev_t >= min_ln_ms:
                            prev_item[1] = new_tail
                        else:
                            prev_item[1] = prev_t
                        active_ln[other] = None
            # Also forbid starting two simultaneous LNs on the same hand (0+1 or 2+3)
            ln_hands = {}
            for item in row:
                lane, tail = item[0], item[1]
                if tail > t:
                    h = lane // 2
                    if h in ln_hands:
                        item[1] = t
                    else:
                        ln_hands[h] = item
            for item in row:
                lane, tail = item[0], item[1]
                lane_last_start[lane] = t
                lane_last_end[lane] = max(t, tail)
                if tail > t:
                    active_ln[lane] = (t, item)

    # Final strict guarantee: zero overlaps, hard physical floor on Dan, valid tails, strictly sorted
    cleaned = []
    lane_busy = [-10000] * 4
    lane_prev_t = [-10000] * 4
    lane_prev_ln = [False] * 4
    residual_jacks = 0
    for t in times:
        seen = set()
        for lane, tail in rows_map[t]:
            if lane in seen or t <= lane_busy[lane] + 18:
                continue
            if is_dan and (t - lane_prev_t[lane]) < hard_same_lane:
                continue
            if tail > t:
                tail = min(tail, _next_on_lane(lane, t) - LN_RELEASE_GAP_MS)
            if tail - t < min_ln_ms:
                tail = t
            if ln_mode != "noodle" and tail > t and lane_prev_ln[lane]:
                tail = t
            seen.add(lane)
            if t - lane_prev_t[lane] < 105:
                residual_jacks += 1
            cleaned.append((t, lane, tail))
            lane_prev_t[lane] = t
            lane_busy[lane] = max(t, tail)
            lane_prev_ln[lane] = tail > t

    cleaned = sorted(cleaned)
    if peak_cap < 90.0:
        cleaned = _enforce_peak_cap(
            cleaned, peak_cap, bpm, offset,
            is_noodle=(ln_mode == "noodle"),
            anti_consec_ln=(ln_mode != "noodle"),
        )
    return cleaned, residual_jacks


def _build_noodle_notes(
    sid: str, track: dict, bar_slots: list, bar_rel_rms: list[float],
    active_bars: list[int], sections: dict[int, str],
    motifs: dict[int, tuple[int, bool, str]],
    beat: float, start: float, scale_mult: float,
):
    """Build 가래떡 / Noodle LN-heavy chart (target >=78% long notes, ~14.5 NPS) with:
    - Section variety:
        * verse/rest: smooth alternating 1/2-1 beat ribbons (minimal same-hand hold overlap)
        * build: staircased build weaves with crisp release anchors
        * chorus: crisp inverse/shield 2K/3K bursts with clean split-hand swaps
    - 3-tier phrase motif continuity (Motif% >= 22%)
    - Distinct section loudness curve (rRMS >= 0.40) and strict peak cap
    """
    rng = random.Random(sid + "_noodle_v7")
    bar_sec = (4.0 * beat) / 1000.0
    target_nps = float(track["nps"]) * scale_mult
    gap_ms = max(24, round(beat * 0.07))
    step_ms = beat / 4.0

    templates: dict[int, list[tuple[int, tuple[int, ...], tuple[int, ...]]]] = {}
    notes: list[list[int]] = []
    active_ln_ref: list[list[int] | None] = [None, None, None, None]
    busy = [-1000] * 4
    hold_until = [-1000] * 4
    last_was_ln = [False] * 4
    last_ln_end = [-10000] * 4
    cursor = 0
    shield_flip = 0

    def emit_noodle_note(t: int, lane: int, tail: int, allow_shh_trim: bool) -> int:
        other = lane ^ 1
        if allow_shh_trim and active_ln_ref[other] is not None and active_ln_ref[other][2] > t:
            ref = active_ln_ref[other]
            trimmed = t - 16
            if trimmed - ref[0] >= 86:
                ref[2] = trimmed
                hold_until[other] = trimmed
                busy[other] = min(busy[other], trimmed + LN_RELEASE_GAP_MS)
                last_ln_end[other] = trimmed
            else:
                # Only leave overlap if trimming would destroy a super-short LN
                pass
        rec = [t, lane, tail]
        notes.append(rec)
        busy[lane] = tail + (LN_RELEASE_GAP_MS if tail > t else gap_ms)
        last_was_ln[lane] = tail > t
        if tail > t:
            hold_until[lane] = tail
            last_ln_end[lane] = tail
            active_ln_ref[lane] = rec
        else:
            active_ln_ref[lane] = None
        return tail

    for bar in active_bars:
        sec = sections.get(bar, "verse")
        rel = bar_rel_rms[bar]
        slots = bar_slots[bar]
        aud_slots = [i for i in range(16) if slots[i][13]]
        if not aud_slots:
            continue
        aud_frac = len(aud_slots) / 16.0

        # Motif reuse for cohesive repeating 가래떡 ribbon patterns (preserve mirrored lanes!)
        if bar in motifs and motifs[bar][0] in templates and templates[motifs[bar][0]]:
            src_b, mirror, role = motifs[bar]
            bar_tmpl = []
            for slot_i, src_lanes, src_lens in templates[src_b]:
                if not slots[slot_i][13]:
                    continue
                t = slots[slot_i][1]
                use_lanes = list(src_lanes)
                use_lens = list(src_lens)
                if role == "echo" and slot_i >= 12 and len(use_lanes) == 1:
                    use_lanes[0] = (use_lanes[0] + 1) % 4
                elif role == "escalate" and slot_i in (0, 8) and len(use_lanes) == 1:
                    use_lanes.append((use_lanes[0] + 2) % 4)
                    use_lens.append(use_lens[0] if use_lens[0] > 0 else 2)

                out_lanes = []
                out_lens = []
                for l, ln_st in zip(use_lanes, use_lens):
                    nl = (3 - l) if mirror else l
                    if t < busy[nl] or nl in out_lanes:
                        free = [c for c in range(4) if t >= busy[c] and c not in out_lanes]
                        if not free:
                            continue
                        free.sort(key=lambda c: (
                            1 if hold_until[c ^ 1] > t else 0,
                            1 if (ln_st > 0 and last_was_ln[c]) else 0,
                            last_ln_end[c],
                            0 if c == nl else 1,
                        ))
                        nl = free[0]
                    if ln_st > 0:
                        tail = t + max(90, round(ln_st * step_ms) - gap_ms)
                    else:
                        tail = t
                    emit_noodle_note(t, nl, tail, allow_shh_trim=(len(use_lanes) <= 2))
                    out_lanes.append(nl)
                    out_lens.append(ln_st)
                if out_lanes:
                    bar_tmpl.append((slot_i, tuple(out_lanes), tuple(out_lens)))
            templates[bar] = bar_tmpl
            continue

        # Distinct verse/build/chorus density lift blended with audio RMS
        if sec == "rest":
            sec_mult = 0.66 + 0.14 * min(1.0, rel / 0.30)
        elif sec == "chorus":
            sec_mult = 1.14 + 0.18 * min(1.0, max(0.0, (rel - 0.50) / 0.50))
        elif sec == "build":
            sec_mult = 1.00 + 0.12 * min(1.0, rel)
        else:
            sec_mult = 0.80 + 0.16 * min(1.0, max(0.0, (rel - 0.25) / 0.55))

        bar_budget = max(12, round(target_nps * bar_sec * sec_mult * aud_frac))
        bar_budget = min(int(track["peak"] * bar_sec * 1.15), bar_budget)

        step_slots = [i for i in range(16) if slots[i][13]]
        slot_scores = []
        for i in step_slots:
            flx, rms, pitch, kick, snare, mel, hat = slots[i][2:9]
            if sec == "verse":
                pulse = 0.60 if (i % 4 == 0) else (0.42 if (i % 2 == 0) else 0.08)
            elif sec == "build":
                pulse = 0.52 if (i % 4 == 0) else (0.34 if (i % 2 == 0) else 0.18)
            else:
                pulse = 0.56 if (i % 4 == 0) else (0.40 if (i % 2 == 0) else 0.18)
            slot_scores.append((flx * 0.45 + kick * 0.55 + snare * 0.55 + mel * 0.75 + pulse, i))
        slot_scores.sort(reverse=True)

        slot_k = [0] * 16
        rem = bar_budget
        if sec == "chorus":
            for beat_i in (0, 8, 4, 12):
                if rem <= 1 or beat_i not in step_slots:
                    continue
                if beat_i == 0 and rem >= 3 and rel >= 0.85:
                    slot_k[beat_i] = 3
                    rem -= 3
                elif rem >= 2:
                    slot_k[beat_i] = 2
                    rem -= 2
        elif sec == "build":
            for beat_i in (0, 8):
                if rem >= 2 and beat_i in step_slots:
                    slot_k[beat_i] = 2
                    rem -= 2

        for _, idx in slot_scores:
            if rem <= 0:
                break
            if slot_k[idx] == 0:
                slot_k[idx] = 1
                rem -= 1
        for cap_k in (2, 3):
            if rem <= 0:
                break
            for _, idx in slot_scores:
                if rem <= 0:
                    break
                if cap_k == 3 and sec != "chorus":
                    continue
                if slot_k[idx] == cap_k - 1 and (cap_k == 2 or idx % 4 == 0):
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

            if sec == "chorus" and k == 2:
                shield_pairs = ((0, 2), (1, 3), (0, 3), (1, 2))
                pref_pair = shield_pairs[(shield_flip + i // 4) % 4]
                shield_flip += 1
                pref_order = list(pref_pair) + [l for l in range(4) if l not in pref_pair]
            elif sec == "build":
                stair = (0, 2, 1, 3) if (bar % 2 == 0) else (3, 1, 2, 0)
                lead_l = stair[(i // 2 + bar) % 4]
                pref_order = [lead_l, (lead_l + 2) % 4, (lead_l + 1) % 4, (lead_l + 3) % 4]
            else:
                want_hand = (i // 2 + bar) % 2
                base_l = _pitch_to_lane(pitch, cursor, bar)
                hand_lanes = [l for l in range(4) if l // 2 == want_hand]
                other_lanes = [l for l in range(4) if l // 2 != want_hand]
                if base_l in hand_lanes:
                    hand_lanes.sort(key=lambda l: 0 if l == base_l else 1)
                pref_order = hand_lanes + other_lanes

            free.sort(key=lambda l: (
                1 if hold_until[l ^ 1] > t else 0,
                1 if last_was_ln[l] else 0,
                pref_order.index(l),
                last_ln_end[l],
            ))
            chosen = free[:k]
            if k == 2 and len(chosen) == 2 and chosen[0] // 2 == chosen[1] // 2:
                opp = [l for l in free if l // 2 != chosen[0] // 2]
                if opp:
                    chosen[1] = opp[0]

            out_lanes = []
            out_lens = []
            for l in chosen:
                cursor = l
                want_ln = (rng.random() < (0.82 if last_was_ln[l] else 0.94))
                if sec == "chorus" and i % 4 == 3 and k == 1:
                    want_ln = False
                if want_ln:
                    if sec == "verse" or sec == "rest":
                        # Smooth 1/2 to 3/4-beat ribbons (no stubby 176ms walls on verse!)
                        ln_st = 3 if (i % 4 == 0) else 2
                    elif sec == "build":
                        ln_st = 3 if (i % 8 == 0) else 2
                    else:
                        # Chorus: crisp 1/2-beat shield holds for dense 16-18 NPS bursts!
                        ln_st = 2
                    tail = t + max(92, round(ln_st * step_ms) - gap_ms)
                else:
                    ln_st = 0
                    tail = t
                emit_noodle_note(t, l, tail, allow_shh_trim=(k <= 2))
                out_lanes.append(l)
                out_lens.append(ln_st)
            if out_lanes:
                bar_tmpl.append((i, tuple(out_lanes), tuple(out_lens)))
        templates[bar] = bar_tmpl

    return cleanup_chart(
        [(r[0], r[1], r[2]) for r in notes], beat, False, "noodle",
        style="noodle_ln", bpm=track["bpm"], offset=track["offset"], peak_cap=track["peak"],
    )


def _build_step_groove(
    sid: str, track: dict, bar_slots: list, budgets: dict[int, int],
    sections: dict[int, str], motifs: dict[int, tuple[int, bool, str]],
    sus_scores: list[list[float]], sus_steps: list[list[int]], ln_thresh: float,
):
    """Build musical STEP 1-3 & GROOVE 1-3 + luna_spar charts with distinct per-song
    signatures, memorable motif continuity (prioritizing preferred motif lanes over
    strict lane balancing), zero same-hand hold conflicts, and strict peak caps.
    """
    style = track["style"]
    beat = 60000.0 / track["bpm"]
    step = track["tier"].startswith("STEP")
    is_swing = (style == "swing")
    is_ln_tech = (style == "ln_tech")
    is_denim = (style == "denim")
    is_cj = (style == "chordjack")

    if style == "stairs":
        jump_gap = 999999
    elif style == "jumpstream":
        jump_gap = max(260, math.floor(beat * 0.90))
    elif is_denim:
        # True readable denim at half-beat/beat chorus hooks (>= 200ms at 150 BPM)
        jump_gap = max(195, round(beat * 0.49))
    elif is_swing:
        jump_gap = max(210, round(beat * 0.58))
    elif is_cj:
        # Straight-8th split-hand chordjacks at 165 BPM (8th = 181.8ms >= 180ms)
        jump_gap = 178
    else:
        jump_gap = max(STEP_GROOVE_REPEAT_MS, round(beat * 0.48))

    min_length = 3 if style == "stairs" else (3 if is_ln_tech else (2 if is_swing else 2))

    notes = []
    # patterns[bar] = {"slots": {i: tuple(lanes)}, "doubles": set(double_slots), "lns": set(ln_slots)}
    patterns: dict[int, dict] = {}
    last_start = [-10000] * 4
    release = [-20000] * 4
    counts = [0, 0, 0, 0]
    lead = -1
    last_time = last_double = -10000
    last_denim_pair: tuple[int, int] | None = None
    last_cj_pair: tuple[int, int] | None = None
    recent_singles = deque(maxlen=4)

    for bar, budget in budgets.items():
        slots = bar_slots[bar]
        section = sections[bar]
        bar_end = round(track["offset"] + (bar + 1) * 4 * beat)
        src, mirror, role = motifs.get(bar, (-1, False, ""))
        src_pat = patterns.get(src)
        echo = src_pat["slots"] if src_pat else {}
        echo_doubles = src_pat["doubles"] if src_pat else set()
        echo_lns = src_pat["lns"] if src_pat else set()
        patterns[bar] = {"slots": {}, "doubles": set(), "lns": set()}

        # Per-style & section jump quotas (clear verse -> build -> chorus contrast!)
        if style == "stairs":
            jumps = 0
        elif style == "jumpstream":
            # ~18-24% 2K split jumps on beats 1 & 3 (and beat 2/4 in chorus)
            jumps = 0 if section == "rest" else (2 if section == "chorus" else (2 if section == "build" else 1))
        elif is_denim:
            jumps = 0 if section == "rest" else (4 if section == "chorus" else (3 if section == "build" else 2))
        elif is_swing:
            jumps = 0 if section == "rest" else (4 if section == "chorus" else (3 if section == "build" else 2))
        elif is_ln_tech:
            # Clear verse (1 jump, lush LNs) -> build (3 jumps) -> chorus (4 jumps + weaving LNs) lift!
            jumps = 0 if section == "rest" else (4 if section == "chorus" else (3 if section == "build" else 1))
        elif is_cj:
            # Strong verse/chorus contrast: 2 jumps in verse -> 4 in build -> 6 straight-8th chordjacks in chorus!
            jumps = 0 if section == "rest" else (6 if section == "chorus" else (4 if section == "build" else 2))
        else:
            jumps = 0
        if bar == 0 and style != "stairs":
            jumps = min(jumps, 1)

        scores = {}
        for i, slot in enumerate(slots):
            if not slot[13]:
                continue
            if is_swing and (i % 4 == 3):
                continue  # Authentic 8th-note triplet swing uses 0.00 (0), 0.33 (1), 0.67 (2)
            if style == "stairs" and (i % 2 == 1):
                if not (section == "chorus" and i in (3, 7, 11, 15) and slot[7] >= 0.62):
                    continue
            flux, _, _, kick, snare, mel, hat = slot[2:9]
            if is_swing:
                pulse = 1.35 if i % 4 == 0 else (1.00 if i % 4 == 2 else -0.25)
                if i in (4, 12):
                    pulse += 0.55  # Snare backbeat anchor!
            elif is_cj:
                pulse = 1.40 if i % 4 == 0 else (1.05 if i % 2 == 0 else -0.15)
            else:
                pulse = 1.25 if i % 4 == 0 else (0.65 if i % 2 == 0 else 0.0)
            if i == 0 and max(kick, snare, mel, flux) >= 0.45:
                pulse += 1.0
            if i % 4 and not (is_swing and i % 4 == 2) and not (is_cj and i % 2 == 0) and not is_ln_tech and max(flux, kick, snare, mel, hat) < 0.28:
                continue
            motif_bonus = 2.0 if (i in echo and (role != "echo" or i < 12)) else 0.0
            scores[i] = flux + 0.6 * kick + 0.7 * snare + 1.4 * mel + 0.25 * hat + pulse + motif_bonus

        if bar == 0 and scores:
            scores[min(scores)] = math.inf  # Preserve the opening attack.
        if not scores:
            continue

        ranked = sorted(scores, key=scores.get, reverse=True)
        if is_ln_tech:
            # Distinct verse (12) -> build (14) -> chorus (16) ceiling so rRMS stays high!
            limit = 16 if section == "chorus" else (14 if section == "build" else 11)
        elif is_swing:
            limit = 12 if section == "chorus" else 10
        elif is_cj:
            limit = 12
        elif style == "stairs":
            limit = 9 if section == "chorus" else 8
        else:
            limit = 14
        if bar % 4 == 3 and style not in ("stairs", "ln_tech", "swing"):
            limit = max(6, limit - 1)

        n_slots = min(limit, max(1, budget - jumps))
        if echo:
            core_slots = [i for i in sorted(echo) if i in scores and (i < 12 or role == "mirror")]
            chosen_set = set(core_slots[:n_slots])
            for i in ranked:
                if len(chosen_set) >= n_slots:
                    break
                chosen_set.add(i)
            chosen = sorted(chosen_set)
        else:
            chosen = sorted(ranked[:n_slots])

        # Only mark cramped quick pairs on swing (NEVER straight 16th notes on 145-165 BPM!)
        times = [last_time] + [slots[i][1] for i in chosen] + [bar_end]
        quick = (
            {i for j, i in enumerate(chosen, 1)
             if min(times[j] - times[j - 1], times[j + 1] - times[j]) < 95}
            if is_swing else set()
        )

        doubles = set()
        if jumps > 0:
            max_d = min(jumps, max(1, budget - len(chosen)))
            if role == "escalate":
                max_d = min(len(chosen), max_d + 1)

            def accent(i):
                kick, snare, mel, hat = slots[i][5:9]
                base_a = scores[i] + 2.0 * min(max(kick, snare), max(mel, hat))
                if style == "jumpstream" and i in (0, 8):
                    base_a += 2.2
                elif is_swing and i in (4, 12):
                    base_a += 2.5
                elif is_denim and i % 2 == 0:
                    base_a += 1.6
                elif is_cj and i % 2 == 0:
                    base_a += 2.2
                if i in echo_doubles:
                    base_a += 2.2
                return base_a

            accents = sorted(chosen, key=accent, reverse=True)
            for i in accents:
                if len(doubles) >= max_d:
                    break
                t = slots[i][1]
                if (i in quick and not is_cj) or t - last_double < jump_gap:
                    continue
                if is_cj and (i % 2 != 0):
                    continue
                if is_denim and (i % 2 != 0):
                    continue
                if all(abs(t - slots[k][1]) >= jump_gap for k in doubles):
                    doubles.add(i)

        double_times = sorted(slots[k][1] for k in doubles)

        for j, i in enumerate(chosen):
            t = slots[i][1]
            is_motif_slot = i in echo and (role != "echo" or i < 12)
            preferred = echo.get(i, ()) if is_motif_slot else ()
            if mirror and preferred:
                preferred = tuple(3 - l for l in preferred)
            if not preferred:
                if style == "stairs":
                    if bar % 4 in (0, 2):
                        lane = (0, 1, 2, 3, 2, 1, 0, 1)[j % 8]
                    else:
                        lane = (3, 2, 1, 0, 1, 2, 3, 2)[j % 8]
                    preferred = (lane,)
                elif is_denim and i in doubles:
                    if last_denim_pair == (0, 2):
                        preferred = (1, 3)
                    elif last_denim_pair == (1, 3):
                        preferred = (0, 2)
                    elif last_denim_pair == (0, 3):
                        preferred = (1, 2)
                    elif last_denim_pair == (1, 2):
                        preferred = (0, 3)
                    else:
                        preferred = (0, 2) if ((bar + i // 4) % 2 == 0) else (0, 3)
                elif is_cj and i in doubles:
                    cj_cycle = ((0, 2), (0, 3), (1, 3), (1, 2))
                    if last_cj_pair in cj_cycle and (t - last_double) <= 220:
                        preferred = cj_cycle[(cj_cycle.index(last_cj_pair) + 1) % 4]
                    else:
                        preferred = cj_cycle[(bar + i // 2) % 4]
                else:
                    preferred = (int(np.clip(round(slots[i][4] * 3.0), 0, 3)),)

            free = [l for l in range(4) if t - last_start[l] >= STEP_GROOVE_REPEAT_MS
                    and t - max(release[l], release[l ^ 1]) >= LN_RELEASE_GAP_MS]
            if not free:
                continue
            if not is_ln_tech and i % 4 and t - last_time < 150 and all(l // 2 == lead // 2 for l in free):
                continue

            if t - last_time > 270:
                recent_singles.clear()
            trill = (len(recent_singles) == 4 and recent_singles[0] == recent_singles[2]
                     and recent_singles[1] == recent_singles[3])

            min_c = min(counts)

            def priority(l):
                drift = max(0, counts[l] - min_c - 3)
                not_pref = 0 if l in preferred else 1
                same_hand = (l // 2 == lead // 2 and t - last_time <= 210)
                if is_ln_tech and len(free) <= 2:
                    same_hand = False
                repeat = (t - last_start[l] < (170 if is_cj else 220)) or (trill and l == recent_singles[0])
                if is_motif_slot:
                    return (l == lead, not_pref, repeat, drift, same_hand, last_start[l])
                if is_denim and i in doubles:
                    return (not_pref, repeat, drift, last_start[l])
                if is_cj and i in doubles:
                    return (not_pref, drift, last_start[l])
                return (l == lead, same_hand, repeat, not_pref, drift, last_start[l])

            free.sort(key=priority)
            lanes = [free[0]]
            if i in doubles:
                other = [l for l in free if l // 2 != lanes[0] // 2]
                if other:
                    if len(preferred) >= 2:
                        other.sort(key=lambda l: (0 if l in preferred else 1, priority(l)))
                    lanes.append(other[0])
                    lanes.sort()
                    last_double = t
                    if is_denim:
                        last_denim_pair = (lanes[0], lanes[1])
                    if is_cj:
                        last_cj_pair = (lanes[0], lanes[1])

            patterns[bar]["slots"][i] = tuple(lanes)
            if len(lanes) == 2:
                patterns[bar]["doubles"].add(i)
            lead = lanes[0] if len(lanes) == 1 else -1
            if len(lanes) == 1:
                recent_singles.append(lead)
            else:
                recent_singles.clear()

            # Decide musical LN holds (special opposite-hand weaving for ln_tech!)
            if is_ln_tech:
                # 1-2 beat opposite-hand LN weaving (4..8 steps = 414..828ms at 145 BPM)
                raw_len = sus_steps[bar][i] if sus_steps[bar][i] >= 4 else (6 if i % 4 == 0 else 4)
                length = min(raw_len, 8, 16 - i)
                end = i + length
                nxt_d = next((dt for dt in double_times if dt > t), 10**9)
                raw_tail = slots[end][1] if end < 16 else (bar_end - LN_RELEASE_GAP_MS - 4)
                # Cap tail cleanly BEFORE next 2K jump (with >= LN_RELEASE_GAP_MS clearance)
                cand_tail = min(raw_tail, nxt_d - LN_RELEASE_GAP_MS, bar_end - LN_RELEASE_GAP_MS - 4)
                dur_ok = (cand_tail - t >= round(beat * 0.55))
                eff_sus = sus_scores[bar][i]
                if eff_sus <= 0.0 and i % 2 == 0 and slots[i][11] >= 0.28:
                    eff_sus = 0.24 + 0.26 * slots[i][11] + (0.12 if i % 4 == 0 else 0.0)
                if i in echo_lns:
                    eff_sus = max(eff_sus, ln_thresh + 0.10)
                hold = (len(lanes) == 1 or i % 4 == 0) and dur_ok and eff_sus >= ln_thresh and i % 2 == 0
            else:
                max_h_steps = 8 if style == "stairs" else (6 if step else 4)
                raw_len = sus_steps[bar][i] if sus_steps[bar][i] >= min_length else (4 if (i in echo_lns and i % 4 == 0) else 0)
                length = min(raw_len, max_h_steps, 16 - i)
                end = i + length
                if is_swing and end < 16 and end % 4 == 3:
                    end -= 1
                    length = end - i
                eff_sus = sus_scores[bar][i]
                if i in echo_lns and length >= min_length:
                    eff_sus = max(eff_sus, ln_thresh + 0.08)
                elif eff_sus <= 0.0 and style in ("jumpstream", "denim", "chordjack") and i % 4 == 0 and slots[i][11] >= 0.45 and length == 0:
                    # Natural tonal beat fallback when adaptive threshold lowers
                    length = min(4, 16 - i)
                    end = i + length
                    eff_sus = 0.28 + 0.20 * slots[i][11]
                cand_tail = slots[end][1] if end < 16 else bar_end
                hold = (
                    length >= min_length
                    and eff_sus >= ln_thresh
                    and t - max(release) >= LN_RELEASE_GAP_MS
                    and (not step or (len(lanes) == 1 and i % 2 == 0))
                    and (style != "stairs" or (i % 2 == 0 and length >= 3))
                    and not (is_denim and i in doubles)
                    and not (is_cj and (i in doubles or section == "chorus" and len(doubles) >= 5))
                    and not any(i <= k < end for k in quick)
                    and not any(i < k < end for k in doubles)
                    and sum(i < k < end for k in chosen) <= (2 if style == "stairs" else 4)
                )

            for l in lanes:
                tail = t
                if hold and release[l] < last_start[l] and t - max(release[l], release[l ^ 1]) >= LN_RELEASE_GAP_MS:
                    min_cd = beat * (0.85 if is_ln_tech else 1.50)
                    if t - release[l] >= min_cd:
                        if cand_tail - t >= (360 if style == "stairs" else 160):
                            tail = cand_tail
                            release[l] = tail
                            patterns[bar]["lns"].add(i)
                            hold = False
                notes.append((t, l, tail))
                last_start[l] = t
                counts[l] += 1
            last_time = t

    cleaned = _enforce_peak_cap(
        sorted(notes), track["peak"], track["bpm"], track["offset"],
        is_noodle=False, anti_consec_ln=True,
    )
    return cleaned, 0


def _build_notes_pass(
    sid: str, track: dict, bar_slots: list,
    bar_rel_rms: list[float], bar_rel_flux: list[float],
    active_bars: list[int], sections: dict[int, str],
    motifs: dict[int, tuple[int, bool, str]],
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
    ln_mode = cfg["ln_mode"]
    max_ln_k = cfg["max_ln_k"]
    step_ms = beat / 4.0
    release_trim = max(44, round(beat * 0.16))
    min_ln_ms = max(110, round(beat * 0.36))
    same_lane_ln_cd = max(620, round(beat * 1.75))

    bar_sec = (4.0 * beat) / 1000.0
    target_nps = float(track["nps"])
    max_bar_notes = min(16 * max_k, max(4, math.floor(track["peak"] * bar_sec)))

    # Wider musical section density curve (clear verse -> build -> chorus lift, rRMS >= 0.40)
    # while keeping healthy MinAct floors (no sudden mid-song difficulty cliffs!)
    aud_fracs = {
        b: max(0.125, sum(1 for sl in bar_slots[b] if sl[13]) / 16.0)
        for b in active_bars
    }
    raw_weights = []
    for b in active_bars:
        sec = sections.get(b, "verse")
        rel = bar_rel_rms[b]
        if sec == "rest":
            w = 0.56 + 0.18 * min(1.0, rel / 0.28)
        elif sec == "chorus":
            w = 1.14 + 0.20 * min(1.0, max(0.0, (rel - 0.45) / 0.55))
        elif sec == "build":
            w = 0.96 + 0.14 * min(1.0, rel)
        else:
            w = 0.72 + 0.22 * min(1.0, max(0.0, (rel - 0.20) / 0.60))
        # Extra contrast on b07 (chordjack) so verse vs chorus punch stands out unmistakably
        if style == "chordjack":
            if sec == "chorus":
                w *= 1.12
            elif sec == "verse":
                w *= 0.88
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
            lo_b = max(2, round(target_nps * bar_sec * 0.54 * af))
            hi_b = min(max_bar_notes, max(lo_b, round(target_nps * bar_sec * 0.82 * af)))
        else:
            lo_b = max(3, round(target_nps * bar_sec * 0.70 * af))
            hi_b = min(max_bar_notes, max(lo_b, round(target_nps * bar_sec * 1.32 * af)))
        bar_budgets[b] = max(lo_b, min(hi_b, budget))

    if track["tier"].startswith(("STEP", "GROOVE")):
        return _build_step_groove(
            sid, track, bar_slots, bar_budgets, sections, motifs, sus_scores, sus_steps, ln_thresh,
        )

    # ---- Dan charts (b08 Rlpha .. b11 Relta) ----
    # Pre-select major crash downbeats for 4K quads on b11 (dan_delta): target 12-28 quads!
    quad_bars: set[int] = set()
    if style == "dan_delta":
        crash_cands = []
        for b in active_bars:
            if b == 0 or not bar_slots[b][0][13]:
                continue
            sec = sections.get(b, "verse")
            if sec not in ("chorus", "build"):
                continue
            sl0 = bar_slots[b][0]
            crash_sc = sl0[2] * 0.6 + sl0[5] * 0.8 + sl0[6] * 0.7 + bar_rel_rms[b] * 0.9 + (0.6 if b % 4 == 0 else 0.0)
            crash_cands.append((crash_sc, b))
        crash_cands.sort(reverse=True)
        target_quads = max(16, min(24, round(len(active_bars) * 0.27)))
        for _, b in crash_cands:
            if len(quad_bars) >= target_quads:
                break
            # Space quads by at least 2 bars so each 4K crash feels huge and dramatic
            if all(abs(b - qb) >= 2 for qb in quad_bars):
                quad_bars.add(b)

    templates: dict[int, list[tuple[int, tuple[int, ...], tuple[int, ...]]]] = {}
    notes: list[tuple[int, int, int]] = []
    busy = [-1000] * 4
    last_start = [-10000] * 4
    hold_until = [-1000] * 4
    last_was_ln = [False] * 4
    last_ln_end = [-10000] * 4
    lane_counts = [0, 0, 0, 0]
    prev_pitch = 0.5
    lane_cursor = 1
    prev_lead = -1
    DAN_FLOOR_MS = 115  # Hard physical same-lane floor on b08-b11

    def calc_tail(bar_idx: int, slot_i: int, t: int, ln_st: int) -> int:
        if ln_st <= 0:
            return t
        raw_end = t + round(ln_st * step_ms) - release_trim
        bar_end_t = bar_slots[bar_idx][15][1] + round(step_ms)
        if slot_i + ln_st <= 16:
            tail = min(raw_end, bar_end_t - release_trim)
        else:
            tail = min(raw_end, bar_end_t + round(1.5 * step_ms) - release_trim)
        if tail - t < min_ln_ms:
            return t
        return tail

    def emit_fill(bar_idx: int, next_is_quad: bool) -> None:
        """Ergonomic 16th-note 4-lane roll (ZERO 39-43ms 32nd fill-to-downbeat jacks!)."""
        sub = 4
        # Stop at 3.50 (fi=0,1,2) before a 4K quad so all 4 lanes have >= 158ms breath!
        n_hits = 3 if next_is_quad else 4
        seq = (0, 1, 2, 3) if (bar_idx % 2 == 0) else (3, 2, 1, 0)
        for fi in range(n_hits):
            f_pos = 3.0 + fi / float(sub)
            ft = apply_adjust(round(start + (bar_idx * 4.0 + f_pos) * beat), track)
            free = [
                l for l in range(4)
                if ft >= busy[l]
                and (ft - last_start[l]) >= DAN_FLOOR_MS
                and (ln_mode != "musical" or hold_until[l ^ 1] <= ft)
            ]
            if not free:
                continue
            lane = seq[fi]
            if lane not in free:
                free.sort(key=lambda l: (-(ft - last_start[l]), lane_counts[l]))
                lane = free[0]
            notes.append((ft, lane, ft))
            last_start[lane] = ft
            # Block this lane for >= DAN_FLOOR_MS so next bar's downbeat NEVER collides!
            busy[lane] = ft + DAN_FLOOR_MS
            last_was_ln[lane] = False
            lane_counts[lane] += 1

    def allocate_dan_chords(bar_idx: int, sec: str, rel_e: float, budget: int, slots: list, do_fill: bool, next_is_quad: bool) -> list[int]:
        """Accent-first chord allocation for Dan charts (b08-b11):
        1. Allocate 4K quads (b11 crashes) FIRST, with clean breaths on slot 1 & prev slot 15.
        2. Allocate 3K hands SECOND on strong downbeats/crashes per style quota.
        3. Allocate 2K jumps THIRD on remaining strong beats/8ths (never 16th-adjacent to 3K/4K).
        4. Fill remaining bar budget with 1K stream/melody slots (with musical phrase breaths!).
        Enforces k_prev + k_cur <= 4 on all adjacent 16th slots -> ZERO unavoidable sub-115ms jacks!
        """
        chord_k = [0] * 16
        avail = [i for i in range(16) if slots[i][13] and not (do_fill and i >= 12)]
        if not avail:
            return chord_k

        # Reserve musical phrase breaths:
        # - b08 (Rlpha): crisp 8-16 note musical streams (breath at slot 15, and slot 7 on verse/build/even chorus)
        # - b09 (Reta): phrase breath at bar end on odd non-fill bars (16-32 note flowing streams)
        # - b11 (Relta): breath before/after every 4K quad crash!
        blocked = set()
        if next_is_quad:
            blocked.add(15)
        if style == "dan_alpha" and not do_fill:
            blocked.add(15)
            if sec in ("verse", "build") or (bar_idx % 2 == 0):
                blocked.add(7)
        elif style == "dan_beta" and not do_fill and (bar_idx % 2 == 1):
            blocked.add(15)

        usable = [i for i in avail if i not in blocked]
        if not usable:
            usable = avail

        slot_sc: dict[int, float] = {}
        for i in usable:
            _, _, flx, rms, pitch, kick, snare, mel, hat = slots[i][:9]
            beat_b = 0.42 if (i % 4 == 0) else (0.22 if (i % 2 == 0) else 0.0)
            sus_b = 0.16 if (ln_mode != "none" and sus_scores[bar_idx][i] >= ln_thresh) else 0.0
            slot_sc[i] = flx * 0.55 + kick * 0.70 + snare * 0.70 + mel * 0.85 + hat * 0.30 + rms * 0.20 + beat_b + sus_b

        rem = budget

        # 1) 4K quad on pre-planned b11 crash downbeat (slot 0)
        if bar_idx in quad_bars and 0 in usable and rem >= 4:
            chord_k[0] = 4
            rem -= 4
            blocked.add(1)  # Clean 8th-note breath after 4K crash (>= 158ms!)
            usable = [i for i in usable if i != 1]

        # 2) Style-specific 3K hand quota on strong downbeats / crashes / chordjacks
        if sec == "rest":
            want_3k = 0
        elif style == "dan_alpha":
            want_3k = (1 if (sec == "chorus" and rel_e >= 0.76) else (1 if (sec == "build" and bar_idx % 2 == 0) else 0))
        elif style == "dan_beta":
            want_3k = (2 if (sec == "chorus" and rel_e >= 0.90) else (1 if sec in ("chorus", "build") else 0))
        elif style == "dan_gamma":
            want_3k = (3 if sec == "chorus" else (2 if sec == "build" else (1 if bar_idx % 2 == 0 else 0)))
        elif style == "dan_delta":
            want_3k = (4 if sec == "chorus" else (3 if sec == "build" else (2 if rel_e >= 0.55 else 1)))
        else:
            want_3k = 0

        hand_cands = [i for i in usable if chord_k[i] == 0 and (i % 2 == 0 if style == "dan_delta" else i % 4 == 0)]
        hand_cands.sort(key=lambda i: slot_sc[i] + (0.4 if i == 0 else 0.0), reverse=True)
        placed_3k = 0
        for i in hand_cands:
            if placed_3k >= want_3k or rem < 3:
                break
            # Never 16th-adjacent to another 3K/4K chord (8th spacing >= 158ms is crisp chordjack!)
            if (i > 0 and chord_k[i - 1] >= 2) or (i < 15 and chord_k[i + 1] >= 2):
                continue
            chord_k[i] = 3
            rem -= 3
            placed_3k += 1

        # 3) Strong-beat / 8th-note 2K jump quota
        if sec == "rest":
            want_2k = 0
        elif style == "dan_alpha":
            want_2k = 4 if sec == "chorus" else (3 if sec == "build" else 2)
        elif style == "dan_beta":
            want_2k = 4 if sec == "chorus" else (3 if sec == "build" else 2)
        elif style == "dan_gamma":
            want_2k = 4 if sec == "chorus" else (3 if sec == "build" else 3)
        elif style == "dan_delta":
            # Punchy straight-8th chordjacks! Fill remaining even slots with 2K jumps
            want_2k = 5 if sec == "chorus" else (4 if sec == "build" else 3)
        else:
            want_2k = 2

        jump_cands = [i for i in usable if chord_k[i] == 0 and (i % 2 == 0)]
        jump_cands.sort(key=lambda i: slot_sc[i] + (0.3 if i % 4 == 0 else 0.0), reverse=True)
        placed_2k = 0
        for i in jump_cands:
            if placed_2k >= want_2k or rem < 2:
                break
            # Maintain k_prev + k_cur <= 4 on adjacent 16ths (so never 16th-adjacent to 3K or 4K!)
            if (i > 0 and chord_k[i - 1] >= 3) or (i < 15 and chord_k[i + 1] >= 3):
                continue
            chord_k[i] = 2
            rem -= 2
            placed_2k += 1

        # 4) Fill remaining budget with 1K stream/melody slots (respecting adjacent k_prev + k_cur <= 4!)
        singles_cands = [i for i in usable if chord_k[i] == 0]
        singles_cands.sort(key=lambda i: slot_sc[i], reverse=True)
        for i in singles_cands:
            if rem <= 0:
                break
            if (i > 0 and chord_k[i - 1] >= 4) or (i < 15 and chord_k[i + 1] >= 4):
                continue
            chord_k[i] = 1
            rem -= 1

        # 5) If budget still has surplus, gently upgrade safe 1K even slots to 2K (still obeying k_a + k_b <= 4!)
        if rem > 0 and sec != "rest":
            up_cands = [i for i in usable if chord_k[i] == 1 and (i % 2 == 0)]
            up_cands.sort(key=lambda i: slot_sc[i], reverse=True)
            for i in up_cands:
                if rem <= 0:
                    break
                if (i > 0 and chord_k[i - 1] >= 3) or (i < 15 and chord_k[i + 1] >= 3):
                    continue
                chord_k[i] = 2
                rem -= 1

        return chord_k

    for bar in active_bars:
        slots = bar_slots[bar]
        budget = bar_budgets[bar]
        rel_e = bar_rel_rms[bar]
        sec = sections.get(bar, "verse")
        next_is_quad = (bar + 1) in quad_bars
        sec_max_k = 1 if sec == "rest" else (3 if sec == "verse" and max_k == 4 else max_k)

        beat4_hat = max(slots[12][8], slots[13][8], slots[14][8], slots[15][8])
        do_fill = (
            sec in ("build", "chorus")
            and (bar % 4 == 3)
            and (beat4_hat > 0.64)
            and (bar not in quad_bars)
            and all(slots[k][13] for k in range(12, 16))
        )

        # ---- Branch A: 3-tier Phrase Motif (Mirror / Echo-with-turnaround / Escalate) ----
        if (
            bar in motifs
            and bar not in quad_bars
            and motifs[bar][0] in templates
            and templates[motifs[bar][0]]
        ):
            src_b, mirror, role = motifs[bar]
            src_tmpl = templates[src_b]

            working = []
            for slot_i, src_lanes, src_lens in src_tmpl:
                if (do_fill and slot_i >= 12) or (next_is_quad and slot_i == 15):
                    continue
                if not slots[slot_i][13]:
                    continue
                m_lanes = [(3 - l) if mirror else l for l in src_lanes]
                m_lens = list(src_lens)
                # Beat-4 turnaround variation on "echo" (and light tweak on "mirror") prevents verbatim cloning!
                if role == "echo" and slot_i >= 12:
                    m_lanes = [(l + 1) % 4 for l in m_lanes]
                elif role == "escalate" and slot_i in (0, 8) and len(m_lanes) < min(3, sec_max_k):
                    # Escalate strong downbeat on final chorus!
                    extra_l = next((c for c in ((m_lanes[0] + 2) % 4, 0, 1, 2, 3) if c not in m_lanes), None)
                    if extra_l is not None:
                        m_lanes.append(extra_l)
                        m_lens.append(0)
                working.append([slot_i, m_lanes, m_lens])

            # Ensure k_prev + k_cur <= 4 on adjacent 16th slots inside working motif
            w_by_slot = {w[0]: w for w in working}
            for s_i in sorted(w_by_slot):
                if (s_i - 1) in w_by_slot:
                    prev_k = len(w_by_slot[s_i - 1][1])
                    cur_w = w_by_slot[s_i]
                    while len(cur_w[1]) > 1 and prev_k + len(cur_w[1]) > 4:
                        cur_w[1].pop()
                        cur_w[2].pop()

            cur_cnt = sum(len(x[1]) for x in working)
            target_cnt = budget if not do_fill else max(3, budget - 4)
            delta = target_cnt - cur_cnt

            if delta > 2:
                used_slots = {x[0] for x in working}
                extra_cands = []
                for i in range(16):
                    if (do_fill and i >= 12) or (next_is_quad and i == 15) or (not slots[i][13]):
                        continue
                    if style == "dan_alpha" and i in (7, 15):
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
                working.sort(key=lambda x: x[0])
            elif delta < -2:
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
                        working[idx_w][1].pop()
                        working[idx_w][2].pop()
                        delta += 1
                    elif kind == "single":
                        drop_rows.add(idx_w)
                        delta += 1
                working = [w for idx_w, w in enumerate(working) if idx_w not in drop_rows]

            # Lookahead next chord slot in working for b08 LN clearance
            chord_slots_w = [w[0] for w in working if len(w[1]) >= 2]

            bar_tmpl = []
            for slot_i, m_lanes, m_lens in working:
                t = slots[slot_i][1]
                out_lanes = []
                out_lens = []
                for lane, ln_st in zip(m_lanes, m_lens):
                    eff_st = ln_st if (ln_st > 0 and ln_mode != "none" and sus_scores[bar][slot_i] >= ln_thresh * 0.85) else 0
                    if eff_st > 0 and ln_mode == "musical":
                        nxt_c = next((cs for cs in chord_slots_w if cs > slot_i), 16)
                        eff_st = min(eff_st, nxt_c - slot_i)
                        if eff_st < 2 or len(m_lanes) >= 2:
                            eff_st = 0
                    want_ln = eff_st > 0
                    bad_same_ln = want_ln and (last_was_ln[lane] or (t - last_ln_end[lane]) < same_lane_ln_cd)
                    bad_shh = (ln_mode == "musical" and hold_until[lane ^ 1] > t)
                    bad_floor = (t - last_start[lane]) < DAN_FLOOR_MS
                    if t < busy[lane] or bad_same_ln or bad_shh or bad_floor or lane in out_lanes:
                        free = [
                            l for l in range(4)
                            if t >= busy[l]
                            and (t - last_start[l]) >= DAN_FLOOR_MS
                            and l not in out_lanes
                            and (ln_mode != "musical" or hold_until[l ^ 1] <= t)
                        ]
                        if not free:
                            continue
                        free.sort(key=lambda l: (
                            1 if (want_ln and last_was_ln[l]) else 0,
                            1 if (want_ln and (t - last_ln_end[l]) < same_lane_ln_cd) else 0,
                            0 if l == lane else 1,
                            lane_counts[l],
                            -(t - last_start[l]),
                        ))
                        lane = free[0]
                    if want_ln and (last_was_ln[lane] or (t - last_ln_end[lane]) < same_lane_ln_cd or hold_until[lane ^ 1] > t):
                        eff_st = 0
                    tail = calc_tail(bar, slot_i, t, eff_st) if (eff_st > 0 and ln_mode != "none") else t
                    actual_st = eff_st if tail > t else 0
                    notes.append((t, lane, tail))
                    last_start[lane] = t
                    busy[lane] = tail + (LN_RELEASE_GAP_MS if tail > t else 28)
                    last_was_ln[lane] = tail > t
                    if tail > t:
                        hold_until[lane] = tail + 16
                        last_ln_end[lane] = tail
                    lane_counts[lane] += 1
                    out_lanes.append(lane)
                    out_lens.append(actual_st)
                if out_lanes:
                    if len(out_lanes) == 1:
                        prev_lead = out_lanes[0]
                    bar_tmpl.append((slot_i, tuple(out_lanes), tuple(out_lens)))
            templates[bar] = bar_tmpl
            if do_fill:
                emit_fill(bar, next_is_quad)
            continue

        # ---- Branch B: Generate original Dan bar with Accent-First Chord Allocation ----
        chord_k = allocate_dan_chords(bar, sec, rel_e, budget, slots, do_fill, next_is_quad)
        chord_slots_b = [idx for idx in range(16) if chord_k[idx] >= 2]

        bar_tmpl = []
        for i in range(16):
            if do_fill and i >= 12:
                continue
            k = chord_k[i]
            if k <= 0:
                continue
            pos, t, flx, rms, pitch, kick, snare, mel, hat = slots[i][:9]
            free = [
                l for l in range(4)
                if t >= busy[l]
                and (t - last_start[l]) >= DAN_FLOOR_MS
                and (ln_mode != "musical" or hold_until[l ^ 1] <= t)
            ]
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

            # Decide musical LN holds on b08 (dan_alpha): ZERO same-hand hold conflicts!
            hold_cnt = 0
            ln_st = 0
            if ln_mode == "musical" and max_ln_k > 0 and k == 1 and sus_scores[bar][i] >= ln_thresh and sus_steps[bar][i] > 0:
                active_holds = sum(1 for l in range(4) if hold_until[l] > t)
                if active_holds == 0:
                    nxt_c = next((cs for cs in chord_slots_b if cs > i), 16)
                    cand_st = min(sus_steps[bar][i], 4, nxt_c - i)
                    if cand_st >= 2:
                        ln_st = cand_st
                        hold_cnt = 1

            avail_ordered = [l for l in order if l in free]
            # Mild lane-balance tie-break on b08/Dan so all 4 lanes stay ~25% each
            min_lc = min(lane_counts)
            if hold_cnt > 0 and avail_ordered:
                avail_ordered.sort(key=lambda l: (
                    1 if last_was_ln[l] else 0,
                    1 if (t - last_ln_end[l]) < same_lane_ln_cd else 0,
                    max(0, lane_counts[l] - min_lc - 8),
                    order.index(l),
                ))
            elif avail_ordered:
                # For 1K streams, strongly prefer lanes with >= 135ms gap and balanced counts
                avail_ordered.sort(key=lambda l: (
                    1 if (k == 1 and (t - last_start[l]) < 135) else 0,
                    max(0, lane_counts[l] - min_lc - 10),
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
                want_ln = (
                    j < hold_cnt
                    and not last_was_ln[lane]
                    and (t - last_ln_end[lane]) >= same_lane_ln_cd
                    and hold_until[lane ^ 1] <= t
                )
                tail = calc_tail(bar, i, t, ln_st) if want_ln else t
                actual_st = ln_st if tail > t else 0
                notes.append((t, lane, tail))
                last_start[lane] = t
                busy[lane] = tail + (LN_RELEASE_GAP_MS if tail > t else 28)
                last_was_ln[lane] = tail > t
                if tail > t:
                    hold_until[lane] = tail + 16
                    last_ln_end[lane] = tail
                lane_counts[lane] += 1
                out_lanes.append(lane)
                out_lens.append(actual_st)
            if out_lanes:
                bar_tmpl.append((i, tuple(out_lanes), tuple(out_lens)))

        templates[bar] = bar_tmpl
        if do_fill:
            emit_fill(bar, next_is_quad)

    return cleanup_chart(
        notes, beat, cfg["allow_accent_jack"], ln_mode,
        style=style, bpm=track["bpm"], offset=track["offset"], peak_cap=track["peak"],
    )


def build_notes(sid: str, track: dict, duration: float, feat: dict):
    beat = 60000.0 / track["bpm"]
    style = track["style"]
    # Start right at Bar 0 (offset)! RhythmPlayfield already provides 2000ms lead_in_ms before t=0.
    start = float(track["offset"])
    end = duration * 1000.0 - 1100.0
    bars = math.floor((end - start) / (4.0 * beat))
    if bars < 1:
        raise ValueError(f"{sid}: audio too short")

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
            beat_i = i // 4
            sub = i % 4
            if style == "swing":
                # Authentic 8th-note triplet swing (0.00, 0.33, 0.67, 1.00) on BOTH b05 and luna_spar!
                sub_pos = (0.0, 1.0 / 3.0, 2.0 / 3.0, 5.0 / 6.0)[sub]
                pos = beat_i + sub_pos
            else:
                # Pure straight 16th grid (including b07 chordjack -> crisp 182ms straight-8th chordjacks!)
                pos = i / 4.0
            t = apply_adjust(round(start + (bar * 4.0 + pos) * beat), track)
            flx, rms, pitch, kick, snare, mel, hat, bass_b, mel_b, tonal, ch = sample_window(
                feat, t, half_win_ms=half_win
            )
            audible = t >= first_audible_ms - 70.0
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

    cfg = STYLE_CFG[style]
    sections = _classify_sections(active_bars, bar_rel_rms, bar_rel_flux)
    motifs = _detect_bar_motifs(bar_slots, active_bars, sections, style=style)
    sus_scores, sus_steps = _compute_sustain_map(bar_slots, cfg, beat)

    ln_min_sus = float(cfg["ln_min_sus"])
    ln_lo, ln_hi = cfg.get("ln_target", (0.0, float(cfg["ln_max_cap"])))
    ln_floor = 0.14 if cfg["ln_mode"] == "tech" else 0.24
    if cfg["ln_mode"] in ("none", "noodle") or ln_hi <= 0.0:
        ln_thresh = 999.0
    else:
        ln_thresh = ln_min_sus

    target = float(track["nps"])
    scale_mult = 1.0
    notes, jacks = [], 0
    for _it in range(12):
        notes, jacks = _build_notes_pass(
            sid, track, bar_slots, bar_rel_rms, bar_rel_flux,
            active_bars, sections, motifs, sus_scores, sus_steps,
            beat, start, scale_mult, ln_thresh,
        )
        if not notes or notes[-1][0] <= notes[0][0]:
            break
        actual_nps = len(notes) * 1000.0 / (notes[-1][0] - notes[0][0])
        actual_ln = sum(1 for t, _, tail in notes if tail > t) / float(len(notes))

        nps_ok = abs(actual_nps - target) <= 0.35
        if cfg["ln_mode"] in ("none", "noodle"):
            ln_ok = True
        else:
            ln_ok = (ln_lo <= actual_ln <= ln_hi) or (actual_ln < ln_lo and ln_thresh <= ln_floor + 1e-4)

        if nps_ok and ln_ok:
            break

        if not nps_ok:
            scale_mult = max(0.45, min(2.6, scale_mult * (target / max(0.5, actual_nps))))

        if not ln_ok:
            if actual_ln > ln_hi:
                ln_thresh *= min(1.30, 1.0 + max(0.06, (actual_ln - ln_hi) * 2.4))
            elif actual_ln < ln_lo:
                ln_thresh = max(ln_floor, ln_thresh * max(0.72, 1.0 - max(0.08, (ln_lo - actual_ln) * 2.4)))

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
    if sid in ("b01", "b12"):
        notes, jacks = build_over_me_chart(sid, tr, duration)
    else:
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
    cli.add_argument("--only", nargs="+", choices=list(TRACKS) + ["luna_spar"])
    args = cli.parse_args()
    only_set = set(args.only) if args.only else None
    for folder in ("songs/story", "music"):
        (args.out / folder).mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=args.out) as work:
        for sid, tr in TRACKS.items():
            if only_set is None or sid in only_set:
                build(sid, tr, args.raw, args.out, Path(work))
        if only_set is None or "luna_spar" in only_set:
            build("luna_spar", LUNA_SPAR_DEF, args.raw, args.out, Path(work))
        if not only_set:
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
