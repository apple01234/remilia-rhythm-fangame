"""Show to the Remilia 전체 에셋·음원·채보(.osz)·맵 통합 검증기.

표준 라이브러리만 사용하며, Pillow 없이도 PNG 해상도와 .osz/.osu 무결성을 검사한다.
사용법: python3 tools/verify_assets.py
"""
from __future__ import annotations

import json
import re
import struct
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

PORTRAITS_STANDARD = [
    "player", "trainee", "foreman", "wrecker", "fisher",
    "guild", "champ", "icedj", "magician", "keeper", "noodle_master",
]
PORTRAITS_SUPPLIED = ["remilia", "lion", "cub"]
BATTLE_SPRITES_SUPPLIED = ["remilia", "lion"]
BATTLE_BGS = [
    "arena", "arena_final", "castle", "castle_gate",
    "castle_prologue", "frost", "industrial", "industrial_deep", "lake",
]
OBJECTS_10 = ["D", "K", "L", "P", "T", "crystal", "dash", "guard", "n", "pine"]
SPRITES_40 = [
    "arena_host", "challenger", "champ", "combo_sage", "cub",
    "dealer", "driver", "elder", "fisher", "foreman",
    "guild", "hermit", "icedj", "keeper", "keeper_w",
    "kid", "librarian", "lion", "luna", "magician",
    "maid", "merchant", "metronome", "mine_brother", "miner",
    "miner_ghost", "noodle_master", "player", "postman", "prop_chest", "prop_sign",
    "ranger", "reed_kid", "remilia", "rest_clerk", "snow",
    "spelunker", "trainee", "villager", "watcher", "wrecker",
]
BGMS = [
    "title", "town", "mine", "highway", "lake",
    "market", "snow", "cave", "tower", "castle", "showtime",
]
BANNED_TERMS = ("레엄령", "Scarlet Decree", "b12_scarlet_decree")


def png_info(path: Path) -> tuple[int, int, int]:
    with path.open("rb") as f:
        sig = f.read(8)
        if sig != b"\x89PNG\r\n\x1a\n":
            raise ValueError(f"PNG 시그니처 불일치: {path}")
        _length, chunk = struct.unpack(">I4s", f.read(8))
        if chunk != b"IHDR":
            raise ValueError(f"IHDR 청크 누락: {path}")
        w, h, _bit_depth, color_type = struct.unpack(">IIBB", f.read(10))
        return w, h, color_type


def png_size(path: Path) -> tuple[int, int]:
    w, h, _color_type = png_info(path)
    return w, h


def check_images(errors: list[str], warnings: list[str]) -> None:
    # 1. 타일셋 및 타이틀·크레딧 배경
    tiles_path = ROOT / "assets/tiles/tiles.png"
    if not tiles_path.exists():
        errors.append("누락: assets/tiles/tiles.png")
    else:
        w, h = png_size(tiles_path)
        if (w, h) != (384, 672):
            errors.append(f"타일셋 해상도 불일치: assets/tiles/tiles.png ({w}x{h}, 기대 384x672)")

    for ui_name, label in [("title_bg.png", "타이틀 배경"), ("credits_bg.png", "크레딧 배경")]:
        ui_path = ROOT / f"assets/ui/{ui_name}"
        if not ui_path.exists():
            errors.append(f"누락: assets/ui/{ui_name}")
        else:
            w, h = png_size(ui_path)
            if w * 9 != h * 16:
                warnings.append(f"{label} 비율 확인 필요: {w}x{h} (16:9 권장)")

    # 1-1. 오브젝트 아틀라스 및 개별 투명 오브젝트 10종 (48x48)
    obj_atlas = ROOT / "assets/atlases/objects_atlas.png"
    if not obj_atlas.exists():
        errors.append("누락: assets/atlases/objects_atlas.png")
    else:
        png_size(obj_atlas)
    for oid in OBJECTS_10:
        p = ROOT / f"assets/objects/{oid}.png"
        if not p.exists():
            errors.append(f"누락: {p.relative_to(ROOT)}")
        else:
            w, h = png_size(p)
            if (w, h) != (48, 48):
                errors.append(f"오브젝트 규격 불일치: {p.relative_to(ROOT)} ({w}x{h}, 기대 48x48)")

    # 1-2. 필드 NPC·프롭 스프라이트 40종 (96x96 RGBA) 및 sprites_atlas.png (576x672 RGBA)
    sprites_atlas = ROOT / "assets/atlases/sprites_atlas.png"
    if not sprites_atlas.exists():
        errors.append("누락: assets/atlases/sprites_atlas.png")
    else:
        w, h, color_type = png_info(sprites_atlas)
        if (w, h) != (576, 672) or color_type != 6:
            errors.append(
                f"필드 스프라이트 아틀라스 규격 불일치: assets/atlases/sprites_atlas.png "
                f"({w}x{h}, color_type={color_type}, 기대 576x672 RGBA)"
            )
    for sid in SPRITES_40:
        p = ROOT / f"assets/sprites/{sid}.png"
        if not p.exists():
            errors.append(f"누락: {p.relative_to(ROOT)}")
        else:
            w, h, color_type = png_info(p)
            if (w, h) != (96, 96) or color_type != 6:
                errors.append(
                    f"필드 스프라이트 규격 불일치: {p.relative_to(ROOT)} "
                    f"({w}x{h}, color_type={color_type}, 기대 96x96 RGBA)"
                )
    manifest_path = ROOT / "assets/atlases/manifest.json"
    if not manifest_path.exists():
        errors.append("누락: assets/atlases/manifest.json")
    else:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        sp_entry = manifest.get("sprites", {})
        if sp_entry.get("cell") != [96, 96] or sp_entry.get("size") != [576, 672]:
            errors.append(
                f"manifest.json sprites 메타데이터 불일치: cell={sp_entry.get('cell')}, size={sp_entry.get('size')}"
            )
        regions = sp_entry.get("regions", {})
        if sorted(regions.keys()) != SPRITES_40:
            errors.append(
                f"manifest.json sprites 영역 키 불일치: {len(regions)}개 (기대 {len(SPRITES_40)}개)"
            )
        else:
            for sid, rect in regions.items():
                if not (isinstance(rect, list) and len(rect) == 4 and rect[2] == 96 and rect[3] == 96):
                    errors.append(f"manifest.json sprites[{sid}] 영역 규격 불일치: {rect}")
                elif rect[0] < 0 or rect[1] < 0 or rect[0] + 96 > 576 or rect[1] + 96 > 672:
                    errors.append(f"manifest.json sprites[{sid}] 아틀라스 범위 초과: {rect}")

    # 2. 전투 배경 9종
    for bg in BATTLE_BGS:
        p = ROOT / f"assets/battle_bg/{bg}.png"
        if not p.exists():
            errors.append(f"누락: {p.relative_to(ROOT)}")
        else:
            w, h = png_size(p)
            if w * 9 != h * 16:
                warnings.append(f"전투 배경 비율 확인 필요: {p.relative_to(ROOT)} ({w}x{h})")

    # 3. 초상화 (도트 얼굴 176x176 이하 정사각, 사용자 제공 원본 최대 128x128)
    for cid in PORTRAITS_STANDARD:
        p = ROOT / f"assets/portraits/{cid}.png"
        if not p.exists():
            errors.append(f"누락: {p.relative_to(ROOT)}")
        else:
            w, h = png_size(p)
            if w > 176 or h > 176 or w != h:
                errors.append(f"초상화 규격 초과: {p.relative_to(ROOT)} ({w}x{h}, 기대 <=176x176 정사각)")

    for cid in PORTRAITS_SUPPLIED:
        p = ROOT / f"assets/portraits/{cid}.png"
        if not p.exists():
            errors.append(f"누락: {p.relative_to(ROOT)}")
        else:
            w, h = png_size(p)
            if w > 128 or h > 128 or w != h:
                warnings.append(f"원본 초상화 크기 확인: {p.relative_to(ROOT)} ({w}x{h})")

    # 4. 전투 전신 스프라이트 (128~256 정사각, 화면에서는 같은 높이로 그린다)
    for cid in PORTRAITS_STANDARD + BATTLE_SPRITES_SUPPLIED:
        p = ROOT / f"assets/battle_sprites/{cid}.png"
        if not p.exists():
            errors.append(f"누락: {p.relative_to(ROOT)}")
        else:
            w, h = png_size(p)
            if w != h or not 128 <= w <= 256:
                errors.append(f"전투 스프라이트 규격 불일치: {p.relative_to(ROOT)} ({w}x{h}, 기대 128~256 정사각)")


def check_bgms(errors: list[str]) -> None:
    for bgm in BGMS:
        p = ROOT / f"music/{bgm}.ogg"
        if not p.exists():
            errors.append(f"누락: music/{bgm}.ogg")
        elif p.stat().st_size < 10_000:
            errors.append(f"BGM 파일 크기 이상: music/{bgm}.ogg ({p.stat().st_size}B)")
        else:
            with p.open("rb") as f:
                if f.read(4) != b"OggS":
                    errors.append(f"Ogg 헤더 불일치: music/{bgm}.ogg")


def check_charts(errors: list[str], warnings: list[str]) -> None:
    tracks_path = ROOT / "data/story_tracks.json"
    if not tracks_path.exists():
        errors.append("누락: data/story_tracks.json")
        return
    tracks = json.loads(tracks_path.read_text(encoding="utf-8"))
    if len(tracks) != 13:
        errors.append(f"story_tracks.json 곡 수 이상: {len(tracks)} (기대 13)")

    check_list = list(tracks.items())
    luna_osz = ROOT / "songs/story/luna_spar.osz"
    if not luna_osz.exists():
        errors.append("누락: songs/story/luna_spar.osz")
    else:
        check_list.append(("luna_spar", {"song": "Backstage Fox", "bpm": 120.0, "nps": 6.8}))

    prev_nps = 0.0
    for sid, tr in check_list:
        osz = ROOT / f"songs/story/{sid}.osz"
        if not osz.exists():
            errors.append(f"누락: songs/story/{sid}.osz")
            continue
        try:
            with zipfile.ZipFile(osz) as zf:
                names = zf.namelist()
                osu_files = [n for n in names if n.lower().endswith(".osu")]
                if len(osu_files) != 1:
                    errors.append(f"{sid}.osz: .osu 파일 수 이상 ({len(osu_files)}개)")
                    continue
                if "audio.ogg" not in names:
                    errors.append(f"{sid}.osz: audio.ogg 누락")
                else:
                    if zf.read("audio.ogg")[:4] != b"OggS":
                        errors.append(f"{sid}.osz: audio.ogg가 유효한 Ogg가 아님")

                text = zf.read(osu_files[0]).decode("utf-8", errors="replace")
        except zipfile.BadZipFile:
            errors.append(f"{sid}.osz: 손상된 ZIP 파일")
            continue

        m_title = re.search(r"^Title:(.*)$", text, re.M)
        m_cs = re.search(r"^CircleSize:(\d+)", text, re.M)
        m_tp = re.search(r"\[TimingPoints\]\s*\n([^\[\n]+)", text)
        m_ho = re.search(r"\[HitObjects\]\s*\n(.*)", text, re.S)

        if not m_title or m_title.group(1).strip() != tr["song"]:
            errors.append(f"{sid}.osz: Title 불일치 (기대 {tr['song']})")
        if not m_cs or int(m_cs.group(1)) != 4:
            errors.append(f"{sid}.osz: CircleSize가 4가 아님")
        if m_tp:
            parts = m_tp.group(1).strip().split(",")
            bpm = 60000.0 / float(parts[1])
            if abs(bpm - float(tr["bpm"])) > 0.1:
                errors.append(f"{sid}.osz: BPM 불일치 ({bpm:.2f} != {tr['bpm']})")
        else:
            errors.append(f"{sid}.osz: TimingPoints 누락")

        if not m_ho:
            errors.append(f"{sid}.osz: HitObjects 누락")
            continue

        note_lines = [ln.strip() for ln in m_ho.group(1).splitlines() if ln.strip()]
        if not note_lines:
            errors.append(f"{sid}.osz: 노트가 비어 있음")
            continue

        last_end = [-1, -1, -1, -1]
        first_t, last_t = None, 0
        overlap = 0
        for ln in note_lines:
            cols = ln.split(",")
            x, t, kind = int(cols[0]), int(cols[2]), int(cols[3])
            lane = min(3, max(0, x * 4 // 512))
            end_t = int(cols[5].split(":")[0]) if (kind & 128) else t
            if t <= last_end[lane]:
                overlap += 1
            last_end[lane] = max(t, end_t)
            if first_t is None or t < first_t:
                first_t = t
            if t > last_t:
                last_t = t

        if overlap:
            errors.append(f"{sid}.osz: 레인 중첩 노트 {overlap}개")

        span_sec = max((last_t - (first_t or 0)) / 1000.0, 1.0)
        nps = len(note_lines) / span_sec
        if abs(nps - tr["nps"]) >= 3.0:
            warnings.append(f"{sid}.osz: 평균 NPS 편차 ({nps:.1f} vs 목표 {tr['nps']})")
        if sid not in ("b01", "b13", "luna_spar"):
            if nps <= prev_nps:
                warnings.append(f"{sid}.osz: 난이도 곡선 역전 ({nps:.1f} <= 이전 {prev_nps:.1f})")
            prev_nps = nps


def check_text_hygiene(errors: list[str]) -> None:
    exts = {".gd", ".md", ".py", ".json", ".tscn", ".tres", ".txt"}
    skip_dirs = {".git", "extern", "bin", ".godot"}
    for p in ROOT.rglob("*"):
        if not p.is_file() or p.suffix not in exts:
            continue
        if any(part in skip_dirs for part in p.parts):
            continue
        if p.name == "verify_assets.py":
            continue
        txt = p.read_text(encoding="utf-8", errors="ignore")
        for term in BANNED_TERMS:
            if term in txt:
                errors.append(f"금지어 '{term}' 발견: {p.relative_to(ROOT)}")


def check_maps(errors: list[str]) -> None:
    proc = subprocess.run(
        [sys.executable, str(ROOT / "tools/check_maps.py")],
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        out = (proc.stdout + proc.stderr).strip()
        errors.append(f"맵 검사 실패:\n{out}")


def main() -> int:
    errors: list[str] = []
    warnings: list[str] = []

    check_images(errors, warnings)
    check_bgms(errors)
    check_charts(errors, warnings)
    check_text_hygiene(errors)
    check_maps(errors)

    print("=== Show to the Remilia 에셋·채보 통합 검증 ===")
    print(f"초상화: {len(PORTRAITS_STANDARD) + len(PORTRAITS_SUPPLIED)}종 | 전투 스프라이트: {len(PORTRAITS_STANDARD) + len(BATTLE_SPRITES_SUPPLIED)}종 | 배경: {len(BATTLE_BGS) + 1}종")
    print(f"필드 BGM: {len(BGMS)}곡 | 스토리 채보: 13곡 + luna_spar | 맵: 41개")

    if warnings:
        print(f"\n[경고 {len(warnings)}건]")
        for w in warnings:
            print("  -", w)
    if errors:
        print(f"\n[오류 {len(errors)}건]")
        for e in errors:
            print("  -", e)
        return 1

    print("\n결과: 모든 에셋·음원·채보·맵 검증을 통과했습니다.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
