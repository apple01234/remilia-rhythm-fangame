"""Show to the Remilia 고품질 아케이드 효과음(SFX) 16종 생성기.

numpy와 표준 라이브러리(wave)만으로 레이어드 FM·하모닉 합성, 피치 엔벨로프,
서브베이스 펀치, 소프트 리미팅을 적용한 44.1kHz 16-bit 모노 WAV를 생성한다.
사용법: python3 tools/gen_sfx.py
"""
from __future__ import annotations

import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "sfx"
SR = 44100


def _t(dur: float) -> np.ndarray:
    return np.linspace(0.0, dur, max(1, int(SR * dur)), endpoint=False)


def _env(n: int, attack: float = 0.002, release: float = 0.015) -> np.ndarray:
    e = np.ones(n, dtype=np.float64)
    a = min(n, max(1, int(SR * attack)))
    r = min(n, max(1, int(SR * release)))
    e[:a] = np.linspace(0.0, 1.0, a) ** 0.7
    e[-r:] *= np.linspace(1.0, 0.0, r) ** 1.4
    return e


def _fm_bell(freq: float, dur: float, mod_ratio: float = 2.0, mod_index: float = 1.8,
             decay: float = 14.0, attack: float = 0.002) -> np.ndarray:
    t = _t(dur)
    mod_env = np.exp(-decay * 1.4 * t)
    mod = mod_index * mod_env * np.sin(2.0 * np.pi * freq * mod_ratio * t)
    sig = np.sin(2.0 * np.pi * freq * t + mod)
    sig += 0.25 * np.sin(2.0 * np.pi * freq * 2.0 * t) * np.exp(-decay * 1.8 * t)
    return sig * np.exp(-decay * t) * _env(len(t), attack=attack, release=min(0.02, dur * 0.3))


def _arcade_lead(freq: float, dur: float, decay: float = 10.0, detune: float = 0.004) -> np.ndarray:
    t = _t(dur)
    p1 = (freq * (1.0 - detune)) * t
    p2 = (freq * (1.0 + detune)) * t
    sq1 = np.where((p1 % 1.0) < 0.25, 1.0, -1.0)
    sq2 = np.where((p2 % 1.0) < 0.30, 1.0, -1.0)
    tri = 4.0 * np.abs((freq * 0.5 * t) % 1.0 - 0.5) - 1.0
    sig = 0.42 * sq1 + 0.38 * sq2 + 0.30 * tri
    # 부드러운 고역 완화 (3-tap lowpass)
    sig = np.convolve(sig, [0.25, 0.5, 0.25], mode="same")
    return sig * np.exp(-decay * t) * _env(len(t), attack=0.002, release=min(0.025, dur * 0.3))


def _sweep(f0: float, f1: float, dur: float, decay: float = 12.0, exp_curve: bool = True) -> np.ndarray:
    t = _t(dur)
    if exp_curve and f0 > 0 and f1 > 0:
        freqs = f0 * ((f1 / f0) ** (t / max(dur, 1e-6)))
    else:
        freqs = np.linspace(f0, f1, len(t))
    phase = 2.0 * np.pi * np.cumsum(freqs) / SR
    sig = np.sin(phase) + 0.3 * np.sin(2.0 * phase)
    return sig * np.exp(-decay * t) * _env(len(t), attack=0.001, release=min(0.018, dur * 0.35))


def _lowpass(x: np.ndarray, width: int) -> np.ndarray:
    if width <= 1:
        return x
    k = np.ones(width, dtype=np.float64) / width
    return np.convolve(x, k, mode="same")


def _place(buf: np.ndarray, sig: np.ndarray, start_sec: float, gain: float = 1.0) -> None:
    i0 = int(round(start_sec * SR))
    i1 = min(len(buf), i0 + len(sig))
    if i0 < len(buf) and i1 > i0:
        buf[i0:i1] += sig[: i1 - i0] * gain


def _soft_limit_save(path: Path, samples: np.ndarray, peak: float = 0.86) -> None:
    # DC 오프셋 제거 + 부드러운 tanh 새추레이션으로 펀치감 확보
    samples = samples - np.mean(samples)
    m = float(np.max(np.abs(samples)))
    if m > 1e-9:
        samples = np.tanh(samples / m * 1.35) / np.tanh(1.35) * peak
    pcm = np.clip(samples * 32767.0, -32768, 32767).astype(np.int16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def build_all() -> dict[str, np.ndarray]:
    rng = np.random.default_rng(2026)

    # 1. cursor: 유리처럼 맑고 빠른 아케이드 커서 틱
    cursor = (
        0.65 * _fm_bell(1318.5, 0.042, mod_ratio=2.5, mod_index=1.2, decay=52.0, attack=0.001)
        + 0.35 * _sweep(2200.0, 1100.0, 0.025, decay=90.0)[: int(SR * 0.042)]
        if False else np.zeros(int(SR * 0.048))
    )
    _place(cursor, _fm_bell(1318.5, 0.045, mod_ratio=2.0, mod_index=1.1, decay=50.0, attack=0.001), 0.0, 0.75)
    _place(cursor, _sweep(2400.0, 1300.0, 0.018, decay=110.0), 0.0, 0.30)

    # 2. confirm: 일본 아케이드 캐비닛 스타일 2단 화음 결정음
    confirm = np.zeros(int(SR * 0.22))
    _place(confirm, _fm_bell(783.99, 0.09, mod_ratio=2.0, mod_index=1.4, decay=24.0), 0.0, 0.70)
    _place(confirm, _fm_bell(1174.66, 0.16, mod_ratio=2.0, mod_index=1.6, decay=14.0), 0.048, 0.85)
    _place(confirm, _fm_bell(1567.98, 0.17, mod_ratio=3.0, mod_index=0.8, decay=16.0), 0.048, 0.35)

    # 3. cancel: 부드럽게 떨어지는 2음 취소음
    cancel = np.zeros(int(SR * 0.17))
    _place(cancel, _fm_bell(523.25, 0.07, mod_ratio=1.5, mod_index=0.9, decay=28.0), 0.0, 0.65)
    _place(cancel, _fm_bell(349.23, 0.12, mod_ratio=1.5, mod_index=0.7, decay=20.0), 0.045, 0.75)

    # 4. dialogue_blip: 귀가 편한 따뜻한 포먼트풍 대사 타자음
    t_b = _t(0.036)
    blip_core = (
        0.65 * np.sin(2.0 * np.pi * 520.0 * t_b)
        + 0.25 * np.sin(2.0 * np.pi * 1040.0 * t_b)
        + 0.10 * np.sin(2.0 * np.pi * 1560.0 * t_b)
    )
    dialogue_blip = blip_core * np.exp(-65.0 * t_b) * _env(len(t_b), attack=0.002, release=0.012)

    # 5. chest: 반짝이는 메이저9 보물상자 팡파르
    chest = np.zeros(int(SR * 0.56))
    for i, f in enumerate([523.25, 659.25, 783.99, 987.77, 1174.66]):
        _place(chest, _fm_bell(f, 0.22 if i == 4 else 0.11, mod_ratio=2.0, mod_index=1.7, decay=10.0 if i == 4 else 18.0), i * 0.068, 0.65)
    _place(chest, _fm_bell(1567.98, 0.28, mod_ratio=3.0, mod_index=1.0, decay=9.0), 0.272, 0.45)

    # 6. puzzle_ok: 맑은 크리스탈 3화음 차임
    puzzle_ok = np.zeros(int(SR * 0.40))
    for i, f in enumerate([659.25, 987.77, 1318.51]):
        _place(puzzle_ok, _fm_bell(f, 0.24, mod_ratio=2.0, mod_index=1.3, decay=12.0), i * 0.065, 0.75)

    # 7. door: 저역 스텝 펀치 + 필터드 우쉬
    door = np.zeros(int(SR * 0.18))
    _place(door, _sweep(200.0, 68.0, 0.13, decay=18.0), 0.0, 0.85)
    t_d = _t(0.16)
    whoosh = _lowpass(rng.uniform(-1.0, 1.0, len(t_d)), 20) * np.exp(-16.0 * t_d) * _env(len(t_d), 0.01, 0.05)
    _place(door, whoosh, 0.015, 0.45)

    # 8. hit_perfect: 리듬게임용 초선명 아케이드 탬버린·클릭 펀치 (40ms)
    hit_perfect = np.zeros(int(SR * 0.042))
    t_hp = _t(0.042)
    snap = rng.uniform(-1.0, 1.0, len(t_hp)) * np.exp(-160.0 * t_hp)
    # 하이패스 효과로 고역 어택만 살림
    snap = snap - _lowpass(snap, 5)
    _place(hit_perfect, _sweep(2400.0, 980.0, 0.028, decay=85.0), 0.0, 0.65)
    _place(hit_perfect, _fm_bell(3135.96, 0.040, mod_ratio=1.5, mod_index=1.0, decay=90.0, attack=0.0005), 0.0, 0.40)
    _place(hit_perfect, snap, 0.0, 0.55)

    # 9. hit_great: 살짝 따뜻한 림샷/우드블록 계열 타격 (40ms)
    hit_great = np.zeros(int(SR * 0.042))
    t_hg = _t(0.042)
    click = rng.uniform(-1.0, 1.0, len(t_hg)) * np.exp(-150.0 * t_hg)
    _place(hit_great, _sweep(1350.0, 620.0, 0.032, decay=75.0), 0.0, 0.75)
    _place(hit_great, _lowpass(click, 4), 0.0, 0.32)

    # 10. hit_miss: 귀에 거슬리지 않는 짧은 로우 펀치 버즈 (105ms)
    hit_miss = np.zeros(int(SR * 0.105))
    _place(hit_miss, _sweep(155.0, 62.0, 0.10, decay=24.0), 0.0, 0.85)
    _place(hit_miss, _arcade_lead(110.0, 0.085, decay=26.0, detune=0.015), 0.0, 0.35)

    # 11. rush_up: 에너지가 치솟는 슈퍼소우·FM 스윕 + 반짝임
    rush_up = np.zeros(int(SR * 0.30))
    _place(rush_up, _sweep(330.0, 1760.0, 0.24, decay=6.5), 0.0, 0.55)
    for i, f in enumerate([659.25, 880.0, 1318.51, 1760.0]):
        _place(rush_up, _arcade_lead(f, 0.12, decay=13.0), i * 0.045, 0.45)

    # 12. battle_win: 화려한 아케이드 클리어 팡파르 + 3화음 여운
    battle_win = np.zeros(int(SR * 0.92))
    melody = [(523.25, 0.0), (659.25, 0.09), (783.99, 0.18), (1046.5, 0.27), (987.77, 0.40), (1046.5, 0.50)]
    for f, st in melody:
        dur = 0.40 if st >= 0.50 else 0.13
        _place(battle_win, _arcade_lead(f, dur, decay=6.5 if st >= 0.50 else 13.0), st, 0.55)
        _place(battle_win, _fm_bell(f * 2.0, dur, mod_ratio=2.0, mod_index=1.2, decay=9.0), st, 0.25)
    # 마지막 코드 보강 (C5 + E5 + G5 + C6)
    for f in [523.25, 659.25, 783.99, 1046.5]:
        _place(battle_win, _fm_bell(f, 0.40, mod_ratio=2.0, mod_index=1.0, decay=6.0), 0.50, 0.28)

    # 13. battle_lose: 여운 있는 하강 마이너7 폭사 징글
    battle_lose = np.zeros(int(SR * 0.74))
    for i, f in enumerate([392.0, 369.99, 349.23, 293.66]):
        dur = 0.34 if i == 3 else 0.15
        _place(battle_lose, _arcade_lead(f, dur, decay=6.0 if i == 3 else 11.0, detune=0.008), i * 0.13, 0.55)
        _place(battle_lose, _fm_bell(f * 0.5, dur, mod_ratio=1.5, mod_index=0.8, decay=7.0), i * 0.13, 0.35)

    # 14. damage: 차에 부딪히거나 적에게 맞았을 때의 묵직한 충돌음
    damage = np.zeros(int(SR * 0.26))
    t_dm = _t(0.18)
    crunch = _lowpass(rng.uniform(-1.0, 1.0, len(t_dm)), 9) * np.exp(-26.0 * t_dm)
    _place(damage, _sweep(260.0, 48.0, 0.24, decay=13.0), 0.0, 0.95)
    _place(damage, crunch, 0.0, 0.70)

    # 15. push: 바위가 바닥을 끄는 짧은 마찰음
    push = np.zeros(int(SR * 0.17))
    t_ps = _t(0.16)
    scrape = _lowpass(rng.uniform(-1.0, 1.0, len(t_ps)), 26) * (0.6 + 0.4 * np.sin(2.0 * np.pi * 34.0 * t_ps))
    _place(push, scrape * _env(len(t_ps), 0.012, 0.07), 0.0, 0.85)
    _place(push, _sweep(120.0, 58.0, 0.12, decay=16.0), 0.0, 0.45)

    # 16. finish_blow: 마지막 일격. 짧은 타격 뒤에 저역이 길게 떨어진다
    finish_blow = np.zeros(int(SR * 0.62))
    t_fb = _t(0.30)
    blast = rng.uniform(-1.0, 1.0, len(t_fb)) * np.exp(-15.0 * t_fb)
    _place(finish_blow, _sweep(1900.0, 320.0, 0.05, decay=40.0), 0.0, 0.60)
    _place(finish_blow, _sweep(320.0, 36.0, 0.58, decay=5.5), 0.0, 1.0)
    _place(finish_blow, _lowpass(blast, 6), 0.004, 0.65)

    return {
        "cursor": cursor,
        "confirm": confirm,
        "cancel": cancel,
        "dialogue_blip": dialogue_blip,
        "chest": chest,
        "puzzle_ok": puzzle_ok,
        "door": door,
        "hit_perfect": hit_perfect,
        "hit_great": hit_great,
        "hit_miss": hit_miss,
        "rush_up": rush_up,
        "battle_win": battle_win,
        "battle_lose": battle_lose,
        "damage": damage,
        "push": push,
        "finish_blow": finish_blow,
    }


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, data in build_all().items():
        path = OUT_DIR / f"{name}.wav"
        _soft_limit_save(path, data)
        dur_ms = int(round(len(data) / SR * 1000))
        print(f"OK  {path.relative_to(ROOT)}  ({dur_ms} ms, {path.stat().st_size} B)")


if __name__ == "__main__":
    main()
