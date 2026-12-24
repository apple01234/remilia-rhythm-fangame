"""모든 필드 캐릭터 스프라이트를 선명한 2등신 픽셀아트(도트)로 통일한다.
- remilia, lion, cub, luna: 흐릿한 축소 일러스트를 32x32 전신 2등신 도트로 새로 그림 (초상화/전투 일러스트 원본은 보존)
- 나머지 assets/sprites/*.png 및 assets/player_anim/*.png: 반투명 블러 제거 + 도트 팔레트 스냅
"""
from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SPRITES_DIR = ROOT / "assets" / "sprites"
PLAYER_ANIM_DIR = ROOT / "assets" / "player_anim"


def hex_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def add_pixel_outline(img: Image.Image, outline_rgba=(24, 16, 32, 255)) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 0:
                        dst[x, y] = outline_rgba
                        break
    return out


def paint_grid(rows: list[str], pal: dict[str, str], size: int = 32) -> Image.Image:
    """16x16 또는 32x32 ASCII 도트 그리드를 깔끔한 32x32 픽셀아트로 변환."""
    gh = len(rows)
    gw = len(rows[0])
    im = Image.new("RGBA", (gw, gh), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in pal:
                px[x, y] = hex_rgba(pal[ch])
    if (gw, gh) != (size, size):
        im = im.resize((size, size), Image.Resampling.NEAREST)
    return im


def make_remilia() -> Image.Image:
    # 32x32 전신 2등신 도트: 흰 모브캡+빨간리본, 연보라 단발, 박쥐날개, 진홍 고딕드레스
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # 박쥐 날개 (배경)
    d.polygon([(3, 13), (10, 16), (9, 23), (5, 22), (2, 18)], fill=hex_rgba("#2a0e1d"))
    d.polygon([(28, 13), (21, 16), (22, 23), (26, 22), (29, 18)], fill=hex_rgba("#2a0e1d"))
    d.line([(4, 15), (9, 17)], fill=hex_rgba("#6b1b36"))
    d.line([(27, 15), (22, 17)], fill=hex_rgba("#6b1b36"))
    # 모브캡 (흰 프릴 모자 + 빨간 리본)
    d.rectangle([10, 2, 21, 7], fill=hex_rgba("#f4f0f8"))
    d.rectangle([9, 4, 22, 7], fill=hex_rgba("#dcd6e8"))
    d.rectangle([11, 2, 20, 4], fill=hex_rgba("#ffffff"))
    d.rectangle([10, 6, 13, 7], fill=hex_rgba("#d92644"))  # 왼쪽 리본
    # 연보라 단발 머리
    d.rectangle([9, 7, 22, 15], fill=hex_rgba("#b8b2dc"))
    d.rectangle([10, 7, 21, 10], fill=hex_rgba("#d2ccf0"))
    # 얼굴
    d.rectangle([11, 10, 20, 16], fill=hex_rgba("#ffe4d4"))
    d.rectangle([11, 15, 20, 16], fill=hex_rgba("#f0c6b2"))
    # 붉은 눈
    d.rectangle([12, 12, 13, 14], fill=hex_rgba("#c81432"))
    d.rectangle([18, 12, 19, 14], fill=hex_rgba("#c81432"))
    d.point([(12, 12), (18, 12)], fill=hex_rgba("#ff8aa0"))
    # 앞머리 포인트
    d.rectangle([14, 9, 17, 11], fill=hex_rgba("#b8b2dc"))
    # 진홍 고딕 드레스 & 흰 프릴 카라
    d.rectangle([12, 17, 19, 19], fill=hex_rgba("#ffffff"))
    d.rectangle([14, 18, 17, 19], fill=hex_rgba("#ffcf68"))
    d.rectangle([11, 19, 20, 23], fill=hex_rgba("#a81632"))
    d.rectangle([10, 22, 21, 27], fill=hex_rgba("#c81d3d"))
    d.rectangle([11, 22, 13, 26], fill=hex_rgba("#e23656"))
    d.rectangle([10, 26, 21, 27], fill=hex_rgba("#f4f0f8"))  # 치마 흰 프릴
    # 팔
    d.rectangle([9, 19, 10, 22], fill=hex_rgba("#ffe4d4"))
    d.rectangle([21, 19, 22, 22], fill=hex_rgba("#ffe4d4"))
    # 다리 & 구두
    d.rectangle([12, 28, 14, 29], fill=hex_rgba("#ffe4d4"))
    d.rectangle([17, 28, 19, 29], fill=hex_rgba("#ffe4d4"))
    d.rectangle([11, 29, 14, 30], fill=hex_rgba("#3a1222"))
    d.rectangle([17, 29, 20, 30], fill=hex_rgba("#3a1222"))
    return add_pixel_outline(im)


def make_lion() -> Image.Image:
    # 32x32 전신 2등신 사돌이 도트: 풍성한 갈기, 사자 얼굴, 빨간 스카프, 갈색 조끼
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # 갈기
    d.rectangle([7, 4, 24, 17], fill=hex_rgba("#a6531c"))
    d.rectangle([9, 2, 22, 18], fill=hex_rgba("#bf6524"))
    d.rectangle([10, 3, 21, 6], fill=hex_rgba("#d97e32"))
    # 귀
    d.rectangle([8, 4, 10, 6], fill=hex_rgba("#f0ba54"))
    d.rectangle([21, 4, 23, 6], fill=hex_rgba("#f0ba54"))
    # 얼굴
    d.rectangle([11, 7, 20, 15], fill=hex_rgba("#f6c667"))
    d.rectangle([12, 12, 19, 15], fill=hex_rgba("#ffe4a8"))  # 주둥이
    # 눈 & 코 & 미소
    d.rectangle([12, 9, 13, 11], fill=hex_rgba("#241812"))
    d.rectangle([18, 9, 19, 11], fill=hex_rgba("#241812"))
    d.rectangle([15, 11, 16, 12], fill=hex_rgba("#4a2414"))  # 코
    d.line([(13, 14), (18, 14)], fill=hex_rgba("#7a3a18"))
    # 빨간 스카프
    d.rectangle([10, 16, 21, 18], fill=hex_rgba("#d92a38"))
    d.rectangle([19, 17, 23, 19], fill=hex_rgba("#ff4c5b"))
    # 셔츠 + 갈색 조끼 + 듬직한 팔
    d.rectangle([10, 19, 21, 25], fill=hex_rgba("#efe5d0"))
    d.rectangle([10, 19, 13, 25], fill=hex_rgba("#784422"))
    d.rectangle([18, 19, 21, 25], fill=hex_rgba("#784422"))
    d.rectangle([10, 24, 21, 25], fill=hex_rgba("#4a2814"))  # 벨트
    d.rectangle([15, 24, 16, 25], fill=hex_rgba("#ffd25a"))  # 버클
    d.rectangle([7, 19, 9, 24], fill=hex_rgba("#f0ba54"))
    d.rectangle([22, 19, 24, 24], fill=hex_rgba("#f0ba54"))
    # 바지 & 부츠
    d.rectangle([11, 26, 15, 29], fill=hex_rgba("#384a68"))
    d.rectangle([16, 26, 20, 29], fill=hex_rgba("#384a68"))
    d.rectangle([10, 29, 15, 30], fill=hex_rgba("#4a2814"))
    d.rectangle([16, 29, 21, 30], fill=hex_rgba("#4a2814"))
    return add_pixel_outline(im)


def make_cub() -> Image.Image:
    # 32x32 아기 사자 전신 도트 (귀엽고 작은 크기)
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # 작은 꼬리
    d.rectangle([22, 22, 25, 24], fill=hex_rgba("#f6c667"))
    d.rectangle([24, 20, 26, 22], fill=hex_rgba("#bf6524"))
    # 복슬한 아기 갈기
    d.rectangle([10, 10, 21, 19], fill=hex_rgba("#cf752c"))
    d.rectangle([11, 9, 20, 11], fill=hex_rgba("#e58e3c"))
    # 귀
    d.rectangle([10, 9, 12, 11], fill=hex_rgba("#f6c667"))
    d.rectangle([19, 9, 21, 11], fill=hex_rgba("#f6c667"))
    # 얼굴
    d.rectangle([12, 12, 19, 18], fill=hex_rgba("#ffd678"))
    d.rectangle([13, 16, 18, 18], fill=hex_rgba("#fff0c4"))
    d.rectangle([13, 14, 14, 15], fill=hex_rgba("#241812"))
    d.rectangle([17, 14, 18, 15], fill=hex_rgba("#241812"))
    d.rectangle([15, 16, 16, 16], fill=hex_rgba("#5a2a14"))
    # 작은 몸통 & 빨간 목수건
    d.rectangle([12, 19, 19, 21], fill=hex_rgba("#e03848"))
    d.rectangle([11, 21, 20, 26], fill=hex_rgba("#ffd678"))
    d.rectangle([13, 22, 18, 25], fill=hex_rgba("#fff0c4"))
    # 작은 발
    d.rectangle([11, 27, 14, 29], fill=hex_rgba("#e8b04c"))
    d.rectangle([17, 27, 20, 29], fill=hex_rgba("#e8b04c"))
    return add_pixel_outline(im)


def make_luna() -> Image.Image:
    # 32x32 전신 2등신 루나 도트: 은발 트윈테일, 고양이귀, 헤드셋, 적흑 의상, 흰/빨간 꼬리
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # 폭신한 여우/고양이 꼬리 (왼쪽 뒤)
    d.polygon([(4, 17), (9, 20), (10, 25), (5, 25), (3, 21)], fill=hex_rgba("#ecebf4"))
    d.rectangle([3, 17, 6, 19], fill=hex_rgba("#d92644"))  # 꼬리 끝 붉은 포인트
    # 은발 트윈테일 (좌우)
    d.rectangle([7, 8, 10, 17], fill=hex_rgba("#d8d6e8"))
    d.rectangle([21, 8, 24, 17], fill=hex_rgba("#d8d6e8"))
    d.rectangle([8, 8, 10, 10], fill=hex_rgba("#d92644"))  # 좌 리본
    d.rectangle([21, 8, 23, 10], fill=hex_rgba("#d92644"))  # 우 리본
    # 고양이 귀
    d.rectangle([10, 3, 12, 6], fill=hex_rgba("#ecebf4"))
    d.rectangle([19, 3, 21, 6], fill=hex_rgba("#ecebf4"))
    d.point([(11, 5), (20, 5)], fill=hex_rgba("#f4a4b4"))
    # 은발 메인 머리
    d.rectangle([10, 6, 21, 14], fill=hex_rgba("#ecebf4"))
    d.rectangle([11, 6, 20, 8], fill=hex_rgba("#ffffff"))
    # 얼굴
    d.rectangle([11, 9, 20, 15], fill=hex_rgba("#ffe4d6"))
    d.rectangle([12, 11, 13, 13], fill=hex_rgba("#c87a24"))  # 금안
    d.rectangle([18, 11, 19, 13], fill=hex_rgba("#c87a24"))
    d.point([(12, 11), (18, 11)], fill=hex_rgba("#fff2b2"))
    # 목에 건 검은 헤드셋
    d.rectangle([10, 16, 21, 18], fill=hex_rgba("#2b2638"))
    d.rectangle([11, 16, 12, 18], fill=hex_rgba("#d92644"))
    d.rectangle([19, 16, 20, 18], fill=hex_rgba("#d92644"))
    # 적흑 아이돌 드레스
    d.rectangle([11, 18, 20, 22], fill=hex_rgba("#2c2232"))
    d.rectangle([13, 18, 18, 21], fill=hex_rgba("#c81e3c"))
    d.rectangle([10, 22, 21, 26], fill=hex_rgba("#c81e3c"))
    d.rectangle([10, 22, 13, 25], fill=hex_rgba("#2c2232"))
    d.rectangle([18, 22, 21, 25], fill=hex_rgba("#2c2232"))
    d.rectangle([10, 25, 21, 26], fill=hex_rgba("#f4f0f8"))
    # 팔
    d.rectangle([9, 19, 10, 22], fill=hex_rgba("#ffe4d6"))
    d.rectangle([21, 19, 22, 22], fill=hex_rgba("#ffe4d6"))
    # 다리 & 검은 부츠
    d.rectangle([12, 27, 14, 28], fill=hex_rgba("#ffe4d6"))
    d.rectangle([17, 27, 19, 28], fill=hex_rgba("#ffe4d6"))
    d.rectangle([12, 28, 14, 30], fill=hex_rgba("#2c2030"))
    d.rectangle([17, 28, 19, 30], fill=hex_rgba("#2c2030"))
    return add_pixel_outline(im)


def crisp_pixelize(path: Path, colors: int = 24) -> None:
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    # 1) 하드 알파: 반투명 흐림 경계 제거
    px = im.load()
    mask = Image.new("L", (w, h), 0)
    mpx = mask.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a >= 128:
                mpx[x, y] = 255
                px[x, y] = (r, g, b, 255)
            else:
                px[x, y] = (0, 0, 0, 0)
    # 2) 깔끔한 도트 팔레트 스냅 (디더링 없음)
    rgb = im.convert("RGB").quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGBA")
    rgb.putalpha(mask)
    rgb.save(path)


def main() -> None:
    custom = {
        "remilia": make_remilia(),
        "lion": make_lion(),
        "cub": make_cub(),
        "luna": make_luna(),
    }
    for name, img in custom.items():
        out = SPRITES_DIR / f"{name}.png"
        img.save(out)
        print(f"PIXEL_REDRAW {out.relative_to(ROOT)} ({img.size[0]}x{img.size[1]})")

    cleaned_sp = 0
    for p in sorted(SPRITES_DIR.glob("*.png")):
        if p.stem in custom or p.stem.startswith("prop_"):
            continue
        crisp_pixelize(p, colors=22)
        cleaned_sp += 1

    cleaned_anim = 0
    for p in sorted(PLAYER_ANIM_DIR.glob("*.png")):
        crisp_pixelize(p, colors=24)
        cleaned_anim += 1

    print(f"CRISP_PIXELIZED sprites={cleaned_sp}, player_anim={cleaned_anim}")


if __name__ == "__main__":
    main()
