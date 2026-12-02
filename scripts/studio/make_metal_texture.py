"""Post-process raw FLUX.1 Kontext metal paint into a seamless 1024x1024 WebP tile.

Run with ComfyUI's Python (Pillow + NumPy):
    /home/marcos/lab/comfyui/.venv/bin/python scripts/studio/make_metal_texture.py

Reads:
    /mnt/ai-models/outputs/raw/metal_paint_raw.png
Outputs:
    studio/textures/metal_paint.webp
    /tmp/metal_paint_2x2.png
"""

from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter


REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_INPUT = Path("/mnt/ai-models/outputs/raw/metal_paint_raw.png")
DEFAULT_OUTPUT = REPO_ROOT / "studio" / "textures" / "metal_paint.webp"
DEFAULT_PREVIEW = Path("/tmp/metal_paint_2x2.png")

TILE_SIZE = 1024
TARGET_MEAN_SRGB = np.array([0.532, 0.477, 0.631], dtype=np.float32)
TARGET_STD_SRGB = 0.024


def crop_border(arr: np.ndarray, frac: float = 0.04) -> np.ndarray:
    h, w, _ = arr.shape
    dy = max(1, int(round(h * frac)))
    dx = max(1, int(round(w * frac)))
    return arr[dy : h - dy, dx : w - dx]


def resize_float(arr: np.ndarray, size: int) -> np.ndarray:
    u8 = np.clip(arr * 255.0, 0.0, 255.0).astype(np.uint8)
    im = Image.fromarray(u8, mode="RGB").resize((size, size), Image.Resampling.LANCZOS)
    return np.asarray(im, dtype=np.float32) / 255.0


def gaussian_blur_float(arr: np.ndarray, radius: int) -> np.ndarray:
    u8 = np.clip(arr * 255.0, 0.0, 255.0).astype(np.uint8)
    blurred = Image.fromarray(u8, mode="RGB").filter(ImageFilter.GaussianBlur(radius=radius))
    return np.asarray(blurred, dtype=np.float32) / 255.0


def flatten_illumination(arr: np.ndarray, radius: int = 32) -> np.ndarray:
    """Remove low-frequency linear gradient + blur drift so edges match evenly."""
    h, w, _ = arr.shape
    y = np.linspace(-1.0, 1.0, h, dtype=np.float64)[:, None]
    x = np.linspace(-1.0, 1.0, w, dtype=np.float64)[None, :]
    ones, bx, by = np.broadcast_arrays(np.ones((h, w), dtype=np.float64), x, y)
    basis = np.stack([ones, bx, by], axis=-1).reshape(-1, 3)
    flat = arr.astype(np.float64).reshape(-1, 3)
    coeffs, _, _, _ = np.linalg.lstsq(basis, flat, rcond=None)
    plane = (basis @ coeffs).reshape(h, w, 3).astype(np.float32)
    arr = np.clip(arr - plane + plane.mean(axis=(0, 1), keepdims=True), 0.0, 1.0)
    low = gaussian_blur_float(arr, radius=radius)
    return np.clip(arr - low + low.mean(axis=(0, 1), keepdims=True), 0.0, 1.0)


def make_seamless_tile(arr: np.ndarray) -> np.ndarray:
    """Blend with a half-tile-shifted copy using a smooth separable cosine mask."""
    h, w, _ = arr.shape
    shifted = np.roll(arr, shift=(h // 2, w // 2), axis=(0, 1))
    wy = 0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(h, dtype=np.float32) / h)
    wx = 0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(w, dtype=np.float32) / w)
    mask = wy[:, None] * wx[None, :]
    w_orig = mask
    w_shift = 1.0 - w_orig
    return arr * w_orig[:, :, None] + shifted * w_shift[:, :, None]


def normalize_color(arr: np.ndarray) -> np.ndarray:
    arr64 = arr.astype(np.float64)
    mean = arr64.mean(axis=(0, 1), keepdims=True)
    centered = arr64 - mean
    cur_std = float(centered.std())
    scale = TARGET_STD_SRGB / max(cur_std, 1e-4)
    # Clamp contrast scaling so noisy or super-flat inputs stay natural.
    scale = float(np.clip(scale, 0.35, 2.8))
    out = TARGET_MEAN_SRGB[None, None, :] + centered * scale
    return np.clip(out, 0.02, 0.98).astype(np.float32)


def process_texture(src: Path, dst: Path, preview: Path | None) -> None:
    im = Image.open(src).convert("RGB")
    arr = np.asarray(im, dtype=np.float32) / 255.0

    # 1. Crop 4% edge border to remove diffusion vignette.
    arr = crop_border(arr, 0.04)
    arr = resize_float(arr, TILE_SIZE)

    # 2. Flat-field illumination leveling: remove linear gradient & low-frequency drift.
    arr = flatten_illumination(arr, radius=32)

    # 3. Seamless wrap-blend.
    arr = make_seamless_tile(arr)

    # 4. Normalize mean lilac-grey sRGB & subtle satin brushwork contrast.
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
    p = argparse.ArgumentParser(description="Make seamless metal paint WebP tile.")
    p.add_argument("--input", type=Path, default=DEFAULT_INPUT)
    p.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    p.add_argument("--preview", type=Path, default=DEFAULT_PREVIEW)
    args = p.parse_args()
    process_texture(args.input, args.output, args.preview)


if __name__ == "__main__":
    main()
