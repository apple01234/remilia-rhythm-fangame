"""Map the Over Me stem/arrangement cues to two distinct 4K tap charts."""
from collections import deque
import json
from pathlib import Path


SCORES = Path(__file__).parent / "scores"
LAYERS = ("kick", "snare", "hat", "riff", "voc", "arp", "lead", "stab", "bass", "crash")
WEIGHTS = (1.10, 0.95, 0.44, 1.06, 1.15, 0.92, 1.05, 0.76, 0.64, 1.05)
PROLOGUE_BUDGET = {"intro": 54, "shout": 54, "drop": 58, "verse": 53, "pre": 58,
                   "chorus": 62, "solo": 62, "outro": 55}
FINALE_BUDGET = {"intro": 22, "build": 27, "drop": 27, "verse": 24, "pre": 26,
                 "chorus": 27, "solo": 29, "break": 21, "final": 30, "outro": 28}


def _row_sizes(cues, budget, prologue, opening_swell=False):
    """Choose accent rows first, then spend the density budget on layers."""
    candidates = []
    for i, cue in enumerate(cues):
        kick, snare, hat, riff, voc, arp, lead, stab, bass, crash = cue
        strongest = max(cue)
        if not strongest and (not prologue or i % 4 or opening_swell):
            continue  # do not chart echoes or silence as if they had fresh attacks
        if opening_swell and i % 2 and strongest < 2:
            continue
        if not prologue and i % 2 and max(snare, kick, riff, voc) < 5:
            continue  # 32nds are for fills or quick source phrases, not constant padding
        musical = sum(x * w for x, w in zip(cue, WEIGHTS))
        accent = max(kick, snare, voc, lead, crash)
        score = musical + 0.9 * strongest + (5 if i % 8 == 0 else 2 if i % 4 == 0 else 0)
        if i % 2:
            score -= 5 if prologue else 7
        if prologue:
            size = 3 if i % 2 == 0 else 2
        else:
            size = 3 if i % 2 == 0 and accent >= 5 else (2 if i % 2 == 0 else 1)
        if opening_swell:
            size = 2 if strongest >= 2 else 1
        elif i % 8 == 0 and (crash or (prologue and i == 0 and accent >= 7)):
            size = 4
        for k in range(1, size + 1):
            # Favor a real attack over thickening a weak row, and reward the vocal
            # or drum accent rather than making each 16th the same size.
            value = score + (24 if k == 1 else 0) - (k - 1) * 10
            if k > 1:
                value += accent * 1.25 - (7 if i % 2 else 0)
            candidates.append((value, -k, i))
    sizes = [0] * 32
    for _, _, i in sorted(candidates, reverse=True)[:budget]:
        sizes[i] += 1
    return sizes


def build_over_me_chart(sid, track, duration):
    score = json.loads((SCORES / f"{sid}.json").read_text(encoding="utf-8"))
    if (score["bpm"], score["offset"]) != (track["bpm"], track["offset"]):
        raise ValueError(f"{sid}: tempo and offset must match the cue score")

    prologue = sid == "b01"
    budget_by_section = PROLOGUE_BUDGET if prologue else FINALE_BUDGET
    step = 60000.0 / track["bpm"] / 8
    tap_limit = int(track["peak"])
    last = [-1000] * 4
    counts = [0] * 4
    window = deque()
    notes = []
    last_pitch = 0
    last_lanes = set()
    lead_lane = 1

    for b, row in enumerate(score["bars"]):
        streams = [row.get(name, "0" * 32) for name in LAYERS]
        cues = [tuple(int(v) for v in vals) for vals in zip(*streams, strict=True)]
        budget = budget_by_section[row["sec"]]
        opening_swell = prologue and b == 0
        if opening_swell:
            budget = 14  # first audible sweep, then the full quarter-note kick
        sizes = _row_sizes(cues, budget, prologue, opening_swell)
        for i, (cue, k) in enumerate(zip(cues, sizes)):
            if not k:
                continue
            t = round(track["offset"] + (b * 32 + i) * step)
            if t >= duration * 1000:
                raise ValueError(f"{sid}: cue at {t}ms falls outside the audio")
            while window and t - window[0] >= 1000:
                window.popleft()
            k = min(k, tap_limit - len(window))
            if not k:
                continue
            kick, snare, _, riff, voc, arp, lead, _, _, crash = cue
            pitch = row["pitch"][i] if max(riff, voc, arp, lead) >= 4 else 0
            turn = (pitch > last_pitch) - (pitch < last_pitch) if pitch and last_pitch else 0
            # Mirror calls every four bars. Runs follow the contour when the
            # lead moves; kicks and snares answer from the opposite hand.
            mirror = (b // 4) % 2
            if turn:
                preferred = (lead_lane + turn) % 4
            elif kick >= 6 or crash:
                preferred = 3 if mirror else 0
            elif snare >= 5:
                preferred = 1 if mirror else 2
            else:
                contour = (0, 2, 1, 3) if not mirror else (3, 1, 2, 0)
                preferred = contour[(i // 2 + b % 4) % 4]

            order = sorted(range(4), key=lambda lane: (
                t - last[lane] < (step * (1.5 if prologue else 1.9)),
                lane != preferred,
                lane // 2 == preferred // 2 and lane != preferred,
                lane in last_lanes,
                counts[lane],
            ))
            lanes = sorted(order[:k])
            for lane in lanes:
                notes.append((t, lane, t))
                last[lane] = t
                counts[lane] += 1
                window.append(t)
            if pitch:
                last_pitch = pitch
            lead_lane = order[0]
            last_lanes = set(lanes)
    return notes, 0
