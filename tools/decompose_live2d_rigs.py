#!/usr/bin/env python3
"""Decompose 512x512 Live2D bust-up illustrations into truly separated layered parts.

Generates per-character directories under `assets/live2d/rigs/<char_id>/`:
  - Individual tight-cropped transparent RGBA part PNGs (back hair / twintails,
    wings, ribbons, ears, torso with extended neck, left/right arms, clean
    inpainted head_base, left/right eye sclera + iris + upper lash, eyebrows,
    mouth_closed, side hair locks, front bangs, headset/accessories).
  - `rig.userdata3.json` manifest (automatically exported by Godot's export
    include_filter `*.userdata3.json` alongside imported PNGs) with exact pixel
    bboxes, pivots, z-order slots, skin/lip palettes, and Live2D deformer metadata.

Usage:
  python3 tools/decompose_live2d_rigs.py --all
  python3 tools/decompose_live2d_rigs.py --char luna --qa-dir /tmp/l2d_qa
"""

from __future__ import annotations

import argparse
import json
from collections import deque
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

DEFAULT_RIGS_DIR = Path("assets/live2d/rigs")
PAD_PX = 4


# ---------------------------------------------------------------------------
# Mask & Image Processing Primitives (Pure NumPy + Pillow)
# ---------------------------------------------------------------------------

def poly_mask(shape: Tuple[int, int], points: Sequence[Tuple[float, float]], feather: float = 0.0) -> np.ndarray:
    """Rasterize a polygon into a float32 [0..1] mask of (H, W)."""
    h, w = shape
    img = Image.new("L", (w, h), 0)
    draw = ImageDraw.Draw(img)
    draw.polygon([(float(x), float(y)) for x, y in points], fill=255)
    if feather > 0.0:
        img = img.filter(ImageFilter.GaussianBlur(radius=feather))
    return np.asarray(img, dtype=np.float32) / 255.0


def ellipse_mask(
    shape: Tuple[int, int],
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    angle_deg: float = 0.0,
    feather: float = 1.2,
) -> np.ndarray:
    """Smooth antialiased rotated ellipse mask in float32 [0..1]."""
    h, w = shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx = xx - cx
    dy = yy - cy
    if abs(angle_deg) > 1e-4:
        rad = np.deg2rad(angle_deg)
        ca, sa = np.cos(rad), np.sin(rad)
        rx_p = dx * ca + dy * sa
        ry_p = -dx * sa + dy * ca
        dx, dy = rx_p, ry_p
    d = np.sqrt((dx / max(rx, 0.5)) ** 2 + (dy / max(ry, 0.5)) ** 2)
    edge = max(feather / max(min(rx, ry), 1.0), 0.02)
    t = np.clip((1.0 + edge * 0.5 - d) / edge, 0.0, 1.0)
    return (t * t * (3.0 - 2.0 * t)).astype(np.float32)


def blur_float(arr: np.ndarray, radius: float) -> np.ndarray:
    """Gaussian blur a single-channel float32 [0..1] array via Pillow."""
    if radius <= 0.0:
        return arr.copy()
    u8 = np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8)
    blurred = Image.fromarray(u8, mode="L").filter(ImageFilter.GaussianBlur(radius=radius))
    return np.asarray(blurred, dtype=np.float32) / 255.0


def dilate_bool(mask: np.ndarray, radius: int = 1) -> np.ndarray:
    """Fast 8-connected binary dilation."""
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
        if h > 1 and w > 1:
            out[1:, 1:] |= cur[:-1, :-1]
            out[1:, :-1] |= cur[:-1, 1:]
            out[:-1, 1:] |= cur[1:, :-1]
            out[:-1, :-1] |= cur[1:, 1:]
    return out


def erode_bool(mask: np.ndarray, radius: int = 1) -> np.ndarray:
    return ~dilate_bool(~mask, radius=radius)


def connected_from_seeds(mask: np.ndarray, seeds: np.ndarray) -> np.ndarray:
    """Return pixels in `mask` connected (4-neighbor) to any True pixel in `seeds`."""
    h, w = mask.shape
    visited = np.zeros((h, w), dtype=bool)
    start = mask & seeds
    ys, xs = np.where(start)
    q: deque[Tuple[int, int]] = deque()
    for y, x in zip(ys.tolist(), xs.tolist()):
        visited[y, x] = True
        q.append((y, x))
    while q:
        cy, cx = q.popleft()
        if cy > 0 and mask[cy - 1, cx] and not visited[cy - 1, cx]:
            visited[cy - 1, cx] = True
            q.append((cy - 1, cx))
        if cy + 1 < h and mask[cy + 1, cx] and not visited[cy + 1, cx]:
            visited[cy + 1, cx] = True
            q.append((cy + 1, cx))
        if cx > 0 and mask[cy, cx - 1] and not visited[cy, cx - 1]:
            visited[cy, cx - 1] = True
            q.append((cy, cx - 1))
        if cx + 1 < w and mask[cy, cx + 1] and not visited[cy, cx + 1]:
            visited[cy, cx + 1] = True
            q.append((cy, cx + 1))
    return visited


def keep_large_components(mask: np.ndarray, min_area: int = 32) -> np.ndarray:
    h, w = mask.shape
    visited = np.zeros((h, w), dtype=bool)
    out = np.zeros((h, w), dtype=bool)
    ys, xs = np.where(mask)
    for y, x in zip(ys.tolist(), xs.tolist()):
        if visited[y, x]:
            continue
        comp: List[Tuple[int, int]] = []
        q = deque([(y, x)])
        visited[y, x] = True
        while q:
            cy, cx = q.popleft()
            comp.append((cy, cx))
            for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not visited[ny, nx]:
                    visited[ny, nx] = True
                    q.append((ny, nx))
        if len(comp) >= min_area:
            for cy, cx in comp:
                out[cy, cx] = True
    return out


def rgb_to_hsv(rgb_01: np.ndarray) -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    r, g, b = rgb_01[..., 0], rgb_01[..., 1], rgb_01[..., 2]
    cmax = np.maximum(np.maximum(r, g), b)
    cmin = np.minimum(np.minimum(r, g), b)
    delta = cmax - cmin
    h = np.zeros_like(cmax)
    nz = delta > 1e-6
    rm = nz & (cmax == r)
    gm = nz & (cmax == g) & ~rm
    bm = nz & (cmax == b) & ~rm & ~gm
    h[rm] = (60.0 * ((g[rm] - b[rm]) / delta[rm]) + 360.0) % 360.0
    h[gm] = 60.0 * ((b[gm] - r[gm]) / delta[gm]) + 120.0
    h[bm] = 60.0 * ((r[bm] - g[bm]) / delta[bm]) + 240.0
    s = np.where(cmax > 1e-6, delta / np.maximum(cmax, 1e-6), 0.0)
    return h, s, cmax


def inpaint_harmonic(
    rgb: np.ndarray,
    hole_mask: np.ndarray,
    source_mask: np.ndarray,
    iterations: int = 160,
    vertical_bias: float = 0.5,
) -> np.ndarray:
    """Material-restricted harmonic inpainting inside `hole_mask` using `source_mask`."""
    out = rgb.astype(np.float32).copy()
    hole = hole_mask.astype(bool)
    src = source_mask.astype(bool) & ~hole
    if not np.any(hole) or not np.any(src):
        return out

    ys, xs = np.where(hole)
    h, w = hole.shape
    y0 = max(0, int(ys.min()) - 24)
    y1 = min(h, int(ys.max()) + 25)
    x0 = max(0, int(xs.min()) - 24)
    x1 = min(w, int(xs.max()) + 25)

    sub_rgb = out[y0:y1, x0:x1].copy()
    sub_hole = hole[y0:y1, x0:x1]
    sub_src = src[y0:y1, x0:x1]
    if not np.any(sub_src):
        med = np.median(rgb[src], axis=0)
        out[hole] = med
        return out

    known = sub_src.copy()
    remaining = sub_hole.copy()
    fallback_col = np.median(sub_rgb[sub_src], axis=0)
    for _ in range(max(sub_hole.shape) + 4):
        if not np.any(remaining):
            break
        acc = np.zeros_like(sub_rgb)
        cnt = np.zeros(sub_hole.shape, dtype=np.float32)
        for dy, dx, wt in ((-1, 0, vertical_bias), (1, 0, vertical_bias), (0, -1, 1.0 - vertical_bias), (0, 1, 1.0 - vertical_bias)):
            sy0 = max(0, -dy)
            sy1 = sub_hole.shape[0] - max(0, dy)
            sx0 = max(0, -dx)
            sx1 = sub_hole.shape[1] - max(0, dx)
            ty0 = max(0, dy)
            ty1 = sub_hole.shape[0] - max(0, -dy)
            tx0 = max(0, dx)
            tx1 = sub_hole.shape[1] - max(0, -dx)
            k = known[sy0:sy1, sx0:sx1].astype(np.float32) * wt
            acc[ty0:ty1, tx0:tx1] += sub_rgb[sy0:sy1, sx0:sx1] * k[..., None]
            cnt[ty0:ty1, tx0:tx1] += k
        frontier = remaining & (cnt > 1e-5)
        if not np.any(frontier):
            sub_rgb[remaining] = fallback_col
            known[remaining] = True
            break
        sub_rgb[frontier] = acc[frontier] / cnt[frontier, None]
        known[frontier] = True
        remaining[frontier] = False

    valid = (sub_src | sub_hole).astype(np.float32)
    wv = float(np.clip(vertical_bias, 0.15, 0.85))
    wh = 1.0 - wv
    for _ in range(iterations):
        num = np.zeros_like(sub_rgb)
        den = np.zeros(sub_hole.shape, dtype=np.float32)
        w_u = valid[:-1, :] * wv
        num[1:, :] += sub_rgb[:-1, :] * w_u[..., None]
        den[1:, :] += w_u
        w_d = valid[1:, :] * wv
        num[:-1, :] += sub_rgb[1:, :] * w_d[..., None]
        den[:-1, :] += w_d
        w_l = valid[:, :-1] * wh
        num[:, 1:] += sub_rgb[:, :-1] * w_l[..., None]
        den[:, 1:] += w_l
        w_r = valid[:, 1:] * wh
        num[:, :-1] += sub_rgb[:, 1:] * w_r[..., None]
        den[:, :-1] += w_r
        upd = sub_hole & (den > 1e-5)
        sub_rgb[upd] = num[upd] / den[upd, None]

    out[y0:y1, x0:x1] = sub_rgb
    return out


def make_rgba(rgb: np.ndarray, alpha_01: np.ndarray) -> np.ndarray:
    a = np.clip(alpha_01 * 255.0 + 0.5, 0, 255).astype(np.uint8)
    out = np.zeros((rgb.shape[0], rgb.shape[1], 4), dtype=np.uint8)
    out[..., :3] = np.clip(rgb + 0.5, 0, 255).astype(np.uint8)
    out[..., 3] = a
    out[a == 0] = 0
    return out


def crop_and_save_part(
    rgba: np.ndarray,
    out_path: Path,
    pad: int = PAD_PX,
    alpha_thresh: int = 3,
) -> Dict[str, object]:
    """Tight-crop RGBA part with transparent padding, save PNG, return bbox metadata."""
    a = rgba[..., 3]
    ys, xs = np.where(a > alpha_thresh)
    h, w = a.shape
    if xs.size == 0:
        x0, y0, x1, y1 = 0, 0, 16, 16
        crop = np.zeros((16, 16, 4), dtype=np.uint8)
    else:
        x0 = max(0, int(xs.min()) - pad)
        y0 = max(0, int(ys.min()) - pad)
        x1 = min(w, int(xs.max()) + 1 + pad)
        y1 = min(h, int(ys.max()) + 1 + pad)
        crop = rgba[y0:y1, x0:x1].copy()
        crop[crop[..., 3] == 0] = 0
    out_path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(crop, mode="RGBA").save(out_path, "PNG", optimize=True)
    return {
        "file": out_path.name,
        "bbox": [x0, y0, x1 - x0, y1 - y0],
        "opaque_px": int(np.count_nonzero(crop[..., 3] > 20)),
    }


# ---------------------------------------------------------------------------
# Shared Facial Feature Extraction (Eyes, Eyebrows, Mouth)
# ---------------------------------------------------------------------------

def detect_skin_mask(rgb: np.ndarray, alpha_01: np.ndarray) -> np.ndarray:
    """Identify warm peach/cream anime skin pixels (excluding bright cool-white hair & red)."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    return (
        (alpha_01 > 0.85)
        & (r > 195.0)
        & (g > 155.0)
        & (b > 135.0)
        & ((r - b) > 10.0)
        & ((r - g) > 4.0)
        & ((r - g) < 75.0)
        & ((g - b) >= -6.0)
    )


def extract_eye_assembly(
    rgb: np.ndarray,
    skin_mask: np.ndarray,
    side: str,
    sclera_poly: Sequence[Tuple[float, float]],
    iris_cx: float,
    iris_cy: float,
    iris_rx: float,
    iris_ry: float,
    lash_poly: Sequence[Tuple[float, float]],
    lid_skin_sample_box: Tuple[int, int, int, int],
) -> Tuple[Dict[str, np.ndarray], np.ndarray, List[float]]:
    """Extract clean sclera, extrapolated iris, and anti-aliased upper lash for one eye."""
    h, w, _ = rgb.shape

    sx0, sy0, sx1, sy1 = lid_skin_sample_box
    patch_skin = skin_mask[sy0:sy1, sx0:sx1]
    if np.count_nonzero(patch_skin) >= 8:
        lid_rgb = np.median(rgb[sy0:sy1, sx0:sx1][patch_skin], axis=0)
    else:
        lid_rgb = np.array([252.0, 232.0, 218.0], dtype=np.float32)

    # 1. Clean white sclera with soft anime upper-lid shadow gradient
    sclera_alpha = poly_mask((h, w), sclera_poly, feather=0.9)
    sclera_rgb = np.zeros((h, w, 3), dtype=np.float32)
    sclera_rgb[..., 0] = 252.0
    sclera_rgb[..., 1] = 247.0
    sclera_rgb[..., 2] = 246.0
    ys_s, _ = np.where(sclera_alpha > 0.2)
    y_top = float(ys_s.min()) if ys_s.size else iris_cy - iris_ry
    y_bot = float(ys_s.max()) if ys_s.size else iris_cy + iris_ry
    yy = np.arange(h, dtype=np.float32)[:, None]
    t_top = np.clip((yy - y_top) / max(y_bot - y_top, 1.0), 0.0, 1.0)
    top_shadow = np.clip((0.36 - t_top) / 0.36, 0.0, 1.0) ** 1.6
    sclera_rgb[..., 0] *= 1.0 - top_shadow * 0.14
    sclera_rgb[..., 1] *= 1.0 - top_shadow * 0.18
    sclera_rgb[..., 2] *= 1.0 - top_shadow * 0.12
    sclera_rgba = make_rgba(sclera_rgb, sclera_alpha)

    # 2. Extracted crimson iris + pupil + catchlights, smoothly extrapolated upward
    iris_core_a = ellipse_mask((h, w), iris_cx, iris_cy, iris_rx, iris_ry, feather=1.3)
    iris_ext_a = ellipse_mask((h, w), iris_cx, iris_cy - 1.2, iris_rx * 1.02, iris_ry * 1.12, feather=1.4)
    iris_rgb = rgb.copy()
    r_c, g_c, b_c = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    lum = 0.299 * r_c + 0.587 * g_c + 0.114 * b_c
    above_sclera = (iris_ext_a > 0.05) & ((sclera_alpha < 0.65) | ((yy < iris_cy - iris_ry * 0.45) & (lum < 68.0)))
    iris_valid = (iris_core_a > 0.6) & (sclera_alpha > 0.75) & ~above_sclera
    if np.any(above_sclera) and np.any(iris_valid):
        filled = inpaint_harmonic(iris_rgb, above_sclera, iris_valid, iterations=80, vertical_bias=0.72)
        iris_rgb = np.where(above_sclera[..., None], filled * 0.88, iris_rgb)
    iris_rgba = make_rgba(iris_rgb, iris_ext_a)

    # 3. Clean upper eyelash (+ outer wing + subtle crease)
    lash_roi = poly_mask((h, w), lash_poly, feather=1.0)
    sclera_inner = erode_bool(sclera_alpha > 0.55, radius=1)
    skin_lum = float(0.299 * lid_rgb[0] + 0.587 * lid_rgb[1] + 0.114 * lid_rgb[2])
    darkness = np.clip((skin_lum - lum - 14.0) / max(skin_lum - 48.0, 40.0), 0.0, 1.0)
    lash_strength = np.clip(darkness * 1.65, 0.0, 1.0)
    lash_strength = lash_strength * lash_strength * (3.0 - 2.0 * lash_strength)
    below_lash_cut = sclera_inner & (yy > (iris_cy - iris_ry * 0.35))
    lash_alpha = lash_roi * lash_strength * (~below_lash_cut).astype(np.float32)
    safe_a = np.maximum(lash_alpha, 0.15)[..., None]
    unp_lash = np.clip((rgb - (1.0 - lash_alpha[..., None]) * lid_rgb[None, None, :]) / safe_a, 0.0, 255.0)
    lash_rgb = np.where(lash_alpha[..., None] > 0.04, unp_lash, 0.0)
    lash_rgba = make_rgba(lash_rgb, lash_alpha)

    remove_mask = dilate_bool((sclera_alpha > 0.12) | (lash_alpha > 0.08), radius=2)
    return (
        {
            f"eye_{side}_sclera": sclera_rgba,
            f"eye_{side}_iris": iris_rgba,
            f"eye_{side}_lash": lash_rgba,
        },
        remove_mask,
        (lid_rgb / 255.0).tolist(),
    )


def build_clean_eyebrow(
    shape: Tuple[int, int],
    p0: Tuple[float, float],
    p1: Tuple[float, float],
    p2: Tuple[float, float],
    color_rgb: Tuple[float, float, float] = (112.0, 92.0, 100.0),
    thickness: float = 1.65,
) -> Tuple[np.ndarray, np.ndarray]:
    """Render a clean, hair-free tapered quadratic Bezier anime eyebrow + removal mask."""
    h, w = shape
    # Sample 64 points along quadratic Bezier from p0 -> p1 -> p2
    ts = np.linspace(0.0, 1.0, 64, dtype=np.float32)
    bx = (1.0 - ts) ** 2 * p0[0] + 2.0 * (1.0 - ts) * ts * p1[0] + ts ** 2 * p2[0]
    by = (1.0 - ts) ** 2 * p0[1] + 2.0 * (1.0 - ts) * ts * p1[1] + ts ** 2 * p2[1]
    # Tapered width (thin at outer & inner tips, fuller in middle)
    taper = np.maximum(np.sin(ts * np.pi), 0.0) ** 0.55
    radii = thickness * (0.35 + 0.65 * taper)

    # Compute tight bounding box for speed
    x0 = max(0, int(np.floor(bx.min() - 6)))
    x1 = min(w, int(np.ceil(bx.max() + 7)))
    y0 = max(0, int(np.floor(by.min() - 6)))
    y1 = min(h, int(np.ceil(by.max() + 7)))

    yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
    # Signed distance to tapered Bezier centerline
    dx = xx[..., None] - bx[None, None, :]
    dy = yy[..., None] - by[None, None, :]
    dist = np.sqrt(dx * dx + dy * dy) - radii[None, None, :]
    min_d = dist.min(axis=-1)
    # Soft 1.2px anti-aliasing
    cov = np.clip((0.75 - min_d) / 1.35, 0.0, 1.0)
    cov = (cov * cov * (3.0 - 2.0 * cov)) * 0.88

    alpha_full = np.zeros((h, w), dtype=np.float32)
    alpha_full[y0:y1, x0:x1] = cov
    rgb_full = np.zeros((h, w, 3), dtype=np.float32)
    rgb_full[..., 0] = color_rgb[0]
    rgb_full[..., 1] = color_rgb[1]
    rgb_full[..., 2] = color_rgb[2]

    brow_rgba = make_rgba(rgb_full, alpha_full)
    # Slightly wider removal mask to erase the original painted brow line from bangs cleanly
    rem = np.zeros((h, w), dtype=bool)
    rem[y0:y1, x0:x1] = min_d < 1.8
    return brow_rgba, rem


def extract_mouth_closed(
    rgb: np.ndarray,
    skin_mask: np.ndarray,
    mouth_box: Tuple[int, int, int, int],
    fang_box: Optional[Tuple[int, int, int, int]] = None,
) -> Tuple[np.ndarray, np.ndarray, List[float]]:
    """Extract the character's original closed smile line (+ optional fang) + removal mask."""
    h, w, _ = rgb.shape
    x0, y0, x1, y1 = mouth_box
    roi = np.zeros((h, w), dtype=bool)
    roi[y0:y1, x0:x1] = True

    ring = dilate_bool(roi, radius=5) & ~dilate_bool(roi, radius=1) & skin_mask
    if np.count_nonzero(ring) >= 12:
        skin_rgb = np.median(rgb[ring], axis=0)
    else:
        skin_rgb = np.array([254.0, 234.0, 220.0], dtype=np.float32)

    skin_lum = float(0.299 * skin_rgb[0] + 0.587 * skin_rgb[1] + 0.114 * skin_rgb[2])
    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    diff = skin_lum - lum

    # Lower threshold (6.0) keeps the entire smile stroke continuous & silky smooth
    mouth_a = np.clip((diff - 6.0) / 48.0, 0.0, 1.0)
    mouth_a = np.where(roi, mouth_a, 0.0)

    fang_pix = np.zeros((h, w), dtype=bool)
    if fang_box is not None:
        fx0, fy0, fx1, fy1 = fang_box
        f_roi = np.zeros((h, w), dtype=bool)
        f_roi[fy0:fy1, fx0:fx1] = True
        r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
        # Pure ivory fang pixel right inside the tiny fang box
        fang_pix = f_roi & (b > skin_rgb[2] + 4.0) & (r > 236.0) & (g > 230.0)
        mouth_a = np.where(fang_pix, np.maximum(mouth_a, 0.95), mouth_a)

    mouth_a[mouth_a < 0.08] = 0.0
    safe_a = np.maximum(mouth_a, 0.18)[..., None]
    unp = np.clip((rgb - (1.0 - mouth_a[..., None]) * skin_rgb[None, None, :]) / safe_a, 0.0, 255.0)
    if fang_box is not None:
        unp[fang_pix] = rgb[fang_pix]
    mouth_rgba = make_rgba(unp, mouth_a)

    remove_mask = dilate_bool((mouth_a > 0.06) | fang_pix, radius=2)
    return mouth_rgba, remove_mask, (skin_rgb / 255.0).tolist()


# ---------------------------------------------------------------------------
# LUNA Full Multi-Part Decomposition
# ---------------------------------------------------------------------------

def decompose_luna(src_path: Path, out_dir: Path) -> Dict[str, object]:
    """Decompose Luna (512x512 RGBA) into 21 independently animated Live2D parts."""
    img = Image.open(src_path).convert("RGBA")
    arr = np.asarray(img, dtype=np.float32)
    rgb = arr[..., :3]
    alpha = arr[..., 3] / 255.0
    h, w = alpha.shape
    fg = alpha > 0.08

    hue, sat, val = rgb_to_hsv(rgb / 255.0)
    skin_mask = detect_skin_mask(rgb, alpha)

    # --- 1. HEADSET (charcoal headband + left earcup + boom mic) ---
    headset_roi = (
        poly_mask((h, w), [
            (184, 155), (190, 112), (212, 82), (242, 68), (270, 68), (300, 82),
            (322, 112), (328, 155), (322, 170), (316, 130), (298, 94), (270, 80),
            (242, 80), (214, 94), (196, 132), (194, 155)
        ]) > 0.5
    ) | (
        poly_mask((h, w), [
            (176, 146), (206, 148), (210, 200), (246, 210), (246, 224),
            (214, 222), (188, 204), (176, 186)
        ]) > 0.5
    )
    dark_charcoal = fg & headset_roi & (val < 0.44) & (sat < 0.32)
    headset_bool = keep_large_components(
        dilate_bool(dark_charcoal, radius=1) & headset_roi & fg & (val < 0.62) & (sat < 0.25),
        min_area=18,
    )
    headset_alpha = np.where(headset_bool, alpha, 0.0)
    headset_alpha = np.clip(np.minimum(alpha, blur_float(headset_alpha, 0.45) * 1.15), 0.0, 1.0)
    headset_rgba = make_rgba(rgb, headset_alpha)

    headset_hole = dilate_bool(headset_bool, radius=2) & fg
    silver_hair_src = fg & ~headset_hole & (val > 0.64) & (sat < 0.16)
    headset_in_skin = (
        headset_hole
        & (poly_mask((h, w), [(196, 182), (254, 182), (254, 228), (196, 228)]) > 0.5)
        & dilate_bool(skin_mask, radius=10)
    )
    headset_in_hair = headset_hole & ~headset_in_skin

    rgb_no_headset = rgb.copy()
    rgb_no_headset = inpaint_harmonic(rgb_no_headset, headset_in_skin, skin_mask & ~headset_hole, iterations=120, vertical_bias=0.5)
    rgb_no_headset = inpaint_harmonic(rgb_no_headset, headset_in_hair, silver_hair_src, iterations=120, vertical_bias=0.65)

    mic_outside_face = (
        headset_bool
        & (poly_mask((h, w), [(188, 198), (222, 206), (226, 226), (186, 224)]) > 0.5)
        & ~dilate_bool(skin_mask, radius=3)
    )

    # --- 2. TWINTAIL RIBBONS (ribbon_l, ribbon_r) ---
    rib_l_roi = poly_mask((h, w), [(150, 106), (196, 106), (196, 218), (150, 218)]) > 0.5
    rib_r_roi = poly_mask((h, w), [(316, 106), (362, 106), (362, 218), (316, 218)]) > 0.5
    red_excess = rgb[..., 0] - np.maximum(rgb[..., 1], rgb[..., 2])
    is_red = fg & (red_excess > 30.0) & (rgb[..., 0] > 85.0)
    rib_l_core = is_red & rib_l_roi & ~headset_bool
    rib_l_bool = keep_large_components(
        dilate_bool(rib_l_core, radius=2) & rib_l_roi & fg & ~headset_bool & ((red_excess > 12.0) | (val < 0.45)),
        min_area=40,
    )
    rib_r_core = is_red & rib_r_roi & ~headset_bool
    rib_r_bool = keep_large_components(
        dilate_bool(rib_r_core, radius=2) & rib_r_roi & fg & ~headset_bool & ((red_excess > 12.0) | (val < 0.45)),
        min_area=40,
    )
    ribbon_l_alpha = np.minimum(alpha, blur_float(rib_l_bool.astype(np.float32), 0.5))
    ribbon_r_alpha = np.minimum(alpha, blur_float(rib_r_bool.astype(np.float32), 0.5))
    ribbon_l_rgba = make_rgba(rgb, ribbon_l_alpha)
    ribbon_r_rgba = make_rgba(rgb, ribbon_r_alpha)

    # --- 3. FOX/CAT EARS (ear_l, ear_r) — strictly excluding ribbons & headset ---
    ear_l_poly = poly_mask((h, w), [
        (170, 14), (208, 14), (242, 66), (238, 84), (212, 100), (192, 118), (174, 112)
    ], feather=0.9)
    ear_r_poly = poly_mask((h, w), [
        (304, 14), (342, 14), (338, 112), (320, 118), (300, 100), (274, 84), (270, 66)
    ], feather=0.9)
    rib_excl = dilate_bool(rib_l_bool | rib_r_bool, radius=2)
    ear_l_alpha = np.clip(alpha * ear_l_poly * (1.0 - headset_alpha * 0.9) * (~rib_excl).astype(np.float32), 0.0, 1.0)
    ear_r_alpha = np.clip(alpha * ear_r_poly * (1.0 - headset_alpha * 0.9) * (~rib_excl).astype(np.float32), 0.0, 1.0)
    ear_l_rgba = make_rgba(rgb_no_headset, ear_l_alpha)
    ear_r_rgba = make_rgba(rgb_no_headset, ear_r_alpha)

    # --- 4. TWINTAILS (back_hair_l, back_hair_r) ---
    # Strictly outside the white sleeve & red arm bow (which start at x=153 on left / x=359 on right for y=300..388).
    # Only the very bottom crimson hair tip curl (x=150..173, y=389..402 and mirror) crosses onto the white sleeve!
    tw_l_zone = poly_mask((h, w), [
        (160, 108), (190, 108), (186, 214), (176, 260), (168, 298),
        (151, 336), (151, 386), (174, 390), (174, 405), (112, 412),
        (90, 355), (102, 250), (126, 165), (146, 118)
    ]) > 0.5
    tw_r_zone = poly_mask((h, w), [
        (322, 108), (352, 108), (366, 118), (386, 165), (410, 250),
        (422, 355), (400, 412), (338, 405), (338, 390), (361, 386),
        (361, 336), (344, 298), (336, 260), (326, 214)
    ]) > 0.5
    # In the narrow tip-over-sleeve overlap (y >= 384 and x >= 149 on left / x <= 363 on right),
    # allow ONLY crimson-red hair tip pixels (NEVER white sleeve or dark sleeve outline!).
    yy_g = np.arange(h)[:, None]
    xx_g = np.arange(w)[None, :]
    sleeve_overlap_l = (yy_g >= 384) & (xx_g >= 149)
    sleeve_overlap_r = (yy_g >= 384) & (xx_g <= 363)
    is_crimson_tip = (red_excess > 22.0) & (rgb[..., 0] > 75.0)
    tw_l_raw = fg & tw_l_zone & ~rib_l_bool & ~headset_bool & (~sleeve_overlap_l | is_crimson_tip)
    tw_r_raw = fg & tw_r_zone & ~rib_r_bool & ~headset_bool & (~sleeve_overlap_r | is_crimson_tip)
    seed_tw_l = np.zeros((h, w), dtype=bool)
    seed_tw_l[115:180, 145:175] = True
    seed_tw_r = np.zeros((h, w), dtype=bool)
    seed_tw_r[115:180, 337:367] = True
    tw_l_full = connected_from_seeds(tw_l_raw | (rib_l_bool & tw_l_zone), seed_tw_l)
    tw_r_full = connected_from_seeds(tw_r_raw | (rib_r_bool & tw_r_zone), seed_tw_r)
    tw_l_rgb = inpaint_harmonic(rgb_no_headset, tw_l_full & rib_l_bool, tw_l_raw, iterations=90, vertical_bias=0.72)
    tw_r_rgb = inpaint_harmonic(rgb_no_headset, tw_r_full & rib_r_bool, tw_r_raw, iterations=90, vertical_bias=0.72)
    back_hair_l_alpha = np.minimum(alpha, blur_float(tw_l_full.astype(np.float32), 0.45))
    back_hair_r_alpha = np.minimum(alpha, blur_float(tw_r_full.astype(np.float32), 0.45))
    back_hair_l_rgba = make_rgba(tw_l_rgb, back_hair_l_alpha)
    back_hair_r_rgba = make_rgba(tw_r_rgb, back_hair_r_alpha)

    # --- 5. HEAD, EYES, BROWS, MOUTH, FRONT HAIR ---
    head_poly = poly_mask((h, w), [
        (178, 120), (192, 82), (222, 66), (290, 66), (320, 82), (334, 120),
        (334, 212), (318, 250), (296, 248), (282, 224), (256, 237),
        (230, 224), (216, 248), (194, 250), (178, 212)
    ], feather=0.7)
    head_alpha_full = np.clip(
        alpha * head_poly
        * (1.0 - np.maximum(ear_l_alpha, ear_r_alpha) * 0.95)
        * (1.0 - np.maximum(back_hair_l_alpha, back_hair_r_alpha) * 0.95)
        * (1.0 - np.maximum(ribbon_l_alpha, ribbon_r_alpha) * 0.95)
        * (~mic_outside_face).astype(np.float32),
        0.0, 1.0,
    )

    eye_l_sclera_poly = [
        (210, 174), (218, 171), (228, 170), (238, 173), (242, 178),
        (238, 185), (229, 188), (218, 186), (212, 180)
    ]
    eye_l_lash_poly = [
        (203, 172), (212, 165), (227, 163), (240, 168), (246, 178),
        (241, 182), (235, 176), (225, 174), (214, 176), (206, 179)
    ]
    eye_r_sclera_poly = [
        (270, 178), (274, 173), (284, 170), (294, 171), (302, 174),
        (300, 180), (294, 186), (283, 188), (274, 185)
    ]
    eye_r_lash_poly = [
        (266, 178), (272, 168), (285, 163), (300, 165), (309, 172),
        (306, 179), (298, 176), (287, 174), (277, 176), (271, 182)
    ]
    eye_l_parts, eye_l_rem, lid_l_rgb = extract_eye_assembly(
        rgb_no_headset, skin_mask, "l",
        eye_l_sclera_poly, 230.0, 180.0, 9.2, 8.6,
        eye_l_lash_poly, (214, 158, 240, 168),
    )
    eye_r_parts, eye_r_rem, lid_r_rgb = extract_eye_assembly(
        rgb_no_headset, skin_mask, "r",
        eye_r_sclera_poly, 282.0, 180.0, 9.2, 8.6,
        eye_r_lash_poly, (272, 158, 298, 168),
    )

    # Crisp hair-free anime eyebrows matching Luna's exact arch
    brow_l_rgba, brow_l_rem = build_clean_eyebrow((h, w), (212.0, 152.5), (227.0, 148.5), (242.0, 153.0), (124.0, 100.0, 106.0), thickness=1.25)
    brow_r_rgba, brow_r_rem = build_clean_eyebrow((h, w), (270.0, 153.0), (285.0, 148.5), (300.0, 152.5), (124.0, 100.0, 106.0), thickness=1.25)

    mouth_rgba, mouth_rem, lip_skin_rgb = extract_mouth_closed(
        rgb_no_headset, skin_mask, (242, 206, 270, 218), fang_box=None
    )

    # Front bangs + side face-framing cheek locks
    bangs_zone = poly_mask((h, w), [
        (182, 130), (194, 86), (224, 72), (288, 72), (318, 86), (330, 130),
        (332, 214), (316, 250), (296, 248), (292, 200), (300, 174), (288, 164),
        (268, 174), (256, 178), (244, 174), (224, 164), (212, 174), (220, 200),
        (216, 248), (196, 250), (180, 214)
    ]) > 0.5
    eye_any_rem = eye_l_rem | eye_r_rem
    warm_skin_loose = (rgb_no_headset[..., 0] - rgb_no_headset[..., 2] > 14.0) & (rgb_no_headset[..., 0] > 185.0)
    front_hair_bool = keep_large_components(
        (head_alpha_full > 0.2) & bangs_zone & ~skin_mask & ~eye_any_rem & ~mouth_rem & ~warm_skin_loose,
        min_area=30,
    )
    front_hair_rgb = inpaint_harmonic(
        rgb_no_headset,
        (brow_l_rem | brow_r_rem) & front_hair_bool,
        front_hair_bool & ~(brow_l_rem | brow_r_rem),
        iterations=80,
        vertical_bias=0.72,
    )
    front_hair_alpha = np.minimum(head_alpha_full, blur_float(front_hair_bool.astype(np.float32), 0.55))
    front_hair_rgba = make_rgba(front_hair_rgb, front_hair_alpha)

    # Head base: completely smooth forehead skin behind bangs + clean cheeks/chin
    forehead_zone = poly_mask((h, w), [
        (206, 128), (256, 114), (306, 128), (308, 184), (204, 184)
    ]) > 0.5
    head_base_inpaint_skin = (
        eye_l_rem | eye_r_rem | mouth_rem
        | ((brow_l_rem | brow_r_rem) & forehead_zone)
        | (dilate_bool(front_hair_bool, 2) & forehead_zone)
    )
    skin_clean_src = skin_mask & ~head_base_inpaint_skin & ~headset_hole
    head_base_rgb = inpaint_harmonic(rgb_no_headset, head_base_inpaint_skin, skin_clean_src, iterations=200, vertical_bias=0.5)
    brow_in_hair = (brow_l_rem | brow_r_rem) & ~forehead_zone
    if np.any(brow_in_hair):
        head_base_rgb = inpaint_harmonic(head_base_rgb, brow_in_hair, silver_hair_src & ~brow_in_hair, iterations=60, vertical_bias=0.65)
    jaw_face_poly = poly_mask((h, w), [
        (184, 120), (196, 82), (226, 68), (286, 68), (316, 82), (328, 120),
        (324, 192), (302, 206), (284, 224), (256, 237), (228, 224), (210, 206), (188, 192)
    ], feather=0.7)
    head_base_alpha = np.clip(head_alpha_full * jaw_face_poly, 0.0, 1.0)
    head_base_rgba = make_rgba(head_base_rgb, head_base_alpha)

    # --- 6. TORSO & ARMS ---
    # Exclude twintails/ribbons EXCEPT in the tiny 20x8 tip curl crossing over the white sleeve,
    # where the arm sleeve continues seamlessly behind the twintail tip!
    tip_over_sleeve = (tw_l_full & sleeve_overlap_l) | (tw_r_full & sleeve_overlap_r)
    tw_outside_sleeve = (tw_l_full | tw_r_full | rib_l_bool | rib_r_bool) & ~tip_over_sleeve
    tw_excl = blur_float(dilate_bool(tw_outside_sleeve, radius=1).astype(np.float32), 0.5)
    body_alpha = np.clip(
        alpha
        * (1.0 - tw_excl)
        * (1.0 - head_alpha_full * 0.96),
        0.0, 1.0,
    )
    # Inpaint the tiny crimson tip curl on the white sleeve so arm_l/r are 100% continuous when twintails swing!
    sleeve_rgb = rgb.copy()
    tip_hole = dilate_bool(tip_over_sleeve, radius=2) & (body_alpha > 0.2)
    sleeve_src = (body_alpha > 0.75) & ~tip_hole & (red_excess < 18.0)
    if np.any(tip_hole):
        sleeve_rgb = inpaint_harmonic(sleeve_rgb, tip_hole, sleeve_src, iterations=80, vertical_bias=0.65)

    # Tight tapered upper-neck extension strictly behind the chin (x: 243..269, y: 214..236)
    neck_ext_mask = poly_mask((h, w), [
        (244, 214), (268, 214), (271, 238), (241, 238)
    ], feather=0.6) > 0.35
    torso_rgb = rgb.copy()
    neck_skin_sample = skin_mask & (np.arange(h)[:, None] >= 224) & (np.arange(h)[:, None] <= 245) & (np.arange(w)[None, :] >= 240) & (np.arange(w)[None, :] <= 272)
    if np.count_nonzero(neck_skin_sample) < 12:
        neck_skin_sample = skin_mask & (np.arange(h)[:, None] >= 210) & (np.arange(h)[:, None] <= 236)
    neck_fill_hole = neck_ext_mask & (body_alpha < 0.85)
    torso_rgb = inpaint_harmonic(torso_rgb, neck_fill_hole, neck_skin_sample, iterations=80, vertical_bias=0.75)

    # Cleanly remove stray side-hair shadow tips above y=250 outside neck on torso
    upper_clean_torso = poly_mask((h, w), [
        (241, 212), (271, 212), (274, 240), (318, 250), (322, 296), (320, 355),
        (336, 405), (374, 468), (398, 512), (114, 512), (138, 468), (176, 405),
        (192, 355), (190, 296), (194, 250), (238, 240)
    ], feather=0.9)
    torso_alpha_full = np.maximum(body_alpha, neck_ext_mask.astype(np.float32))
    torso_alpha = np.clip(torso_alpha_full * upper_clean_torso, 0.0, 1.0)

    # Arms tucked 8px inward behind torso seam, strictly keeping sleeves & red arm bows intact!
    arm_l_ext_poly = poly_mask((h, w), [
        (68, 268), (202, 260), (204, 305), (206, 345), (206, 378),
        (186, 416), (154, 468), (132, 512), (62, 512)
    ], feather=0.9)
    arm_r_ext_poly = poly_mask((h, w), [
        (310, 260), (444, 268), (450, 512), (380, 512), (358, 468),
        (326, 416), (306, 378), (306, 345), (308, 305)
    ], feather=0.9)
    arm_l_raw = (body_alpha * arm_l_ext_poly) > 0.12
    arm_r_raw = (body_alpha * arm_r_ext_poly) > 0.12
    seed_al = np.zeros((h, w), dtype=bool)
    seed_al[310:420, 155:195] = True
    seed_ar = np.zeros((h, w), dtype=bool)
    seed_ar[310:420, 317:357] = True
    arm_l_conn = connected_from_seeds(arm_l_raw, seed_al)
    arm_r_conn = connected_from_seeds(arm_r_raw, seed_ar)
    arm_l_alpha = np.clip(body_alpha * arm_l_ext_poly * blur_float(dilate_bool(arm_l_conn, 1).astype(np.float32), 0.5), 0.0, 1.0)
    arm_r_alpha = np.clip(body_alpha * arm_r_ext_poly * blur_float(dilate_bool(arm_r_conn, 1).astype(np.float32), 0.5), 0.0, 1.0)

    arm_l_rgba = make_rgba(sleeve_rgb, arm_l_alpha)
    arm_r_rgba = make_rgba(sleeve_rgb, arm_r_alpha)
    torso_rgba = make_rgba(torso_rgb, torso_alpha)

    part_specs = [
        ("back_hair_l", back_hair_l_rgba, "head_back", [178.0, 128.0], "twintail_l", {"grid": [4, 10], "parallax": [-0.22, -0.12]}),
        ("back_hair_r", back_hair_r_rgba, "head_back", [334.0, 128.0], "twintail_r", {"grid": [4, 10], "parallax": [-0.22, -0.12]}),
        ("ribbon_l", ribbon_l_rgba, "head_back", [182.0, 126.0], "ribbon_l", {"grid": [3, 4], "parallax": [-0.14, -0.08]}),
        ("ribbon_r", ribbon_r_rgba, "head_back", [330.0, 126.0], "ribbon_r", {"grid": [3, 4], "parallax": [-0.14, -0.08]}),
        ("arm_l", arm_l_rgba, "body", [190.0, 280.0], "arm_l", {"grid": [4, 6], "parallax": [0.0, 0.0]}),
        ("arm_r", arm_r_rgba, "body", [322.0, 280.0], "arm_r", {"grid": [4, 6], "parallax": [0.0, 0.0]}),
        ("torso", torso_rgba, "body", [256.0, 512.0], "torso", {"grid": [6, 8], "parallax": [0.0, 0.0]}),
        ("ear_l", ear_l_rgba, "head_back", [206.0, 104.0], "ear_l", {"grid": [4, 5], "parallax": [-0.14, -0.16]}),
        ("ear_r", ear_r_rgba, "head_back", [306.0, 104.0], "ear_r", {"grid": [4, 5], "parallax": [-0.14, -0.16]}),
        ("head_base", head_base_rgba, "head_front", [256.0, 180.0], "head_base", {"grid": [6, 6], "parallax": [0.22, 0.18]}),
        ("eye_l_sclera", eye_l_parts["eye_l_sclera"], "eye_l", [227.0, 180.0], "eye_sclera", {}),
        ("eye_l_iris", eye_l_parts["eye_l_iris"], "eye_l", [230.0, 180.0], "eye_iris", {}),
        ("eye_l_lash", eye_l_parts["eye_l_lash"], "eye_l", [226.0, 173.0], "eye_lash", {}),
        ("eye_r_sclera", eye_r_parts["eye_r_sclera"], "eye_r", [285.0, 180.0], "eye_sclera", {}),
        ("eye_r_iris", eye_r_parts["eye_r_iris"], "eye_r", [282.0, 180.0], "eye_iris", {}),
        ("eye_r_lash", eye_r_parts["eye_r_lash"], "eye_r", [286.0, 173.0], "eye_lash", {}),
        ("mouth_closed", mouth_rgba, "mouth", [256.0, 211.0], "mouth_closed", {}),
        ("front_hair", front_hair_rgba, "head_front", [256.0, 98.0], "front_hair", {"grid": [6, 6], "parallax": [0.64, 0.54]}),
        ("brow_l", brow_l_rgba, "head_front", [227.0, 151.0], "brow_l", {"parallax": [0.60, 0.50]}),
        ("brow_r", brow_r_rgba, "head_front", [285.0, 151.0], "brow_r", {"parallax": [0.60, 0.50]}),
        ("headset", headset_rgba, "head_front", [256.0, 140.0], "accessory", {"parallax": [0.54, 0.44]}),
    ]

    char_dir = out_dir / "luna"
    char_dir.mkdir(parents=True, exist_ok=True)
    parts_meta: List[Dict[str, object]] = []
    for pid, prgba, grp, piv, role, extra in part_specs:
        info = crop_and_save_part(prgba, char_dir / f"{pid}.png")
        entry: Dict[str, object] = {
            "id": pid,
            "file": info["file"],
            "group": grp,
            "role": role,
            "bbox": info["bbox"],
            "pivot": piv,
            "opaque_px": info["opaque_px"],
        }
        entry.update(extra)
        parts_meta.append(entry)

    manifest = {
        "version": 2,
        "char_id": "luna",
        "canvas_size": [w, h],
        "neck_pivot": [256.0, 224.0],
        "body_pivot": [256.0, 512.0],
        "arms_behind_torso": True,
        "has_fang": False,
        "eyes": {
            "l": {"center": [227.0, 180.0], "iris_center": [230.0, 180.0], "size": [30.0, 17.0], "lid_color": lid_l_rgb, "parallax": [0.56, 0.46]},
            "r": {"center": [285.0, 180.0], "iris_center": [282.0, 180.0], "size": [30.0, 17.0], "lid_color": lid_r_rgb, "parallax": [0.56, 0.46]},
        },
        "mouth": {
            "center": [256.0, 211.0],
            "width": 20.0,
            "max_height": 15.0,
            "skin_color": lip_skin_rgb,
            "line_color": [0.36, 0.20, 0.22],
            "cavity_color": [0.46, 0.14, 0.20],
            "tongue_color": [0.92, 0.48, 0.54],
            "parallax": [0.58, 0.48],
        },
        "cheeks": {
            "l": [216.0, 196.0],
            "r": [296.0, 196.0],
            "radius": [18.0, 10.0],
        },
        "parts": parts_meta,
    }
    (char_dir / "rig.userdata3.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    return manifest


# ---------------------------------------------------------------------------
# REMILIA Full Multi-Part Decomposition
# ---------------------------------------------------------------------------

def decompose_remilia(src_path: Path, out_dir: Path) -> Dict[str, object]:
    """Decompose Remilia (512x512 RGBA) into 20 independently animated Live2D parts."""
    img = Image.open(src_path).convert("RGBA")
    arr = np.asarray(img, dtype=np.float32)
    rgb = arr[..., :3]
    alpha = arr[..., 3] / 255.0
    h, w = alpha.shape
    fg = alpha > 0.08

    hue, sat, val = rgb_to_hsv(rgb / 255.0)
    skin_mask = detect_skin_mask(rgb, alpha)

    is_silver_hair = fg & (val > 0.56) & (sat < 0.22) & ((rgb[..., 2] - rgb[..., 0]) > -12.0)

    # --- 1. BAT WINGS (wing_l, wing_r) — zero membrane holes, clean root tucked behind back_hair ---
    wing_l_zone = poly_mask((h, w), [
        (8, 136), (176, 136), (176, 232), (132, 266), (8, 266)
    ]) > 0.5
    wing_r_zone = poly_mask((h, w), [
        (336, 136), (504, 136), (504, 266), (380, 266), (336, 232)
    ]) > 0.5
    # Any opaque non-silver pixel in wing_zone (covers highlights AND dark veins with zero holes!)
    wing_l_raw = fg & wing_l_zone & ~is_silver_hair
    wing_r_raw = fg & wing_r_zone & ~is_silver_hair
    seed_wl = np.zeros((h, w), dtype=bool)
    seed_wl[170:230, 50:120] = True
    seed_wr = np.zeros((h, w), dtype=bool)
    seed_wr[170:230, 392:462] = True
    # Narrow hair-crossing bridge strictly where the thin hair strand crosses the wing root
    wing_l_bridge_zone = poly_mask((h, w), [(126, 178), (176, 198), (176, 222), (126, 226)]) > 0.5
    wing_r_bridge_zone = poly_mask((h, w), [(336, 198), (386, 178), (386, 226), (336, 222)]) > 0.5
    hair_cross_l = dilate_bool(wing_l_bridge_zone & is_silver_hair, radius=2) & wing_l_zone
    hair_cross_r = dilate_bool(wing_r_bridge_zone & is_silver_hair, radius=2) & wing_r_zone
    wing_l_comp = connected_from_seeds(wing_l_raw | hair_cross_l, seed_wl)
    wing_r_comp = connected_from_seeds(wing_r_raw | hair_cross_r, seed_wr)

    # Narrow 8px root tuck strictly behind opaque hair/shoulder (never protruding into empty background!)
    wing_l_root_ext = (poly_mask((h, w), [(158, 198), (184, 202), (184, 220), (158, 222)]) > 0.5) & fg & ~wing_l_raw
    wing_r_root_ext = (poly_mask((h, w), [(328, 202), (354, 198), (354, 222), (328, 220)]) > 0.5) & fg & ~wing_r_raw
    wing_l_mask = wing_l_comp | wing_l_root_ext
    wing_r_mask = wing_r_comp | wing_r_root_ext
    wing_l_hole = (wing_l_mask & (~wing_l_raw | hair_cross_l)) | wing_l_root_ext
    wing_r_hole = (wing_r_mask & (~wing_r_raw | hair_cross_r)) | wing_r_root_ext
    wing_l_src = wing_l_raw & ~wing_l_hole
    wing_r_src = wing_r_raw & ~wing_r_hole
    wing_l_rgb = inpaint_harmonic(rgb, wing_l_hole, wing_l_src, iterations=120, vertical_bias=0.35)
    wing_r_rgb = inpaint_harmonic(rgb, wing_r_hole, wing_r_src, iterations=120, vertical_bias=0.35)
    wing_l_alpha = np.where(wing_l_raw & wing_l_comp, alpha, np.where(wing_l_mask, alpha, 0.0))
    wing_r_alpha = np.where(wing_r_raw & wing_r_comp, alpha, np.where(wing_r_mask, alpha, 0.0))
    wing_l_rgba = make_rgba(wing_l_rgb, wing_l_alpha)
    wing_r_rgba = make_rgba(wing_r_rgb, wing_r_alpha)

    # --- 2. FRONT SIDE-DRAPING SILVER LOCKS (side_hair_l, side_hair_r) ---
    sh_l_zone = poly_mask((h, w), [
        (178, 132), (218, 134), (228, 226), (224, 260), (192, 258), (186, 212), (174, 165)
    ]) > 0.5
    sh_r_zone = poly_mask((h, w), [
        (294, 134), (334, 132), (338, 165), (326, 212), (320, 258), (288, 260), (284, 226)
    ]) > 0.5
    sh_l_core = is_silver_hair & sh_l_zone & ~skin_mask
    sh_r_core = is_silver_hair & sh_r_zone & ~skin_mask
    seed_shl = np.zeros((h, w), dtype=bool)
    seed_shl[145:175, 190:215] = True
    seed_shr = np.zeros((h, w), dtype=bool)
    seed_shr[145:175, 296:322] = True
    sh_l_bool = connected_from_seeds(sh_l_core, seed_shl)
    sh_r_bool = connected_from_seeds(sh_r_core, seed_shr)
    sh_l_a = np.minimum(alpha, blur_float(dilate_bool(sh_l_bool, 1).astype(np.float32), 0.45) * sh_l_zone.astype(np.float32))
    sh_r_a = np.minimum(alpha, blur_float(dilate_bool(sh_r_bool, 1).astype(np.float32), 0.45) * sh_r_zone.astype(np.float32))
    side_hair_l_rgba = make_rgba(rgb, sh_l_a)
    side_hair_r_rgba = make_rgba(rgb, sh_r_a)

    # --- 3. LONG FLOWING BACK HAIR (back_hair_l, back_hair_r) ---
    # Strictly silver hair + interior arm-sleeve bridge ONLY behind opaque red sleeves/shoulders (NEVER covering bat wings!).
    bh_l_zone = poly_mask((h, w), [
        (88, 118), (208, 118), (202, 225), (214, 340), (190, 412), (90, 412)
    ]) > 0.5
    bh_r_zone = poly_mask((h, w), [
        (304, 118), (424, 118), (422, 412), (322, 412), (298, 340), (310, 225)
    ]) > 0.5
    bh_l_raw = is_silver_hair & bh_l_zone & ~sh_l_bool & ~skin_mask
    bh_r_raw = is_silver_hair & bh_r_zone & ~sh_r_bool & ~skin_mask
    is_not_red_arm = (rgb[..., 0] - rgb[..., 2]) < 24.0
    bh_l_bool = keep_large_components(dilate_bool(bh_l_raw, 1) & bh_l_zone & fg & is_not_red_arm & ~sh_l_bool, min_area=25)
    bh_r_bool = keep_large_components(dilate_bool(bh_r_raw, 1) & bh_r_zone & fg & is_not_red_arm & ~sh_r_bool, min_area=25)

    # Bridge strictly behind the opaque red sleeves (y >= 220, strictly inside red-sleeve silhouette, NEVER on bat wings!)
    # so swinging back hair has continuous vertical strands with ZERO dark elbow-shaped slit!
    red_sleeve_l = fg & ~wing_l_raw & (poly_mask((h, w), [(158, 220), (194, 224), (186, 348), (144, 355), (118, 294), (124, 260)]) > 0.5)
    red_sleeve_r = fg & ~wing_r_raw & (poly_mask((h, w), [(318, 224), (354, 220), (380, 266), (382, 348), (326, 355), (314, 290)]) > 0.5)
    bh_l_tuck = (red_sleeve_l | (dilate_bool(bh_l_bool, 7) & fg & ~wing_l_raw & (np.arange(h)[:, None] >= 200))) & ~bh_l_bool
    bh_r_tuck = (red_sleeve_r | (dilate_bool(bh_r_bool, 7) & fg & ~wing_r_raw & (np.arange(h)[:, None] >= 200))) & ~bh_r_bool
    # Keep tucked bridge strictly inside bh_l_zone/bh_r_zone
    bh_l_tuck &= bh_l_zone
    bh_r_tuck &= bh_r_zone
    bh_l_rgb = inpaint_harmonic(rgb, bh_l_tuck, bh_l_raw, iterations=120, vertical_bias=0.82)
    bh_r_rgb = inpaint_harmonic(rgb, bh_r_tuck, bh_r_raw, iterations=120, vertical_bias=0.82)
    # Add natural vertical lavender hair-strand shading stripes on the behind-sleeve fill so it looks like real hair strands!
    xx_s = np.arange(w, dtype=np.float32)[None, :]
    strand_mod = (0.92 + 0.08 * np.sin(xx_s * 0.72) * np.cos(xx_s * 0.23))[..., None]
    bh_l_rgb = np.where(bh_l_tuck[..., None], np.clip(bh_l_rgb * strand_mod, 0.0, 255.0), bh_l_rgb)
    bh_r_rgb = np.where(bh_r_tuck[..., None], np.clip(bh_r_rgb * strand_mod, 0.0, 255.0), bh_r_rgb)
    bh_l_alpha = np.where(bh_l_bool, alpha, np.where(bh_l_tuck, alpha * 0.96, 0.0))
    bh_r_alpha = np.where(bh_r_bool, alpha, np.where(bh_r_tuck, alpha * 0.96, 0.0))
    back_hair_l_rgba = make_rgba(bh_l_rgb, bh_l_alpha)
    back_hair_r_rgba = make_rgba(bh_r_rgb, bh_r_alpha)

    # --- 4. HEAD, EYES, BROWS, MOUTH, FRONT HAIR ---
    # Trace Remilia's EXACT crisp U-shaped chin & jawline (chin bottom at (255, 175)!)
    head_poly = poly_mask((h, w), [
        (172, 118), (184, 58), (218, 22), (294, 22), (328, 58), (338, 118),
        (322, 148), (304, 142), (296, 152), (284, 164), (269, 172), (255, 176),
        (241, 172), (226, 164), (214, 152), (206, 142), (188, 148)
    ], feather=0.6)
    head_alpha_full = np.clip(alpha * head_poly, 0.0, 1.0)

    eye_l_sclera_poly = [
        (211, 121), (217, 117), (227, 116), (236, 119), (240, 124),
        (237, 130), (228, 133), (218, 131), (212, 126)
    ]
    eye_l_lash_poly = [
        (205, 121), (213, 114), (226, 113), (237, 116), (243, 123),
        (239, 125), (233, 120), (224, 118), (214, 121), (208, 125)
    ]
    eye_r_sclera_poly = [
        (267, 120), (271, 114), (282, 112), (292, 114), (297, 118),
        (294, 125), (284, 129), (273, 128), (267, 124)
    ]
    eye_r_lash_poly = [
        (264, 120), (270, 112), (282, 109), (295, 111), (304, 116),
        (300, 121), (293, 116), (282, 115), (272, 118), (267, 123)
    ]
    eye_l_parts, eye_l_rem, lid_l_rgb = extract_eye_assembly(
        rgb, skin_mask, "l",
        eye_l_sclera_poly, 228.5, 125.0, 8.6, 8.4,
        eye_l_lash_poly, (243, 126, 265, 142),
    )
    eye_r_parts, eye_r_rem, lid_r_rgb = extract_eye_assembly(
        rgb, skin_mask, "r",
        eye_r_sclera_poly, 280.5, 121.0, 8.6, 8.4,
        eye_r_lash_poly, (243, 126, 265, 142),
    )

    # Exact painted eyebrow curves matched to remilia.png (zero leftover dark fragments!)
    brow_l_rgba, brow_l_rem = build_clean_eyebrow((h, w), (208.5, 102.5), (224.5, 103.5), (240.5, 107.0), (122.0, 98.0, 108.0), thickness=1.15)
    brow_r_rgba, brow_r_rem = build_clean_eyebrow((h, w), (261.5, 106.0), (277.5, 100.5), (295.0, 98.5), (122.0, 98.0, 108.0), thickness=1.15)

    # Extra removal masks for the original painted brows + thin static eyelid creases above both lashes
    lum_full = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    brow_band_l = dilate_bool(brow_l_rem, radius=2)
    brow_band_r = dilate_bool(brow_r_rem, radius=2)
    orig_brow_erase = brow_l_rem | brow_r_rem | ((brow_band_l | brow_band_r) & (lum_full < 218.0))
    crease_l_zone = poly_mask((h, w), [(210, 110), (239, 111), (241, 116), (210, 115)]) > 0.5
    crease_r_zone = poly_mask((h, w), [(265, 108), (296, 106), (298, 112), (265, 114)]) > 0.5
    crease_erase = dilate_bool((crease_l_zone | crease_r_zone) & (lum_full < 192.0) & ~is_silver_hair, radius=1)

    mouth_rgba, mouth_rem, lip_skin_rgb = extract_mouth_closed(
        rgb, skin_mask, (243, 148, 269, 159), fang_box=(260, 151, 267, 158)
    )

    # Front bangs: smooth continuous hair-vs-skin color matte (ZERO hard x/y step lines, ZERO boxy cutout!)
    # Remilia's silver-lavender hair has warmth (R - B) <= +6; warm peach skin has warmth >= +22.
    bangs_zone_f = poly_mask((h, w), [
        (170, 118), (182, 54), (218, 20), (294, 20), (330, 54), (340, 118),
        (324, 150), (301, 146), (299, 126), (296, 114), (282, 110), (268, 115),
        (257, 130), (244, 124), (234, 113), (215, 113), (208, 125), (207, 146), (186, 150)
    ], feather=0.9)

    # Tight eye mask ONLY over actual eye sclera + upper lash (never carving into bangs!)
    eye_l_tight = (eye_l_parts["eye_l_sclera"][..., 3] > 22) | (eye_l_parts["eye_l_lash"][..., 3] > 32)
    eye_r_tight = (eye_r_parts["eye_r_sclera"][..., 3] > 22) | (eye_r_parts["eye_r_lash"][..., 3] > 32)
    eye_tight = dilate_bool(eye_l_tight | eye_r_tight, radius=1)
    eye_keepout = 1.0 - blur_float(eye_tight.astype(np.float32), 0.75)

    yy_r = np.arange(h)[:, None]
    xx_r = np.arange(w)[None, :]
    warmth = rgb[..., 0] - rgb[..., 2]  # silver hair: -22..+6, skin: +20..+42

    # Continuous hair matte from warmth (smoothly feathers delicate translucent bang tips over skin!)
    # Above y=78 (crown) and outside face temples, hair is 100% opaque; smooth blend only in face region.
    face_blend_mask = poly_mask((h, w), [
        (206, 76), (255, 64), (304, 76), (305, 136), (205, 136)
    ], feather=3.5)
    raw_hair_matte = np.clip((20.0 - warmth) / 15.0, 0.0, 1.0)
    raw_hair_matte = raw_hair_matte * raw_hair_matte * (3.0 - 2.0 * raw_hair_matte)
    # Exclude dark eye creases / brow strokes from inflating matte over pure skin
    raw_hair_matte = np.where((crease_erase | eye_tight) & (warmth > 8.0), 0.0, raw_hair_matte)
    # Outside face_blend_mask, keep full hair opacity; inside, use smooth hair matte
    hair_matte = (1.0 - face_blend_mask) * 1.0 + face_blend_mask * raw_hair_matte
    hair_matte = np.clip(hair_matte * bangs_zone_f * eye_keepout, 0.0, 1.0)
    # Remove any isolated tiny flecks disconnected from main hair mass
    hair_main = keep_large_components(hair_matte > 0.12, min_area=40)
    hair_main_soft = blur_float(dilate_bool(hair_main, 1).astype(np.float32), 0.7)
    front_hair_alpha = np.clip(head_alpha_full * hair_matte * hair_main_soft * (~mouth_rem).astype(np.float32), 0.0, 1.0)
    front_hair_bool = front_hair_alpha > 0.30

    # Erase original painted eyebrows cleanly from front_hair strictly along vertical hair strands!
    fh_brow_hole = (orig_brow_erase | crease_erase) & (front_hair_alpha > 0.05)
    fh_clean_src = (front_hair_alpha > 0.55) & ~fh_brow_hole & (warmth < 10.0) & (lum_full > 135.0)
    front_hair_rgb = inpaint_harmonic(
        rgb,
        fh_brow_hole,
        fh_clean_src,
        iterations=120,
        vertical_bias=0.88,
    )
    # Un-premultiply warm skin tint out of semi-transparent bang tips (0.08 < a < 0.85) so tips stay pure silver-lavender!
    est_skin = np.array([252.0, 230.0, 218.0], dtype=np.float32)
    semi_tip = (front_hair_alpha > 0.08) & (front_hair_alpha < 0.85) & (face_blend_mask > 0.2) & ~fh_brow_hole
    safe_fa = np.maximum(front_hair_alpha, 0.22)[..., None]
    unmixed = np.clip((front_hair_rgb - (1.0 - front_hair_alpha[..., None]) * est_skin[None, None, :]) / safe_fa, 0.0, 255.0)
    front_hair_rgb = np.where(semi_tip[..., None], front_hair_rgb * 0.45 + unmixed * 0.55, front_hair_rgb)
    front_hair_rgba = make_rgba(front_hair_rgb, front_hair_alpha)

    # Forehead & eye-socket skin zone on head_base: strictly INSIDE the anatomical face contour!
    # Outer eyelash tips outside face_skin_zone get inpainted with SILVER HAIR (never peach skin!).
    face_skin_zone = poly_mask((h, w), [
        (215, 76), (255, 65), (295, 76), (299, 108), (298, 134), (210, 134), (209, 108)
    ]) > 0.5
    pure_lower_skin = (
        skin_mask
        & ~eye_l_rem & ~eye_r_rem & ~mouth_rem & ~crease_erase & ~orig_brow_erase
        & (front_hair_alpha < 0.05)
        & (warmth > 20.0)
        & (yy_r >= 131) & (yy_r <= 168)
    )
    head_base_inpaint_skin = (
        ((eye_l_rem | eye_r_rem | crease_erase | orig_brow_erase) & face_skin_zone)
        | mouth_rem
        | (face_skin_zone & (yy_r <= 130))
    )
    skin_clean_src = pure_lower_skin & ~head_base_inpaint_skin
    head_base_rgb = inpaint_harmonic(rgb, head_base_inpaint_skin, skin_clean_src, iterations=260, vertical_bias=0.5)
    # Any brow/eye-wing removal pixels outside face_skin_zone sit on silver hair -> inpaint with silver hair!
    outer_in_hair = (orig_brow_erase | eye_l_rem | eye_r_rem | crease_erase) & ~face_skin_zone & (head_alpha_full > 0.2)
    if np.any(outer_in_hair):
        head_base_rgb = inpaint_harmonic(head_base_rgb, outer_in_hair, is_silver_hair & ~outer_in_hair, iterations=90, vertical_bias=0.80)
    head_base_rgba = make_rgba(head_base_rgb, head_alpha_full)

    # Sample exact eyelid cover RGB directly from the cleanly inpainted forehead/eyelid skin!
    lid_l_rgb = (np.median(head_base_rgb[115:122, 217:236].reshape(-1, 3), axis=0) / 255.0).tolist()
    lid_r_rgb = (np.median(head_base_rgb[112:119, 272:291].reshape(-1, 3), axis=0) / 255.0).tolist()

    # --- 5. TORSO & ARMS ---
    is_gold_epaulette = fg & (rgb[..., 0] > 105.0) & (rgb[..., 1] > 78.0) & ((rgb[..., 0] - rgb[..., 2]) > 32.0) & (yy_r >= 184) & (yy_r <= 238)
    wing_sub = np.where(is_gold_epaulette, 0.0, np.maximum(wing_l_alpha, wing_r_alpha))
    clothing_alpha = np.clip(
        alpha
        * (1.0 - wing_sub * 0.95)
        * (1.0 - np.maximum(bh_l_bool.astype(np.float32), bh_r_bool.astype(np.float32)) * 0.95)
        * (1.0 - head_alpha_full * 0.94),
        0.0, 1.0,
    )
    # Material-segmented inpainting behind side_hair_l/r on torso:
    # 1) Gold epaulette zone -> pure gold pixels
    # 2) Red jacket chest zone -> vibrant crimson jacket pixels
    # 3) Dark collar/cravat zone -> dark collar pixels
    sh_hole = dilate_bool((sh_l_a > 0.12) | (sh_r_a > 0.12), radius=3) & (alpha > 0.3)
    ep_zone = (yy_r >= 186) & (yy_r <= 228) & ((xx_s < 216) | (xx_s > 296))
    chest_zone = (yy_r >= 224)
    collar_zone = ~ep_zone & ~chest_zone

    gold_src = (clothing_alpha > 0.78) & ~sh_hole & is_gold_epaulette
    red_src = (clothing_alpha > 0.80) & ~sh_hole & ~is_silver_hair & (rgb[..., 0] > 105.0) & ((rgb[..., 0] - rgb[..., 1]) > 35.0)
    dark_src = (clothing_alpha > 0.78) & ~sh_hole & ~is_silver_hair & (val < 0.42)

    torso_rgb = rgb.copy()
    torso_rgb = inpaint_harmonic(torso_rgb, sh_hole & ep_zone, gold_src, iterations=140, vertical_bias=0.65)
    torso_rgb = inpaint_harmonic(torso_rgb, sh_hole & chest_zone, red_src, iterations=160, vertical_bias=0.45)
    torso_rgb = inpaint_harmonic(torso_rgb, sh_hole & collar_zone, dark_src, iterations=120, vertical_bias=0.55)

    # Extend neck cleanly upward behind Remilia's U-shaped chin (x: 236..274, y: 158..184)
    neck_ext = poly_mask((h, w), [(238, 158), (272, 158), (274, 184), (236, 184)], feather=0.6) > 0.35
    neck_skin_src = skin_mask & (yy_r >= 166) & (yy_r <= 188) & (xx_s >= 238) & (xx_s <= 272)
    if np.count_nonzero(neck_skin_src) < 10:
        neck_skin_src = skin_mask & (yy_r >= 152) & (yy_r <= 174)
    torso_rgb = inpaint_harmonic(torso_rgb, neck_ext & (clothing_alpha < 0.85), neck_skin_src, iterations=80, vertical_bias=0.75)
    torso_base_alpha = np.maximum(clothing_alpha, np.maximum(sh_l_a, sh_r_a) * 0.98)
    torso_base_alpha = np.maximum(torso_base_alpha, neck_ext.astype(np.float32))

    arm_l_poly = poly_mask((h, w), [
        (164, 214), (198, 224), (192, 266), (168, 286), (186, 336),
        (208, 344), (218, 360), (206, 392), (182, 394), (160, 382),
        (142, 362), (114, 298), (118, 264), (144, 222)
    ], feather=0.8)
    arm_r_poly = poly_mask((h, w), [
        (312, 222), (344, 218), (358, 282), (376, 384), (388, 456),
        (378, 496), (348, 494), (336, 434), (324, 376), (314, 312), (304, 258)
    ], feather=0.8)
    arm_l_alpha = np.clip(clothing_alpha * arm_l_poly * (1.0 - sh_l_a * 0.9) * (~is_gold_epaulette).astype(np.float32), 0.0, 1.0)
    arm_r_alpha = np.clip(clothing_alpha * arm_r_poly * (1.0 - sh_r_a * 0.9) * (~is_gold_epaulette).astype(np.float32), 0.0, 1.0)
    arm_l_rgba = make_rgba(rgb, arm_l_alpha)
    arm_r_rgba = make_rgba(rgb, arm_r_alpha)

    torso_poly = poly_mask((h, w), [
        (152, 186), (236, 156), (274, 156), (360, 186), (358, 236),
        (322, 240), (314, 326), (348, 422), (382, 512), (118, 512),
        (164, 392), (196, 342), (190, 240), (154, 236)
    ], feather=0.9)
    torso_alpha = np.clip(torso_base_alpha * torso_poly, 0.0, 1.0)
    hand_on_torso = (arm_l_alpha > 0.3) & (torso_alpha > 0.3)
    if np.any(hand_on_torso):
        torso_rgb = inpaint_harmonic(torso_rgb, hand_on_torso, (torso_alpha > 0.78) & ~hand_on_torso & ~sh_hole, iterations=80, vertical_bias=0.5)
    torso_rgba = make_rgba(torso_rgb, torso_alpha)

    part_specs = [
        ("wing_l", wing_l_rgba, "body_back", [176.0, 204.0], "wing_l", {"grid": [6, 4], "parallax": [-0.18, -0.08]}),
        ("wing_r", wing_r_rgba, "body_back", [336.0, 204.0], "wing_r", {"grid": [6, 4], "parallax": [-0.18, -0.08]}),
        ("back_hair_l", back_hair_l_rgba, "head_back", [196.0, 128.0], "back_hair_l", {"grid": [4, 9], "parallax": [-0.22, -0.12]}),
        ("back_hair_r", back_hair_r_rgba, "head_back", [316.0, 128.0], "back_hair_r", {"grid": [4, 9], "parallax": [-0.22, -0.12]}),
        ("torso", torso_rgba, "body", [256.0, 512.0], "torso", {"grid": [6, 8], "parallax": [0.0, 0.0]}),
        ("arm_l", arm_l_rgba, "body", [188.0, 216.0], "arm_l", {"grid": [4, 6], "parallax": [0.0, 0.0]}),
        ("arm_r", arm_r_rgba, "body", [322.0, 216.0], "arm_r", {"grid": [4, 6], "parallax": [0.0, 0.0]}),
        ("head_base", head_base_rgba, "head_front", [255.0, 124.0], "head_base", {"grid": [6, 6], "parallax": [0.22, 0.18]}),
        ("eye_l_sclera", eye_l_parts["eye_l_sclera"], "eye_l", [226.0, 124.5], "eye_sclera", {}),
        ("eye_l_iris", eye_l_parts["eye_l_iris"], "eye_l", [228.5, 125.0], "eye_iris", {}),
        ("eye_l_lash", eye_l_parts["eye_l_lash"], "eye_l", [225.0, 117.5], "eye_lash", {}),
        ("eye_r_sclera", eye_r_parts["eye_r_sclera"], "eye_r", [281.5, 121.0], "eye_sclera", {}),
        ("eye_r_iris", eye_r_parts["eye_r_iris"], "eye_r", [280.5, 121.0], "eye_iris", {}),
        ("eye_r_lash", eye_r_parts["eye_r_lash"], "eye_r", [282.5, 114.0], "eye_lash", {}),
        ("mouth_closed", mouth_rgba, "mouth", [255.5, 152.5], "mouth_closed", {}),
        ("side_hair_l", side_hair_l_rgba, "head_front", [200.0, 134.0], "side_hair_l", {"grid": [3, 7], "parallax": [0.54, 0.44]}),
        ("side_hair_r", side_hair_r_rgba, "head_front", [308.0, 134.0], "side_hair_r", {"grid": [3, 7], "parallax": [0.54, 0.44]}),
        ("front_hair", front_hair_rgba, "head_front", [255.0, 56.0], "front_hair", {"grid": [6, 6], "parallax": [0.64, 0.54]}),
        ("brow_l", brow_l_rgba, "head_front", [224.5, 104.0], "brow_l", {"parallax": [0.60, 0.50]}),
        ("brow_r", brow_r_rgba, "head_front", [278.0, 101.0], "brow_r", {"parallax": [0.60, 0.50]}),
    ]

    char_dir = out_dir / "remilia"
    char_dir.mkdir(parents=True, exist_ok=True)
    parts_meta: List[Dict[str, object]] = []
    for pid, prgba, grp, piv, role, extra in part_specs:
        info = crop_and_save_part(prgba, char_dir / f"{pid}.png")
        entry: Dict[str, object] = {
            "id": pid,
            "file": info["file"],
            "group": grp,
            "role": role,
            "bbox": info["bbox"],
            "pivot": piv,
            "opaque_px": info["opaque_px"],
        }
        entry.update(extra)
        parts_meta.append(entry)

    manifest = {
        "version": 2,
        "char_id": "remilia",
        "canvas_size": [w, h],
        "neck_pivot": [255.0, 174.0],
        "body_pivot": [256.0, 512.0],
        "arms_behind_torso": False,
        "has_fang": True,
        "eyes": {
            "l": {"center": [226.0, 124.5], "iris_center": [228.5, 125.0], "size": [30.0, 17.0], "lid_color": lid_l_rgb, "parallax": [0.56, 0.46]},
            "r": {"center": [281.5, 121.0], "iris_center": [280.5, 121.0], "size": [30.0, 17.0], "lid_color": lid_r_rgb, "parallax": [0.56, 0.46]},
        },
        "mouth": {
            "center": [255.5, 152.5],
            "width": 21.0,
            "max_height": 15.0,
            "skin_color": lip_skin_rgb,
            "line_color": [0.38, 0.20, 0.22],
            "cavity_color": [0.48, 0.13, 0.20],
            "tongue_color": [0.92, 0.46, 0.54],
            "parallax": [0.58, 0.48],
        },
        "cheeks": {
            "l": [216.0, 138.0],
            "r": [294.0, 136.0],
            "radius": [18.0, 10.0],
        },
        "parts": parts_meta,
    }
    (char_dir / "rig.userdata3.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    return manifest


# ---------------------------------------------------------------------------
# Diagnostic QA Sheet Builder
# ---------------------------------------------------------------------------

def render_qa_sheet(char_id: str, rigs_dir: Path, qa_dir: Path) -> None:
    char_dir = rigs_dir / char_id
    manifest = json.loads((char_dir / "rig.userdata3.json").read_text(encoding="utf-8"))
    parts = manifest["parts"]
    orig = Image.open(rigs_dir / f"{char_id}.png").convert("RGBA")

    cols = 5
    rows = (len(parts) + cols - 1) // cols
    tile = 160
    pad = 10
    sheet = Image.new("RGBA", (cols * tile + (cols + 1) * pad, rows * (tile + 20) + pad), (24, 20, 34, 255))
    draw = ImageDraw.Draw(sheet)

    checker = Image.new("RGBA", (tile, tile), (195, 195, 205, 255))
    cd = ImageDraw.Draw(checker)
    for yy in range(0, tile, 16):
        for xx in range(0, tile, 16):
            if ((xx // 16) + (yy // 16)) % 2 == 1:
                cd.rectangle([xx, yy, xx + 15, yy + 15], fill=(145, 145, 158, 255))

    for i, p in enumerate(parts):
        col = i % cols
        row = i // cols
        x = pad + col * (tile + pad)
        y = pad + row * (tile + 20)
        pimg = Image.open(char_dir / p["file"]).convert("RGBA")
        pw, ph = pimg.size
        scale = min((tile - 12) / max(pw, 1), (tile - 12) / max(ph, 1))
        nw, nh = max(1, int(round(pw * scale))), max(1, int(round(ph * scale)))
        resized = pimg.resize((nw, nh), Image.Resampling.LANCZOS)
        comp = checker.copy()
        comp.alpha_composite(resized, ((tile - nw) // 2, (tile - nh) // 2))
        sheet.paste(comp, (x, y + 18))
        draw.text((x + 2, y + 2), f"{p['id']} ({pw}x{ph})", fill=(245, 240, 255, 255))

    qa_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(qa_dir / f"{char_id}_parts_sheet.png")

    comp_full = Image.new("RGBA", orig.size, (0, 0, 0, 0))
    for p in parts:
        pimg = Image.open(char_dir / p["file"]).convert("RGBA")
        bx, by, _, _ = p["bbox"]
        if p["role"] == "eye_iris":
            side = "l" if p["id"].startswith("eye_l") else "r"
            scl_p = next(q for q in parts if q["id"] == f"eye_{side}_sclera")
            scl_img = Image.open(char_dir / scl_p["file"]).convert("RGBA")
            full_iris = Image.new("RGBA", orig.size, (0, 0, 0, 0))
            full_iris.paste(pimg, (bx, by))
            full_scl = Image.new("RGBA", orig.size, (0, 0, 0, 0))
            full_scl.paste(scl_img, (scl_p["bbox"][0], scl_p["bbox"][1]))
            ia = np.asarray(full_iris).copy()
            sa = np.asarray(full_scl)[..., 3]
            ia[..., 3] = (ia[..., 3].astype(np.float32) * (sa.astype(np.float32) / 255.0)).astype(np.uint8)
            comp_full.alpha_composite(Image.fromarray(ia, mode="RGBA"))
        else:
            comp_full.alpha_composite(pimg, (bx, by))

    dark = Image.new("RGBA", (orig.width * 2 + 24, orig.height + 36), (28, 24, 40, 255))
    dd = ImageDraw.Draw(dark)
    c1 = Image.new("RGBA", orig.size, (34, 30, 48, 255))
    c1.alpha_composite(orig)
    c2 = Image.new("RGBA", orig.size, (34, 30, 48, 255))
    c2.alpha_composite(comp_full)
    dark.paste(c1, (8, 28))
    dark.paste(c2, (orig.width + 16, 28))
    dd.text((12, 8), f"{char_id}: ORIGINAL", fill=(255, 220, 120, 255))
    dd.text((orig.width + 20, 8), f"{char_id}: RECOMPOSED ({len(parts)} PARTS)", fill=(140, 255, 190, 255))
    dark.save(qa_dir / f"{char_id}_neutral_compare.png")

    a_orig = np.asarray(orig, dtype=np.float32)
    a_comp = np.asarray(comp_full, dtype=np.float32)
    mask = a_orig[..., 3] > 200
    mae = float(np.mean(np.abs(a_orig[mask, :3] - a_comp[mask, :3])))
    print(f"[QA:{char_id}] {len(parts)} parts generated | neutral RGB MAE={mae:.2f}/255")


DECOMPOSERS = {
    "luna": decompose_luna,
    "remilia": decompose_remilia,
}


def main() -> int:
    parser = argparse.ArgumentParser(description="Decompose Live2D bust-up rigs into layered transparent parts.")
    parser.add_argument("--char", choices=sorted(DECOMPOSERS.keys()), help="Character id to decompose")
    parser.add_argument("--all", action="store_true", help="Decompose all supported rigs")
    parser.add_argument("--rigs-dir", type=Path, default=DEFAULT_RIGS_DIR)
    parser.add_argument("--qa-dir", type=Path, help="Optional directory to output visual QA contact sheets")
    args = parser.parse_args()

    targets = sorted(DECOMPOSERS.keys()) if args.all else ([args.char] if args.char else [])
    if not targets:
        parser.error("Specify --all or --char <id>")

    for cid in targets:
        src = args.rigs_dir / f"{cid}.png"
        if not src.exists():
            raise SystemExit(f"Missing rig source texture: {src}")
        manifest = DECOMPOSERS[cid](src, args.rigs_dir)
        print(f"[{cid}] Decomposed into {len(manifest['parts'])} parts -> {args.rigs_dir / cid}/rig.userdata3.json")
        if args.qa_dir:
            render_qa_sheet(cid, args.rigs_dir, args.qa_dir)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
