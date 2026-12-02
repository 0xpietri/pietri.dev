"""Post-process 2 raw FLUX.1 Kontext vein-free wood paints into studio/textures/planks.webp.

Run with ComfyUI's Python (Pillow + NumPy):
    /home/marcos/lab/comfyui/.venv/bin/python scripts/studio/make_floor_texture.py

Reads:
    /mnt/ai-models/outputs/raw/floor_wood_smooth_0_raw.png
    /mnt/ai-models/outputs/raw/floor_wood_smooth_1_raw.png
Outputs:
    studio/textures/planks.webp (512x1536: two 256x1536 boards side by side)
    /tmp/planks_preview.png
"""

from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter


REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_INPUTS = [
    Path("/mnt/ai-models/outputs/raw/floor_wood_smooth_0_raw.png"),
    Path("/mnt/ai-models/outputs/raw/floor_wood_smooth_1_raw.png"),
]
DEFAULT_OUTPUT = REPO_ROOT / "studio" / "textures" / "planks.webp"
DEFAULT_PREVIEW = Path("/tmp/planks_preview.png")

TILE_SIZE = 1024
BOARD_W = 256
BOARD_H = 1536

# Two harmonious, vein-free dark plum-wood tones matching room_reference.jpg.
BOARD_TARGETS = [
    (np.array([0.390, 0.218, 0.268], dtype=np.float32), 0.022),  # Warm Muted Plum-Burgundy
    (np.array([0.335, 0.190, 0.252], dtype=np.float32), 0.021),  # Deeper Muted Plum-Mahogany
]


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


def flatten_illumination(arr: np.ndarray, radius: int = 48) -> np.ndarray:
    """Remove low-frequency linear gradient & blur drift so edges match evenly."""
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


def normalize_color(arr: np.ndarray, target_mean: np.ndarray, target_std: float) -> np.ndarray:
    arr64 = arr.astype(np.float64)
    mean = arr64.mean(axis=(0, 1), keepdims=True)
    centered = arr64 - mean
    cur_std = float(centered.std())
    scale = target_std / max(cur_std, 1e-4)
    scale = float(np.clip(scale, 0.35, 7.5))
    out = target_mean[None, None, :] + centered * scale
    return np.clip(out, 0.02, 0.98).astype(np.float32)


def make_board(src: Path, target_mean: np.ndarray, target_std: float) -> np.ndarray:
    im = Image.open(src).convert("RGB")
    arr = np.asarray(im, dtype=np.float32) / 255.0
    arr = crop_border(arr, 0.04)
    arr = resize_float(arr, TILE_SIZE)
    arr = flatten_illumination(arr, radius=48)
    arr = make_seamless_tile(arr)
    arr = normalize_color(arr, target_mean, target_std)
    # Stack seamless 1024x1024 tile vertically and slice central 256x1536 strip (1:1 texel density).
    stacked = np.concatenate([arr, arr], axis=0)
    x0 = (TILE_SIZE - BOARD_W) // 2
    return stacked[0:BOARD_H, x0 : x0 + BOARD_W]


def build_preview(boards: list[np.ndarray], out_path: Path) -> None:
    """Save side-by-side boards alongside a simulated staggered plank-grid tile preview."""
    atlas = np.concatenate(boards, axis=1)
    atlas_im = Image.fromarray(np.clip(np.round(atlas * 255.0), 0, 255).astype(np.uint8), mode="RGB")

    cols = 12
    pw, ph = 96, 576
    grid_h = BOARD_H
    grid_w = cols * pw
    grid = np.zeros((grid_h, grid_w, 3), dtype=np.float32)
    rng = np.random.default_rng(42)

    board_thumbs = [
        np.asarray(
            Image.fromarray(np.clip(np.round(b * 255.0), 0, 255).astype(np.uint8)).resize(
                (pw, ph), Image.Resampling.LANCZOS
            ),
            dtype=np.float32,
        )
        / 255.0
        for b in boards
    ]

    for c in range(cols):
        offset = int(((c * 0.6180339) % 1.0) * ph)
        y = -offset
        while y < grid_h:
            b_idx = int(rng.integers(0, len(board_thumbs)))
            piece = board_thumbs[b_idx].copy()
            if rng.random() > 0.5:
                piece = piece[::-1, ::-1, :]
            piece *= 1.0 + rng.uniform(-0.055, 0.055)
            y0 = max(0, y)
            y1 = min(grid_h, y + ph)
            py0 = y0 - y
            py1 = py0 + (y1 - y0)
            grid[y0:y1, c * pw : (c + 1) * pw] = np.clip(piece[py0:py1], 0.0, 1.0)
            if y > 0:
                grid[max(0, y - 2) : min(grid_h, y + 2), c * pw : (c + 1) * pw] = [0.04, 0.025, 0.065]
            y += ph
        if c > 0:
            grid[:, c * pw - 1 : c * pw + 1] = [0.04, 0.025, 0.065]

    grid_im = Image.fromarray(np.clip(np.round(grid * 255.0), 0, 255).astype(np.uint8), mode="RGB")
    pad = 24
    canvas = Image.new("RGB", (atlas_im.width + pad + grid_im.width, BOARD_H), (20, 14, 30))
    canvas.paste(atlas_im, (0, 0))
    canvas.paste(grid_im, (atlas_im.width + pad, 0))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, "PNG")


def process_floor(inputs: list[Path], dst: Path, preview: Path | None) -> None:
    if len(inputs) != 2:
        raise ValueError(f"Expected 2 input boards, got {len(inputs)}")
    boards: list[np.ndarray] = []
    for i, (src, (target_mean, target_std)) in enumerate(zip(inputs, BOARD_TARGETS)):
        b = make_board(src, target_mean, target_std)
        boards.append(b)
        actual_mean = b.mean(axis=(0, 1)).round(3)
        actual_std = b.std(axis=(0, 1)).round(3)
        print(f"Board {i} ({src.name}): mean sRGB={actual_mean}, std={actual_std}")

    atlas = np.concatenate(boards, axis=1)
    out_u8 = np.clip(np.round(atlas * 255.0), 0, 255).astype(np.uint8)
    out_im = Image.fromarray(out_u8, mode="RGB")
    dst.parent.mkdir(parents=True, exist_ok=True)
    out_im.save(dst, "WEBP", quality=92, method=6)
    overall_mean = atlas.mean(axis=(0, 1)).round(3)
    print(f"Saved {dst} ({atlas.shape[1]}x{atlas.shape[0]}), overall mean sRGB={overall_mean}")

    if preview is not None:
        build_preview(boards, preview)
        print(f"Saved preview {preview}")


def main() -> None:
    p = argparse.ArgumentParser(description="Make 2-wood vein-free planks.webp floor atlas.")
    p.add_argument("--inputs", nargs=2, type=Path, default=DEFAULT_INPUTS)
    p.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    p.add_argument("--preview", type=Path, default=DEFAULT_PREVIEW)
    args = p.parse_args()
    process_floor(list(args.inputs), args.output, args.preview)


if __name__ == "__main__":
    main()
