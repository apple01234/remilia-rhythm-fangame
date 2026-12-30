"""Build optional 4K free-play archives from local source files and track_features frames.
Usage: python tools/free_tracks.py MP3_DIRECTORY FEATURE_DIRECTORY OUTPUT_DIRECTORY
For each input, first decode to mono 16 kHz PCM with ffmpeg -i song.mp3 -ar 16000
-ac 1 -f s16le song.pcm, then run the compiled C++ tool: track_features song.pcm song.bin
"""
from bisect import bisect_left, insort
from collections import defaultdict
from pathlib import Path
import json
import sys
import zipfile
import numpy as np

# File stem, beat rate, base melody density, Normal phrase budget (NPS), motif.
SET = [
    ("Before_the_Rush", 120, 1.9, 7, "01232103"),
    ("Perfect_Clear", 124, 2.1, 7.4, "02131203"),
    ("The_Jester_s_High_Wire_Act", 134, 2.4, 8, "03213021"),
    ("Pacific_High_Tide", 142, 2.6, 8.4, "01321320"),
    ("Bone_Chapel_Waltz", 150, 2.7, 8.6, "023310"),
    ("Midnight_in_the_Nave", 150, 2.9, 9, "03210123"),
    ("Where_the_Light_Bends", 150, 3.0, 9.2, "02132310"),
    ("Midnight_Intercept", 150, 3.3, 9.55, "03120321"),
    ("The_Archway_s_Final_Toll", 150, 3.4, 10.2, "02130312"),
    ("Velocity_Breach", 150, 3.6, 10.4, "12031230"),
    ("Requiem_of_the_Iron_Spire", 150, 3.8, 10.8, "31202103"),
    ("The_Monarch’s_Last_Stance", 150, 4.0, 11.2, "31201302"),
    ("Midnight_Horizon", 160, 4.1, 11.4, "03213012"),
    ("Podium_Finish", 164, 4.3, 11.8, "10231302"),
    ("Under_A_Frozen_Sky", 175, 4.6, 12.6, "21301203"),
    ("Last_Token_Standing", 180, 4.9, 13, "12032103"),
    ("The_Crimson_Prelude", 180, 5.1, 13.4, "01320231"),
    ("The_Baroque_Siege", 210, 5.5, 14.2, "31201320"),
]


def select(peaks, strength, window, count, gap):
    """Choose local accents by phrase, leaving space for rests and breathing."""
    result = []
    for start in range(0, len(strength), window):
        part = peaks[(peaks >= start) & (peaks < start + window)]
        if not len(part):
            continue
        intensity = np.clip(strength[part].mean() / 1.35, .54, 1.15)
        chosen = []
        for t in part[np.argsort(-strength[part])]:
            if result and t-result[-1] < gap:
                continue
            if all(abs(t-u) >= gap for u in chosen):
                chosen.append(int(t))
            if len(chosen) >= round(count * intensity):
                break
        result.extend(sorted(chosen))
    return np.array(result)


def arrange_normal(notes, strength, energy, beat, pulse, phrase, motif, target):
    """Keep the melody and its holds. Add subdivisions and split-hand accents."""
    chords = defaultdict(list)
    lanes = [[] for _ in range(4)]
    for t, lane, end in notes:
        chords[t].append(lane)
        lanes[lane].append((t, end))
    first, last = notes[0][0], notes[-1][0]
    loud = energy.mean(axis=1)
    reference = np.quantile(loud, .7)
    gap = max(13, round(pulse * .19))
    # Follow the recorded attack near each sixteenth, including small tempo drift.
    ticks = np.arange(np.ceil(beat[first]*4), beat[last]*4) / 4
    grid = np.rint((ticks-beat[0])*pulse).astype(int)
    radius = max(2, round(pulse*.045))
    candidates = defaultdict(list)
    for i, t in enumerate(grid):
        u = int(t-radius + np.argmax(strength[t-radius:t+radius+1]))
        if first < u < last and strength[u] > .12 and loud[u] > reference*.06:
            candidates[u//phrase].append((u, i))

    def add(u, pos):
        # Check both neighbours since fills are inserted in accent order.
        preferred = int(motif[pos % len(motif)])
        if u//phrase % 4 == 2:
            preferred = 3-preferred
        choices = []
        for k, seq in enumerate(lanes):
            if any(k//2 == other//2 for other in chords.get(u, ())):
                continue
            j = bisect_left(seq, (u,))
            prev = seq[j-1][1] if j else -1000
            nxt = seq[j][0] if j < len(seq) else last+1000
            if min(u-prev, nxt-u) < 32:
                continue
            sibling = lanes[k^1]
            a = bisect_left(sibling, (u,))
            if a and sibling[a-1][1] > sibling[a-1][0] and sibling[a-1][1]+24 > u:
                continue
            choices.append((abs(k-preferred) + .02*len(seq) - min(100, u-prev)*.012, k))
        if not choices:
            return False
        lane = min(choices)[1]
        insort(lanes[lane], (u, u))
        chords[u].append(lane)
        notes.append((u, lane, u))
        return True

    for section, fills in candidates.items():
        start, stop = section*phrase, (section+1)*phrase
        scale = np.clip(loud[start:stop].mean()/reference, .5, 1.12)
        budget = round(target * (min(stop,last)-max(first,start))/200 * scale)
        times = sorted(t for t in chords if start-gap <= t < stop+gap)
        count = sum(len(chords[t]) for t in times if start <= t < stop)
        single_goal = round(budget * (.9 if target < 8 else .82))
        for u, i in sorted(fills, key=lambda p: -strength[p[0]]):
            if count >= single_goal:
                break
            if all(abs(u-v) >= gap for v in times) and add(u, i):
                times.append(u)
                count += 1
        jumps = [t for t in chords if start-pulse <= t < stop+pulse and len(chords[t]) == 2]
        for u in sorted(times, key=lambda v: -strength[v]):
            if count >= budget:
                break
            if not start <= u < stop or u in (first, last) or strength[u] < .5:
                continue
            if all(abs(u-v) >= pulse*.48 for v in jumps) and add(u, round(beat[u]*4)+2):
                jumps.append(u)
                count += 1
    return sorted(notes)


def score(features, bpm, density, target, motif):
    flux, energy = np.hsplit(features, 2)
    norm = flux / (np.quantile(flux, .94, axis=0) + .0001)
    onset = .55*norm.max(axis=1) + .45*norm.mean(axis=1)
    pulse = 12000 / bpm
    beats = 12 if len(motif) == 6 else 16
    phrase = round(pulse * beats)
    # Estimate beat phase from repeated attacks. Keep actual peak times for swing.
    t = np.arange(len(onset))
    phase = np.angle(np.dot(onset, np.exp(2j*np.pi*t/pulse))) / (2*np.pi) % 1
    beat = t/pulse - phase
    weight = 1 + sum(a*np.exp(-((beat*n-np.rint(beat*n))/(.055*n))**2)
                     for a,n in ((.45,1),(.25,2),(.15,4)))
    strength = onset * weight
    peaks = np.where((t > 100) & (t < len(t)-45) & (onset > .47) &
                     (onset >= np.roll(onset, 1)) & (onset > np.roll(onset, -1)))[0]
    main = select(peaks, strength, phrase, density*phrase/200, max(16, round(66/density)))
    light = set(select(main, strength*np.sqrt(weight), phrase, min(2.25, density*.46)*phrase/200, 55))
    light.update([main[0],main[-1]])
    # Avoid a short interval into the common ending.
    light.difference_update(t for t in list(light) if 0 < main[-1]-t < 50 or 0 < t-main[0] < 50)
    notes, easy = [], []
    free = [-100]*4
    last = -1
    cutoff = np.quantile(strength[main], .91 if density < 3 else .84)
    sustained = np.quantile(energy, .58, axis=0)
    for i,u in enumerate(main):
        section = u//phrase
        if i == 0 or u-main[i-1] > pulse*2:
            pos = 0
        preferred = int(motif[pos % len(motif)])
        if section % 4 == 2:
            preferred = 3-preferred
        pos += 1
        band = int(norm[u].argmax())
        # Keep the accents and the melodic contour, with no same-lane overlaps.
        choices = [k for k in range(4) if free[k] <= u]
        lane = min(choices, key=lambda k: (k == last)*2 + abs(k-preferred)*.65 +
                   abs(k-band*.6)*.38 + (last//2 == k//2)*.35)
        tail = u
        next_u = main[i+1] if i+1<len(main) else len(t)-10
        stop = min(next_u-27, u+round(1.75*pulse))
        if stop-u >= 62 and 0 < band < 5:
            # A release needs continuous energy in the attacked band.
            e = energy[u+6:stop,band]
            if np.quantile(e,.2) > sustained[band]*.67 and e.mean() > sustained[band]*1.1:
                tail = stop
        notes.append((u,lane,tail))
        free[lane] = tail + 31
        if u in light:
            easy.append((u,lane,tail))
        if strength[u] >= cutoff and density >= 2.6 and tail == u and u > 350:
            other = [k for k in choices if k//2 != lane//2 and k != last]
            if other and i and u-main[i-1] >= 25 and next_u-u >= 25:
                k = min(other, key=lambda j: free[j])
                notes.append((u,k,u))
                free[k] = u + 31
        last = lane
    normal = arrange_normal(notes, strength, energy, beat, pulse, phrase, motif, target)
    return round(phase*pulse*5), normal, easy


def chart(name, bpm, offset, level, notes):
    data = f"""osu file format v14

[General]
AudioFilename: audio.mp3
Mode: 3

[Metadata]
Title:{name}
Artist:Local
Creator:Show to the Remilia
Version:{level}

[Difficulty]
CircleSize:4
OverallDifficulty:7

[TimingPoints]
{offset},{60000/bpm:.9f},4,1,0,100,1,0

[HitObjects]
"""
    for start, lane, end in notes:
        obj = f"128,0,{end*5}:0:0:0:0:" if end>start else "1,0,0:0:0:0:"
        data += f"{lane*128+64},192,{start*5},{obj}\n"
    return data.encode()


def build(src, cache, dest):
    dest.mkdir(parents=True, exist_ok=True)
    for index, (stem,bpm,density,target,motif) in enumerate(SET,1):
        features = np.fromfile(cache/(stem+".bin"),np.float32).reshape(-1,12)
        title = stem.replace("_s_", "’s ").replace("_"," ")
        audio = next(src.rglob(stem+".mp3"))
        offset, main, light = score(features,bpm,density,target,motif)
        path = dest/f"free_{index:02}.osz"
        with zipfile.ZipFile(path.with_suffix(".tmp"),"w") as z:
            z.write(audio,"audio.mp3")
            z.writestr("track.json", json.dumps({"duration_ms":len(features)*5}))
            for version,notes in (("Normal",main),("Light",light)):
                z.writestr(version+".osu",chart(title,bpm,offset,version,notes))
        path.with_suffix(".tmp").replace(path)
        print(index,title, len(main),len(light),sum(c>a for a,b,c in main),
              "tail",round((len(features)-main[-1][2])/200,2))


if __name__ == "__main__":
    build(*map(Path,sys.argv[1:]))
