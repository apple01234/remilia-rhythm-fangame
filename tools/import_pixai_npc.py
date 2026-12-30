"""PixAI로 만든 보스·대화 얼굴 그림을 게임 도트로 옮긴다.

사용법: python3 tools/import_pixai_npc.py <그림 폴더>   (pillow, numpy, scipy 필요)
실행한 뒤: python3 tools/build_atlases.py --only battle_sprites portraits

- 그림 속 도트 한 칸을 찾아 1픽셀로 옮긴다. 정해진 크기로 억지로 줄이지 않으므로 결과 크기는 그림마다 다르다.
- 필드 캐릭터와 색이 다른 얼굴은 recolor()에서 색만 맞춘다.
"""
from __future__ import annotations

import colorsys
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parent.parent
PORTRAITS = ROOT / "assets" / "portraits"
BATTLE = ROOT / "assets" / "battle_sprites"

BOSSES = {
    "trainee": "media_1798459244", "trainee_alt": "media_1798458772 (1)",
    "keeper": "media_1798459240", "keeper_alt": "media_1798458772",
    "champ": "media_1798459237", "champ_alt": "media_1798458771",
    "magician": "media_1798459268", "magician_alt": "media_1798458773",
    "wrecker": "media_1798459272", "wrecker_alt": "media_1798458773 (1)",
    "icedj": "media_1798459277", "icedj_alt": "media_1798458774",
}
FACES = {
    "player_alt": "media_1798505487", "ranger": "media_1798505498", "rest_clerk": "media_1798505681",
    "merchant": "from-PixAI-2094247589888775773-0",
    "villager": "media_1798458775 (1)", "watcher": "media_1798458775", "snow": "media_1798458776",
    "reed_kid": "media_1798458777",
    "postman": "media_1798458780", "spelunker": "media_1798458781", "miner": "media_1798458784",
    "mine_brother": "media_1798458785", "librarian": "media_1798458787 (1)", "maid": "media_1798458787",
    "challenger": "media_1798458789", "arena_host": "media_1798458804", "hermit": "media_1798458805",
    "elder": "media_1798458806", "combo_sage": "media_1798458807", "keeper_w": "media_1798458809",
    "metronome": "media_1798458810", "noodle_master": "media_1798458812", "dealer": "media_1798458813",
    "miner_ghost": "media_1798458815 (1)", "kid": "media_1798458815", "driver": "media_1798458816",
}
# 세로 그림(1104x1824)에서 얼굴로 쓸 시작 높이와 길이
CROP = {"player_alt": (350, 1104), "ranger": (40, 1104), "rest_clerk": (250, 1300)}
# 대화창 얼굴 칸이 1080p에서 174픽셀이라 이보다 크면 도트가 빠져 보인다
FACE_MAX = 174
# 회색 머리·옷이 배경과 비슷해서 배경을 좁게 잡아야 하는 그림
GRAY = {"keeper_w", "metronome", "miner"}
# 배경색과 같은 은색 부품이 있어 안쪽을 뚫지 않는 그림
SOLID = {"player_alt"}


def edge_profile(a: np.ndarray, axis: int) -> np.ndarray:
    g = np.abs(np.diff(a, axis=axis)).sum(2)
    return np.r_[0, np.where(g > 30, g, 0).sum(1 - axis).astype(float)]


def find_pitch(profiles: list[np.ndarray]) -> float:
    flat = [p - nd.uniform_filter1d(p, 41) for p in profiles]
    parts = [(g, w) for g in flat for w in np.array_split(np.arange(len(g)), 6)]
    pitches = np.arange(4, 17, 0.02)
    score = [sum(abs((g[w] * np.exp(-2j * np.pi * w / p)).sum()) for g, w in parts) for p in pitches]
    return float(pitches[int(np.argmax(score))])


def find_cuts(g: np.ndarray, p: float) -> list[int]:
    """칸 간격을 p에 가깝게 유지하면서 도트 경계를 가장 많이 지나는 절단선."""
    n = len(g)
    g = np.minimum(g / (g.mean() + 1e-6), 6)
    lo, hi = max(2, int(p * 0.75)), int(np.ceil(p * 1.25))
    best = np.full(n + hi, -1e9)
    back = np.zeros(n + hi, int)
    best[:hi] = 0
    for i in range(1, n + hi):
        for d in range(lo, min(hi, i) + 1):
            v = best[i - d] + (g[i] if i < n else 0) - 1.2 * (d - p) ** 2
            if v > best[i]:
                best[i], back[i] = v, i - d
    e = n + int(np.argmax(best[n:]))
    cuts = {0}
    while e > 0:
        cuts.add(min(e, n))
        e = int(back[e])
    return sorted(cuts)


def snap(path: Path, cid: str) -> np.ndarray:
    a = np.asarray(Image.open(path).convert("RGB")).astype(int)
    if cid in CROP:
        top, length = CROP[cid]
        a = a[top:top + length]
    pr = [edge_profile(a, 0), edge_profile(a, 1)]
    p = find_pitch(pr)
    cy, cx = find_cuts(pr[0], p), find_cuts(pr[1], p)
    out = np.zeros((len(cy) - 1, len(cx) - 1, 3), int)
    for y in range(len(cy) - 1):
        for x in range(len(cx) - 1):
            my, mx = int(cy[y + 1] - cy[y] > 3), int(cx[x + 1] - cx[x] > 3)
            cell = a[cy[y] + my:cy[y + 1] - my, cx[x] + mx:cx[x + 1] - mx]
            out[y, x] = np.median(cell.reshape(-1, 3), axis=0)
    return out


def foreground(a: np.ndarray, cid: str) -> np.ndarray:
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.zeros((h, w), bool)
    edge[:3] = edge[:, :3] = edge[:, -3:] = True
    edge &= np.abs(a - np.median(a[edge], axis=0)).max(2) < 16
    m = np.c_[xx[edge], yy[edge], np.ones(edge.sum())]
    c = np.linalg.lstsq(m, a[edge], rcond=None)[0]
    dist = np.abs(a - (xx[..., None] * c[0] + yy[..., None] * c[1] + c[2])).max(2)
    like = dist < (12 if cid in GRAY else 20)
    # 윤곽선의 한 칸 틈으로 배경이 새어 들어가지 않게 한다
    core = nd.binary_erosion(like, np.ones((3, 3)), border_value=1) if cid in GRAY else like
    lab, _ = nd.label(core)
    outer = set(np.r_[lab[0], lab[: h * 2 // 3, 0], lab[: h * 2 // 3, -1]]) if cid in GRAY else set(
        np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])
    bg = np.isin(lab, list(outer - {0}))
    if cid in GRAY:
        bg = nd.binary_dilation(bg, np.ones((3, 3)), iterations=2) & (dist < 20)
    elif cid not in SOLID:
        lab, n = nd.label((dist < 9) & ~bg)
        for k in range(1, n + 1):
            hole = lab == k
            if hole.sum() >= 14:
                bg |= nd.binary_dilation(hole, iterations=2) & like
    fg = ~bg
    lab, n = nd.label(fg, np.ones((3, 3)))
    size = nd.sum(fg, lab, range(1, n + 1))
    for k, s in enumerate(size, 1):
        if s < 60:
            fg[lab == k] = False
    return fg


def to_hsv(a: np.ndarray) -> np.ndarray:
    out = np.array([colorsys.rgb_to_hsv(*(p / 255.0)) for p in a.reshape(-1, 3)]).reshape(a.shape)
    out[..., 0] *= 360
    return out


def to_rgb(hsv: np.ndarray) -> np.ndarray:
    v = np.clip(hsv / [360, 1, 1], 0, 1)
    return np.array([colorsys.hsv_to_rgb(*p) for p in v.reshape(-1, 3)]).reshape(hsv.shape) * 255


def recolor(a: np.ndarray, fg: np.ndarray, cid: str) -> np.ndarray:
    """그림은 그대로 두고 옷·머리 색만 필드 캐릭터에 맞춘다."""
    q = to_hsv(a)
    h, s, v = q[..., 0].copy(), q[..., 1].copy(), q[..., 2].copy()
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    y, x = yy / a.shape[0], xx / a.shape[1]

    def put(mask, hue, sat, val):
        mask = mask & fg
        q[mask] = np.stack([np.full(a.shape[:2], float(hue)), sat * np.ones_like(s), val * np.ones_like(v)], -1)[mask]

    def big(mask, least):
        lab, n = nd.label(mask)
        return np.isin(lab, [k for k in range(1, n + 1) if (lab == k).sum() >= least])

    if cid == "watcher":
        put((h > 130) & (h < 205) & (s > 0.2), 222, s * 0.75, v * 1.05)
    elif cid == "villager":
        put((y > 0.66) & (s < 0.14) & (v > 0.5), 205, 0.34 + s, v * 0.97)
    elif cid == "snow":
        blue = (h > 180) & (h < 235) & (s > 0.06)
        hat = blue & (y < 0.485) & ~((y > 0.45) & (x < 0.30))
        put(hat, 38, s * 0.32, v * 0.98)
        put(blue & ~hat & (s > 0.12), 20, np.clip(s * 0.9 + 0.22, 0, 0.7), v * 0.66)
        red = ((h > 345) | (h < 12)) & (s > 0.6) & (y > 0.5)
        put(red, 212, s * 0.42, v * 0.78)
        put((h >= 12) & (h < 40) & (s > 0.35) & (y > 0.72), 358, 0.78, v * 1.05)
    elif cid == "reed_kid":
        green = (h > 120) & (h < 185) & (s > 0.12) & (v < 0.55) & ~((y > 0.62) & (x > 0.62))
        eye = green & (y > 0.51) & (y < 0.66) & (x > 0.45) & (x < 0.80)
        put(green & ~eye, 27, 0.56, np.where(v < 0.17, v * 1.6, 0.36 + v * 0.95))
        put(eye, 24, 0.5, v * 1.1)
        put((h > 20) & (h < 65) & (s > 0.16) & (y > 0.7), 150, s * 0.75, v * 1.08)
    elif cid == "ranger":
        put((h > 75) & (h < 170) & (s > 0.2) & (y < 0.58), 66, s * 0.95, v * 1.1)
        put((h < 38) & (s > 0.35) & (v > 0.5) & (y > 0.33) & (y < 0.78), 21, s * 0.72, v * 1.08)
    elif cid == "rest_clerk":
        blue = (h > 200) & (h < 265) & (s > 0.3)
        hat = big(blue & (v > 0.17), 2000)
        hair = blue & ~hat & (y > 0.35) & (y < 0.8)
        put(hair, 18, s * 0.6, v * 0.72)
        put(blue & ~hair, 220, s * 0.8, v * 0.85)
    elif cid == "postman":
        low = y > 0.66
        put(low & (h > 185) & (h < 245) & (s > 0.3), 140, s * 0.55, v * 1.0)
        put(((h > 340) | (h < 12)) & (s > 0.6) & (low | (y < 0.3)), 38, s * 0.8, v * 0.9)
        put((h > 95) & (h < 150) & (s > 0.3) & (y > 0.28) & (y < 0.6), 24, s * 0.5, v * 0.75)
        put((h >= 145) & (h < 170) & (s > 0.4) & (y < 0.4), 142, s * 0.66, v * 0.8)
    elif cid == "spelunker":
        put((h > 28) & (h < 52) & (s > 0.36) & (v > 0.35) & (y > 0.36) & (y < 0.72), 22, s * 0.95, v * 0.62)
    elif cid == "mine_brother":
        hair = big((v < 0.17) & (y > 0.25) & (y < 0.82), 150)
        put(hair, 18, 0.62, 0.24 + v * 0.6)
        put((h > 195) & (h < 235) & (s > 0.4) & (y > 0.6), 3, s * 1.05, v * 1.05)
        put((h > 12) & (h < 40) & (s > 0.75) & (y > 0.76), 213, s * 0.6, v * 0.78)
    elif cid == "challenger":
        put((v > 0.3) & (v < 0.72) & (s < 0.4) & (h > 150) & (h < 250) & (y > 0.3) & (y < 0.82) & (x < 0.72),
            20, 0.62 - v * 0.6, np.clip(v * 1.55, 0, 0.95))
    elif cid.startswith("wrecker"):
        # 새하얀 얼굴·손만 살색으로. 고글·쇠사슬·지퍼는 가늘거나 구역 밖이라 남는다
        top = np.argwhere(fg).min(0)[0] / a.shape[0]
        skin = big((v > 0.8) & (s < 0.12), 6)
        yellow = (h > 40) & (h < 65) & (s > 0.6) & (v > 0.6)
        lens = np.argwhere(yellow & fg).max(0)[0] / a.shape[0]
        hook = (y > 0.47) & ((x < 0.40) if cid == "wrecker" else (x > 0.58) & (y > 0.62))
        put(skin & (y > lens) & (y > top) & ~hook, 22, 0.30, 0.94)
    return np.clip(to_rgb(q), 0, 255)


def pixel_art(folder: Path, name: str, cid: str) -> Image.Image:
    a = snap(folder / f"{name}.png", cid)
    fg = foreground(a, cid)
    a = recolor(a, fg, cid)
    im = Image.fromarray(np.dstack([a.round() * fg[..., None], fg * 255]).astype("uint8"), "RGBA")
    return im.crop(im.getbbox())


def body_canvas(im: Image.Image) -> Image.Image:
    # 기존 전투 그림처럼 위아래 4%를 비우고 발을 바닥에 맞춘다
    n = max(int(np.ceil(im.height / 0.92)), im.width)
    out = Image.new("RGBA", (n, n))
    out.paste(im, ((n - im.width) // 2, n - round(n * 0.04) - im.height))
    return out


def face_canvas(im: Image.Image) -> Image.Image:
    n = max(im.size)
    out = Image.new("RGBA", (n, n))
    out.paste(im, ((n - im.width) // 2, n - im.height))
    if n > FACE_MAX:
        out = out.resize((FACE_MAX, FACE_MAX), Image.Resampling.BOX)
        out.putalpha(out.getchannel("A").point(lambda v: 255 if v >= 128 else 0))
    return out


def bust(im: Image.Image, cid: str) -> Image.Image:
    """전신 그림에서 머리와 어깨만 잘라 대화 얼굴로 쓴다."""
    ratio, cx, y0 = BUST[cid]
    n = round(im.height * ratio)
    x0 = round(im.width * cx) - n // 2
    return im.crop((x0, round(im.height * y0), x0 + n, round(im.height * y0) + n))


# 얼굴 구역: 전신 높이 대비 한 변, 가로 중심, 시작 높이
BUST = {
    "trainee": (0.40, 0.56, 0.0), "trainee_alt": (0.40, 0.50, 0.0),
    "keeper": (0.36, 0.50, 0.0), "keeper_alt": (0.36, 0.67, 0.0),
    "champ": (0.34, 0.44, 0.0), "champ_alt": (0.34, 0.36, 0.0),
    "magician": (0.48, 0.52, 0.0), "magician_alt": (0.48, 0.50, 0.0),
    "wrecker": (0.36, 0.56, 0.0), "wrecker_alt": (0.36, 0.44, 0.0),
    "icedj": (0.42, 0.55, 0.0), "icedj_alt": (0.42, 0.58, 0.05),
}


def main() -> None:
    folder = Path(sys.argv[1])
    for cid, name in BOSSES.items():
        im = pixel_art(folder, name, cid)
        body_canvas(im).save(BATTLE / f"{cid}.png", optimize=True)
        bust(im, cid).save(PORTRAITS / f"{cid}.png", optimize=True)
        print(cid, im.size)
    for cid, name in FACES.items():
        im = face_canvas(pixel_art(folder, name, cid))
        im.save(PORTRAITS / f"{cid}.png", optimize=True)
        print(cid, im.size)


if __name__ == "__main__":
    main()
