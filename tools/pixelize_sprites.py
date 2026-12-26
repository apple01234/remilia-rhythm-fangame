"""모든 비-Live2D 캐릭터 스프라이트·초상화·전투 스프라이트를 선명한 픽셀아트(도트)로 통일한다.

원본 보존 (절대 덮어쓰지 않음):
  - assets/sprites/: remilia, lion, postman, trainee, villager, watcher, wrecker, prop_chest, prop_sign (이미 선명한 픽셀아트)
  - assets/portraits/: remilia*, lion*, cub, luna* 및 이미 <=64색 픽셀아트인 초상화
  - assets/battle_sprites/: lion*, remilia* 및 이미 <=64색 픽셀아트인 전투 스프라이트

처리 대상:
  - 색상 수가 96색을 초과하거나 반투명 알파(soft alpha)가 남아있는 부드러운 AI 일러스트/축소 이미지들만
    하드 알파(0/255) + 경계 선명화 + 디더링 없는 플랫 팔레트 양자화로 진정한 픽셀아트로 정제한다.

사용법:
  python3 tools/pixelize_sprites.py
"""
from __future__ import annotations

from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance

ROOT = Path(__file__).resolve().parent.parent
SPRITES_DIR = ROOT / "assets" / "sprites"
PORTRAITS_DIR = ROOT / "assets" / "portraits"
BATTLE_SPRITES_DIR = ROOT / "assets" / "battle_sprites"
PLAYER_ANIM_DIR = ROOT / "assets" / "player_anim"

PRESERVE_SPRITES = {
    "remilia", "lion", "postman", "trainee", "villager", "watcher", "wrecker",
    "prop_chest", "prop_sign",
}
PRESERVE_PORTRAITS = {
    "remilia", "remilia_alt", "remilia_chibi",
    "lion", "lion_alt", "cub",
    "luna", "luna_alt",
}
PRESERVE_BATTLE_SPRITES = {
    "remilia", "remilia_alt", "remilia_prologue",
    "lion", "lion_alt",
    "luna", "luna_alt",
}


def count_colors_and_soft_alpha(im: Image.Image) -> tuple[int, int]:
    arr = np.asarray(im.convert("RGBA"))
    a = arr[..., 3]
    fg = a >= 128
    soft_a = int(np.count_nonzero((a > 0) & (a < 255)))
    if not np.any(fg):
        return 0, soft_a
    n_colors = int(len(np.unique(arr[fg, :3].reshape(-1, 3), axis=0)))
    return n_colors, soft_a


def remove_dark_corner_bg(im: Image.Image, lum_thresh: float = 118.0) -> Image.Image:
    """어두운 단색/실내 배경을 코너에서 flood-fill로 제거해 투명 초상화로 만든다."""
    arr = np.asarray(im.convert("RGBA")).copy()
    h, w = arr.shape[:2]
    lum = 0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]
    # 상단 좌/우 코너와 상단 가장자리에서 어두운 배경 픽셀만 시드
    visited = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for sx in range(w):
        if lum[0, sx] < lum_thresh:
            visited[0, sx] = True
            q.append((sx, 0))
    for sy in range(int(h * 0.72)):
        for sx in (0, w - 1):
            if not visited[sy, sx] and lum[sy, sx] < lum_thresh:
                visited[sy, sx] = True
                q.append((sx, sy))
    while q:
        x, y = q.popleft()
        arr[y, x] = [0, 0, 0, 0]
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny, nx]:
                if lum[ny, nx] < lum_thresh:
                    visited[ny, nx] = True
                    q.append((nx, ny))
    # Keep only the main character connected component (removes floating background lanterns/specks)
    fg = arr[..., 3] > 0
    seen = np.zeros((h, w), dtype=bool)
    best_comp: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            if fg[y, x] and not seen[y, x]:
                comp: list[tuple[int, int]] = []
                cq: deque[tuple[int, int]] = deque([(x, y)])
                seen[y, x] = True
                while cq:
                    cx, cy = cq.popleft()
                    comp.append((cx, cy))
                    for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                        if 0 <= nx < w and 0 <= ny < h and fg[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            cq.append((nx, ny))
                if len(comp) > len(best_comp):
                    best_comp = comp
    keep = np.zeros((h, w), dtype=bool)
    for cx, cy in best_comp:
        keep[cy, cx] = True
    arr[~keep] = [0, 0, 0, 0]
    return Image.fromarray(arr, mode="RGBA")


def crisp_pixelize_image(
    im: Image.Image,
    colors: int = 28,
    sharpness: float = 1.45,
    contrast: float = 1.12,
    alpha_thresh: int = 128,
) -> Image.Image:
    """부드러운 안티앨리어싱 이미지를 선명한 하드 알파 + 플랫 도트 팔레트로 변환한다."""
    rgba = im.convert("RGBA")
    arr = np.asarray(rgba)
    a = arr[..., 3]
    mask = a >= alpha_thresh
    if not np.any(mask):
        return rgba

    # RGB만 선명화 (투명 경계 색 번짐 방지를 위해 배경을 중앙값 색으로 채움)
    med = np.median(arr[mask, :3], axis=0).astype(np.uint8)
    rgb = arr[..., :3].copy()
    rgb[~mask] = med

    rgb_im = Image.fromarray(rgb, mode="RGB")
    if sharpness != 1.0:
        rgb_im = ImageEnhance.Sharpness(rgb_im).enhance(sharpness)
    if contrast != 1.0:
        rgb_im = ImageEnhance.Contrast(rgb_im).enhance(contrast)

    # 디더링 없는 MEDIANCUT 팔레트 스냅 (도트 특유의 깔끔한 플랫 컬러 블록)
    quant_rgb = rgb_im.quantize(
        colors=colors,
        method=Image.Quantize.MEDIANCUT,
        dither=Image.Dither.NONE,
    ).convert("RGB")

    out = np.zeros((arr.shape[0], arr.shape[1], 4), dtype=np.uint8)
    out[..., :3] = np.asarray(quant_rgb)
    out[mask, 3] = 255
    out[~mask] = 0
    return Image.fromarray(out, mode="RGBA")


def process_dir(
    directory: Path,
    preserve: set[str],
    colors: int,
    sharpness: float,
    contrast: float,
    color_limit: int = 96,
    clean_bg_stems: set[str] | None = None,
) -> int:
    changed = 0
    for p in sorted(directory.glob("*.png")):
        if p.stem in preserve:
            continue
        im = Image.open(p).convert("RGBA")
        n_colors, soft_a = count_colors_and_soft_alpha(im)
        if n_colors <= color_limit and soft_a == 0:
            continue
        if clean_bg_stems and p.stem in clean_bg_stems:
            im = remove_dark_corner_bg(im, lum_thresh=118.0)
        out = crisp_pixelize_image(im, colors=colors, sharpness=sharpness, contrast=contrast)
        out.save(p, "PNG", optimize=True)
        new_c, new_sa = count_colors_and_soft_alpha(out)
        print(f"PIXELIZED {p.relative_to(ROOT)} ({im.size[0]}x{im.size[1]}): {n_colors}c/{soft_a}sa -> {new_c}c/{new_sa}sa")
        changed += 1
    return changed


def main() -> None:
    sp_n = process_dir(SPRITES_DIR, PRESERVE_SPRITES, colors=30, sharpness=1.45, contrast=1.12)
    pt_n = process_dir(
        PORTRAITS_DIR,
        PRESERVE_PORTRAITS,
        colors=28,
        sharpness=1.55,
        contrast=1.14,
        clean_bg_stems={"noodle_master"},
    )
    bs_n = process_dir(BATTLE_SPRITES_DIR, PRESERVE_BATTLE_SPRITES, colors=40, sharpness=1.35, contrast=1.10)
    pa_n = process_dir(PLAYER_ANIM_DIR, set(), colors=28, sharpness=1.20, contrast=1.05, color_limit=64)
    print(f"DONE pixelized sprites={sp_n} portraits={pt_n} battle_sprites={bs_n} player_anim={pa_n}")


if __name__ == "__main__":
    main()
