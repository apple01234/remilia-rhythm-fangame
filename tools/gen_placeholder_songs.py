"""스토리 전투 12판의 임시 곡과 4키 채보를 만든다: songs/story/bNN.osz
곡은 신스로 만든 자리표시용이다. Suno 곡이 나오면 osu! 에디터로 채보를 만들어 같은 이름의 osz로 바꾼다.
필요한 것: numpy, ffmpeg. 사용법: python3 tools/gen_placeholder_songs.py
"""
import io, math, os, random, subprocess, tempfile, wave, zipfile
import numpy as np

RATE = 44100
OUT = "songs/story"

# id, 제목, BPM, 근음(MIDI), 길이(초), 난이도(1~9)
SONGS = [
    ("b01", "Black Box (Prologue)", 150, 50, 50, 9),
    ("b02", "출근길 피아노", 120, 57, 70, 1),
    ("b03", "First Match", 140, 52, 80, 2),
    ("b04", "Black Box", 150, 50, 85, 3),
    ("b05", "Lion's Circus", 136, 55, 85, 3),
    ("b06", "Silver Lake (가제)", 145, 53, 90, 4),
    ("b07", "Golden Market (가제)", 165, 56, 90, 5),
    ("b08", "Sunday Arena", 160, 54, 95, 5),
    ("b09", "Cold Brew", 174, 51, 100, 6),
    ("b10", "Roulette Fever", 180, 58, 100, 7),
    ("b11", "Crimson Rank", 190, 49, 105, 8),
    ("b12", "레엄령 ~Scarlet Decree~", 200, 50, 120, 9),
]

# 난이도별: 8분음 확률, 16분 확률, 동시치기 확률, 롱노트 확률
# 동시치기와 밀도는 osu!mania로 옮긴 DJMAX 4B 채보 통계를 참고했다 (곡과 채보는 쓰지 않음).
# 9단계(최종전)는 쉬운 SC 수준: 초당 약 12노트, 동시치기 비율 약 0.4
LEVELS = {1: (0.0, 0.0, 0.0, 0.06), 2: (0.25, 0.0, 0.05, 0.08), 3: (0.45, 0.0, 0.1, 0.1),
          4: (0.6, 0.04, 0.16, 0.1), 5: (0.7, 0.08, 0.22, 0.1), 6: (0.8, 0.12, 0.28, 0.1),
          7: (0.85, 0.18, 0.42, 0.1), 8: (0.88, 0.3, 0.6, 0.1), 9: (0.95, 0.45, 0.8, 0.08)}
PROG = [0, 8, 3, 10]  # 단조 i - VI - III - VII (근음에서 반음 거리)


def midi_hz(m): return 440.0 * 2 ** ((m - 69) / 12)


def env(n, attack=0.005, decay=0.2):
    t = np.arange(n) / RATE
    return np.minimum(1, t / attack) * np.exp(-t / decay)


def add(buf, start, sig):
    i = int(start * RATE)
    if i >= len(buf): return
    sig = sig[: len(buf) - i]
    buf[i:i + len(sig)] += sig


def kick():
    n = int(0.25 * RATE); t = np.arange(n) / RATE
    f = 50 + 110 * np.exp(-t * 30)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 12) * 0.9


def snare(rng):
    n = int(0.18 * RATE)
    return (rng.uniform(-1, 1, n) * 0.5 + np.sin(2 * np.pi * 190 * np.arange(n) / RATE) * 0.3) * env(n, 0.001, 0.06)


def hat(rng):
    n = int(0.05 * RATE)
    s = rng.uniform(-1, 1, n)
    s = np.diff(s, prepend=0)
    return s * env(n, 0.001, 0.015) * 0.25


def tone(m, dur, kind="saw", vol=0.2, decay=0.3):
    n = int(dur * RATE); t = np.arange(n) / RATE; f = midi_hz(m)
    if kind == "saw":
        s = 2 * (t * f % 1) - 1
    elif kind == "square":
        s = np.sign(np.sin(2 * np.pi * f * t))
    else:
        s = np.sin(2 * np.pi * f * t) + 0.3 * np.sin(4 * np.pi * f * t)
    return s * env(n, 0.005, decay) * vol


def render(bpm, root, length, rng):
    beat = 60.0 / bpm
    buf = np.zeros(int(length * RATE) + RATE)
    k = kick(); bars = int(length / (beat * 4))
    for bar in range(bars):
        chord = root + PROG[bar % 4]
        t0 = bar * 4 * beat
        for b in range(4):
            add(buf, t0 + b * beat, k)
            if b % 2 == 1: add(buf, t0 + b * beat, snare(rng))
            for h in range(2): add(buf, t0 + (b + h * 0.5) * beat, hat(rng))
            add(buf, t0 + b * beat, tone(chord - 12, beat * 0.9, "square", 0.12, 0.25))
            add(buf, t0 + (b + 0.5) * beat, tone(chord - 5, beat * 0.4, "square", 0.08, 0.12))
        if bar >= 1:
            # 리드 아르페지오: 화음 구성음을 16분음으로
            notes = [chord + 12, chord + 15, chord + 19, chord + 24]
            for s in range(16):
                m = notes[(s * 3 + bar) % 4] if bar % 8 < 6 else notes[s % 2] + 2
                add(buf, t0 + s * beat / 4, tone(m, beat / 4, "saw", 0.07, 0.08))
        add(buf, t0, tone(chord + 12, beat * 4, "sine", 0.06, 1.5))
    buf /= max(1e-6, np.max(np.abs(buf))) / 0.85
    return buf[: int(length * RATE)]


def chart(bpm, length, level, rng):
    """[(시간ms, 레인, 끝ms)] 반환. 첫 두 마디는 비운다."""
    e8, e16, chord_p, ln_p = LEVELS[level]
    beat = 60000.0 / bpm
    notes = []
    busy_until = [0.0] * 4
    last_lane = -1
    total_beats = int(length * 1000 / beat) - 4
    def free_lanes(t):
        return [l for l in range(4) if busy_until[l] <= t]
    def place(t, count, allow_ln=True):
        nonlocal last_lane
        lanes = free_lanes(t)
        rng.shuffle(lanes)
        if level >= 5 and last_lane in lanes and len(lanes) > 1:
            lanes.remove(last_lane)  # 빠른 곡에서 같은 레인 연타 줄이기
        for lane in lanes[:count]:
            end = t
            if allow_ln and rng.random() < ln_p:
                end = t + beat * rng.choice([1, 1.5, 2])
            notes.append((t, lane, end))
            busy_until[lane] = (end if end > t else t) + beat * 0.25
            last_lane = lane
    for b in range(8, total_beats):
        t = b * beat
        section = (b // 32) % 4  # 0,1 = 절, 2 = 후렴, 3 = 쉬는 구간
        dens = {0: 0.8, 1: 0.9, 2: 1.0, 3: 0.55}[section]
        if b % 4 == 0 and rng.random() < chord_p * 2 * dens:
            place(t, 2)
        elif rng.random() < (0.97 if level > 1 else 0.85) * (dens if section == 3 else 1):
            place(t, 2 if rng.random() < chord_p * dens else 1)
        if rng.random() < e8 * dens:
            place(t + beat / 2, 2 if rng.random() < chord_p * 0.5 else 1, allow_ln=False)
            if rng.random() < e16 * dens * 2:
                place(t + beat * 0.75, 1, allow_ln=False)
        if rng.random() < e16 * dens:
            place(t + beat * 0.25, 1, allow_ln=False)
    notes.sort()
    return [(round(t), l, round(e)) for t, l, e in notes]


def osu_text(title, bpm, notes):
    lines = ["osu file format v14", "", "[General]", "AudioFilename: audio.ogg", "AudioLeadIn: 0", "Mode: 3", "",
             "[Metadata]", "Title:" + title.encode("ascii", "replace").decode(), "TitleUnicode:" + title,
             "Artist:Placeholder", "ArtistUnicode:임시 곡 (Suno 곡으로 바꿀 예정)", "Creator:remilia-fangame",
             "Version:Story", "", "[Difficulty]", "CircleSize:4", "OverallDifficulty:5", "", "[TimingPoints]",
             "0,%.6f,4,2,0,50,1,0" % (60000.0 / bpm), "", "[HitObjects]"]
    for t, lane, end in notes:
        x = int(512 * lane / 4 + 64)
        if end > t:
            lines.append("%d,192,%d,128,0,%d:0:0:0:0:" % (x, t, end))
        else:
            lines.append("%d,192,%d,1,0,0:0:0:0:" % (x, t))
    return "\n".join(lines) + "\n"


def main():
    os.makedirs(OUT, exist_ok=True)
    for sid, title, bpm, root, length, level in SONGS:
        rng = random.Random(sid)
        nrng = np.random.default_rng(int(sid[1:]))
        audio = render(bpm, root, length, nrng)
        with tempfile.TemporaryDirectory() as tmp:
            wav = os.path.join(tmp, "a.wav"); ogg = os.path.join(tmp, "a.ogg")
            with wave.open(wav, "wb") as w:
                w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
                w.writeframes((audio * 32767).astype("<i2").tobytes())
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "2", ogg], check=True)
            notes = chart(bpm, length, level, rng)
            with zipfile.ZipFile(os.path.join(OUT, sid + ".osz"), "w", zipfile.ZIP_DEFLATED) as z:
                z.write(ogg, "audio.ogg")
                z.writestr("%s [Story].osu" % sid, osu_text(title, bpm, notes))
        print(sid, title, bpm, "notes", len(notes), "LN", sum(1 for n in notes if n[2] > n[0]))


main()
