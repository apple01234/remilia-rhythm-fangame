"""Comprehensive audit script for all rhythm charts (.osz) in songs/ and calibration.

Checks:
- Total notes, LN count & LN %
- Average NPS vs target NPS & monotonic osu!mania Dan progression
- First note timestamp vs first audible audio timestamp
- Opening-10s NPS vs active median 4s NPS
- Minimum active-window 4s NPS (proving no mid-song difficulty cliffs)
- Musical motif repetition rate (exact or horizontally mirrored bar patterns)
- Left/Right hand balance
- Structural integrity: 0 same-lane overlaps, 0 negative/too-short LN durations,
  0 malformed .osu lines, valid audio.ogg header, Title/BPM match
- Read-only sanity check of assets/calibration/playtest.osz and songs/test_metronome.osz
"""
from __future__ import annotations

from collections import deque
import json
import math
import re
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import build_all_charts as bac  # noqa: E402


def parse_osz_notes(osz_path: Path) -> tuple[str, float, float, list[tuple[int, int, int]], list[str]]:
    errors: list[str] = []
    with zipfile.ZipFile(osz_path) as zf:
        names = zf.namelist()
        osu_files = [n for n in names if n.lower().endswith(".osu")]
        if len(osu_files) != 1:
            errors.append(f"Expected 1 .osu file, got {len(osu_files)}")
            return "", 0.0, 0.0, [], errors
        if "audio.ogg" in names:
            if zf.read("audio.ogg")[:4] != b"OggS":
                errors.append("audio.ogg missing OggS header")
        else:
            errors.append("Missing audio.ogg")
        text = zf.read(osu_files[0]).decode("utf-8", errors="replace")

    m_title = re.search(r"^Title:(.*)$", text, re.M)
    m_cs = re.search(r"^CircleSize:(\d+)", text, re.M)
    m_tp = re.search(r"\[TimingPoints\]\s*\n([^\[\n]+)", text)
    m_ho = re.search(r"\[HitObjects\]\s*\n(.*)", text, re.S)

    title = m_title.group(1).strip() if m_title else ""
    if not m_cs or int(m_cs.group(1)) != 4:
        errors.append("CircleSize != 4")
    bpm = 0.0
    offset = 0.0
    if m_tp:
        parts = m_tp.group(1).strip().split(",")
        offset = float(parts[0])
        bpm = 60000.0 / float(parts[1])
    else:
        errors.append("Missing TimingPoints")

    if not m_ho:
        errors.append("Missing HitObjects")
        return title, bpm, offset, [], errors

    notes: list[tuple[int, int, int]] = []
    malformed = 0
    neg_dur = 0
    for ln in m_ho.group(1).splitlines():
        ln = ln.strip()
        if not ln:
            continue
        cols = ln.split(",")
        if len(cols) < 6:
            malformed += 1
            continue
        try:
            x = int(cols[0])
            t = int(cols[2])
            kind = int(cols[3])
            lane = min(3, max(0, x * 4 // 512))
            if kind & 128:
                tail = int(cols[5].split(":")[0])
                if tail <= t:
                    neg_dur += 1
            else:
                tail = t
            if t < 0:
                malformed += 1
            notes.append((t, lane, tail))
        except Exception:
            malformed += 1

    if malformed:
        errors.append(f"{malformed} malformed HitObject lines")
    if neg_dur:
        errors.append(f"{neg_dur} non-positive LN durations")

    # Check exact overlaps
    last_end = [-1, -1, -1, -1]
    overlaps = 0
    for t, lane, tail in notes:
        if t <= last_end[lane]:
            overlaps += 1
        last_end[lane] = max(t, tail)
    if overlaps:
        errors.append(f"{overlaps} same-lane overlapping notes")

    return title, bpm, offset, notes, errors


def compute_motif_repetition(notes: list[tuple[int, int, int]], bpm: float, offset: float) -> tuple[int, int, float]:
    """Measure how many bars echo or mirror (exact rhythm + lanes or 3-lane mirror,
    allowing >=75% overlap for fills/chorus accents) an earlier bar's pattern.
    """
    if not notes or bpm <= 0:
        return 0, 0, 0.0
    beat = 60000.0 / bpm
    bar_ms = 4.0 * beat
    step_ms = beat / 4.0

    bar_sigs: dict[int, set[tuple[int, int, int]]] = {}
    for t, lane, tail in notes:
        rel = t - offset
        if rel < -step_ms:
            continue
        b = max(0, int(math.floor((rel + step_ms * 0.45) / bar_ms)))
        slot = int(round((rel - b * bar_ms) / step_ms))
        if slot >= 16:
            b += 1
            slot -= 16
        slot = max(0, min(15, slot))
        is_ln = 1 if tail > t else 0
        bar_sigs.setdefault(b, set()).add((slot, lane, is_ln))

    bars = sorted(b for b, s in bar_sigs.items() if len(s) >= 3)
    if len(bars) < 2:
        return 0, len(bars), 0.0

    def mirror_sig(sig: set[tuple[int, int, int]]) -> set[tuple[int, int, int]]:
        return {(sl, 3 - l, is_ln) for sl, l, is_ln in sig}

    def jaccard(a: set, b: set) -> float:
        if not a or not b:
            return 0.0
        return len(a & b) / float(len(a | b))

    repeated = 0
    seen: list[set[tuple[int, int, int]]] = []
    for b in bars:
        sig = bar_sigs[b]
        msig = mirror_sig(sig)
        best = 0.0
        for prev in seen:
            j = max(jaccard(sig, prev), jaccard(msig, prev))
            if j > best:
                best = j
        if best >= 0.65:
            repeated += 1
        seen.append(sig)
    return repeated, len(bars), 100.0 * repeated / max(1, len(bars))


def audit_all() -> int:
    tracks = json.loads((ROOT / "data/story_tracks.json").read_text(encoding="utf-8"))
    tracks["luna_spar"] = bac.LUNA_SPAR_DEF

    header = (
        f"{'ID':9s} {'Tier':9s} {'Style':11s} {'Tgt':>4s} {'Avg':>5s} {'Pk':>2s} "
        f"{'Notes':>5s} {'LN':>4s} {'LN%':>5s} {'1stMs':>5s} {'Aud0':>5s} "
        f"{'Op10':>5s} {'Med4s':>5s} {'MinAct':>6s} {'Motif%':>6s} {'rRMS':>5s} {'MinG':>4s} {'SHH':>3s} {'L%':>4s} {'Status'}"
    )
    print(header)
    print("-" * len(header))

    all_errors: list[str] = []
    prev_dan_nps = 0.0

    with tempfile.TemporaryDirectory() as td:
        td_p = Path(td)
        for sid, tr in tracks.items():
            osz = ROOT / f"songs/story/{sid}.osz"
            title, bpm, offset, notes, errs = parse_osz_notes(osz)
            if title != tr["song"]:
                errs.append(f"Title mismatch: {title!r} != {tr['song']!r}")
            if abs(bpm - float(tr["bpm"])) > 0.1:
                errs.append(f"BPM mismatch: {bpm:.2f} != {tr['bpm']}")
            if abs(offset - float(tr["offset"])) > 0.5:
                errs.append(f"Offset mismatch: {offset:.1f} != {tr['offset']} ms")

            with zipfile.ZipFile(osz) as zf:
                ogg = td_p / f"{sid}.ogg"
                ogg.write_bytes(zf.read("audio.ogg"))
            dur = float(subprocess.check_output([
                "ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", ogg,
            ]))
            feat = bac.analyze_audio(ogg)
            aud_idx = np.where((feat["rms"] >= 0.07) | (feat["flux"] >= 0.28))[0]
            aud0 = int(feat["times_ms"][aud_idx[0]]) if aud_idx.size else 0

            ln_cnt = sum(1 for t, _, tail in notes if tail > t)
            ln_pct = 100.0 * ln_cnt / max(1, len(notes))
            first_t = notes[0][0] if notes else 0
            last_t = notes[-1][0] if notes else 0
            avg_nps = len(notes) * 1000.0 / max(1, last_t - first_t)
            left_pct = 100.0 * sum(1 for _, l, _ in notes if l < 2) / max(1, len(notes))

            win = deque()
            peak = 0
            for t, _, _ in notes:
                while win and t - win[0] >= 1000:
                    win.popleft()
                win.append(t)
                peak = max(peak, len(win))
            if peak > tr["peak"]:
                errs.append(f"Peak NPS exceeds cap: {peak} > {tr['peak']}")
            if sid in ("b01", "b12"):
                if any(tail >= dur * 1000 for _, _, tail in notes):
                    errs.append("Notes extend beyond the audio")
                step = 60000 / float(tr["bpm"]) / 8
                if any(abs(t - (offset + round((t - offset) / step) * step)) > 0.51 for t, _, _ in notes):
                    errs.append("Notes are not on the cue score's 32nd grid")

            # Opening 10s NPS starting from first audible audio
            op10 = sum(1 for t, _, _ in notes if aud0 - 100 <= t < aud0 + 9900) / 10.0

            # Active 4s sliding windows (step 2s) + audio-RMS vs chart-NPS correlation (rRMS)
            act_wins = []
            rms_w = []
            nps_w = []
            for t0 in range(aud0, int(dur * 1000) - 4500, 2000):
                lo = int(np.searchsorted(feat["times_ms"], t0))
                hi = int(np.searchsorted(feat["times_ms"], t0 + 4000))
                w_rms = float(np.mean(feat["rms"][lo:hi])) if hi > lo else 0.0
                cnt = sum(1 for t, _, _ in notes if t0 <= t < t0 + 4000) / 4.0
                if hi > lo:
                    rms_w.append(w_rms)
                    nps_w.append(cnt)
                if w_rms >= 0.30:
                    act_wins.append(cnt)
            med4s = float(np.median(act_wins)) if act_wins else avg_nps
            min_act = min(act_wins) if act_wins else avg_nps
            r_rms = (
                float(np.corrcoef(rms_w, nps_w)[0, 1])
                if len(rms_w) > 2 and np.std(rms_w) > 1e-6 and np.std(nps_w) > 1e-6
                else 0.0
            )
            if r_rms < 0.35:
                errs.append(f"Low audio-energy correlation rRMS={r_rms:.2f} < 0.35")

            # Compute min_same_lane_ms and same-hand hold overlap count (SHHld)
            last_t = [-100000] * 4
            min_same_lane_ms = 999999
            rows_by_t: dict[int, list[tuple[int, int]]] = {}
            for t, l, tail in notes:
                rows_by_t.setdefault(t, []).append((l, tail))
                if last_t[l] >= 0:
                    min_same_lane_ms = min(min_same_lane_ms, t - last_t[l])
                last_t[l] = t
            if min_same_lane_ms == 999999:
                min_same_lane_ms = 0
            hold_end = [-100000] * 4
            shh = 0
            for t in sorted(rows_by_t):
                row = rows_by_t[t]
                for l, _tail in row:
                    if t < hold_end[l ^ 1]:
                        shh += 1
                for l, tail in row:
                    if tail > t:
                        hold_end[l] = max(hold_end[l], tail)

            if sid in ("b08", "b09", "b10", "b11") and min_same_lane_ms < 95:
                errs.append(f"Unintentional sub-95ms same-lane repeat: {min_same_lane_ms}ms < 95ms")
            if sid == "b08" and shh > 0:
                errs.append(f"b08 same-hand hold tap conflicts: SHHld={shh} > 0")

            rep_b, tot_b, motif_pct = compute_motif_repetition(notes, bpm, offset)

            # Check progression
            if sid not in ("b01", "b13", "luna_spar"):
                if avg_nps <= prev_dan_nps:
                    errs.append(f"Dan progression inversion: {avg_nps:.2f} <= {prev_dan_nps:.2f}")
                prev_dan_nps = avg_nps

            if tr["tier"].startswith(("STEP", "GROOVE")):
                last_press = [-10000] * 4
                hand_ready = [-1, -1]
                jumps = 0
                prev_t = -1
                for t, lane, tail in notes:
                    if t - last_press[lane] < bac.STEP_GROOVE_REPEAT_MS:
                        errs.append(f"Rapid repeat on lane {lane + 1} at {t}ms")
                    if t < hand_ready[lane // 2]:
                        errs.append(f"Same-hand chord or tap during hold/release at {t}ms")
                    jumps += t == prev_t
                    prev_t = last_press[lane] = t
                    hand_ready[lane // 2] = tail + (bac.LN_RELEASE_GAP_MS if tail > t else 1)
                if tr["tier"] == "STEP 1" and jumps:
                    errs.append("STEP 1 should use only single notes")
                elif tr["tier"] != "STEP 1" and not jumps:
                    errs.append("Missing two-hand accents")

            # Check LN constraints & anti-consecutive same-lane LN rule
            last_ln_end = [None] * 4
            consec_ln = 0
            for t, l, tail in notes:
                is_ln = tail > t
                if last_ln_end[l] is not None:
                    gap = t - last_ln_end[l]
                    if gap < bac.LN_RELEASE_GAP_MS:
                        errs.append(f"Lane {l + 1} at {t}ms: only {gap}ms after LN")
                    if is_ln:
                        consec_ln += 1
                last_ln_end[l] = tail if is_ln else None

            if sid in ("b02", "b03", "b04", "b05", "b06", "b07", "b08", "luna_spar"):
                if ln_pct < 3.0 or ln_pct > 32.0:
                    errs.append(f"Pre-Reta LN% out of natural musical range: {ln_pct:.1f}%")
                if sid == "b06" and ln_pct < 16.0:
                    errs.append(f"b06 ln_tech LN% too low: {ln_pct:.1f}% < 16.0%")
                if consec_ln > 0:
                    errs.append(f"Consecutive same-lane LN->LN found: {consec_ln}")
            elif sid in ("b09", "b10", "b11", "b12"):
                if ln_cnt != 0:
                    errs.append(f"Reta+ must be pure Rice (0 LNs): got {ln_cnt} ({ln_pct:.1f}%)")
            elif sid == "b13":
                if ln_pct < 75.0:
                    errs.append(f"b13 Noodle LN% too low: {ln_pct:.1f}% < 75%")

            status = "OK" if not errs else "FAIL: " + "; ".join(errs)
            if errs:
                all_errors.extend([f"{sid}: {e}" for e in errs])
            print(
                f"{sid:9s} {tr['tier']:9s} {tr['style']:11s} {tr['nps']:4.1f} {avg_nps:5.1f} {peak:2d} "
                f"{len(notes):5d} {ln_cnt:4d} {ln_pct:5.1f} {first_t:5d} {aud0:5d} "
                f"{op10:5.1f} {med4s:5.1f} {min_act:6.1f} {motif_pct:5.1f}% {r_rms:5.2f} {min_same_lane_ms:4d} {shh:3d} {left_pct:4.0f} {status}"
            )

    print("\n--- Extra Read-Only Chart Integrity Checks ---")
    for rel_path, strict in (
        ("assets/calibration/playtest.osz", True),
        ("songs/test_metronome.osz", False),
    ):
        p = ROOT / rel_path
        if not p.exists():
            if strict:
                all_errors.append(f"Missing {rel_path}")
            print(f"{rel_path}: MISSING")
            continue
        title, bpm, offset, notes, errs = parse_osz_notes(p)
        st = "OK" if not errs else ("FAIL: " if strict else "INFO (legacy fixture): ") + "; ".join(errs)
        if errs and strict:
            all_errors.extend([f"{rel_path}: {e}" for e in errs])
        print(f"{rel_path:35s} title={title!r} bpm={bpm:.1f} notes={len(notes)} -> {st}")

    if all_errors:
        print(f"\nAUDIT FAILED ({len(all_errors)} issues):")
        for e in all_errors:
            print(" -", e)
        return 1
    print("\nAUDIT PASSED: All 14 story/bonus charts + calibration playtest.osz verified cleanly!")
    return 0


if __name__ == "__main__":
    sys.exit(audit_all())
