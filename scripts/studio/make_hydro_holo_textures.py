"""Generate 4 transparent RGBA holographic telemetry panels for the angled hydroponic console.

Run with the ComfyUI venv Python (Pillow):
    /home/marcos/lab/comfyui/.venv/bin/python scripts/studio/make_hydro_holo_textures.py

Outputs under studio/assets/hydroponics/:
    holo_water.webp
    holo_nutrients.webp
    holo_climate.webp
    holo_system.webp
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


REPO_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "studio" / "assets" / "hydroponics"
ORBITRON_FONT = Path(__file__).resolve().parent / "fonts" / "Orbitron-Medium.ttf"

FONT_MONO_CANDIDATES = [
    "/usr/share/fonts/truetype/liberation/LiberationMono-Bold.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationMono-Regular.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
]

CYAN_GLOW = (158, 251, 255, 255)
CYAN_BRIGHT = (127, 248, 255, 245)
CYAN_MID = (90, 218, 248, 195)
CYAN_DIM = (75, 188, 232, 115)
CYAN_FAINT = (70, 175, 220, 56)
PINK_BRIGHT = (255, 111, 176, 245)
PINK_MID = (255, 111, 176, 175)
LILAC_BRIGHT = (200, 156, 255, 245)
LILAC_MID = (200, 156, 255, 175)
GOLD_BRIGHT = (255, 216, 138, 245)

TARGET_W, TARGET_H = 768, 686
HI_W, HI_H = TARGET_W * 2, TARGET_H * 2  # 1536 x 1372


def load_font(candidates: list[str], size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for path in candidates:
        if Path(path).is_file():
            return ImageFont.truetype(path, size=size)
    return ImageFont.load_default()


def load_title_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    if ORBITRON_FONT.is_file():
        return ImageFont.truetype(str(ORBITRON_FONT), size=size)
    return load_font(FONT_MONO_CANDIDATES, size)


def new_canvas() -> tuple[
    Image.Image,
    ImageDraw.ImageDraw,
    ImageFont.FreeTypeFont | ImageFont.ImageFont,
    ImageFont.FreeTypeFont | ImageFont.ImageFont,
    ImageFont.FreeTypeFont | ImageFont.ImageFont,
    ImageFont.FreeTypeFont | ImageFont.ImageFont,
]:
    im = Image.new("RGBA", (HI_W, HI_H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(im)
    f_title = load_title_font(44)
    f_big = load_font(FONT_MONO_CANDIDATES, 52)
    f_med = load_font(FONT_MONO_CANDIDATES, 34)
    f_small = load_font(FONT_MONO_CANDIDATES, 28)
    return im, draw, f_title, f_big, f_med, f_small


def draw_header(
    draw: ImageDraw.ImageDraw,
    title: str,
    tag: str,
    tag_col: tuple[int, int, int, int],
    f_title: ImageFont.FreeTypeFont | ImageFont.ImageFont,
    f_small: ImageFont.FreeTypeFont | ImageFont.ImageFont,
) -> tuple[int, int, int, int]:
    pad_x, pad_y = 86, 84
    x0, x1 = pad_x, HI_W - pad_x
    draw.text((x0, pad_y), title, font=f_title, fill=CYAN_GLOW)
    tb = draw.textbbox((0, 0), tag, font=f_small)
    draw.text((x1 - (tb[2] - tb[0]), pad_y + 12), tag, font=f_small, fill=tag_col)
    draw.line((x0, pad_y + 68, x1, pad_y + 68), fill=CYAN_DIM, width=3)
    return x0, pad_y + 92, x1, HI_H - 84


def draw_dashed_circle(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    r: float,
    color: tuple[int, int, int, int],
    width: int = 3,
    dash_deg: float = 10.0,
    gap_deg: float = 8.0,
) -> None:
    step = dash_deg + gap_deg
    deg = 0.0
    box = (cx - r, cy - r, cx + r, cy + r)
    while deg < 360.0:
        draw.arc(box, start=deg, end=min(deg + dash_deg, 360.0), fill=color, width=width)
        deg += step


def save_panel(im: Image.Image, filename: str) -> None:
    final_im = im.resize((TARGET_W, TARGET_H), Image.Resampling.LANCZOS)
    out = OUT_DIR / filename
    final_im.save(out, "WEBP", quality=94, method=6)
    print(f"Saved {out} ({final_im.size[0]}x{final_im.size[1]})")


def _draw_fish_silhouette(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    length: float,
    height: float,
    flip_x: bool,
    outline_col: tuple[int, int, int, int],
    fill_col: tuple[int, int, int, int],
    stripe_col: tuple[int, int, int, int],
) -> None:
    """Draw a sleek glowing holographic koi/fish silhouette with dorsal/pectoral fins & koi stripes."""
    s = -1.0 if flip_x else 1.0  # +1 faces right, -1 faces left
    pts_top: list[tuple[float, float]] = []
    pts_bot: list[tuple[float, float]] = []
    n = 18
    for i in range(n + 1):
        t = i / n  # 0=nose, 1=tail peduncle
        lx = (0.42 - t * 0.78) * length * s
        if t < 0.30:
            env = math.sin((t / 0.30) * math.pi * 0.5) ** 0.72
        else:
            u = (t - 0.30) / 0.70
            env = (math.cos(u * math.pi * 0.43) ** 1.15) * 0.88 + 0.14
        hy = height * 0.5 * env
        pts_top.append((cx + lx, cy - hy))
        pts_bot.append((cx + lx, cy + hy))

    # Forked tail fin
    tail = [
        (cx - 0.36 * length * s, cy - 0.14 * height),
        (cx - 0.62 * length * s, cy - 0.54 * height),
        (cx - 0.49 * length * s, cy),
        (cx - 0.62 * length * s, cy + 0.52 * height),
        (cx - 0.36 * length * s, cy + 0.14 * height),
    ]
    draw.polygon(tail, fill=fill_col, outline=outline_col)
    draw.line(tail + [tail[0]], fill=outline_col, width=4)

    # Dorsal & pectoral fins
    dorsal = [
        (cx + 0.10 * length * s, cy - 0.42 * height),
        (cx - 0.04 * length * s, cy - 0.82 * height),
        (cx - 0.18 * length * s, cy - 0.66 * height),
        (cx - 0.14 * length * s, cy - 0.32 * height),
    ]
    draw.polygon(dorsal, fill=fill_col, outline=outline_col)
    draw.line(dorsal + [dorsal[0]], fill=outline_col, width=3)

    pectoral = [
        (cx + 0.14 * length * s, cy + 0.14 * height),
        (cx + 0.02 * length * s, cy + 0.62 * height),
        (cx - 0.10 * length * s, cy + 0.48 * height),
        (cx + 0.02 * length * s, cy + 0.18 * height),
    ]
    draw.polygon(pectoral, fill=fill_col, outline=outline_col)

    # Main body
    body = pts_top + list(reversed(pts_bot))
    draw.polygon(body, fill=fill_col, outline=outline_col)
    draw.line(body + [body[0]], fill=outline_col, width=5)

    # Koi bands & eye
    for band_t in (0.28, 0.54):
        bx = cx + (0.42 - band_t * 0.78) * length * s
        draw.line((bx, cy - 0.36 * height, bx - 0.05 * length * s, cy + 0.32 * height), fill=stripe_col, width=10)
    ex = cx + 0.28 * length * s
    ey = cy - 0.10 * height
    er = max(6.0, height * 0.085)
    draw.ellipse((ex - er, ey - er, ex + er, ey + er), fill=outline_col)


def build_holo_water() -> None:
    """PECERA // BIO-TRACK: prominent swimming fish silhouettes, biometric reticles, O2/pH/temp."""
    im, draw, f_title, f_big, f_med, f_small = new_canvas()
    x0, y0, x1, y1 = draw_header(draw, "PECERA // BIO", "14 FISH OK", CYAN_BRIGHT, f_title, f_small)
    inner_w = x1 - x0

    # Upper fish sonar / biometric tracking tank viewport
    vp_y0, vp_y1 = y0 + 8, y0 + 720
    draw.rounded_rectangle((x0, vp_y0, x1, vp_y1), radius=18, outline=CYAN_DIM, width=3)
    for frac in (0.25, 0.50, 0.75):
        gy = vp_y0 + frac * (vp_y1 - vp_y0)
        draw.line((x0 + 18, gy, x1 - 18, gy), fill=CYAN_FAINT, width=2)
    for k in range(1, 6):
        gx = x0 + (k / 6.0) * inner_w
        draw.line((gx, vp_y0 + 16, gx, vp_y1 - 16), fill=CYAN_FAINT, width=2)

    # Swim path arcs
    draw.arc((x0 + 90, vp_y0 + 120, x1 - 120, vp_y1 - 60), start=190, end=345, fill=CYAN_DIM, width=3)
    draw.arc((x0 + 200, vp_y0 + 170, x1 - 80, vp_y1 - 20), start=15, end=165, fill=PINK_MID, width=3)

    # 3 crisp glowing fish silhouettes (2 large koi + 1 smaller companion)
    f1_cx, f1_cy = x0 + inner_w * 0.36, vp_y0 + 250
    _draw_fish_silhouette(draw, f1_cx, f1_cy, 410, 145, False, CYAN_GLOW, (80, 230, 255, 72), PINK_BRIGHT)
    # Target reticle around primary koi
    rc_r = 128
    draw_dashed_circle(draw, f1_cx + 30, f1_cy, rc_r, CYAN_BRIGHT, width=3, dash_deg=18, gap_deg=12)
    draw.text((f1_cx - 115, f1_cy - 164), "KOI-01 // 23.4C", font=f_small, fill=CYAN_BRIGHT)

    f2_cx, f2_cy = x0 + inner_w * 0.72, vp_y0 + 485
    _draw_fish_silhouette(draw, f2_cx, f2_cy, 330, 118, True, PINK_BRIGHT, (255, 111, 176, 68), CYAN_GLOW)
    draw_dashed_circle(draw, f2_cx - 20, f2_cy, 96, PINK_MID, width=2, dash_deg=14, gap_deg=12)

    f3_cx, f3_cy = x0 + inner_w * 0.24, vp_y0 + 545
    _draw_fish_silhouette(draw, f3_cx, f3_cy, 210, 76, False, LILAC_BRIGHT, (200, 156, 255, 70), CYAN_BRIGHT)

    draw.text((x0 + 24, vp_y0 + 18), "SONAR TRACKING // 258 CM PANORAMIC", font=f_small, fill=CYAN_MID)
    draw.text((x1 - 220, vp_y1 - 46), "FEED: 04H", font=f_small, fill=LILAC_BRIGHT)

    # Lower 3 water/biometric cards
    cards_y0 = vp_y1 + 28
    cards_y1 = y1 - 16
    cw = (inner_w - 40) / 3
    stats = [
        ("O2 SAT", "98%", CYAN_GLOW),
        ("PH LEVEL", "6.8", PINK_BRIGHT),
        ("TEMP H2O", "23.4 C", LILAC_BRIGHT),
    ]
    for i, (lbl, val, col) in enumerate(stats):
        bx0 = x0 + i * (cw + 20)
        draw.rounded_rectangle((bx0, cards_y0, bx0 + cw, cards_y1), radius=14, outline=CYAN_DIM, width=3)
        draw.text((bx0 + 26, cards_y0 + 22), lbl, font=f_small, fill=CYAN_MID)
        draw.text((bx0 + 26, cards_y0 + 72), val, font=f_big, fill=col)

    save_panel(im, "holo_water.webp")


def build_holo_nutrients() -> None:
    """NUTRIENT DOSING: N/P/K/Ca/Mg/Fe vertical bar chart, EC 1.6 mS, dosing valve telemetry."""
    im, draw, f_title, f_big, f_med, f_small = new_canvas()
    x0, y0, x1, y1 = draw_header(draw, "NUTRIENTS", "EC 1.6 mS", PINK_BRIGHT, f_title, f_small)
    inner_w = x1 - x0

    # Top telemetry summary strip
    box_h = 136
    cols_top = [
        ("EC TARGET", "1.6 mS", CYAN_GLOW),
        ("TDS", "820 PPM", LILAC_BRIGHT),
        ("DOSING", "AUTO", PINK_BRIGHT),
    ]
    bw = (inner_w - 40) / 3
    for i, (lbl, val, col) in enumerate(cols_top):
        bx0 = x0 + i * (bw + 20)
        draw.rounded_rectangle((bx0, y0, bx0 + bw, y0 + box_h), radius=12, outline=CYAN_DIM, width=3)
        draw.text((bx0 + 22, y0 + 16), lbl, font=f_small, fill=CYAN_MID)
        draw.text((bx0 + 22, y0 + 58), val, font=f_med, fill=col)

    # Vertical bar chart for N, P, K, Ca, Mg, Fe
    g_top = y0 + 186
    g_bot = y1 - 150
    for frac in (0.0, 0.25, 0.5, 0.75, 1.0):
        gy = g_top + frac * (g_bot - g_top)
        draw.line((x0, gy, x1, gy), fill=CYAN_FAINT, width=2)

    elements = [
        ("N", 0.86, CYAN_BRIGHT),
        ("P", 0.68, PINK_BRIGHT),
        ("K", 0.91, LILAC_BRIGHT),
        ("Ca", 0.78, CYAN_BRIGHT),
        ("Mg", 0.62, GOLD_BRIGHT),
        ("Fe", 0.74, PINK_BRIGHT),
    ]
    n_el = len(elements)
    slot_w = inner_w / n_el
    bar_w = slot_w * 0.54
    for i, (sym, ratio, col) in enumerate(elements):
        cx = x0 + (i + 0.5) * slot_w
        bx0 = cx - bar_w * 0.5
        bx1 = cx + bar_w * 0.5
        n_segs = 12
        seg_gap = 10
        seg_h = ((g_bot - g_top) - (n_segs - 1) * seg_gap) / n_segs
        lit = int(round(ratio * n_segs))
        for s in range(n_segs):
            sy1 = g_bot - s * (seg_h + seg_gap)
            sy0 = sy1 - seg_h
            draw.rounded_rectangle((bx0, sy0, bx1, sy1), radius=5, fill=col if s < lit else CYAN_FAINT)
        lb = draw.textbbox((0, 0), sym, font=f_med)
        draw.text((cx - (lb[2] - lb[0]) / 2, g_bot + 16), sym, font=f_med, fill=col)

    # Bottom valve status row
    vy0 = y1 - 68
    draw.line((x0, vy0 - 16, x1, vy0 - 16), fill=CYAN_DIM, width=2)
    draw.text((x0, vy0), "VALVE A: OPEN   VALVE B: SYNC", font=f_small, fill=CYAN_BRIGHT)
    tb = draw.textbbox((0, 0), "RESERVE 88%", font=f_small)
    draw.text((x1 - (tb[2] - tb[0]), vy0), "RESERVE 88%", font=f_small, fill=LILAC_BRIGHT)

    save_panel(im, "holo_nutrients.webp")


def _draw_botanical_leaf(
    draw: ImageDraw.ImageDraw,
    base_x: float,
    base_y: float,
    length: float,
    width: float,
    angle_deg: float,
    outline_col: tuple[int, int, int, int],
    fill_col: tuple[int, int, int, int],
    vein_col: tuple[int, int, int, int],
) -> None:
    """Draw a crisp glowing holographic botanical leaf with midrib and lateral veins."""
    ang = math.radians(angle_deg)
    ca, sa = math.cos(ang), math.sin(ang)

    def to_pt(along: float, side: float) -> tuple[float, float]:
        # angle=0 points straight UP (-Y); positive angle tilts right (+X)
        px = base_x + along * sa + side * ca
        py = base_y - along * ca + side * sa
        return (px, py)

    left_pts, right_pts = [], []
    n = 16
    for i in range(n + 1):
        t = i / n
        along = length * t
        half_w = width * 0.5 * (math.sin(math.pi * t) ** 0.85) * (1.12 - 0.28 * t)
        left_pts.append(to_pt(along, -half_w))
        right_pts.append(to_pt(along, half_w))

    poly = left_pts + list(reversed(right_pts))
    draw.polygon(poly, fill=fill_col, outline=outline_col)
    draw.line(poly + [poly[0]], fill=outline_col, width=5)

    # Stem + central midrib
    draw.line((to_pt(-length * 0.14, 0.0), to_pt(length * 0.94, 0.0)), fill=vein_col, width=5)
    # Lateral veins (strictly inside leaf boundary)
    for frac in (0.24, 0.42, 0.60, 0.74):
        w_at = width * 0.29 * (math.sin(math.pi * min(0.95, frac + 0.12)) ** 0.85) * (1.12 - 0.28 * (frac + 0.12))
        draw.line((to_pt(length * frac, 0.0), to_pt(length * (frac + 0.12), -w_at)), fill=vein_col, width=3)
        draw.line((to_pt(length * frac, 0.0), to_pt(length * (frac + 0.12), w_at)), fill=vein_col, width=3)


def build_holo_climate() -> None:
    """FLORA // LEAF SCAN: prominent botanical leaf & sprout silhouettes, chlorophyll & 4-bed vitality."""
    im, draw, f_title, f_big, f_med, f_small = new_canvas()
    x0, y0, x1, y1 = draw_header(draw, "FLORA // LEAF", "CHLORO 96%", LILAC_BRIGHT, f_title, f_small)
    inner_w = x1 - x0

    # Left-top botanical leaf scan reticle (large unmistakable central leaf + twin sprout leaves)
    cx, cy = x0 + 340, y0 + 325
    draw_dashed_circle(draw, cx, cy, 275, CYAN_DIM, width=3, dash_deg=12, gap_deg=8)
    draw.arc((cx - 295, cy - 295, cx + 295, cy + 295), start=-45, end=65, fill=PINK_BRIGHT, width=6)
    draw.arc((cx - 295, cy - 295, cx + 295, cy + 295), start=135, end=245, fill=CYAN_GLOW, width=6)

    stem_y = y0 + 525
    _draw_botanical_leaf(draw, cx, stem_y, 390, 210, -4.0, CYAN_GLOW, (95, 245, 210, 74), CYAN_BRIGHT)
    _draw_botanical_leaf(draw, cx - 10, stem_y - 25, 265, 145, -42.0, PINK_BRIGHT, (255, 111, 176, 62), PINK_BRIGHT)
    _draw_botanical_leaf(draw, cx + 10, stem_y - 35, 255, 140, 38.0, LILAC_BRIGHT, (200, 156, 255, 64), LILAC_BRIGHT)

    # Right-top 4-tier bed vitality + PPFD/RH cards
    rx0 = x0 + 685
    bed_stats = [
        ("CHLORO", "96%", CYAN_GLOW),
        ("HUMIDITY", "64% RH", LILAC_BRIGHT),
        ("PPFD LED", "420 UM", PINK_BRIGHT),
    ]
    for idx, (lbl, val, col) in enumerate(bed_stats):
        my0 = y0 + 18 + idx * 195
        draw.rounded_rectangle((rx0, my0, x1, my0 + 172), radius=14, outline=CYAN_DIM, width=3)
        draw.text((rx0 + 26, my0 + 22), lbl, font=f_small, fill=CYAN_MID)
        draw.text((rx0 + 26, my0 + 74), val, font=f_big, fill=col)

    # Lower 4-shelf foliage vitality bars
    bar_top = y0 + 645
    draw.line((x0, bar_top - 22, x1, bar_top - 22), fill=CYAN_DIM, width=2)
    shelves = [
        ("L4 CANOPY", 0.94, LILAC_BRIGHT),
        ("L3 LETTUCE", 0.89, CYAN_BRIGHT),
        ("L2 TOM/CHIL", 0.92, PINK_BRIGHT),
        ("L1 STRAW/AR", 0.86, CYAN_GLOW),
    ]
    for idx, (lbl, ratio, col) in enumerate(shelves):
        sy = bar_top + idx * 78
        draw.text((x0, sy + 6), lbl, font=f_small, fill=CYAN_MID)
        pct = f"{int(ratio * 100)}%"
        pb = draw.textbbox((0, 0), pct, font=f_small)
        draw.text((x1 - (pb[2] - pb[0]), sy + 6), pct, font=f_small, fill=col)

        bx0, bx1 = x0 + 295, x1 - 105
        bw = bx1 - bx0
        n_segs = 18
        gap = 8
        sw = (bw - (n_segs - 1) * gap) / n_segs
        lit = int(round(ratio * n_segs))
        for k in range(n_segs):
            kx0 = bx0 + k * (sw + gap)
            draw.rounded_rectangle((kx0, sy + 8, kx0 + sw, sy + 38), radius=4, fill=col if k < lit else CYAN_FAINT)

    save_panel(im, "holo_climate.webp")


def build_holo_system() -> None:
    """BIO-FILTER: schematic aquaponic loop (TANK -> FILTER -> BEDS), pump RPM dial, filter health 94%."""
    im, draw, f_title, f_big, f_med, f_small = new_canvas()
    x0, y0, x1, y1 = draw_header(draw, "BIO-FILTER", "HEALTH 94%", CYAN_BRIGHT, f_title, f_small)
    inner_w = x1 - x0

    # Upper schematic loop boxes: TANK -> BIO-FILTER -> BEDS
    box_y0, box_y1 = y0 + 26, y0 + 206
    bw = 360
    boxes = [
        (x0, "PECERA", "258 CM", CYAN_BRIGHT),
        ((x0 + x1 - bw) * 0.5, "FILTER", "94% OK", LILAC_BRIGHT),
        (x1 - bw, "4 BEDS", "ACTIVE", PINK_BRIGHT),
    ]
    for bx0, title, sub, col in boxes:
        draw.rounded_rectangle((bx0, box_y0, bx0 + bw, box_y1), radius=14, outline=col, width=4)
        tb = draw.textbbox((0, 0), title, font=f_med)
        draw.text((bx0 + (bw - (tb[2] - tb[0])) * 0.5, box_y0 + 34), title, font=f_med, fill=col)
        sb = draw.textbbox((0, 0), sub, font=f_small)
        draw.text((bx0 + (bw - (sb[2] - sb[0])) * 0.5, box_y0 + 102), sub, font=f_small, fill=CYAN_MID)

    # Arrows connecting boxes
    cy_mid = (box_y0 + box_y1) * 0.5
    for idx in range(2):
        ax0 = boxes[idx][0] + bw + 14
        ax1 = boxes[idx + 1][0] - 14
        draw.line((ax0, cy_mid, ax1, cy_mid), fill=CYAN_GLOW, width=5)
        draw.polygon([(ax1, cy_mid), (ax1 - 20, cy_mid - 12), (ax1 - 20, cy_mid + 12)], fill=CYAN_GLOW)

    # Return loop line underneath
    ret_y = box_y1 + 52
    c_left = boxes[0][0] + bw * 0.5
    c_right = boxes[2][0] + bw * 0.5
    draw.line((c_right, box_y1 + 6, c_right, ret_y, c_left, ret_y, c_left, box_y1 + 6), fill=PINK_MID, width=4)
    draw.polygon([(c_left, box_y1 + 6), (c_left - 12, box_y1 + 26), (c_left + 12, box_y1 + 26)], fill=PINK_BRIGHT)
    rb = draw.textbbox((0, 0), "NITRIFIED RETURN", font=f_small)
    draw.text(((x0 + x1 - (rb[2] - rb[0])) * 0.5, ret_y - 38), "NITRIFIED RETURN", font=f_small, fill=PINK_BRIGHT)

    # Bottom left: Pump RPM dial; Bottom right: Filter health + pressure gauges
    dial_cx, dial_cy = x0 + 275, y1 - 245
    dial_r = 205
    draw.ellipse((dial_cx - dial_r, dial_cy - dial_r, dial_cx + dial_r, dial_cy + dial_r), outline=CYAN_FAINT, width=4)
    draw.arc((dial_cx - dial_r, dial_cy - dial_r, dial_cx + dial_r, dial_cy + dial_r), start=135, end=375, fill=CYAN_DIM, width=6)
    draw.arc((dial_cx - dial_r, dial_cy - dial_r, dial_cx + dial_r, dial_cy + dial_r), start=135, end=330, fill=CYAN_GLOW, width=16)
    draw_dashed_circle(draw, dial_cx, dial_cy, 154, LILAC_MID, width=3, dash_deg=12, gap_deg=8)

    rpm_txt = "1840"
    rtb = draw.textbbox((0, 0), rpm_txt, font=f_big)
    draw.text((dial_cx - (rtb[2] - rtb[0]) * 0.5, dial_cy - 44), rpm_txt, font=f_big, fill=CYAN_GLOW)
    ulb = draw.textbbox((0, 0), "PUMP RPM", font=f_small)
    draw.text((dial_cx - (ulb[2] - ulb[0]) * 0.5, dial_cy + 24), "PUMP RPM", font=f_small, fill=LILAC_BRIGHT)

    rx0 = x0 + 570
    sys_bars = [
        ("BIO MEDIA", 0.94, CYAN_BRIGHT, "94%"),
        ("UV STERIL", 0.88, LILAC_BRIGHT, "88%"),
        ("PRESSURE", 0.72, PINK_BRIGHT, "1.2 BAR"),
    ]
    for idx, (lbl, ratio, col, vtxt) in enumerate(sys_bars):
        sy = y1 - 430 + idx * 145
        draw.text((rx0, sy), lbl, font=f_small, fill=CYAN_MID)
        vb = draw.textbbox((0, 0), vtxt, font=f_small)
        draw.text((x1 - (vb[2] - vb[0]), sy), vtxt, font=f_small, fill=col)
        bw_sub = x1 - rx0
        n_s = 16
        gap = 8
        sw = (bw_sub - (n_s - 1) * gap) / n_s
        lit = int(round(ratio * n_s))
        for k in range(n_s):
            kx0 = rx0 + k * (sw + gap)
            draw.rounded_rectangle((kx0, sy + 44, kx0 + sw, sy + 78), radius=4, fill=col if k < lit else CYAN_FAINT)

    save_panel(im, "holo_system.webp")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    build_holo_water()
    build_holo_nutrients()
    build_holo_climate()
    build_holo_system()


if __name__ == "__main__":
    main()
