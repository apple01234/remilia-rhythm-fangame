"""타격, 미스, 워프 이펙트 스프라이트 생성기 (48x48 도트).

chest_burst, ice_sparkle, interact_ring, step_dust는 원본 그림이라 건드리지 않는다.
사용법: python3 tools/gen_vfx.py && python3 tools/build_atlases.py
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "vfx"
SIZE = 48
Y, X = np.mgrid[0:SIZE, 0:SIZE] - (SIZE - 1) / 2.0
R = np.hypot(X, Y)
A = np.arctan2(Y, X)


def _ray(angle: float, start: float, end: float, width: float) -> np.ndarray:
    """가운데가 굵고 양 끝이 뾰족한 빛살. 1에 가까울수록 심지"""
    along = X * np.cos(angle) + Y * np.sin(angle)
    across = np.abs(-X * np.sin(angle) + Y * np.cos(angle))
    t = (along - start) / (end - start)
    half = width * np.minimum(1.0, 5.0 * t) * (1.0 - t)
    inside = (t > 0) & (t < 1) & (half > 0)
    return np.where(inside, np.clip(1.0 - across / np.maximum(half, 1e-6), 0.0, 1.0), 0.0)


def _paint(heat: np.ndarray, palette: list[str]) -> np.ndarray:
    """밝기(0~1)를 어두운 색부터 밝은 색까지의 팔레트로 칠한다. 0이면 투명"""
    colors = np.array([[int(c[i:i + 2], 16) for i in (1, 3, 5)] for c in palette])
    level = np.clip((heat * len(palette)).astype(int), 0, len(palette) - 1)
    out = np.zeros((SIZE, SIZE, 4), dtype=np.uint8)
    out[..., :3] = colors[level]
    out[..., 3] = np.where(heat > 0.02, 255, 0)
    return out


def _max(*layers: np.ndarray) -> np.ndarray:
    return np.maximum.reduce(layers)


def hit_perfect() -> np.ndarray:
    long_rays = [_ray(k * np.pi / 2, 3, 24, 4.6) for k in range(4)]
    diagonal = [_ray(k * np.pi / 2 + np.pi / 4, 3, 19, 3.6) for k in range(4)]
    shards = [_ray(k * np.pi / 4 + np.pi / 8, 13, 22, 1.5) * 0.5 for k in range(8)]
    core = np.clip(1.25 - R / 9.0, 0.0, 1.0)
    return _paint(_max(core, *long_rays, *diagonal, *shards),
                  ["#8f1f35", "#d9384a", "#ff6370", "#ffb05c", "#ffe08a", "#fffdf0"])


def hit_great() -> np.ndarray:
    rays = [_ray(k * np.pi / 2 + np.pi / 4, 3, 20, 3.8) for k in range(4)]
    shards = [_ray(k * np.pi / 2, 9, 17, 1.6) * 0.6 for k in range(4)]
    core = np.clip(1.15 - R / 7.5, 0.0, 1.0)
    return _paint(_max(core, *rays, *shards), ["#8a4b16", "#d98a2b", "#ffcf76", "#ffeab0", "#fffdf0"])


def hit_miss() -> np.ndarray:
    # 가운데가 비고 어긋난 X. 맞은 이펙트와 색뿐 아니라 모양으로도 구분된다
    arms = [_ray(k * np.pi / 2 + np.pi / 4 + (0.12 if k % 2 else -0.12), 5, 21, 3.4) for k in range(4)]
    chips = [_ray(a, 14, 19, 1.5) * 0.5 for a in (0.2, 1.75, 3.3, 4.6)]
    return _paint(_max(*arms, *chips), ["#2f2840", "#574b70", "#8a7fa3", "#b8adc8"])


def portal_warp() -> np.ndarray:
    swirl = 0.5 + 0.5 * np.cos(3.0 * A - R * 0.62)
    band = np.clip(1.0 - np.abs(R - 14.0) / 9.0, 0.0, 1.0)
    heat = np.where(swirl > 0.42, swirl * band, 0.0)
    core = np.clip(0.9 - R / 6.0, 0.0, 1.0)
    return _paint(_max(heat, core), ["#4a1030", "#8f1f4d", "#d9386f", "#ff7fa0", "#ffe3ea"])


def main() -> None:
    for make in (hit_perfect, hit_great, hit_miss, portal_warp):
        path = OUT_DIR / f"{make.__name__}.png"
        Image.fromarray(make(), "RGBA").save(path)
        print(f"OK  {path.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
