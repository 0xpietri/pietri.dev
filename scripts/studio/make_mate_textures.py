"""Post-process local FLUX.1 Kontext yerba & calabaza textures and render the
futuristic OLED telemetry screen (`termo_led.webp`) for the studio mate & thermos set.

Run with ComfyUI's Python (Pillow + NumPy):
    /home/marcos/lab/comfyui/.venv/bin/python scripts/studio/make_mate_textures.py

Reads:
    /mnt/ai-models/outputs/raw/yerba_raw.png
    /mnt/ai-models/outputs/raw/calabaza_raw.png

Outputs under studio/assets/mate_set/:
    yerba_albedo.webp
    yerba_normal.webp
    calabaza_albedo.webp
    termo_led.webp
Preview:
    /tmp/termo_led_preview.png
"""

from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont


REPO_ROOT = Path(__file__).resolve().parents[2]
RAW_YERBA = Path("/mnt/ai-models/outputs/raw/yerba_raw.png")
RAW_CALABAZA = Path("/mnt/ai-models/outputs/raw/calabaza_raw.png")
OUT_DIR = REPO_ROOT / "studio" / "assets" / "mate_set"

ORBITRON_FONT = Path(__file__).resolve().parent / "fonts" / "Orbitron-Medium.ttf"
FONT_MONO_CANDIDATES = [
    "/usr/share/fonts/truetype/liberation/LiberationMono-Bold.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationMono-Regular.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
]

TILE_SIZE = 512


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


def normalize_srgb(
    arr: np.ndarray,
    target_mean: np.ndarray,
    target_std: float,
) -> np.ndarray:
    cur_mean = arr.mean(axis=(0, 1), keepdims=True)
    cur_std = max(float(arr.std()), 1e-4)
    centered = (arr - cur_mean) * (target_std / cur_std)
    return np.clip(centered + target_mean[None, None, :], 0.0, 1.0)


def derive_normal_map(albedo: np.ndarray, strength: float = 2.6) -> np.ndarray:
    """Derive tileable tangent-space normal map via periodic Sobel luminance gradients."""
    lum = 0.299 * albedo[:, :, 0] + 0.587 * albedo[:, :, 1] + 0.114 * albedo[:, :, 2]
    lum_n = (lum - lum.mean()) / max(float(lum.std()), 1e-4)

    p = np.pad(lum_n, ((1, 1), (1, 1)), mode="wrap")
    gx = (
        (p[:-2, 2:] + 2.0 * p[1:-1, 2:] + p[2:, 2:])
        - (p[:-2, :-2] + 2.0 * p[1:-1, :-2] + p[2:, :-2])
    ) * 0.125
    gy = (
        (p[2:, :-2] + 2.0 * p[2:, 1:-1] + p[2:, 2:])
        - (p[:-2, :-2] + 2.0 * p[:-2, 1:-1] + p[:-2, 2:])
    ) * 0.125

    nx = -gx * strength
    ny = gy * strength
    nz = np.ones_like(nx)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm = np.stack([nx / norm, ny / norm, nz / norm], axis=-1)
    return np.clip(nrm * 0.5 + 0.5, 0.0, 1.0)


def add_yerba_flake_detail(base: np.ndarray, seed: int = 79) -> np.ndarray:
    """Layer tileable chopped yerba leaf flakes, fine olive-green powder, and pale stems."""
    h, w, _ = base.shape
    rng = np.random.default_rng(seed)

    # Broad multi-scale 1/f^1.1 granular noise (non-periodic/non-wormy)
    white = rng.standard_normal((h, w)).astype(np.float32)
    freq = np.fft.rfft2(white)
    ky = np.fft.fftfreq(h, d=1.0 / h)[:, None]
    kx = np.fft.rfftfreq(w, d=1.0 / w)[None, :]
    r = np.sqrt(kx * kx + ky * ky)
    hp = 1.0 - np.exp(-0.5 * (r / 8.0) ** 2)
    lp = np.exp(-0.5 * (r / 110.0) ** 2)
    gran = np.fft.irfft2(freq * hp * lp / np.maximum(r, 1.0) ** 0.85, s=(h, w)).astype(np.float32)
    gran = (gran - gran.mean()) / max(float(gran.std()), 1e-4)

    out = base.copy()
    out += gran[:, :, None] * np.array([0.040, 0.048, 0.025], dtype=np.float32)

    # Periodic chopped leaf flakes (dark olive, mid mossy green, pale sage) painted onto tile
    im = Image.fromarray(np.clip(out * 255.0, 0.0, 255.0).astype(np.uint8), mode="RGB")
    draw = ImageDraw.Draw(im)
    flake_palette = [
        (58, 72, 34),
        (72, 86, 42),
        (94, 108, 52),
        (114, 126, 66),
        (82, 95, 44),
    ]
    for _ in range(1400):
        cx = int(rng.integers(0, w))
        cy = int(rng.integers(0, h))
        rx = int(rng.integers(3, 9))
        ry = int(rng.integers(2, 6))
        ang = float(rng.uniform(0.0, math.pi))
        col = flake_palette[int(rng.integers(0, len(flake_palette)))]
        pts = []
        for k in range(5):
            a = ang + k * (2.0 * math.pi / 5.0) + float(rng.uniform(-0.25, 0.25))
            rr = float(rng.uniform(0.75, 1.15))
            px = cx + math.cos(a) * rx * rr
            py = cy + math.sin(a) * ry * rr
            pts.append((px, py))
        for ox in (-w, 0, w):
            for oy in (-h, 0, h):
                if -20 <= cx + ox <= w + 20 and -20 <= cy + oy <= h + 20:
                    draw.polygon([(p[0] + ox, p[1] + oy) for p in pts], fill=col)

    # Subtle pale yerba stems (palos)
    stem_palette = [(164, 160, 102), (146, 144, 88), (176, 170, 114)]
    for _ in range(140):
        cx = int(rng.integers(0, w))
        cy = int(rng.integers(0, h))
        ang = float(rng.uniform(0.0, math.pi))
        half_len = float(rng.uniform(4.5, 11.5))
        wid = int(rng.integers(2, 4))
        col = stem_palette[int(rng.integers(0, len(stem_palette)))]
        dx = math.cos(ang) * half_len
        dy = math.sin(ang) * half_len
        for ox in (-w, 0, w):
            for oy in (-h, 0, h):
                if -24 <= cx + ox <= w + 24 and -24 <= cy + oy <= h + 24:
                    draw.line((cx + ox - dx, cy + oy - dy, cx + ox + dx, cy + oy + dy), fill=col, width=wid)

    return np.asarray(im, dtype=np.float32) / 255.0


def process_yerba(src: Path, out_dir: Path) -> None:
    if not src.is_file():
        raise FileNotFoundError(f"Missing raw yerba input: {src}")
    arr = np.asarray(Image.open(src).convert("RGB"), dtype=np.float32) / 255.0
    arr = crop_border(arr, 0.04)
    arr = resize_float(arr, TILE_SIZE)
    arr = flatten_illumination(arr, radius=32)
    arr = make_seamless_tile(arr)
    arr = normalize_srgb(arr, np.array([0.34, 0.39, 0.22], dtype=np.float32), target_std=0.042)
    arr = add_yerba_flake_detail(arr)
    arr = normalize_srgb(arr, np.array([0.34, 0.39, 0.22], dtype=np.float32), target_std=0.065)

    albedo_u8 = np.clip(arr * 255.0, 0.0, 255.0).astype(np.uint8)
    albedo_path = out_dir / "yerba_albedo.webp"
    Image.fromarray(albedo_u8, mode="RGB").save(albedo_path, "WEBP", quality=92, method=6)

    nrm = derive_normal_map(arr, strength=2.6)
    nrm_u8 = np.clip(nrm * 255.0, 0.0, 255.0).astype(np.uint8)
    nrm_path = out_dir / "yerba_normal.webp"
    Image.fromarray(nrm_u8, mode="RGB").save(nrm_path, "WEBP", quality=92, method=6)
    print(f"Saved {albedo_path} (mean={arr.mean(axis=(0,1)).round(3)}, std={arr.std():.3f}) & {nrm_path}")


def process_calabaza(src: Path, out_dir: Path) -> None:
    if not src.is_file():
        raise FileNotFoundError(f"Missing raw calabaza input: {src}")
    arr = np.asarray(Image.open(src).convert("RGB"), dtype=np.float32) / 255.0
    arr = crop_border(arr, 0.04)
    arr = resize_float(arr, TILE_SIZE)
    arr = flatten_illumination(arr, radius=32)
    arr = make_seamless_tile(arr)
    arr = normalize_srgb(arr, np.array([0.56, 0.44, 0.29], dtype=np.float32), target_std=0.045)

    u8 = np.clip(arr * 255.0, 0.0, 255.0).astype(np.uint8)
    out_path = out_dir / "calabaza_albedo.webp"
    Image.fromarray(u8, mode="RGB").save(out_path, "WEBP", quality=92, method=6)
    print(f"Saved {out_path} (mean={arr.mean(axis=(0,1)).round(3)}, std={arr.std():.3f})")


def load_font(candidates: list[str], size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for path in candidates:
        if Path(path).is_file():
            return ImageFont.truetype(path, size=size)
    return ImageFont.load_default()


def load_orbitron(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    if ORBITRON_FONT.is_file():
        return ImageFont.truetype(str(ORBITRON_FONT), size=size)
    return load_font(FONT_MONO_CANDIDATES, size)


def build_termo_led(out_dir: Path) -> None:
    """Render futuristic 512x768 OLED telemetry screen (77°C, 555 ml, liquid gauge)."""
    hi_w, hi_h = 1024, 1536
    target_w, target_h = 512, 768

    bg = (5, 7, 16, 255)
    cyan_glow = (158, 251, 255, 255)
    cyan_bright = (127, 248, 255, 245)
    cyan_mid = (84, 212, 244, 200)
    cyan_dim = (66, 168, 214, 120)
    cyan_faint = (50, 126, 178, 52)
    pink_bright = (255, 111, 176, 255)
    amber_bright = (255, 216, 138, 255)
    lilac_mid = (196, 154, 255, 220)

    im = Image.new("RGBA", (hi_w, hi_h), bg)
    draw = ImageDraw.Draw(im, "RGBA")

    f_title = load_orbitron(40)
    f_temp = load_orbitron(162)
    f_vol = load_orbitron(106)
    f_med = load_font(FONT_MONO_CANDIDATES, 36)
    f_small = load_font(FONT_MONO_CANDIDATES, 28)
    f_micro = load_font(FONT_MONO_CANDIDATES, 22)

    pad = 64
    x0, x1 = pad, hi_w - pad
    y0, y1 = pad, hi_h - pad
    inner_w = x1 - x0

    # Subtle micro dot-grid framing (opaque pre-blended tint so alpha stays 255)
    for gy in range(y0 + 30, y1 - 20, 48):
        for gx in range(x0 + 24, x1 - 16, 48):
            draw.ellipse((gx - 2, gy - 2, gx + 2, gy + 2), fill=(18, 32, 52, 255))

    # Outer bezel HUD corner brackets
    b_len = 46
    for cx, cy, sx, sy in [
        (x0, y0, 1, 1),
        (x1, y0, -1, 1),
        (x0, y1, 1, -1),
        (x1, y1, -1, -1),
    ]:
        draw.line((cx, cy, cx + sx * b_len, cy), fill=cyan_bright, width=5)
        draw.line((cx, cy, cx, cy + sy * b_len), fill=cyan_bright, width=5)

    # Top hairline header: THERM // H2O + glowing status pip
    hdr_y = y0 + 28
    draw.ellipse((x0 + 22, hdr_y + 12, x0 + 42, hdr_y + 32), fill=cyan_glow)
    draw.text((x0 + 58, hdr_y), "THERM // H2O", font=f_title, fill=cyan_glow)
    tag = "ACTIVE"
    tb = draw.textbbox((0, 0), tag, font=f_small)
    draw.text((x1 - 24 - (tb[2] - tb[0]), hdr_y + 8), tag, font=f_small, fill=pink_bright)
    draw.line((x0 + 20, hdr_y + 62, x1 - 20, hdr_y + 62), fill=cyan_dim, width=3)

    # --- Hero Temperature Block: 77°C + Curved Thermal Arc ---
    temp_top = hdr_y + 88
    temp_bot = temp_top + 465
    draw.rounded_rectangle((x0 + 16, temp_top, x1 - 16, temp_bot), radius=24, outline=cyan_dim, width=3)

    # Curved segmented thermal arc gauge around the upper half
    arc_cx = hi_w * 0.5
    arc_cy = temp_top + 300
    arc_r = 266
    n_segs = 28
    start_ang = 200.0
    end_ang = 340.0
    active_segs = int(round(0.77 * n_segs))
    for i in range(n_segs):
        a0 = start_ang + (end_ang - start_ang) * (i / n_segs)
        a1 = start_ang + (end_ang - start_ang) * ((i + 0.72) / n_segs)
        if i < active_segs - 4:
            col = cyan_bright
        elif i < active_segs:
            col = amber_bright if i < active_segs - 1 else pink_bright
        else:
            col = cyan_faint
        draw.arc(
            (arc_cx - arc_r, arc_cy - arc_r, arc_cx + arc_r, arc_cy + arc_r),
            start=a0,
            end=a1,
            fill=col,
            width=18,
        )

    # Pink/amber marker tick at 77°C
    ang_77 = math.radians(start_ang + (end_ang - start_ang) * 0.77)
    mx0 = arc_cx + (arc_r - 24) * math.cos(ang_77)
    my0 = arc_cy + (arc_r - 24) * math.sin(ang_77)
    mx1 = arc_cx + (arc_r + 22) * math.cos(ang_77)
    my1 = arc_cy + (arc_r + 22) * math.sin(ang_77)
    draw.line((mx0, my0, mx1, my1), fill=pink_bright, width=7)

    # Temperature numerals centered inside arc
    temp_str = "77°C"
    ttb = draw.textbbox((0, 0), temp_str, font=f_temp)
    tw, th = ttb[2] - ttb[0], ttb[3] - ttb[1]
    draw.text((arc_cx - tw * 0.5 - ttb[0], temp_top + 158 - ttb[1]), temp_str, font=f_temp, fill=cyan_glow)

    opt_lbl = "TEMP // OPTIMAL MATE"
    otb = draw.textbbox((0, 0), opt_lbl, font=f_small)
    draw.text((arc_cx - (otb[2] - otb[0]) * 0.5, temp_top + 344), opt_lbl, font=f_small, fill=amber_bright)

    # Segmented horizontal thermal bar underneath
    bar_x0, bar_x1 = x0 + 58, x1 - 58
    bar_y0, bar_y1 = temp_bot - 58, temp_bot - 30
    n_h = 20
    gap = 6
    seg_w = ((bar_x1 - bar_x0) - (n_h - 1) * gap) / n_h
    for i in range(n_h):
        sx0 = bar_x0 + i * (seg_w + gap)
        if i < 12:
            scol = cyan_mid
        elif i < 15:
            scol = amber_bright
        elif i == 15:
            scol = pink_bright
        else:
            scol = cyan_faint
        draw.rounded_rectangle((sx0, bar_y0, sx0 + seg_w, bar_y1), radius=4, fill=scol)

    # --- Liquid Volume Block: 555 ml + Vertical Glowing Tank (55.5% full) ---
    vol_top = temp_bot + 26
    vol_bot = y1 - 185
    draw.rounded_rectangle((x0 + 16, vol_top, x1 - 16, vol_bot), radius=24, outline=cyan_dim, width=3)

    # Left vertical tank graphic (dark chamber interior + glowing liquid fill)
    tk_x0, tk_x1 = x0 + 62, x0 + 278
    tk_y0, tk_y1 = vol_top + 48, vol_bot - 48
    tk_h = tk_y1 - tk_y0
    draw.rounded_rectangle((tk_x0, tk_y0, tk_x1, tk_y1), radius=20, fill=(8, 16, 32, 255), outline=cyan_bright, width=4)

    # Liquid fill at 55.5% with vertical cyan gradient + wavy meniscus
    fill_frac = 0.555
    liq_top_base = tk_y1 - tk_h * fill_frac
    liq_layer = Image.new("RGBA", (hi_w, hi_h), (0, 0, 0, 0))
    ldraw = ImageDraw.Draw(liq_layer)

    in_x0, in_x1 = tk_x0 + 8, tk_x1 - 8
    in_y0, in_y1 = tk_y0 + 8, tk_y1 - 8
    for px in range(in_x0, in_x1):
        u = (px - in_x0) / max(1, in_x1 - in_x0)
        wave = 7.0 * math.sin(u * math.pi * 2.4 + 0.6)
        col_top_y = int(round(liq_top_base + wave))
        for py in range(col_top_y, in_y1 + 1):
            vt = (py - col_top_y) / max(1, in_y1 - col_top_y)
            r_c = int(round(92 * (1.0 - vt) + 28 * vt))
            g_c = int(round(240 * (1.0 - vt) + 170 * vt))
            b_c = int(round(255 * (1.0 - vt) + 235 * vt))
            ldraw.point((px, py), fill=(r_c, g_c, b_c, 200))
        ldraw.line((px, col_top_y - 3, px, col_top_y + 4), fill=cyan_glow)

    # Clip liquid layer cleanly to inner rounded rectangle and alpha-composite
    mask = Image.new("L", (hi_w, hi_h), 0)
    mdraw = ImageDraw.Draw(mask)
    mdraw.rounded_rectangle((in_x0, in_y0, in_x1, in_y1), radius=14, fill=255)
    clipped_liq = Image.new("RGBA", (hi_w, hi_h), (0, 0, 0, 0))
    clipped_liq.paste(liq_layer, (0, 0), mask)
    im = Image.alpha_composite(im, clipped_liq)
    draw = ImageDraw.Draw(im, "RGBA")

    # Subtle internal chamber level lines & bubble accents inside liquid
    for frac in (0.75, 0.50, 0.25):
        gy = tk_y1 - tk_h * frac
        draw.line((in_x0 + 10, gy, in_x0 + 26, gy), fill=cyan_dim, width=2)
    for bx, by_off, br in [(tk_x0 + 66, 90, 9), (tk_x0 + 132, 165, 13), (tk_x0 + 168, 62, 7), (tk_x0 + 92, 230, 6)]:
        draw.ellipse((bx - br, in_y1 - by_off - br, bx + br, in_y1 - by_off + br), outline=cyan_glow, width=3)

    # Graduation ticks on right side of tank
    for frac, lbl in [(1.0, "1000"), (0.75, "750"), (0.50, "500"), (0.25, "250")]:
        ty = tk_y1 - tk_h * frac
        draw.line((tk_x1 + 8, ty, tk_x1 + 26, ty), fill=cyan_mid, width=3)
        draw.text((tk_x1 + 34, ty - 12), lbl, font=f_micro, fill=cyan_dim)

    # Right side large 555 ml readout + metadata
    rx = tk_x1 + 115
    draw.text((rx, vol_top + 66), "RESERVE", font=f_small, fill=cyan_mid)
    vtb = draw.textbbox((rx, vol_top + 114), "555", font=f_vol)
    draw.text((rx, vol_top + 114), "555", font=f_vol, fill=cyan_glow)
    draw.text((vtb[2] + 16, vol_top + 158), "ml", font=load_orbitron(56), fill=cyan_bright)

    # Percentage pill + 1.0L micro label
    pill_y0 = vol_top + 256
    draw.rounded_rectangle((rx, pill_y0, x1 - 48, pill_y0 + 54), radius=10, outline=pink_bright, width=3)
    draw.text((rx + 18, pill_y0 + 10), "55.5%  //  1.0L", font=f_small, fill=pink_bright)
    draw.text((rx, pill_y0 + 78), "VACUUM LOCK: ON", font=f_micro, fill=lilac_mid)
    draw.text((rx, pill_y0 + 116), "HOLD: -0.2C/HR", font=f_micro, fill=cyan_mid)

    # --- Bottom Micro Thermal-Hold Waveform ---
    wf_top = vol_bot + 26
    wf_bot = y1 - 24
    draw.rounded_rectangle((x0 + 16, wf_top, x1 - 16, wf_bot), radius=18, outline=cyan_dim, width=2)
    draw.text((x0 + 38, wf_top + 14), "THERMAL CURVE // 6H", font=f_micro, fill=cyan_mid)

    pts: list[tuple[float, float]] = []
    wx0, wx1 = x0 + 38, x1 - 38
    wy_mid = (wf_top + 52 + wf_bot - 16) * 0.5
    for i in range(44):
        u = i / 43.0
        px = wx0 + u * (wx1 - wx0)
        py = wy_mid - 16.0 * (1.0 - 0.35 * u) + 7.0 * math.sin(u * math.pi * 5.0)
        pts.append((px, py))
    draw.line(pts, fill=cyan_bright, width=4)
    draw.ellipse((pts[-1][0] - 7, pts[-1][1] - 7, pts[-1][0] + 7, pts[-1][1] + 7), fill=pink_bright)

    preview_path = Path("/tmp/termo_led_preview.png")
    im.save(preview_path)

    final_im = im.resize((target_w, target_h), Image.Resampling.LANCZOS)
    out_path = out_dir / "termo_led.webp"
    final_im.save(out_path, "WEBP", quality=94, method=6)
    print(f"Saved {out_path} ({final_im.size[0]}x{final_im.size[1]}) & {preview_path}")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    process_yerba(RAW_YERBA, OUT_DIR)
    process_calabaza(RAW_CALABAZA, OUT_DIR)
    build_termo_led(OUT_DIR)


if __name__ == "__main__":
    main()
