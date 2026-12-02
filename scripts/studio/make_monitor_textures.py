"""Generate swappable screen, AOC-inspired MSP badge, and modular 3D-backdrop hologram textures.

Run with the ComfyUI venv Python (Pillow):
    /home/marcos/lab/comfyui/.venv/bin/python scripts/studio/make_monitor_textures.py

Outputs under studio/assets/monitors/:
    screen_center.webp
    pietri_logo.webp
    holo_left.webp
    holo_right_top.webp
    holo_right_mid.webp
    holo_right_bot.webp
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


REPO_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "studio" / "assets" / "monitors"
WEB_BRAND_DIR = REPO_ROOT / "public" / "brand"
ORBITRON_FONT = Path(__file__).resolve().parent / "fonts" / "Orbitron-Medium.ttf"
WALLPAPER_SRC = Path(
    "/home/marcos/.gemini/antigravity/brain/ed43f45e-129b-465e-870d-aa380fd1d7a2/"
    ".user_uploaded/media_1796222958491_b61bd447.jpg"
)

FONT_MONO_CANDIDATES = [
    "/usr/share/fonts/truetype/liberation/LiberationMono-Regular.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
]

CYAN_GLOW = (158, 251, 255, 255)
CYAN_BRIGHT = (127, 248, 255, 245)   # cabin #7ff8ff
CYAN_MID = (90, 218, 248, 185)
CYAN_DIM = (75, 188, 232, 105)
CYAN_FAINT = (70, 175, 220, 52)
PINK_BRIGHT = (255, 111, 176, 245)   # cabin #ff6fb0
PINK_MID = (255, 111, 176, 170)
LILAC_BRIGHT = (200, 156, 255, 245)  # cabin #c89cff
LILAC_MID = (200, 156, 255, 165)
GOLD_BRIGHT = (255, 216, 138, 245)


def load_font(candidates: list[str], size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for path in candidates:
        if Path(path).is_file():
            return ImageFont.truetype(path, size=size)
    return ImageFont.load_default()


def build_center_screen() -> None:
    if not WALLPAPER_SRC.is_file():
        raise FileNotFoundError(f"Missing center wallpaper source: {WALLPAPER_SRC}")
    im = Image.open(WALLPAPER_SRC).convert("RGB")
    out = OUT_DIR / "screen_center.webp"
    im.save(out, "WEBP", quality=94, method=6)
    print(f"Saved {out} ({im.size[0]}x{im.size[1]})")


def _split_orbitron_i(font: ImageFont.FreeTypeFont, anchor_x: int, anchor_y: int) -> tuple[Image.Image, Image.Image, int, int, int]:
    """Split Orbitron 'i' into separate dot and stem masks so dot air gap can be widened."""
    gw, gh = int(font.size * 1.4), int(font.size * 2.2)
    gm = Image.new("L", (gw, gh), 0)
    ImageDraw.Draw(gm).text((anchor_x, anchor_y), "i", fill=255, font=font)
    gb = gm.getbbox()
    if gb is None:
        raise RuntimeError("Empty Orbitron 'i' glyph")
    gx0, gy0, gx1, gy1 = gb
    seen_dot = False
    gap_rows: list[int] = []
    for row in range(gy0, gy1):
        empty = gm.crop((gx0, row, gx1, row + 1)).getbbox() is None
        if not seen_dot and not empty:
            seen_dot = True
        elif seen_dot and empty:
            gap_rows.append(row)
        elif seen_dot and gap_rows and not empty:
            break
    split_y = gap_rows[len(gap_rows) // 2] if gap_rows else gy0
    return gm.crop((gx0, gy0, gx1, split_y)), gm.crop((gx0, split_y, gx1, gy1)), gx0, gy0, split_y


def _render_orbitron_wordmask(
    font_size: int = 360,
    track_ratio: float = 0.20,
    dot_lift_ratio: float = 0.12,
    vertical_scale: float = 1.33,
) -> Image.Image:
    """Render tracked lowercase 'pietri' in Orbitron Medium with lifted 'i' dots and +33% height."""
    font = ImageFont.truetype(str(ORBITRON_FONT), size=font_size)
    tracking = font_size * track_ratio
    dot_lift = int(round(font_size * dot_lift_ratio))

    probe = Image.new("L", (4800, 1200), 0)
    pdraw = ImageDraw.Draw(probe)
    x_cur = 240.0
    y_anchor = 340.0
    anchor_x, anchor_y = 40, font_size
    base_y = int(round(y_anchor)) - anchor_y

    dot_img, stem_img, ix0, iy0, split_y = _split_orbitron_i(font, anchor_x, anchor_y)
    word = "pietri"
    for idx, ch in enumerate(word):
        if ch == "i":
            dx = int(round(x_cur)) + ix0 - anchor_x
            probe.paste(dot_img, (dx, base_y + iy0 - dot_lift), dot_img)
            probe.paste(stem_img, (dx, base_y + split_y), stem_img)
        else:
            pdraw.text((x_cur, y_anchor), ch, fill=255, font=font)
        x_cur += pdraw.textlength(ch, font=font)
        if idx < len(word) - 1:
            x_cur += tracking

    bbox = probe.getbbox()
    if bbox is None:
        raise RuntimeError("Failed to rasterize Orbitron 'pietri' logo")
    crop = probe.crop(bbox)
    cw, ch = crop.size
    return crop.resize((cw, int(round(ch * vertical_scale))), Image.Resampling.LANCZOS)


def _save_white_alpha_webp(mask: Image.Image, out: Path) -> None:
    rgba = Image.new("RGBA", mask.size, (255, 255, 255, 0))
    rgba.putalpha(mask)
    rgba.save(out, "WEBP", quality=94, method=6)
    print(f"Saved {out} ({rgba.size[0]}x{rgba.size[1]})")


def _build_web_favicon(vertical_scale: float) -> None:
    """Export 64x64 Orbitron 'p' favicon in crisp white on deep-black rounded tile."""
    p_font = ImageFont.truetype(str(ORBITRON_FONT), size=256)
    gm = Image.new("L", (512, 512), 0)
    ImageDraw.Draw(gm).text((64, 64), "p", fill=255, font=p_font)
    gb = gm.getbbox()
    if gb is None:
        raise RuntimeError("Failed to rasterize Orbitron 'p' favicon")
    p_crop = gm.crop(gb)
    p_tall = p_crop.resize(
        (p_crop.size[0], int(round(p_crop.size[1] * vertical_scale))),
        Image.Resampling.LANCZOS,
    )
    fit = min(176.0 / p_tall.size[0], 176.0 / p_tall.size[1])
    p_fit = p_tall.resize(
        (max(1, int(round(p_tall.size[0] * fit))), max(1, int(round(p_tall.size[1] * fit)))),
        Image.Resampling.LANCZOS,
    )

    tile = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    ImageDraw.Draw(tile).rounded_rectangle((0, 0, 255, 255), radius=48, fill=(11, 12, 20, 255))
    fg = Image.new("RGBA", p_fit.size, (255, 255, 255, 0))
    fg.putalpha(p_fit)
    tile.alpha_composite(fg, ((256 - p_fit.size[0]) // 2, (256 - p_fit.size[1]) // 2))

    fav = tile.resize((64, 64), Image.Resampling.LANCZOS)
    fav_out = WEB_BRAND_DIR / "favicon.png"
    fav.save(fav_out, "PNG")
    print(f"Saved {fav_out} ({fav.size[0]}x{fav.size[1]})")


def build_pietri_logo() -> None:
    """Render +33% vertical Orbitron Medium 'pietri' for both studio console and web brand."""
    if not ORBITRON_FONT.is_file():
        raise FileNotFoundError(f"Missing Orbitron Medium font: {ORBITRON_FONT}")

    vertical_scale = 1.33
    stretched = _render_orbitron_wordmask(
        font_size=360,
        track_ratio=0.20,
        dot_lift_ratio=0.12,
        vertical_scale=vertical_scale,
    )
    sw, sh = stretched.size

    # 1. Studio 3D console nameplate (768x144)
    scale = min(470.0 / sh, 2640.0 / sw)
    fitted = stretched.resize(
        (max(1, int(round(sw * scale))), max(1, int(round(sh * scale)))),
        Image.Resampling.LANCZOS,
    )
    w_hi, h_hi = 3072, 576
    mask_hi = Image.new("L", (w_hi, h_hi), 0)
    mask_hi.paste(fitted, ((w_hi - fitted.size[0]) // 2, (h_hi - fitted.size[1]) // 2))
    _save_white_alpha_webp(
        mask_hi.resize((768, 144), Image.Resampling.LANCZOS),
        OUT_DIR / "pietri_logo.webp",
    )

    # 2. Web brand wordmark (height 120 px + 6 px transparent pad) & 64x64 favicon
    WEB_BRAND_DIR.mkdir(parents=True, exist_ok=True)
    web_h = 120
    web_w = max(1, int(round(sw * (web_h / sh))))
    web_word = stretched.resize((web_w, web_h), Image.Resampling.LANCZOS)
    web_mask = Image.new("L", (web_w + 12, web_h + 12), 0)
    web_mask.paste(web_word, (6, 6))
    _save_white_alpha_webp(web_mask, WEB_BRAND_DIR / "pietri-logo.webp")

    _build_web_favicon(vertical_scale)


def draw_dashed_circle(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    r: float,
    color: tuple[int, int, int, int],
    width: int = 2,
    dash_deg: float = 8.0,
    gap_deg: float = 6.0,
) -> None:
    step = dash_deg + gap_deg
    deg = 0.0
    box = (cx - r, cy - r, cx + r, cy + r)
    while deg < 360.0:
        draw.arc(box, start=deg, end=min(deg + dash_deg, 360.0), fill=color, width=width)
        deg += step


def build_holo_left() -> None:
    """Left 9:16 panel backdrop: orbital frame for 3D ringed planet + lower gauges/curves."""
    w, h = 1080, 1920
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)

    font_micro = load_font(FONT_MONO_CANDIDATES, 22)
    font_num = load_font(FONT_MONO_CANDIDATES, 26)

    pad_x = 68
    pad_y = 88
    x0, x1 = pad_x, w - pad_x
    inner_w = x1 - x0

    # --- Upper ~54%: Crisp Orbital Reticle framing the 3D HoloVolLeft planet ---
    cx, cy = w // 2, pad_y + 468
    draw.text((x0 + 8, pad_y), "ORBITAL // SOL-UNQ", font=font_micro, fill=CYAN_MID)
    draw.line((x0, pad_y + 34, x1, pad_y + 34), fill=CYAN_FAINT, width=2)

    r_outer = 416
    draw.ellipse((cx - r_outer, cy - r_outer, cx + r_outer, cy + r_outer), outline=CYAN_DIM, width=2)
    draw_dashed_circle(draw, cx, cy, 368, CYAN_FAINT, width=2, dash_deg=7, gap_deg=6)
    draw.arc((cx - 392, cy - 392, cx + 392, cy + 392), start=-55, end=38, fill=PINK_MID, width=4)
    draw.arc((cx - 392, cy - 392, cx + 392, cy + 392), start=142, end=230, fill=LILAC_MID, width=4)

    for deg in range(0, 360, 10):
        ang = math.radians(deg)
        r_in = r_outer - (20 if deg % 30 == 0 else 9)
        draw.line(
            (cx + r_in * math.cos(ang), cy + r_in * math.sin(ang),
             cx + r_outer * math.cos(ang), cy + r_outer * math.sin(ang)),
            fill=CYAN_BRIGHT if deg % 90 == 0 else CYAN_DIM,
            width=3 if deg % 30 == 0 else 2,
        )

    # Subtle outer corner callout ticks (keep center open for 3D volumetric planet)
    draw.line((x0 + 14, cy, x0 + 62, cy), fill=CYAN_DIM, width=2)
    draw.line((x1 - 62, cy, x1 - 14, cy), fill=CYAN_DIM, width=2)
    draw.text((x0 + 12, pad_y + 68), "INC 23.4", font=font_micro, fill=LILAC_BRIGHT)
    draw.text((x1 - 132, pad_y + 68), "LOCK ON", font=font_micro, fill=PINK_BRIGHT)

    # --- Middle ~23%: 3 Circular Radial Gauges (alternating cyan / pink / lilac) + Bars ---
    mid_top = pad_y + 940
    draw.line((x0, mid_top, x1, mid_top), fill=CYAN_FAINT, width=2)
    gauges = [
        ("ORB", 0.84, CYAN_BRIGHT),
        ("CORE", 0.72, PINK_BRIGHT),
        ("SYNC", 0.91, LILAC_BRIGHT),
    ]
    g_cy = mid_top + 132
    g_xs = [x0 + 150, w // 2, x1 - 150]
    g_r = 84
    for (lbl, val, col), g_cx in zip(gauges, g_xs):
        draw.ellipse((g_cx - g_r, g_cy - g_r, g_cx + g_r, g_cy + g_r), outline=CYAN_FAINT, width=3)
        draw.ellipse((g_cx - g_r + 16, g_cy - g_r + 16, g_cx + g_r - 16, g_cy + g_r - 16), outline=CYAN_FAINT, width=2)
        draw.arc((g_cx - g_r, g_cy - g_r, g_cx + g_r, g_cy + g_r), start=-90, end=-90 + 360 * val, fill=col, width=8)
        txt = f"{int(val * 100)}%"
        tb = draw.textbbox((0, 0), txt, font=font_num)
        draw.text((g_cx - (tb[2] - tb[0]) / 2, g_cy - 18), txt, font=font_num, fill=col)
        lb = draw.textbbox((0, 0), lbl, font=font_micro)
        draw.text((g_cx - (lb[2] - lb[0]) / 2, g_cy + 14), lbl, font=font_micro, fill=CYAN_MID)

    seg_top = g_cy + 124
    seg_rows = [
        (0.86, CYAN_BRIGHT),
        (0.68, PINK_BRIGHT),
        (0.79, LILAC_BRIGHT),
    ]
    n_segs = 26
    seg_gap = 8
    seg_w = (inner_w - (n_segs - 1) * seg_gap) / n_segs
    for r_i, (ratio, col) in enumerate(seg_rows):
        sy0 = seg_top + r_i * 32
        lit_count = int(round(ratio * n_segs))
        for s_i in range(n_segs):
            sx0 = x0 + s_i * (seg_w + seg_gap)
            draw.rounded_rectangle((sx0, sy0, sx0 + seg_w, sy0 + 16), radius=4, fill=col if s_i < lit_count else CYAN_FAINT)

    # --- Lower ~23%: Dual Resonance Curves ---
    wave_top = seg_top + 122
    wave_bot = h - pad_y
    draw.line((x0, wave_top, x1, wave_top), fill=CYAN_FAINT, width=2)
    draw.text((x0 + 8, wave_top + 12), "RESONANCE // 142.8 MHZ", font=font_micro, fill=CYAN_MID)

    plot_top = wave_top + 52
    plot_bot = wave_bot - 14
    plot_mid = (plot_top + plot_bot) * 0.5
    for frac in (0.0, 0.25, 0.5, 0.75, 1.0):
        gy_line = plot_top + frac * (plot_bot - plot_top)
        draw.line((x0, gy_line, x1, gy_line), fill=CYAN_FAINT, width=1)
    for k in range(9):
        gx_line = x0 + (k / 8.0) * inner_w
        draw.line((gx_line, plot_top, gx_line, plot_bot), fill=CYAN_FAINT, width=1)

    pts_c, pts_p = [], []
    n_pts = 110
    amp = (plot_bot - plot_top) * 0.40
    for i in range(n_pts):
        t = i / (n_pts - 1)
        px = x0 + t * inner_w
        env = math.sin(math.pi * t) ** 0.55
        yc = plot_mid - env * amp * (0.62 * math.sin(t * 20.0) + 0.38 * math.cos(t * 43.0 + 0.5))
        yp = plot_mid - env * amp * (0.55 * math.cos(t * 15.0 + 1.1) + 0.30 * math.sin(t * 36.0))
        pts_c.append((px, yc))
        pts_p.append((px, yp))
    draw.line(pts_p, fill=PINK_BRIGHT, width=4, joint="curve")
    draw.line(pts_c, fill=CYAN_GLOW, width=5, joint="curve")

    final_im = im.resize((540, 960), Image.Resampling.LANCZOS)
    out = OUT_DIR / "holo_left.webp"
    final_im.save(out, "WEBP", quality=92, method=6)
    print(f"Saved {out} ({final_im.size[0]}x{final_im.size[1]})")


def build_holo_right_top() -> None:
    """Right top module (540x372, aspect 1.4545): radar reticle framing 3D wireframe globe."""
    w, h = 1080, 744
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    font_micro = load_font(FONT_MONO_CANDIDATES, 22)

    pad_x, pad_y = 60, 48
    x0, x1 = pad_x, w - pad_x
    cx, cy = w // 2, h // 2 + 12

    draw.text((x0 + 6, pad_y), "GLOBE SCAN // SEC-04", font=font_micro, fill=CYAN_MID)
    draw.text((x1 - 115, pad_y), "3D LOCK", font=font_micro, fill=PINK_BRIGHT)
    draw.line((x0, pad_y + 32, x1, pad_y + 32), fill=CYAN_FAINT, width=2)

    for r, col in ((280, CYAN_DIM), (242, CYAN_FAINT)):
        draw.ellipse((cx - r, cy - r, cx + r, cy + r), outline=col, width=2)
    draw.arc((cx - 260, cy - 260, cx + 260, cy + 260), start=-35, end=42, fill=CYAN_BRIGHT, width=5)
    draw.arc((cx - 260, cy - 260, cx + 260, cy + 260), start=145, end=220, fill=PINK_BRIGHT, width=5)

    for deg in range(0, 360, 15):
        ang = math.radians(deg)
        r_in = 264 if deg % 45 == 0 else 272
        draw.line(
            (cx + r_in * math.cos(ang), cy + r_in * math.sin(ang),
             cx + 280 * math.cos(ang), cy + 280 * math.sin(ang)),
            fill=CYAN_BRIGHT if deg % 90 == 0 else CYAN_DIM,
            width=3 if deg % 45 == 0 else 2,
        )

    draw.line((x0 + 18, cy, x0 + 96, cy), fill=CYAN_FAINT, width=2)
    draw.line((x1 - 96, cy, x1 - 18, cy), fill=CYAN_FAINT, width=2)

    final_im = im.resize((540, 372), Image.Resampling.LANCZOS)
    out = OUT_DIR / "holo_right_top.webp"
    final_im.save(out, "WEBP", quality=92, method=6)
    print(f"Saved {out} ({final_im.size[0]}x{final_im.size[1]})")


def build_holo_right_mid() -> None:
    """Right middle module (540x254, aspect 2.1239): analyzer scale grid behind 3D bars."""
    w, h = 1080, 508
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    font_micro = load_font(FONT_MONO_CANDIDATES, 22)

    pad_x, pad_y = 60, 42
    x0, x1 = pad_x, w - pad_x
    inner_w = x1 - x0

    draw.text((x0 + 6, pad_y), "SPECTRUM // CH 01-16", font=font_micro, fill=CYAN_MID)
    draw.text((x1 - 125, pad_y), "PEAK +3dB", font=font_micro, fill=LILAC_BRIGHT)
    draw.line((x0, pad_y + 32, x1, pad_y + 32), fill=CYAN_FAINT, width=2)

    g_top = pad_y + 62
    g_bot = h - pad_y - 26
    for frac in (0.0, 0.33, 0.66, 1.0):
        gy = g_top + frac * (g_bot - g_top)
        draw.line((x0, gy, x1, gy), fill=CYAN_FAINT, width=2 if frac == 1.0 else 1)
    for k in range(17):
        gx = x0 + (k / 16.0) * inner_w
        draw.line((gx, g_top, gx, g_bot), fill=CYAN_FAINT, width=1)

    # Subtle bottom channel ticks alternating cyan / pink / lilac
    cols = (CYAN_BRIGHT, PINK_BRIGHT, LILAC_BRIGHT)
    tick_y = g_bot + 10
    for k in range(16):
        tx0 = x0 + k * (inner_w / 16.0) + 6
        tx1 = x0 + (k + 1) * (inner_w / 16.0) - 6
        draw.rectangle((tx0, tick_y, tx1, tick_y + 8), fill=cols[k % 3])

    final_im = im.resize((540, 254), Image.Resampling.LANCZOS)
    out = OUT_DIR / "holo_right_mid.webp"
    final_im.save(out, "WEBP", quality=92, method=6)
    print(f"Saved {out} ({final_im.size[0]}x{final_im.size[1]})")


def build_holo_right_bot() -> None:
    """Right bottom module (540x254, aspect 2.1239): oscilloscope grid behind 3D dual waves."""
    w, h = 1080, 508
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    font_micro = load_font(FONT_MONO_CANDIDATES, 22)

    pad_x, pad_y = 60, 42
    x0, x1 = pad_x, w - pad_x
    inner_w = x1 - x0

    draw.text((x0 + 6, pad_y), "WAVEFORM // LIVE", font=font_micro, fill=CYAN_MID)
    draw.text((x1 - 115, pad_y), "DUAL CH", font=font_micro, fill=PINK_BRIGHT)
    draw.line((x0, pad_y + 32, x1, pad_y + 32), fill=CYAN_FAINT, width=2)

    g_top = pad_y + 56
    g_bot = h - pad_y - 34
    for frac in (0.0, 0.25, 0.5, 0.75, 1.0):
        gy = g_top + frac * (g_bot - g_top)
        draw.line((x0, gy, x1, gy), fill=CYAN_DIM if frac == 0.5 else CYAN_FAINT, width=1)
    for k in range(11):
        gx = x0 + (k / 10.0) * inner_w
        draw.line((gx, g_top, gx, g_bot), fill=CYAN_FAINT, width=1)

    act_y = g_bot + 14
    cols = (CYAN_BRIGHT, PINK_BRIGHT, LILAC_BRIGHT)
    for k in range(28):
        ax0 = x0 + k * (inner_w / 28.0)
        ax1 = ax0 + (inner_w / 28.0) - 7
        active = (k * 5 + 2) % 4 != 0
        draw.rectangle((ax0, act_y, ax1, act_y + 10), fill=cols[k % 3] if active else CYAN_FAINT)

    final_im = im.resize((540, 254), Image.Resampling.LANCZOS)
    out = OUT_DIR / "holo_right_bot.webp"
    final_im.save(out, "WEBP", quality=92, method=6)
    print(f"Saved {out} ({final_im.size[0]}x{final_im.size[1]})")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    build_center_screen()
    build_pietri_logo()
    build_holo_left()
    build_holo_right_top()
    build_holo_right_mid()
    build_holo_right_bot()


if __name__ == "__main__":
    main()
