#!/usr/bin/env python3
"""Prepare 512x512 RGBA Live2D bust-up rig textures from chroma-keyed key art.

Features:
- Automatic background key-color estimation from corner patches (expected #00FF00).
- Two-stage chroma-key matting using green-excess + HSV hue/saturation weighting
  so interior background pockets (hair gaps, arms, wings, twin tails) are cleanly
  removed while protecting cyan, blue, gold, crimson, white, lavender, and skin tones.
- Connected-component cleanup to strip stray dust specks.
- Mathematical green-background un-premultiplication + edge-band despill.
- Tight auto-crop, proportional scaling with comfortable headroom and left/right
  margins, horizontal centering, and bottom-aligned 512x512 RGBA output.
- Alpha coverage and border-transparency verification report.

Usage:
  python3 tools/prepare_live2d_rigs.py --char remilia --src path/to/remilia.jpg
  python3 tools/prepare_live2d_rigs.py --sources sources.json
  python3 tools/prepare_live2d_rigs.py --contact-sheet /tmp/l2d_rigs_check.png
"""

from __future__ import annotations

import argparse
import json
import sys
from collections import deque
from pathlib import Path
from typing import Dict, Iterable, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw

OUT_SIZE = 512
DEFAULT_OUT_DIR = Path("assets/live2d/rigs")
CHARACTER_ORDER = [
    "remilia",
    "lion",
    "luna",
    "champ",
    "icedj",
    "keeper",
    "noodle_master",
]


def estimate_bg_color(rgb: np.ndarray) -> np.ndarray:
    """Estimate chroma-key background RGB from the four corner patches."""
    h, w, _ = rgb.shape
    patch = max(8, min(h, w) // 32)
    corners = np.concatenate(
        [
            rgb[:patch, :patch].reshape(-1, 3),
            rgb[:patch, w - patch :].reshape(-1, 3),
            rgb[h - patch :, :patch].reshape(-1, 3),
            rgb[h - patch :, w - patch :].reshape(-1, 3),
        ],
        axis=0,
    )
    # Use upper corners primarily in case the character's bottom hem touches lower corners.
    upper = np.concatenate(
        [
            rgb[:patch, :patch].reshape(-1, 3),
            rgb[:patch, w - patch :].reshape(-1, 3),
        ],
        axis=0,
    )
    # Pick pixels where green strongly dominates red & blue.
    for pool in (upper, corners):
        excess = pool[:, 1] - np.maximum(pool[:, 0], pool[:, 2])
        green_mask = excess > 80.0
        if np.count_nonzero(green_mask) >= 16:
            return np.median(pool[green_mask], axis=0)
    return np.array([0.0, 255.0, 0.0], dtype=np.float32)


def rgb_to_hsv_np(rgb_01: np.ndarray) -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Vectorized RGB [0..1] -> HSV (H degrees [0..360), S [0..1], V [0..1])."""
    r, g, b = rgb_01[..., 0], rgb_01[..., 1], rgb_01[..., 2]
    cmax = np.maximum(np.maximum(r, g), b)
    cmin = np.minimum(np.minimum(r, g), b)
    delta = cmax - cmin

    h = np.zeros_like(cmax)
    nonzero = delta > 1e-6

    r_mask = nonzero & (cmax == r)
    g_mask = nonzero & (cmax == g) & ~r_mask
    b_mask = nonzero & (cmax == b) & ~r_mask & ~g_mask

    h[r_mask] = (60.0 * ((g[r_mask] - b[r_mask]) / delta[r_mask]) + 360.0) % 360.0
    h[g_mask] = 60.0 * ((b[g_mask] - r[g_mask]) / delta[g_mask]) + 120.0
    h[b_mask] = 60.0 * ((r[b_mask] - g[b_mask]) / delta[b_mask]) + 240.0

    s = np.where(cmax > 1e-6, delta / np.maximum(cmax, 1e-6), 0.0)
    v = cmax
    return h, s, v


def remove_small_islands(alpha: np.ndarray, min_area: int = 120) -> np.ndarray:
    """Drop tiny disconnected foreground islands (noise specks/JPEG artifacts)."""
    h, w = alpha.shape
    fg = alpha > 24
    visited = np.zeros((h, w), dtype=bool)
    keep = np.zeros((h, w), dtype=bool)

    for y in range(h):
        for x in range(w):
            if not fg[y, x] or visited[y, x]:
                continue
            comp: List[Tuple[int, int]] = []
            q = deque([(y, x)])
            visited[y, x] = True
            while q:
                cy, cx = q.popleft()
                comp.append((cy, cx))
                if cy > 0 and fg[cy - 1, cx] and not visited[cy - 1, cx]:
                    visited[cy - 1, cx] = True
                    q.append((cy - 1, cx))
                if cy + 1 < h and fg[cy + 1, cx] and not visited[cy + 1, cx]:
                    visited[cy + 1, cx] = True
                    q.append((cy + 1, cx))
                if cx > 0 and fg[cy, cx - 1] and not visited[cy, cx - 1]:
                    visited[cy, cx - 1] = True
                    q.append((cy, cx - 1))
                if cx + 1 < w and fg[cy, cx + 1] and not visited[cy, cx + 1]:
                    visited[cy, cx + 1] = True
                    q.append((cy, cx + 1))
            if len(comp) >= min_area:
                for cy, cx in comp:
                    keep[cy, cx] = True

    cleaned = np.where(keep | (alpha <= 24), alpha, 0).astype(np.uint8)
    # Also zero out faint alpha dust strictly away from kept components via 2px dilation mask.
    dilated = dilate_mask(keep, radius=2)
    cleaned = np.where(dilated, cleaned, 0).astype(np.uint8)
    return cleaned


def dilate_mask(mask: np.ndarray, radius: int = 2) -> np.ndarray:
    """Fast binary dilation using shifted ORs (Chebyshev ball)."""
    out = mask.copy()
    h, w = mask.shape
    for _ in range(radius):
        cur = out.copy()
        if h > 1:
            out[1:, :] |= cur[:-1, :]
            out[:-1, :] |= cur[1:, :]
        if w > 1:
            out[:, 1:] |= cur[:, :-1]
            out[:, :-1] |= cur[:, 1:]
    return out


def erode_mask(mask: np.ndarray, radius: int = 1) -> np.ndarray:
    """Fast binary erosion using shifted ANDs."""
    return ~dilate_mask(~mask, radius=radius)


def flood_fill_bg_cleanup(alpha: np.ndarray, green_excess: np.ndarray, threshold: float = 16.0) -> np.ndarray:
    """Flood-fill from image borders across weak-green fringe pixels to eliminate outer halos."""
    h, w = alpha.shape
    candidate = (alpha < 210) & (green_excess > threshold)
    visited = np.zeros((h, w), dtype=bool)
    q: deque[Tuple[int, int]] = deque()

    def try_push(y: int, x: int) -> None:
        if not visited[y, x] and (alpha[y, x] == 0 or candidate[y, x]):
            visited[y, x] = True
            q.append((y, x))

    for x in range(w):
        try_push(0, x)
        try_push(h - 1, x)
    for y in range(h):
        try_push(y, 0)
        try_push(y, w - 1)

    while q:
        cy, cx = q.popleft()
        if cy > 0:
            try_push(cy - 1, cx)
        if cy + 1 < h:
            try_push(cy + 1, cx)
        if cx > 0:
            try_push(cy, cx - 1)
        if cx + 1 < w:
            try_push(cy, cx + 1)

    # Zero out outer border fringe pixels that remain mildly green-contaminated.
    kill = visited & candidate & (alpha < 140)
    return np.where(kill, 0, alpha).astype(np.uint8)


def key_green_background(
    img: Image.Image,
    low_excess: float = 20.0,
    high_excess: float = 82.0,
    min_island_area: int = 120,
    despill_radius: int = 4,
) -> Image.Image:
    """Remove solid #00FF00 chroma-key background with edge despill & un-premultiplication."""
    rgb = np.asarray(img.convert("RGB"), dtype=np.float32)
    bg = estimate_bg_color(rgb)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]

    max_rb = np.maximum(r, b)
    green_excess = g - max_rb

    # Hue/saturation check so we only key pixels near chroma-key green (~120 deg)
    # and never touch cyan (~180-200 deg), blue (~210-250 deg), or gold (~40-55 deg).
    hue, sat, val = rgb_to_hsv_np(rgb / 255.0)
    hue_dist_green = np.minimum(np.abs(hue - 120.0), 360.0 - np.abs(hue - 120.0))
    # Full green-key eligibility inside 82..158 deg; fade out sharply outside.
    hue_gate = np.clip((42.0 - hue_dist_green) / 14.0, 0.0, 1.0)
    # Also allow very strong green excess even on JPEG-shifted bright edges.
    strong_excess = np.clip((green_excess - 32.0) / 30.0, 0.0, 1.0)
    key_weight = np.maximum(hue_gate * np.clip((sat - 0.14) / 0.18, 0.0, 1.0), strong_excess)

    # Distance to estimated background color for clean ramp on dark anti-aliased outlines.
    raw_t = np.clip((green_excess - low_excess) / max(high_excess - low_excess, 1.0), 0.0, 1.0)
    # Smoothstep curve for natural hair/wing edge feathering.
    raw_t = raw_t * raw_t * (3.0 - 2.0 * raw_t)
    bg_prob = raw_t * key_weight

    # Force definite background pixels to 0 and definitely-not-green pixels to 1.
    alpha_f = np.clip(1.0 - bg_prob, 0.0, 1.0)
    # Snap near-pure background (e.g. slight JPEG block noise in #00FF00).
    alpha_f[green_excess > high_excess] = 0.0
    # Snap solidly opaque non-green pixels (cyan/blue/gold/red/white/dark outlines).
    protect_mask = (hue_dist_green > 42.0) & (green_excess < 18.0)
    alpha_f[protect_mask] = 1.0
    # Clean very faint edge tails.
    alpha_f[alpha_f < 0.04] = 0.0
    alpha_f[alpha_f > 0.96] = 1.0

    alpha_u8 = (alpha_f * 255.0 + 0.5).astype(np.uint8)
    alpha_u8 = flood_fill_bg_cleanup(alpha_u8, green_excess, threshold=16.0)
    alpha_u8 = remove_small_islands(alpha_u8, min_area=min_island_area)

    # Recompute normalized alpha after cleanup for un-premultiplication.
    a = alpha_u8.astype(np.float32) / 255.0
    bg_g = float(max(bg[1], 200.0))

    # Edge band: foreground pixels close to transparency get un-premultiplied and despilled.
    transparent = alpha_u8 < 250
    edge_band = dilate_mask(transparent, radius=despill_radius) & (alpha_u8 > 0)
    semi = (alpha_u8 > 0) & (alpha_u8 < 250)

    out_r = r.copy()
    out_g = g.copy()
    out_b = b.copy()

    # Un-premultiply green background contribution on semi-transparent edge pixels.
    safe_a = np.maximum(a, 0.18)
    unp_r = np.clip((r - (1.0 - a) * bg[0]) / safe_a, 0.0, 255.0)
    unp_b = np.clip((b - (1.0 - a) * bg[2]) / safe_a, 0.0, 255.0)
    unp_g = np.clip((g - (1.0 - a) * bg_g) / safe_a, 0.0, 255.0)
    # Clamp despilled green against max(R, B) to eliminate residual green halo.
    unp_g = np.minimum(unp_g, np.maximum(unp_r, unp_b))

    out_r = np.where(semi, unp_r, out_r)
    out_g = np.where(semi, unp_g, out_g)
    out_b = np.where(semi, unp_b, out_b)

    # Despill solid pixels inside the edge band (protects white/lavender/cyan/blue/gold/red).
    # For pixels with g > max(r, b) near green hue, gently clamp g -> max(r, b).
    band_spill = edge_band & ~semi & (out_g > np.maximum(out_r, out_b)) & (hue_dist_green < 55.0)
    cap_g = np.maximum(out_r, out_b)
    # Preserve mild warmth/coolness on bright white hair by capping directly at max(r, b).
    out_g = np.where(band_spill, cap_g, out_g)

    # Additional subtle global spill pass for any leftover bright green cast near interior holes.
    # (Safe because none of the 7 characters wear bright pure green.)
    strong_spill = (alpha_u8 > 0) & ((out_g - np.maximum(out_r, out_b)) > 6.0) & (hue_dist_green < 40.0)
    out_g = np.where(strong_spill, np.maximum(out_r, out_b), out_g)

    rgba = np.stack([out_r, out_g, out_b, alpha_u8.astype(np.float32)], axis=-1)
    rgba = np.clip(rgba + 0.5, 0, 255).astype(np.uint8)
    # Strictly zero RGB on fully transparent pixels for clean PNG compression & filtering.
    rgba[rgba[..., 3] == 0] = 0
    return Image.fromarray(rgba, mode="RGBA")


def compose_bust_512(
    rgba_img: Image.Image,
    out_size: int = OUT_SIZE,
    top_margin: int = 20,
    side_margin: int = 16,
    bottom_margin: int = 0,
) -> Tuple[Image.Image, Dict[str, object]]:
    """Auto-crop non-transparent bbox, scale proportionally, center X, bottom-align Y on 512x512."""
    arr = np.asarray(rgba_img)
    alpha = arr[..., 3]
    ys, xs = np.where(alpha > 16)
    if xs.size == 0 or ys.size == 0:
        raise ValueError("Image became completely transparent after chroma keying!")

    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    crop = rgba_img.crop((x0, y0, x1, y1))

    cw, ch = crop.size
    avail_w = out_size - 2 * side_margin
    avail_h = out_size - top_margin - bottom_margin
    scale = min(avail_w / cw, avail_h / ch)
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))

    # Premultiplied-alpha Lanczos resize prevents dark/dirty edge bleeding during downsampling.
    c_arr = np.asarray(crop, dtype=np.float32)
    a_norm = c_arr[..., 3:4] / 255.0
    pm_rgb = c_arr[..., :3] * a_norm
    pm_rgba = np.concatenate([pm_rgb, c_arr[..., 3:4]], axis=-1)
    pm_img = Image.fromarray(np.clip(pm_rgba + 0.5, 0, 255).astype(np.uint8), mode="RGBA")
    resized_pm = pm_img.resize((nw, nh), Image.Resampling.LANCZOS)

    r_arr = np.asarray(resized_pm, dtype=np.float32)
    ra = r_arr[..., 3:4] / 255.0
    out_rgb = np.where(ra > 1e-4, r_arr[..., :3] / np.maximum(ra, 1e-4), 0.0)
    # Prevent 1-LSB quantization during un-premultiplication from re-introducing green fringe.
    semi_out = (r_arr[..., 3] > 0) & (r_arr[..., 3] < 245)
    max_rb_out = np.maximum(out_rgb[..., 0], out_rgb[..., 2])
    out_rgb[..., 1] = np.where(semi_out & (out_rgb[..., 1] > max_rb_out), max_rb_out, out_rgb[..., 1])
    out_arr = np.concatenate([np.clip(out_rgb + 0.5, 0, 255), r_arr[..., 3:4]], axis=-1).astype(np.uint8)
    out_arr[out_arr[..., 3] == 0] = 0
    resized = Image.fromarray(out_arr, mode="RGBA")

    canvas = Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    px = (out_size - nw) // 2
    py = out_size - bottom_margin - nh
    canvas.paste(resized, (px, py))

    # Gather verification stats.
    final = np.asarray(canvas)
    fa = final[..., 3]
    total = out_size * out_size
    cov = float(np.count_nonzero(fa > 16)) / total * 100.0
    # Check remaining strong green pixels anywhere in foreground.
    fr, fg_c, fb = final[..., 0].astype(np.float32), final[..., 1].astype(np.float32), final[..., 2].astype(np.float32)
    g_spill = int(np.count_nonzero((fa > 16) & ((fg_c - np.maximum(fr, fb)) > 20.0)))
    stats = {
        "src_size": list(rgba_img.size),
        "crop_bbox": [x0, y0, x1, y1],
        "placed_size": [nw, nh],
        "placed_xy": [px, py],
        "alpha_coverage_pct": round(cov, 2),
        "border_top_opaque": int(np.count_nonzero(fa[0, :] > 16)),
        "border_left_opaque": int(np.count_nonzero(fa[:, 0] > 16)),
        "border_right_opaque": int(np.count_nonzero(fa[:, -1] > 16)),
        "border_bottom_opaque": int(np.count_nonzero(fa[-1, :] > 16)),
        "green_spill_px": g_spill,
    }
    return canvas, stats


def build_contact_sheet(rig_dir: Path, out_path: Path, char_ids: Optional[Iterable[str]] = None) -> None:
    """Render all available rigs side-by-side over dark slate and checkerboard backdrops."""
    ids = list(char_ids) if char_ids else [c for c in CHARACTER_ORDER if (rig_dir / f"{c}.png").exists()]
    if not ids:
        raise SystemExit(f"No rig PNGs found in {rig_dir}")

    tile = 320
    pad = 16
    cols = min(len(ids), 4)
    rows = (len(ids) + cols - 1) * 2 // cols  # top row(s) checkerboard, bottom row(s) dark
    row_pairs = (len(ids) + cols - 1) // cols

    w = cols * tile + (cols + 1) * pad
    h = row_pairs * 2 * (tile + 28) + pad
    sheet = Image.new("RGBA", (w, h), (22, 18, 30, 255))
    draw = ImageDraw.Draw(sheet)

    def make_checker(size: int, step: int = 16) -> Image.Image:
        ch = Image.new("RGBA", (size, size), (210, 210, 215, 255))
        cd = ImageDraw.Draw(ch)
        for yy in range(0, size, step):
            for xx in range(0, size, step):
                if ((xx // step) + (yy // step)) % 2 == 1:
                    cd.rectangle([xx, yy, xx + step - 1, yy + step - 1], fill=(150, 150, 160, 255))
        return ch

    checker = make_checker(tile)
    dark = Image.new("RGBA", (tile, tile), (24, 18, 34, 255))

    for i, cid in enumerate(ids):
        col = i % cols
        rp = i // cols
        rig = Image.open(rig_dir / f"{cid}.png").convert("RGBA").resize((tile, tile), Image.Resampling.LANCZOS)

        for mode_idx, (label, bg) in enumerate([("checker", checker), ("dark", dark)]):
            row = rp * 2 + mode_idx
            x = pad + col * (tile + pad)
            y = pad + row * (tile + 28)
            comp = bg.copy()
            comp.alpha_composite(rig)
            sheet.paste(comp, (x, y + 20))
            draw.text((x + 4, y + 2), f"{cid} ({label})", fill=(240, 235, 255, 255))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, "PNG")
    print(f"Contact sheet saved: {out_path} ({sheet.size[0]}x{sheet.size[1]}, {len(ids)} rigs)")


def process_one(
    char_id: str,
    src_path: Path,
    out_dir: Path,
    low_excess: float = 20.0,
    high_excess: float = 82.0,
    top_margin: int = 20,
    side_margin: int = 16,
    bottom_margin: int = 0,
) -> Dict[str, object]:
    img = Image.open(src_path)
    keyed = key_green_background(img, low_excess=low_excess, high_excess=high_excess)
    final_img, stats = compose_bust_512(
        keyed,
        out_size=OUT_SIZE,
        top_margin=top_margin,
        side_margin=side_margin,
        bottom_margin=bottom_margin,
    )
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / f"{char_id}.png"
    final_img.save(out_path, "PNG", optimize=True)
    stats["char_id"] = char_id
    stats["out_path"] = str(out_path)
    stats["file_bytes"] = out_path.stat().st_size
    print(
        f"[{char_id}] {out_path} | 512x512 RGBA ({stats['file_bytes']} B) | "
        f"cov={stats['alpha_coverage_pct']}% | "
        f"borders T={stats['border_top_opaque']} L={stats['border_left_opaque']} "
        f"R={stats['border_right_opaque']} B={stats['border_bottom_opaque']} | "
        f"green_spill_px={stats['green_spill_px']}"
    )
    return stats


def main() -> int:
    parser = argparse.ArgumentParser(description="Prepare 512x512 RGBA Live2D bust-up rigs.")
    parser.add_argument("--char", help="Single character id to process")
    parser.add_argument("--src", type=Path, help="Source image path for --char")
    parser.add_argument("--sources", type=Path, help="JSON file mapping char_id -> source path")
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR, help="Output directory")
    parser.add_argument("--low-excess", type=float, default=20.0)
    parser.add_argument("--high-excess", type=float, default=82.0)
    parser.add_argument("--top-margin", type=int, default=20)
    parser.add_argument("--side-margin", type=int, default=16)
    parser.add_argument("--bottom-margin", type=int, default=0)
    parser.add_argument("--contact-sheet", type=Path, help="Optional contact sheet output PNG path")
    parser.add_argument("--decompose", action="store_true", help="Also run multi-part Live2D layer decomposition when supported")
    args = parser.parse_args()

    processed_ids: List[str] = []
    if args.char and args.src:
        process_one(
            args.char,
            args.src,
            args.out_dir,
            low_excess=args.low_excess,
            high_excess=args.high_excess,
            top_margin=args.top_margin,
            side_margin=args.side_margin,
            bottom_margin=args.bottom_margin,
        )
        processed_ids.append(args.char)
    elif args.sources:
        mapping: Dict[str, str] = json.loads(args.sources.read_text(encoding="utf-8"))
        for cid, sp in mapping.items():
            process_one(
                cid,
                Path(sp),
                args.out_dir,
                low_excess=args.low_excess,
                high_excess=args.high_excess,
                top_margin=args.top_margin,
                side_margin=args.side_margin,
                bottom_margin=args.bottom_margin,
            )
            processed_ids.append(cid)
    elif not args.contact_sheet and not args.decompose:
        parser.error("Provide --char + --src, --sources <json>, --decompose, or --contact-sheet <png>.")

    if args.decompose:
        import decompose_live2d_rigs as decomp

        targets = processed_ids if processed_ids else sorted(decomp.DECOMPOSERS.keys())
        for cid in targets:
            if cid in decomp.DECOMPOSERS and (args.out_dir / f"{cid}.png").exists():
                manifest = decomp.DECOMPOSERS[cid](args.out_dir / f"{cid}.png", args.out_dir)
                print(f"[decompose:{cid}] {len(manifest['parts'])} parts -> {args.out_dir / cid}/rig.userdata3.json")

    if args.contact_sheet:
        build_contact_sheet(args.out_dir, args.contact_sheet)
    elif not processed_ids and not args.decompose:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
