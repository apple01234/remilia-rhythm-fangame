"""Show to the Remilia 캐릭터·오브젝트·애니메이션·VFX 스프라이트 아틀라스 생성기.

사용법:
  python3 tools/build_atlases.py
  python3 tools/build_atlases.py --only sprites
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "atlases"
HD_PORTRAITS = {"luna", "luna_alt", "lion", "lion_alt", "remilia", "remilia_alt", "remilia_chibi", "cub"}

ATLAS_SPECS = [
    ("battle_sprites", ROOT / "assets" / "battle_sprites", 256, 7, None),
    ("portraits", ROOT / "assets" / "portraits", 176, 7, lambda p: p.stem not in HD_PORTRAITS),
    ("portraits_hd", ROOT / "assets" / "portraits", 128, 3, lambda p: p.stem in HD_PORTRAITS),
    ("sprites", ROOT / "assets" / "sprites", 96, 6, None),
    ("objects", ROOT / "assets" / "objects", 48, 4, None),
    ("player_anim", ROOT / "assets" / "player_anim", 48, 4, None),
    ("vfx", ROOT / "assets" / "vfx", 48, 4, None),
]


def build_atlas(name: str, src_dir: Path, cell: int, cols: int, pred) -> dict:
    pngs = sorted(src_dir.glob("*.png"))
    if pred is not None:
        pngs = [p for p in pngs if pred(p)]
    if not pngs:
        raise RuntimeError(f"No PNG files found in {src_dir} for {name}")
    rows = math.ceil(len(pngs) / cols)
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (0, 0, 0, 0))
    regions: dict[str, list[int]] = {}

    for idx, path in enumerate(pngs):
        cid = path.stem
        im = Image.open(path).convert("RGBA")
        # 칸보다 작은 그림은 도트가 뭉개지지 않게 원래 크기로 담는다
        if max(im.size) > cell:
            print(f"WARN {path.relative_to(ROOT)} is {im.size[0]}x{im.size[1]}, resizing to {cell}x{cell}")
            im = im.resize((cell, cell), Image.Resampling.NEAREST)
        x = (idx % cols) * cell
        y = (idx // cols) * cell
        sheet.paste(im, (x, y))
        regions[cid] = [x, y, im.width, im.height]

    out_png = OUT_DIR / f"{name}_atlas.png"
    sheet.save(out_png)
    print(f"OK  {out_png.relative_to(ROOT)}  ({sheet.width}x{sheet.height}, {len(pngs)} sprites)")
    return {
        "texture": f"res://assets/atlases/{name}_atlas.png",
        "cell": [cell, cell],
        "size": [sheet.width, sheet.height],
        "regions": regions,
    }


def parse_args() -> argparse.Namespace:
    valid_names = [spec[0] for spec in ATLAS_SPECS]
    parser = argparse.ArgumentParser(description="Build sprite/object/portrait/VFX atlases.")
    parser.add_argument(
        "--only",
        nargs="+",
        metavar="ATLAS",
        help=f"Rebuild only the specified atlas(es) and update only their manifest entries. Choices: {', '.join(valid_names)}",
    )
    args = parser.parse_args()
    if args.only is not None:
        selected: list[str] = []
        for item in args.only:
            for part in item.split(","):
                part = part.strip()
                if not part:
                    continue
                if part not in valid_names:
                    parser.error(f"Unknown atlas '{part}'. Valid choices: {', '.join(valid_names)}")
                if part not in selected:
                    selected.append(part)
        if not selected:
            parser.error("--only requires at least one atlas name.")
        args.only = selected
    return args


def main() -> None:
    args = parse_args()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    manifest_path = OUT_DIR / "manifest.json"

    if args.only is not None:
        if not manifest_path.exists():
            raise RuntimeError(f"Cannot use --only without existing {manifest_path.relative_to(ROOT)}")
        existing = json.loads(manifest_path.read_text(encoding="utf-8"))
        selected = set(args.only)
        manifest: dict[str, dict] = {}
        for name, src_dir, cell, cols, pred in ATLAS_SPECS:
            if name in selected:
                manifest[name] = build_atlas(name, src_dir, cell, cols, pred)
            elif name in existing:
                manifest[name] = existing[name]
        for k, v in existing.items():
            if k not in manifest:
                manifest[k] = v
    else:
        manifest = {}
        for name, src_dir, cell, cols, pred in ATLAS_SPECS:
            manifest[name] = build_atlas(name, src_dir, cell, cols, pred)

    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"OK  {manifest_path.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
