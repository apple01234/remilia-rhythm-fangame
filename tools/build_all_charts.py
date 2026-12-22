"""Build 4K story archives and field music. Python 3.10+, ffprobe and ffmpeg."""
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

ROOT = Path(__file__).resolve().parents[1]
TRACKS = json.loads((ROOT / "data/story_tracks.json").read_text(encoding="utf-8"))
FIELD = "title town mine highway lake market snow cave tower castle showtime".split()
AUDIO = (".ogg", ".wav", ".mp3", ".flac", ".m4a", ".mp4")
# Chord sizes on a sixteenth grid. Phrase accents, bursts and LN take priority.
PATTERNS = {
    "stairs":     "21212121",
    "jumpstream": "21212121",
    "denim":      "32211221",
    "swing":      "22112212",
    "ln_tech":    "21222122",
    "chordjack":  "32312121",
    "handstream": "31213121",
    "inverse":    "32212222",
    "roll":       "31213222",
    "delta":      "31223222",
    "epsilon":    "42323231",
}


def phrase(style, bar, target, rng):
    """Return (position in beats, chord size) pairs for one bar."""
    if style == "overjoy":
        # 64th-note rolls, alternating double trills, then a wall of quad jacks.
        if bar % 8 == 7:
            return [(i / 8, 4) for i in range(32)]
        if bar % 4 == 1:
            return [(i / 16, 2 if i % 8 == 0 else 1) for i in range(64)]
        return [(i / 8, 2) for i in range(32)]

    rows = [(i / 4, int(PATTERNS[style][i % 8])) for i in range(16)]
    if style == "swing":
        # Alternate straight jacks with swung pairs.
        if bar % 2:
            rows = [(t + (1 / 12 if i % 2 else 0), k) for i, (t, k) in enumerate(rows)]
    if bar % 4 == 3:
        if style in ("ln_tech", "handstream"):
            rows[12:] = [(3 + i / 6, 1) for i in range(6)]
        elif style in ("stairs", "roll", "delta", "epsilon"):
            rows[12:] = [(3 + i / 8, 1) for i in range(8)]

    # Distribute the extra heads across the phrase instead of stacking them at the end.
    diff = target - sum(k for _, k in rows)
    step = 1 if diff > 0 else -1
    order = list(range(len(rows)))
    rng.shuffle(order)
    order.sort(key=lambda i: rows[i][0] % 1 != 0 if step > 0 else rows[i][0] % 1 == 0)
    for i in order * 3:
        if not diff:
            break
        t, k = rows[i]
        if 1 <= k + step <= (4 if style in ("delta", "epsilon") else 3):
            rows[i] = t, k + step
            diff -= step
    return rows


def build_notes(sid, track, duration):
    rng = random.Random(sid)
    beat = 60000 / track["bpm"]
    style = track["style"]
    start = track["offset"] + beat * 4
    end = duration * 1000 - 1800
    bars = math.floor((end - start) / (4 * beat))
    if bars < 1:
        raise ValueError(f"{sid}: audio too short")
    notes = []
    busy = [-1000] * 4
    last = []
    for bar in range(bars):
        # Eight-bar phrases, with a denser final chorus.
        lift = (bar / max(1, bars - 1) - .5) * 3
        delta = [-2, 0, -1, 1, -1, 0, 0, 3][bar % 8]
        nps = min(track["peak"], track["nps"] + lift + delta)
        # Inverse holds occupy two lanes. Move those accents to the next measure.
        if style == "epsilon" and bar % 4 != 2:
            nps += 1.05
        count = math.floor(nps * beat * 4 / 1000 + rng.random())
        mirror = rng.choice([0, 3])
        rotation = rng.randrange(4)
        for i, (pos, k) in enumerate(phrase(style, bar, count, rng)):
            t = round(start + (bar * 4 + pos) * beat)
            # Small phase changes measured in the supplied recordings.
            for begin, stop, shift in track.get("adjust_ms", []):
                if begin <= t < stop:
                    t += shift
                    break
            free = [l for l in range(4) if t >= busy[l]]
            stairs = (i + rotation) % 4
            if style == "denim":
                order = [0, 2, 1, 3] if i % 2 == 0 else [1, 3, 0, 2]
            elif style in ("chordjack", "swing", "epsilon") and bar % 3 == 1:
                order = [0, 2, 3, 1] if i % 4 < 2 else [1, 3, 0, 2]
            elif style in ("stairs", "ln_tech", "roll", "delta", "overjoy"):
                if style == "stairs" and pos >= 3 and bar % 4 == 3:
                    stairs = i % 2
                order = [(stairs + d) % 4 for d in (0, 2, 1, 3)]
            else:
                order = rng.sample(range(4), 4)
                if style == "jumpstream" and i in (5, 13):
                    order.remove(last[0] ^ mirror)
                    order.insert(0, last[0] ^ mirror)
                else:
                    order.sort(key=lambda l: (l ^ mirror) in last)
            lanes = [l ^ mirror for l in order if (l ^ mirror) in free][:k]
            hold = 0
            if pos.is_integer() and bar % 4 == 2:
                if style in ("inverse", "epsilon"):
                    hold = 2
                elif style in ("swing", "ln_tech", "overjoy"):
                    hold = 1
            for j, lane in enumerate(lanes):
                tail = t
                if j < hold:
                    tail += round(beat * (.875 if hold == 2 else .75))
                notes.append((t, lane, tail))
                busy[lane] = tail + (12 if style == "overjoy" else 25)
            last = lanes
    return sorted(notes)


def osu_text(sid, tr, notes):
    tier = tr["tier"]
    if sid == "b01":
        tier = "Overjoy " + tier
    elif sid == "b07":
        tier = "SC 15+ / 10th"
    elif sid >= "b08":
        tier += " Dan"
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
        # A distributed project can rebuild the maps without separate master files.
        with zipfile.ZipFile(path) as z:
            ogg.write_bytes(z.read("audio.ogg"))
    duration = float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries",
                     "format=duration", "-of", "csv=p=0", ogg]))
    notes = build_notes(sid, tr, duration)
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
    avg = len(notes) * 1000 / (notes[-1][0] - notes[0][0])
    print(f"{sid} {tr['song']} [{tr['tier']}] {len(notes)} notes, {avg:.1f} NPS, peak {peak}")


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
