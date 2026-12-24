"""사용자 제공 공식 사돌이 고정 + Downloads 캐릭터(34장)·배경(16장) 정제·포즈/장면 배치 스크립트.

사용법: python tools/import_user_art.py
원본 보존:
  - assets/portraits/lion.png, lion_alt.png (공식 사돌이 원본 — 절대 덮어쓰지 않음)
  - assets/portraits/cub.png (아기 사자 원본 — 절대 덮어쓰지 않음)
"""
from __future__ import annotations

from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
CHAR_DIR = Path(r"c:\Users\user\Downloads\character")
BG_DIR = Path(r"c:\Users\user\Downloads\background")

ASSETS = ROOT / "assets"
PORTRAITS = ASSETS / "portraits"
BATTLE_SPRITES = ASSETS / "battle_sprites"
BATTLE_BG = ASSETS / "battle_bg"
UI_DIR = ASSETS / "ui"


def char_path(num: int) -> Path:
    return CHAR_DIR / f"character ({num}).png"


def bg_path(num: int) -> Path:
    return BG_DIR / f"backgroud ({num}).png"


def color_dist(a: tuple[int, int, int], b: tuple[int, int, int]) -> int:
    return max(abs(a[0] - b[0]), abs(a[1] - b[1]), abs(a[2] - b[2]))


def flood_remove_bg(
    im: Image.Image,
    tol: int = 34,
    extra_seeds: list[tuple[int, int]] | None = None,
    trim_frame: int = 0,
    mask_bottom_frac: float = 0.0,
) -> Image.Image:
    """네 코너(+추가 시드)에서 유사 단색 배경만 flood-fill로 투명화한다. 캐릭터 내부 색상은 보존."""
    im = im.convert("RGBA")
    w, h = im.size
    if trim_frame > 0:
        im = im.crop((trim_frame, trim_frame, w - trim_frame, h - trim_frame))
        w, h = im.size
    if mask_bottom_frac > 0.0:
        cut_y = int(h * (1.0 - mask_bottom_frac))
        px = im.load()
        for y in range(cut_y, h):
            for x in range(w):
                r, g, b, _ = px[x, y]
                px[x, y] = (r, g, b, 0)
        h_eff = cut_y
    else:
        h_eff = h

    px = im.load()
    seeds = [(0, 0), (w - 1, 0), (0, h_eff - 1), (w - 1, h_eff - 1)]
    # 가장자리 중간 샘플도 시드로 추가 (테두리 색이 균일한 경우 안전하게 제거)
    seeds += [(w // 2, 0), (w // 2, h_eff - 1), (0, h_eff // 2), (w - 1, h_eff // 2)]
    if extra_seeds:
        seeds.extend(extra_seeds)

    visited = [[False] * w for _ in range(h_eff)]
    q: deque[tuple[int, int, tuple[int, int, int]]] = deque()
    for sx, sy in seeds:
        sx = max(0, min(w - 1, sx))
        sy = max(0, min(h_eff - 1, sy))
        if not visited[sy][sx]:
            r, g, b, a = px[sx, sy]
            if a > 0:
                visited[sy][sx] = True
                q.append((sx, sy, (r, g, b)))

    while q:
        x, y, ref = q.popleft()
        r, g, b, _ = px[x, y]
        px[x, y] = (r, g, b, 0)
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h_eff and not visited[ny][nx]:
                nr, ng, nb, na = px[nx, ny]
                if na > 0 and color_dist((nr, ng, nb), ref) <= tol:
                    visited[ny][nx] = True
                    q.append((nx, ny, ref))

    # 하드 알파 정리
    for y in range(im.size[1]):
        for x in range(w):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255 if a >= 128 else 0)
    return im


def fit_square_canvas(im: Image.Image, size: int, pad_ratio: float = 0.04, n_colors: int = 48) -> Image.Image:
    bbox = im.getbbox()
    if bbox is None:
        return Image.new("RGBA", (size, size), (0, 0, 0, 0))
    crop = im.crop(bbox)
    cw, ch = crop.size
    inner = max(8, int(round(size * (1.0 - pad_ratio * 2.0))))
    scale = min(inner / cw, inner / ch)
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = crop.resize((nw, nh), Image.Resampling.NEAREST)

    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ox = (size - nw) // 2
    oy = size - nh - int(round(size * pad_ratio))
    canvas.paste(resized, (ox, max(0, oy)), resized)
    return quantize_hard_alpha(canvas, n_colors)


def quantize_hard_alpha(im: Image.Image, n_colors: int = 48) -> Image.Image:
    alpha = im.split()[3]
    rgb = im.convert("RGB").quantize(
        colors=n_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE
    ).convert("RGBA")
    px = rgb.load()
    apx = alpha.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            if apx[x, y] < 128:
                px[x, y] = (0, 0, 0, 0)
            else:
                r, g, b, _ = px[x, y]
                px[x, y] = (r, g, b, 255)
    return rgb


def make_portrait_from_cutout(
    im: Image.Image,
    out_size: int,
    crop_box_frac: tuple[float, float, float, float] | None = None,
    n_colors: int = 48,
) -> Image.Image:
    bbox = im.getbbox()
    if bbox is None:
        return Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    char_crop = im.crop(bbox)
    cw, ch = char_crop.size
    if crop_box_frac is not None:
        l, t, r, b = crop_box_frac
        sub = char_crop.crop((int(cw * l), int(ch * t), int(cw * r), int(ch * b)))
    else:
        # 기본: 상단 52% 정사각 상반신/얼굴 크롭
        side = max(1, min(cw, int(ch * 0.52)))
        cx = cw // 2
        x0 = max(0, cx - side // 2)
        x1 = min(cw, x0 + side)
        if x1 - x0 < side:
            x0 = max(0, x1 - side)
        sub = char_crop.crop((x0, 0, x1, min(ch, side)))
    sb = sub.getbbox()
    if sb:
        sub = sub.crop(sb)
    sw, sh = sub.size
    side_max = max(sw, sh)
    sq = Image.new("RGBA", (side_max, side_max), (0, 0, 0, 0))
    sq.paste(sub, ((side_max - sw) // 2, (side_max - sh) // 2), sub)
    out = sq.resize((out_size, out_size), Image.Resampling.NEAREST)
    return quantize_hard_alpha(out, n_colors)


def build_official_lion_battle_sprites() -> None:
    """공식 사돌이 초상화(lion.png, lion_alt.png)를 128x128 픽셀 프레임 전투 스프라이트로 고정 생성."""
    for stem in ("lion", "lion_alt"):
        src = PORTRAITS / f"{stem}.png"
        if not src.exists():
            print(f"SKIP missing official portrait: {src}")
            continue
        im = Image.open(src).convert("RGBA").resize((108, 108), Image.Resampling.NEAREST)
        canvas = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        d = ImageDraw.Draw(canvas)
        # 완전 대칭 2px 픽셀 배지 프레임 (크림슨 외곽 + 골드 내곽 + 그림자)
        d.rectangle((10, 10, 121, 121), fill=(11, 8, 18, 255))
        d.rectangle((6, 6, 117, 117), fill=(217, 56, 74, 255))  # CRIMSON
        d.rectangle((8, 8, 115, 115), fill=(255, 207, 118, 255))  # GOLD
        im = Image.open(src).convert("RGBA").resize((104, 104), Image.Resampling.NEAREST)
        canvas.paste(im, (10, 10), im)
        out = BATTLE_SPRITES / f"{stem}.png"
        canvas.save(out)
        print(f"OK official {out.relative_to(ROOT)} ({canvas.size})")


def process_characters() -> None:
    # (num, tol, trim_frame, mask_bottom_frac, extra_seeds, battle_out, portrait_out, portrait_size, portrait_crop)
    # extra_seeds: 원형 배경 등 코너와 단절된 내부 단색 영역 제거용
    jobs = [
        # player (#1 기본, #2 얼터)
        (1, 34, 0, 0.0, [], "player.png", "player.png", 64, (0.08, 0.0, 0.92, 0.56)),
        (2, 34, 0, 0.0, [(256, 120)], None, "player_alt.png", 64, (0.14, 0.0, 0.86, 0.54)),
        # luna (#3 기본 전투, #4 기본 초상화+얼터 전투, #5 얼터 초상화)
        (3, 32, 0, 0.12, [], "luna.png", None, 128, None),
        (4, 32, 0, 0.12, [], "luna_alt.png", "luna.png", 128, (0.08, 0.0, 0.92, 0.50)),
        (5, 32, 0, 0.12, [], None, "luna_alt.png", 128, (0.14, 0.0, 0.86, 0.44)),
        # remilia (#8 프롤로그, #10 최종전, #12 2페이즈, #11 기본 초상화, #13 얼터 초상화, #14 치비)
        (8, 30, 8, 0.10, [], "remilia_prologue.png", None, 128, None),
        (10, 30, 10, 0.10, [], "remilia.png", None, 128, None),
        (12, 30, 8, 0.12, [], "remilia_alt.png", None, 128, None),
        (11, 30, 0, 0.12, [], None, "remilia.png", 128, (0.16, 0.0, 0.84, 0.42)),
        (13, 30, 0, 0.12, [], None, "remilia_alt.png", 128, (0.16, 0.0, 0.84, 0.44)),
        (14, 30, 0, 0.12, [], None, "remilia_chibi.png", 128, (0.06, 0.0, 0.94, 0.62)),
        # trainee (#16 기본, #15 얼터)
        (16, 36, 0, 0.0, [], "trainee.png", "trainee.png", 64, (0.18, 0.0, 0.86, 0.46)),
        (15, 32, 0, 0.0, [], "trainee_alt.png", "trainee_alt.png", 64, (0.10, 0.0, 0.68, 0.46)),
        # foreman (#17 기본, #18 얼터 전투+초상화, #19 기본 초상화)
        (17, 34, 0, 0.0, [], "foreman.png", None, 64, None),
        (18, 34, 0, 0.0, [], "foreman_alt.png", "foreman_alt.png", 64, (0.16, 0.0, 0.84, 0.46)),
        (19, 34, 0, 0.0, [], None, "foreman.png", 64, (0.16, 0.0, 0.84, 0.44)),
        # wrecker (#20 기본, #21 얼터+초상화 — 차량 우측 상단/중앙 상단 기사 얼굴만 정밀 크롭!)
        (20, 34, 0, 0.0, [], "wrecker.png", None, 64, None),
        (21, 34, 0, 0.0, [], "wrecker_alt.png", "wrecker.png", 64, (0.28, 0.0, 0.72, 0.42)),
        # fisher (#22 기본, #23 얼터)
        (22, 34, 0, 0.0, [], "fisher.png", "fisher.png", 64, (0.16, 0.0, 0.84, 0.46)),
        (23, 30, 0, 0.0, [], "fisher_alt.png", "fisher_alt.png", 64, (0.16, 0.0, 0.84, 0.48)),
        # guild (#24 기본, #25 얼터)
        (24, 34, 0, 0.0, [], "guild.png", "guild.png", 64, (0.18, 0.0, 0.84, 0.44)),
        (25, 34, 0, 0.0, [], "guild_alt.png", "guild_alt.png", 64, (0.18, 0.0, 0.88, 0.48)),
        # champ (#27 기본, #28 얼터, #26 기본 초상화)
        (27, 30, 0, 0.0, [], "champ.png", None, 64, None),
        (28, 30, 0, 0.0, [], "champ_alt.png", "champ_alt.png", 64, (0.16, 0.0, 0.84, 0.44)),
        (26, 34, 0, 0.0, [], None, "champ.png", 64, (0.16, 0.0, 0.84, 0.42)),
        # icedj (#33 기본, #34 얼터)
        (33, 34, 0, 0.0, [], "icedj.png", "icedj.png", 64, (0.18, 0.0, 0.82, 0.44)),
        (34, 34, 0, 0.0, [], "icedj_alt.png", "icedj_alt.png", 64, (0.18, 0.0, 0.82, 0.44)),
        # magician (#31 기본, #32 얼터)
        (31, 30, 0, 0.0, [], "magician.png", "magician.png", 64, (0.18, 0.0, 0.82, 0.44)),
        (32, 30, 0, 0.0, [], "magician_alt.png", "magician_alt.png", 64, (0.20, 0.0, 0.80, 0.44)),
        # keeper (#29 기본, #30 얼터)
        (29, 30, 0, 0.0, [], "keeper.png", "keeper.png", 64, (0.18, 0.0, 0.86, 0.44)),
        (30, 34, 0, 0.0, [], "keeper_alt.png", "keeper_alt.png", 64, (0.14, 0.0, 0.86, 0.44)),
    ]

    for num, tol, trim, mask_bot, seeds, b_out, p_out, p_sz, p_crop in jobs:
        src = char_path(num)
        if not src.exists():
            print(f"MISSING {src}")
            continue
        raw = Image.open(src).convert("RGBA")
        cut = flood_remove_bg(raw, tol=tol, extra_seeds=seeds, trim_frame=trim, mask_bottom_frac=mask_bot)
        if b_out:
            bs = fit_square_canvas(cut, 128, pad_ratio=0.04, n_colors=48)
            bs.save(BATTLE_SPRITES / b_out)
            print(f"OK battle_sprites/{b_out} <- #{num}")
        if p_out:
            pt = make_portrait_from_cutout(cut, p_sz, crop_box_frac=p_crop, n_colors=48)
            pt.save(PORTRAITS / p_out)
            print(f"OK portraits/{p_out} <- #{num}")


def make_gradient_bg(w: int, h: int, top: tuple[int, int, int], bot: tuple[int, int, int]) -> Image.Image:
    """테마에 맞는 2색 스텝 픽셀 그라데이션 배경 (흰 테두리 제거용)."""
    bg = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(bg)
    bands = 24
    for i in range(bands):
        t = i / max(1, bands - 1)
        c = (
            int(top[0] + (bot[0] - top[0]) * t),
            int(top[1] + (bot[1] - top[1]) * t),
            int(top[2] + (bot[2] - top[2]) * t),
            255,
        )
        y0 = int(h * i / bands)
        y1 = int(h * (i + 1) / bands)
        d.rectangle((0, y0, w, y1), fill=c)
    return bg


def clean_background(
    num: int,
    out_path: Path,
    top_col: tuple[int, int, int],
    bot_col: tuple[int, int, int],
    mode: str = "flood_white",
) -> None:
    src = bg_path(num)
    if not src.exists():
        print(f"MISSING {src}")
        return
    im = Image.open(src).convert("RGBA")
    w, h = im.size

    if mode == "crop_bars":
        # #6: 상하 흰 띠를 자동 검출해 잘라낸 뒤 1280x720 풀블리드로 맞춤
        px = im.load()
        top_y = 0
        while top_y < h // 3:
            row_white = sum(1 for x in range(0, w, 8) if px[x, top_y][0] > 235 and px[x, top_y][1] > 235 and px[x, top_y][2] > 235)
            if row_white < (w // 8) * 0.7:
                break
            top_y += 1
        bot_y = h - 1
        while bot_y > h * 2 // 3:
            row_white = sum(1 for x in range(0, w, 8) if px[x, bot_y][0] > 235 and px[x, bot_y][1] > 235 and px[x, bot_y][2] > 235)
            if row_white < (w // 8) * 0.7:
                break
            bot_y -= 1
        crop = im.crop((0, top_y, w, bot_y + 1))
        cw, ch = crop.size
        # 16:9 중앙 크롭으로 왜곡 없이 채움
        target_ratio = 16.0 / 9.0
        cur_ratio = cw / max(1, ch)
        if cur_ratio > target_ratio:
            nw = int(ch * target_ratio)
            x0 = (cw - nw) // 2
            crop = crop.crop((x0, 0, x0 + nw, ch))
        elif cur_ratio < target_ratio:
            nh = int(cw / target_ratio)
            y0 = (ch - nh) // 2
            crop = crop.crop((0, y0, cw, y0 + nh))
        out = crop.resize((1280, 720), Image.Resampling.NEAREST).convert("RGB")
        out.save(out_path)
        print(f"OK {out_path.relative_to(ROOT)} <- #{num} (crop_bars y={top_y}..{bot_y})")
        return

    if mode == "fullbleed":
        out = im.resize((1280, 720), Image.Resampling.NEAREST).convert("RGB")
        out.save(out_path)
        print(f"OK {out_path.relative_to(ROOT)} <- #{num} (fullbleed)")
        return

    # flood_white: 외곽 흰 여백을 테마 딥다크 그라데이션으로 매끄럽게 대체
    px = im.load()
    visited = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()

    def is_white(x: int, y: int) -> bool:
        r, g, b, _ = px[x, y]
        return r > 224 and g > 224 and b > 224

    for x in range(w):
        for y in (0, h - 1):
            if not visited[y][x] and is_white(x, y):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x] and is_white(x, y):
                visited[y][x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx] and is_white(nx, ny):
                visited[ny][nx] = True
                q.append((nx, ny))

    backdrop = make_gradient_bg(w, h, top_col, bot_col)
    backdrop.paste(im, (0, 0), im)
    out = backdrop.resize((1280, 720), Image.Resampling.NEAREST).convert("RGB")
    out.save(out_path)
    print(f"OK {out_path.relative_to(ROOT)} <- #{num} (flood_white)")


def process_backgrounds() -> None:
    jobs = [
        (2, UI_DIR / "title_bg.png", (10, 7, 22), (32, 10, 26), "flood_white"),
        (4, UI_DIR / "credits_bg.png", (10, 6, 20), (38, 12, 30), "flood_white"),
        (6, BATTLE_BG / "arena.png", (18, 13, 36), (12, 9, 24), "crop_bars"),
        (7, BATTLE_BG / "arena_final.png", (16, 12, 34), (10, 6, 22), "flood_white"),
        (8, BATTLE_BG / "industrial.png", (18, 12, 10), (10, 8, 8), "fullbleed"),
        (9, BATTLE_BG / "industrial_deep.png", (16, 10, 9), (8, 6, 6), "fullbleed"),
        (13, BATTLE_BG / "lake.png", (6, 18, 38), (10, 32, 56), "flood_white"),
        (12, BATTLE_BG / "frost.png", (6, 16, 36), (12, 38, 66), "flood_white"),
        (15, BATTLE_BG / "castle_prologue.png", (16, 5, 14), (28, 6, 14), "flood_white"),
        (16, BATTLE_BG / "castle_gate.png", (14, 5, 12), (24, 6, 12), "flood_white"),
        (1, BATTLE_BG / "castle.png", (15, 5, 11), (26, 6, 14), "flood_white"),
    ]
    for num, dst, top, bot, mode in jobs:
        clean_background(num, dst, top, bot, mode)


def main() -> None:
    BATTLE_SPRITES.mkdir(parents=True, exist_ok=True)
    BATTLE_BG.mkdir(parents=True, exist_ok=True)
    UI_DIR.mkdir(parents=True, exist_ok=True)
    build_official_lion_battle_sprites()
    process_characters()
    process_backgrounds()


if __name__ == "__main__":
    main()
