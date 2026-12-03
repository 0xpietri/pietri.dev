"""Post-process raw FLUX.1 Kontext upholstery fabric into a seamless 1024x1024 WebP tile.

Run with ComfyUI's Python (Pillow + NumPy):
    /home/marcos/lab/comfyui/.venv/bin/python scripts/studio/make_fabric_texture.py

Reads:
    /mnt/ai-models/outputs/raw/fabric_terracotta_raw.png
Outputs:
    studio/textures/fabric_terracotta.webp
    /tmp/fabric_terracotta_2x2.png
"""

from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter


REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_INPUT = Path("/mnt/ai-models/outputs/raw/fabric_terracotta_raw.png")
DEFAULT_OUTPUT = REPO_ROOT / "studio" / "textures" / "fabric_terracotta.webp"
DEFAULT_PREVIEW = Path("/tmp/fabric_terracotta_2x2.png")

TILE_SIZE = 1024
TARGET_MEAN_SRGB = np.array([0.72, 0.40, 0.30], dtype=np.float32)
TARGET_STD_SRGB = 0.036


def crop_border(arr: np.ndarray, frac: float = 0.04) -> np.ndarray:
    h, w, _ = arr.shape
    dy = max(1, int(round(h * frac)))
    dx = max(1, int(round(w * frac)))
    return arr[dy : h - dy, dx : w - dx]


def resize_float(arr: np.ndarray, size: int) -> np.ndarray:
    u8 = np.clip(arr * 255.0, 0.0, 255.0).astype(np.uint8)
    im = Image.fromarray(u8, mode="RGB").resize((size, size), Image.Resampling.LANCZOS)
    return np.asarray(im, dtype=np.float32) / 255.0


def subtract_linear_plane(arr: np.ndarray) -> np.ndarray:
    """Fit and remove a 2D linear illumination plane [1, x, y] per channel."""
    h, w, c = arr.shape
    xs = np.linspace(-1.0, 1.0, w, dtype=np.float32)
    ys = np.linspace(-1.0, 1.0, h, dtype=np.float32)
    gx, gy = np.meshgrid(xs, ys)
    design = np.column_stack([np.ones(h * w, dtype=np.float32), gx.ravel(), gy.ravel()])
    out = np.empty_like(arr)
    for ch in range(c):
        vals = arr[:, :, ch].ravel()
        coef, _, _, _ = np.linalg.lstsq(design, vals, rcond=None)
        plane = (design @ coef).reshape(h, w)
        out[:, :, ch] = arr[:, :, ch] - plane + vals.mean()
    return np.clip(out, 0.0, 1.0)


def gaussian_blur_float(arr: np.ndarray, radius: int) -> np.ndarray:
    u8 = np.clip(arr * 255.0, 0.0, 255.0).astype(np.uint8)
    blurred = Image.fromarray(u8, mode="RGB").filter(ImageFilter.GaussianBlur(radius=radius))
    return np.asarray(blurred, dtype=np.float32) / 255.0


def make_seamless_tile(arr: np.ndarray) -> np.ndarray:
    """Blend with a half-tile-shifted copy using a smooth separable cosine mask."""
    h, w, _ = arr.shape
    shifted = np.roll(arr, shift=(h // 2, w // 2), axis=(0, 1))
    wy = 0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(h, dtype=np.float32) / h)
    wx = 0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(w, dtype=np.float32) / w)
    mask = wy[:, None] * wx[None, :]
    return arr * mask[:, :, None] + shifted * (1.0 - mask)[:, :, None]


def normalize_color(arr: np.ndarray) -> np.ndarray:
    mean = arr.mean(axis=(0, 1), keepdims=True)
    centered = arr - mean
    cur_std = float(centered.std())
    scale = TARGET_STD_SRGB / max(cur_std, 1e-4)
    scale = float(np.clip(scale, 0.35, 2.8))
    out = TARGET_MEAN_SRGB[None, None, :] + centered * scale
    return np.clip(out, 0.04, 0.98)


def process_texture(src: Path, dst: Path, preview: Path | None) -> None:
    im = Image.open(src).convert("RGB")
    arr = np.asarray(im, dtype=np.float32) / 255.0

    # 1. Crop 4% edge border to remove diffusion vignette.
    arr = crop_border(arr, 0.04)
    arr = resize_float(arr, TILE_SIZE)

    # 2. Flat-field illumination leveling: linear plane fit + high-pass.
    arr = subtract_linear_plane(arr)
    low = gaussian_blur_float(arr, radius=48)
    arr = np.clip(arr - low + low.mean(axis=(0, 1), keepdims=True), 0.0, 1.0)

    # 3. Seamless wrap-blend.
    arr = make_seamless_tile(arr)

    # 4. Normalize mean warm terracotta sRGB & calm tactile bouclé contrast.
    arr = normalize_color(arr)

    out_u8 = np.clip(np.round(arr * 255.0), 0, 255).astype(np.uint8)
    out_im = Image.fromarray(out_u8, mode="RGB")
    dst.parent.mkdir(parents=True, exist_ok=True)
    out_im.save(dst, "WEBP", quality=92, method=6)

    if preview is not None:
        grid = Image.new("RGB", (TILE_SIZE * 2, TILE_SIZE * 2))
        grid.paste(out_im, (0, 0))
        grid.paste(out_im, (TILE_SIZE, 0))
        grid.paste(out_im, (0, TILE_SIZE))
        grid.paste(out_im, (TILE_SIZE, TILE_SIZE))
        preview.parent.mkdir(parents=True, exist_ok=True)
        grid.save(preview, "PNG")

    actual_mean = arr.mean(axis=(0, 1)).round(3)
    actual_std = arr.std(axis=(0, 1)).round(3)
    print(f"Saved {dst} ({TILE_SIZE}x{TILE_SIZE}), mean sRGB={actual_mean}, std={actual_std}")


def main() -> None:
    p = argparse.ArgumentParser(description="Make seamless upholstery fabric WebP tile.")
    p.add_argument("--input", type=Path, default=DEFAULT_INPUT)
    p.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    p.add_argument("--preview", type=Path, default=DEFAULT_PREVIEW)
    args = p.parse_args()
    process_texture(args.input, args.output, args.preview)


if __name__ == "__main__":
    main()
