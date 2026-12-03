"""Generate 8 lush anime/cyberpunk botanical plant cards via local FLUX.1 Kontext [dev],
anchored to /mnt/ai-models/outputs/inputs/hydro_style_ref.jpg, remove white background cleanly,
and export 512x512 RGBA WebP sprites for 3D curved foliage cards.

Run:
    /home/marcos/lab/comfyui/.venv/bin/python scripts/studio/make_hydro_plant_cards.py
"""

from __future__ import annotations

import argparse
import sys
import time
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

COMFY_DIR = Path("/home/marcos/lab/comfyui")
sys.path.insert(0, str(COMFY_DIR))
import run_kontext  # noqa: E402


REPO_ROOT = Path(__file__).resolve().parents[2]
REF_IMAGE = Path("/mnt/ai-models/outputs/inputs/hydro_style_ref.jpg")
RAW_DIR = Path("/mnt/ai-models/outputs/raw/hydro_plants")
OUT_DIR = REPO_ROOT / "studio" / "assets" / "hydroponics" / "cards"
PREVIEW_PATH = Path("/tmp/hydro_cards_preview.png")

SPECIES = [
    (
        "ornamental_green",
        101,
        "lush trailing ornamental green pothos philodendron and feathery tropical fern cluster with cascading heart-shaped emerald and lime-green leaves",
    ),
    (
        "ornamental_crimson",
        102,
        "dense velvety ornamental crimson-magenta and deep burgundy coleus bush with richly patterned ruby-red and plum leaves",
    ),
    (
        "arugula",
        103,
        "dense lush clump of fresh arugula rocket with vibrant emerald-green deeply lobed serrated leaves",
    ),
    (
        "cherry_tomato",
        104,
        "bushy dark-green tomato plant clump bursting with bright glossy red cherry tomatoes in clusters among serrated tomato leaves",
    ),
    (
        "strawberry",
        105,
        "lush leafy green strawberry plant clump loaded with bright red ripe strawberries and a few small white strawberry blossoms",
    ),
    (
        "chili",
        106,
        "dense glossy dark-green chili pepper plant bush loaded with vibrant bright red and orange hanging chili peppers",
    ),
    (
        "lettuce_green",
        107,
        "full dense ruffled spring-green butterhead and oakleaf lettuce heads overflowing in a lush vibrant green mound",
    ),
    (
        "lettuce_purple",
        108,
        "full dense frilled deep burgundy-purple Lollo Rosso red lettuce heads with crisp green-violet bases overflowing in a lush mound",
    ),
]


def make_prompt(species_desc: str) -> str:
    return (
        "In the exact detailed anime cyberpunk illustration style of the lush plants in this reference image "
        "— crisp thin dark ink outlines on every leaf, rich layered overlapping foliage, deep dark-green/plum interior shadows, "
        "vibrant saturated colors, no photorealism — "
        f"draw a single very dense lush bushy overflowing clump of {species_desc}, "
        "front eye-level view, wide full mound resting flat along the bottom edge, "
        "completely isolated in the center on a pure flat solid uniform white #FFFFFF background, "
        "no pot, no tray, no shelf, no hydroponic frame, no pipes, no lights, no text, no ground shadow."
    )


def remove_white_bg_clean(raw_path: Path, keep_interior_white: bool) -> Image.Image:
    """Border-seeded white background removal with anti-aliased de-fringing and RGB dilation."""
    rgb = np.asarray(Image.open(raw_path).convert("RGB"), dtype=np.float32)
    h, w, _ = rgb.shape

    corners = np.concatenate([
        rgb[:8, :8].reshape(-1, 3),
        rgb[:8, -8:].reshape(-1, 3),
        rgb[-8:, :8].reshape(-1, 3),
        rgb[-8:, -8:].reshape(-1, 3),
    ], axis=0)
    bg_col = np.median(corners, axis=0)
    dist = np.linalg.norm(rgb - bg_col[None, None, :], axis=2)
    luma = rgb.min(axis=2)
    ch_max = rgb.max(axis=2)
    ch_mean = rgb.mean(axis=2)
    r_ch, g_ch, b_ch = rgb[..., 0], rgb[..., 1], rgb[..., 2]

    # White background OR border-connected cast shadows (neutral grey or cool slate-blue on white).
    is_white_cand = (dist < 42.0) & (luma > 195.0)
    is_grey_shadow = ((ch_max - luma) <= 34.0) & (luma >= 125.0)
    is_blue_shadow = (b_ch > r_ch + 14.0) & (b_ch >= g_ch * 0.90) & (ch_mean >= 100.0)
    is_bg_cand = is_white_cand | is_grey_shadow | is_blue_shadow

    bg_mask = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg_cand[y, x] and not bg_mask[y, x]:
                bg_mask[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg_cand[y, x] and not bg_mask[y, x]:
                bg_mask[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not bg_mask[ny, nx] and is_bg_cand[ny, nx]:
                bg_mask[ny, nx] = True
                q.append((ny, nx))

    if not keep_interior_white:
        # Remove small enclosed pure-white, bright grey, or blue shadow pockets.
        pure_white = ((dist < 28.0) & (luma > 228.0)) | (((ch_max - luma) <= 22.0) & (luma >= 180.0)) | is_blue_shadow
        bg_mask = bg_mask | pure_white

    fg = ~bg_mask
    # Drop stray disconnected specks smaller than 150 px.
    lab, n_comp = ndimage.label(fg, structure=np.ones((3, 3)))
    if n_comp > 0:
        sizes = ndimage.sum(np.ones_like(fg), lab, range(n_comp + 1))
        keep = sizes >= 150
        keep[0] = False
        fg = keep[lab]

    # Soft boundary alpha ramp + un-blend background color out of edge pixels.
    near_fg = ndimage.binary_dilation(fg, iterations=1) & ~fg
    ramp = np.clip((dist - 16.0) / 26.0, 0.0, 1.0)
    alpha = np.where(fg, 1.0, np.where(near_fg, ramp * 0.75, 0.0))

    aa = np.clip(alpha, 0.08, 1.0)[..., None]
    defringed = np.clip((rgb - bg_col[None, None, :] * (1.0 - aa)) / aa, 0.0, 255.0)

    # Dilate foreground RGB into transparent pixels so bilinear/mipmap sampling never bleeds white.
    filled = defringed.copy()
    solid = alpha > 0.55
    for _ in range(8):
        if np.all(solid):
            break
        dil = ndimage.binary_dilation(solid)
        ring = dil & ~solid
        if not np.any(ring):
            break
        # Average valid 4-neighbors into newly dilated ring.
        acc = np.zeros_like(filled)
        cnt = np.zeros((h, w, 1), dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            sy = slice(max(0, -dy), h - max(0, dy))
            sx = slice(max(0, -dx), w - max(0, dx))
            ty = slice(max(0, dy), h - max(0, -dy))
            tx = slice(max(0, dx), w - max(0, -dx))
            m = solid[sy, sx][..., None].astype(np.float32)
            acc[ty, tx] += filled[sy, sx] * m
            cnt[ty, tx] += m
        valid_ring = ring & (cnt[..., 0] > 0)
        filled[valid_ring] = acc[valid_ring] / cnt[valid_ring]
        solid = dil

    # Crop tightly around foreground with bottom flush at v=1.0 and 4% side/top margin.
    ys, xs = np.where(alpha > 0.20)
    assert len(ys) > 0, f"Empty foreground after bg removal in {raw_path}"
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    bw = x1 - x0
    bh = y1 - y0
    pad_x = int(round(bw * 0.04))
    pad_top = int(round(bh * 0.05))
    cx0 = max(0, x0 - pad_x)
    cx1 = min(w, x1 + pad_x)
    cy0 = max(0, y0 - pad_top)
    cy1 = y1  # bottom flush!

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[..., :3] = np.clip(filled, 0.0, 255.0).astype(np.uint8)
    rgba[..., 3] = np.clip(alpha * 255.0, 0.0, 255.0).astype(np.uint8)

    crop = Image.fromarray(rgba[cy0:cy1, cx0:cx1], "RGBA")
    # Fit into 512x512 preserving aspect ratio with bottom resting cleanly on y = 512.
    cw, ch = crop.size
    scale = min(512.0 / cw, 512.0 / ch)
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    canvas.paste(resized, ((512 - nw) // 2, 512 - nh))
    return canvas


def build_preview_sheet(cards: list[tuple[str, Image.Image]]) -> None:
    cols, rows = 4, 2
    tile = 256
    sheet = Image.new("RGB", (cols * tile, rows * tile), (28, 20, 44))
    draw = ImageDraw.Draw(sheet)
    # Checkerboard background so alpha edge quality is immediately obvious.
    for r in range(rows):
        for c in range(cols):
            x0, y0 = c * tile, r * tile
            for yy in range(0, tile, 16):
                for xx in range(0, tile, 16):
                    col = (42, 32, 64) if ((xx // 16 + yy // 16) % 2 == 0) else (26, 18, 42)
                    draw.rectangle([x0 + xx, y0 + yy, x0 + xx + 15, y0 + yy + 15], fill=col)

    for idx, (key, im) in enumerate(cards):
        x0 = (idx % cols) * tile
        y0 = (idx // cols) * tile
        thumb = im.resize((tile, tile), Image.Resampling.LANCZOS)
        sheet.paste(thumb, (x0, y0), thumb)
        draw.rectangle([x0, y0, x0 + tile, y0 + 22], fill=(12, 9, 20))
        draw.text((x0 + 6, y0 + 5), key, fill=(240, 235, 255))

    sheet.save(PREVIEW_PATH)
    print(f"Saved preview sheet: {PREVIEW_PATH}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--force", action="store_true", help="Regenerate raw images even if present")
    parser.add_argument("--only", default="", help="Comma-separated species keys to regenerate")
    parser.add_argument("--port", type=int, default=8188)
    args = parser.parse_args()

    only_set = {s.strip() for s in args.only.split(",") if s.strip()} if args.only else set()
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    need_gen = [
        (key, seed, desc)
        for key, seed, desc in SPECIES
        if (not only_set or key in only_set)
        and (args.force or only_set or not (RAW_DIR / f"{key}_raw.png").is_file())
    ]

    if need_gen:
        base_url = f"http://127.0.0.1:{args.port}"
        spawned = None
        try:
            if not run_kontext.server_ready(base_url):
                print(f"Starting ComfyUI on {base_url} (--lowvram)...")
                spawned = run_kontext.start_server(args.port, lowvram=True)
                run_kontext.wait_for_server(base_url, spawned)
                print("ComfyUI ready.")
            uploaded_ref = run_kontext.upload_image(base_url, REF_IMAGE)
            for key, seed, desc in need_gen:
                raw_path = RAW_DIR / f"{key}_raw.png"
                t0 = time.monotonic()
                wf = run_kontext.build_kontext_workflow(
                    uploaded_image_name=uploaded_ref,
                    prompt=make_prompt(desc),
                    width=768,
                    height=768,
                    steps=20,
                    guidance=2.5,
                    seed=seed,
                )
                print(f"Generating {key} (seed={seed})...")
                entry = run_kontext.queue_and_wait(base_url, wf)
                run_kontext.download_first_image(base_url, entry, raw_path)
                print(f"  Saved {raw_path} in {time.monotonic() - t0:.1f}s")
        finally:
            if spawned is not None:
                print("Shutting down ComfyUI...")
                run_kontext.stop_server(spawned)

    cards_out: list[tuple[str, Image.Image]] = []
    for key, _seed, _desc in SPECIES:
        raw_path = RAW_DIR / f"{key}_raw.png"
        im = remove_white_bg_clean(raw_path, keep_interior_white=(key == "strawberry"))
        out_path = OUT_DIR / f"{key}.webp"
        im.save(out_path, "WEBP", quality=90, method=6)
        cards_out.append((key, im))
        print(f"Processed {out_path}")

    build_preview_sheet(cards_out)


if __name__ == "__main__":
    main()
