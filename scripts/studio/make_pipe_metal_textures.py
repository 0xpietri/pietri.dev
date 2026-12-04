"""Post-process raw FLUX.1 Kontext brushed aluminum into seamless 1024x1024 PBR maps.

Run with ComfyUI's Python (Pillow + NumPy):
    /home/marcos/lab/comfyui/.venv/bin/python scripts/studio/make_pipe_metal_textures.py

Reads:
    /mnt/ai-models/outputs/raw/hydro_pipe_metal_raw.png
Outputs under studio/assets/hydroponics/:
    pipe_metal_albedo.webp
    pipe_metal_roughness.webp
    pipe_metal_normal.webp
"""

from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter


REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_INPUT = Path("/mnt/ai-models/outputs/raw/hydro_pipe_metal_raw.png")
OUT_DIR = REPO_ROOT / "studio" / "assets" / "hydroponics"

TILE_SIZE = 1024
TARGET_MEAN_SRGB = np.array([0.74, 0.77, 0.83], dtype=np.float32)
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


def seamless_machined_grain(size: int, seed: int = 91) -> np.ndarray:
    """Generate tileable zero-mean horizontal machined aluminum lathe streaks via periodic FFT."""
    rng = np.random.default_rng(seed)
    white = rng.standard_normal((size, size)).astype(np.float32)
    freq = np.fft.rfft2(white)
    ky = np.fft.fftfreq(size, d=1.0 / size)[:, None]
    kx = np.fft.rfftfreq(size, d=1.0 / size)[None, :]

    band_low = np.exp(-0.5 * ((kx / 9.0) ** 2 + (ky / 190.0) ** 2))
    band_fine = np.exp(-0.5 * ((kx / 20.0) ** 2 + (ky / 380.0) ** 2))
    hp = 1.0 - np.exp(-0.5 * (ky / 6.0) ** 2)
    filt = (0.55 * band_low + 0.45 * band_fine) * hp

    grain = np.fft.irfft2(freq * filt, s=(size, size)).astype(np.float32)
    grain -= grain.mean()
    grain /= max(float(grain.std()), 1e-5)
    return grain


def process_pipe_metal(src: Path, out_dir: Path) -> None:
    if not src.is_file():
        raise FileNotFoundError(f"Missing raw pipe-metal input: {src}")

    im = Image.open(src).convert("RGB")
    arr = np.asarray(im, dtype=np.float32) / 255.0
    arr = crop_border(arr, 0.04)
    arr = resize_float(arr, TILE_SIZE)
    arr = flatten_illumination(arr, radius=36)
    arr = make_seamless_tile(arr)

    lum = (0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2])[:, :, None]
    base = np.clip(0.28 * arr + 0.72 * lum, 0.0, 1.0)
    grain = seamless_machined_grain(TILE_SIZE, seed=91)

    base_centered = base - base.mean(axis=(0, 1), keepdims=True)
    base_scaled = base_centered * (0.018 / max(float(base_centered.std()), 1e-4))
    albedo = TARGET_MEAN_SRGB[None, None, :] + base_scaled + (grain[:, :, None] * 0.028)
    # Match target contrast std cleanly
    albedo_c = albedo - albedo.mean(axis=(0, 1), keepdims=True)
    cur_std = max(float(albedo_c.std()), 1e-4)
    albedo = TARGET_MEAN_SRGB[None, None, :] + albedo_c * (TARGET_STD_SRGB / cur_std)
    albedo = np.clip(albedo, 0.05, 0.98).astype(np.float32)

    albedo_u8 = np.clip(np.round(albedo * 255.0), 0, 255).astype(np.uint8)
    albedo_path = out_dir / "pipe_metal_albedo.webp"
    Image.fromarray(albedo_u8, mode="RGB").save(albedo_path, "WEBP", quality=92, method=6)

    rough = 0.24 - 0.050 * np.tanh(grain * 0.9) + (base[:, :, 0] - float(base[:, :, 0].mean())) * 0.4
    rough = np.clip(rough, 0.15, 0.34)
    rough_u8 = np.clip(np.round(rough * 255.0), 0, 255).astype(np.uint8)
    rough_path = out_dir / "pipe_metal_roughness.webp"
    Image.fromarray(rough_u8, mode="L").save(rough_path, "WEBP", quality=92, method=6)

    dy = np.roll(grain, -1, axis=0) - np.roll(grain, 1, axis=0)
    dx = np.roll(grain, -1, axis=1) - np.roll(grain, 1, axis=1)
    nx = -dx * 0.08
    ny = -dy * 0.26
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
    normal_path = out_dir / "pipe_metal_normal.webp"
    Image.fromarray(normal_u8, mode="RGB").save(normal_path, "WEBP", quality=92, method=6)

    print(
        f"Saved {albedo_path} (mean={albedo.mean(axis=(0, 1)).round(3)}, std={albedo.std(axis=(0, 1)).round(3)})"
    )
    print(f"Saved {rough_path} (range=[{rough.min():.3f}, {rough.max():.3f}])")
    print(f"Saved {normal_path}")


def main() -> None:
    p = argparse.ArgumentParser(description="Post-process brushed aluminum pipe textures.")
    p.add_argument("--input", type=Path, default=DEFAULT_INPUT)
    p.add_argument("--out-dir", type=Path, default=OUT_DIR)
    args = p.parse_args()
    args.out_dir.mkdir(parents=True, exist_ok=True)
    process_pipe_metal(args.input, args.out_dir)


if __name__ == "__main__":
    main()
