"""Post-process raw FLUX.1 Kontext brushed titanium into seamless 1024x1024 PBR maps.

Run with ComfyUI's Python (Pillow + NumPy):
    /home/marcos/lab/comfyui/.venv/bin/python scripts/studio/make_console_metal_textures.py

Reads:
    /mnt/ai-models/outputs/raw/console_metal_raw.png
Outputs under studio/assets/monitors/:
    console_metal_albedo.webp
    console_metal_roughness.webp
    console_metal_normal.webp
"""

from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter


REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_INPUT = Path("/mnt/ai-models/outputs/raw/console_metal_raw.png")
OUT_DIR = REPO_ROOT / "studio" / "assets" / "monitors"

TILE_SIZE = 1024
TARGET_MEAN_SRGB = np.array([0.72, 0.74, 0.79], dtype=np.float32)
TARGET_STD_SRGB = 0.032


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


def flatten_illumination(arr: np.ndarray, radius: int = 36) -> np.ndarray:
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
    h, w, _ = arr.shape
    shifted = np.roll(arr, shift=(h // 2, w // 2), axis=(0, 1))
    wy = 0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(h, dtype=np.float32) / h)
    wx = 0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(w, dtype=np.float32) / w)
    mask = wy[:, None] * wx[None, :]
    return arr * mask[:, :, None] + shifted * (1.0 - mask[:, :, None])


def seamless_brushed_grain(size: int, seed: int = 77) -> np.ndarray:
    """Generate tileable zero-mean horizontal anisotropic brushed-metal streaks via periodic FFT."""
    rng = np.random.default_rng(seed)
    white = rng.standard_normal((size, size)).astype(np.float32)
    freq = np.fft.rfft2(white)
    ky = np.fft.fftfreq(size, d=1.0 / size)[:, None]
    kx = np.fft.rfftfreq(size, d=1.0 / size)[None, :]

    # Strongly elongated along X (narrow kx bandwidth -> long smooth horizontal brush lines),
    # rich multi-frequency detail along Y.
    band_low = np.exp(-0.5 * ((kx / 10.0) ** 2 + (ky / 180.0) ** 2))
    band_fine = np.exp(-0.5 * ((kx / 22.0) ** 2 + (ky / 360.0) ** 2))
    hp = 1.0 - np.exp(-0.5 * (ky / 6.0) ** 2)
    filt = (0.55 * band_low + 0.45 * band_fine) * hp

    grain = np.fft.irfft2(freq * filt, s=(size, size)).astype(np.float32)
    grain -= grain.mean()
    grain /= max(float(grain.std()), 1e-5)
    return grain


def process_console_metal(src: Path, out_dir: Path) -> None:
    if not src.is_file():
        raise FileNotFoundError(f"Missing raw brushed-metal input: {src}")

    im = Image.open(src).convert("RGB")
    arr = np.asarray(im, dtype=np.float32) / 255.0
    arr = crop_border(arr, 0.04)
    arr = resize_float(arr, TILE_SIZE)
    arr = flatten_illumination(arr, radius=36)
    arr = make_seamless_tile(arr)

    # Desaturate slightly toward cool titanium and blend multi-frequency horizontal brushed grain.
    lum = (0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2])[:, :, None]
    base = np.clip(0.30 * arr + 0.70 * lum, 0.0, 1.0)
    grain = seamless_brushed_grain(TILE_SIZE, seed=77)

    # 1. Albedo map: cool silver-titanium brushed surface (mean ~[0.72, 0.74, 0.79], std ~0.032)
    base_centered = base - base.mean(axis=(0, 1), keepdims=True)
    base_scaled = base_centered * (0.016 / max(float(base_centered.std()), 1e-4))
    albedo = TARGET_MEAN_SRGB[None, None, :] + base_scaled + (grain[:, :, None] * 0.024)
    albedo = np.clip(albedo, 0.05, 0.98).astype(np.float32)

    albedo_u8 = np.clip(np.round(albedo * 255.0), 0, 255).astype(np.uint8)
    albedo_path = out_dir / "console_metal_albedo.webp"
    Image.fromarray(albedo_u8, mode="RGB").save(albedo_path, "WEBP", quality=92, method=6)

    # 2. Roughness map: seamless grayscale [0.16 .. 0.34] modulated along brush streaks
    rough = 0.24 - 0.045 * np.tanh(grain * 0.9) + (base[:, :, 0] - float(base[:, :, 0].mean())) * 0.4
    rough = np.clip(rough, 0.16, 0.34)
    rough_u8 = np.clip(np.round(rough * 255.0), 0, 255).astype(np.uint8)
    rough_path = out_dir / "console_metal_roughness.webp"
    Image.fromarray(rough_u8, mode="L").save(rough_path, "WEBP", quality=92, method=6)

    # 3. Normal map: subtle vertical micro-groove derivative (dx tiny, dy crisp)
    dy = np.roll(grain, -1, axis=0) - np.roll(grain, 1, axis=0)
    dx = np.roll(grain, -1, axis=1) - np.roll(grain, 1, axis=1)
    nx = -dx * 0.08
    ny = -dy * 0.24
    nz = np.ones_like(grain)
    norm_len = np.sqrt(nx * nx + ny * ny + nz * nz)
    normal_rgb = np.stack(
        [
            0.5 + 0.5 * (nx / norm_len),
            0.5 + 0.5 * (ny / norm_len),
            0.5 + 0.5 * (nz / norm_len),
        ],
        axis=-1,
    )
    normal_u8 = np.clip(np.round(normal_rgb * 255.0), 0, 255).astype(np.uint8)
    normal_path = out_dir / "console_metal_normal.webp"
    Image.fromarray(normal_u8, mode="RGB").save(normal_path, "WEBP", quality=92, method=6)

    print(
        f"Saved {albedo_path} (mean={albedo.mean(axis=(0, 1)).round(3)}, std={albedo.std(axis=(0, 1)).round(3)})"
    )
    print(f"Saved {rough_path} (range=[{rough.min():.3f}, {rough.max():.3f}])")
    print(f"Saved {normal_path}")


def main() -> None:
    p = argparse.ArgumentParser(description="Post-process brushed titanium console textures.")
    p.add_argument("--input", type=Path, default=DEFAULT_INPUT)
    p.add_argument("--out-dir", type=Path, default=OUT_DIR)
    args = p.parse_args()
    args.out_dir.mkdir(parents=True, exist_ok=True)
    process_console_metal(args.input, args.out_dir)


if __name__ == "__main__":
    main()
