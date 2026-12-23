"""Show to the Remilia 캐릭터·오브젝트·애니메이션·VFX 스프라이트 아틀라스 생성기.

사용법: python3 tools/build_atlases.py
"""
from __future__ import annotations

import json
import math
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "atlases"
HD_PORTRAITS = {"luna", "lion", "lion_alt", "remilia", "cub"}

ATLAS_SPECS = [
    ("battle_sprites", ROOT / "assets" / "battle_sprites", 128, 4, None),
    ("portraits", ROOT / "assets" / "portraits", 64, 6, lambda p: p.stem not in HD_PORTRAITS),
    ("portraits_hd", ROOT / "assets" / "portraits", 128, 3, lambda p: p.stem in HD_PORTRAITS),
    ("sprites", ROOT / "assets" / "sprites", 32, 6, None),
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
        if im.size != (cell, cell):
            im = im.resize((cell, cell), Image.Resampling.LANCZOS if cell >= 128 else Image.Resampling.NEAREST)
        x = (idx % cols) * cell
        y = (idx // cols) * cell
        sheet.paste(im, (x, y), im)
        regions[cid] = [x, y, cell, cell]

    out_png = OUT_DIR / f"{name}_atlas.png"
    sheet.save(out_png)
    print(f"OK  {out_png.relative_to(ROOT)}  ({sheet.width}x{sheet.height}, {len(pngs)} sprites)")
    return {
        "texture": f"res://assets/atlases/{name}_atlas.png",
        "cell": [cell, cell],
        "size": [sheet.width, sheet.height],
        "regions": regions,
    }


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    manifest: dict[str, dict] = {}
    for name, src_dir, cell, cols, pred in ATLAS_SPECS:
        manifest[name] = build_atlas(name, src_dir, cell, cols, pred)
    manifest_path = OUT_DIR / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"OK  {manifest_path.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
