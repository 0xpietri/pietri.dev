"""Cuts marcos's Gemini pictures for the ship (project files mundo/nave/PROMPTS_NAVE.md).

Usage: python3 scripts/ship/cut_assets.py <gemini folder> public/ship

The folder holds his pictures as he sent them (2026-11-30):
- texturas.jpg: the four tiles in a 2 x 2 sheet (wall, ceiling with its light, floor, metal),
  cut along the dark gaps between them into wall/ceiling/floor/metal.webp;
- frentes.jpg: the furniture fronts on magenta; the drawers of the desk, the bedside table,
  the kitchen and the bed's side are cut, the magenta made transparent, and stacked into
  fronts.webp; their boxes in it are printed as shares (left, top, right, bottom) for
  data/ship.json `fronts`;
- ventana-marco-fina.jpg: the thinner window frame (marcos, 2026-11-30: "las ventanas mas altas
  y con el marco mas fino"), on white: the white made transparent, cropped, written as
  window.webp, and the glass's box in it printed as shares for `window_frame.glass`;
- portal-remolino.jpg: the portal's swirl, written as swirl.webp;
- biblioteca.jpg: the wall shelf with its things (marcos, 2026-11-30), cut as shelf.webp and
  hung flat on the right wall; the cupboard under it (its picture stops short of the floor, so
  it is stretched to the box) joins fronts.webp as `cabinet`;
- piezas-2.jpg: more pieces on dark violet (2026-11-30): the monitors seen straight on, the
  office chair from behind, thermos, mate and yerba tin, the ficus, the tap and the kettle;
- interruptor.png: the switch panel drawn flat (2026-11-30), keyed and weathered by
  `weathered` so it sits with the painted pieces;
- piezas.jpg: the loose pieces on magenta (keyboard, plant, lamp), each cut, keyed and written as its own picture for `props`. The magenta
  reached from outside goes, and so does pure magenta anywhere (the gaps between cables); the
  lamp's pink glass, closed in by its outline, stays.
"""

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

TILE = 512
FRONT_WIDTH = 512

# The furniture fronts: their picture and box in it (pixels of the original).
FRONTS = {
    "desk-drawers": ("frentes.jpg", (524, 398, 723, 694)),
    "nightstand": ("frentes.jpg", (808, 414, 1067, 677)),
    "kitchen": ("frentes.jpg", (61, 1128, 849, 1491)),
    "bed-side": ("frentes.jpg", (67, 2071, 956, 2225)),
    "cabinet": ("biblioteca.jpg", (70, 1960, 1722, 2400)),
}

# Pieces drawn turned the wrong way for where they stand (none now: the keyboard's mirror was
# undone so the mouse stays on the right, marcos 2026-11-30).
MIRRORED: set[str] = set()

# The second pieces sheet, on dark violet (piezas-2.jpg, 1536 x 2752): its box per piece, and
# how close to the background a colour may be to count as background (the black tap is close).
PIECES_DARK = {
    "thermos": ((150, 138, 485, 875), 18),
    "mate": ((612, 276, 958, 800), 18),
    "yerbero": ((1092, 268, 1412, 812), 18),
    "monitors": ((130, 915, 1425, 1466), 18),
    "chair": ((474, 1440, 1066, 2160), 18),
    "ficus": ((1028, 1680, 1530, 2712), 18),
    "faucet": ((150, 2060, 598, 2645), 12),
    "kettle": ((600, 2180, 1032, 2710), 18),
}
DARK_BG = np.array([33, 24, 45])

# The wall shelf in biblioteca.jpg (pixels of the 1792 x 2400 original).
SHELF = (140, 110, 1648, 1468)


# The loose pieces' boxes in piezas.jpg (pixels of the 1696 x 2528 original).
PIECES = {
    "keyboard": (657, 470, 1142, 628),
    "plant": (712, 1060, 1036, 1512),
    "lamp": (1262, 1128, 1515, 1548),
}


def magenta(rgb: np.ndarray) -> np.ndarray:
    r, g, b = rgb[..., 0].astype(int), rgb[..., 1].astype(int), rgb[..., 2].astype(int)
    return (r > 170) & (g < 110) & (b > 170) & (r - g > 90)


def keyed(img: Image.Image) -> Image.Image:
    """The picture with its flat magenta made transparent."""
    rgb = np.asarray(img.convert("RGB"))
    alpha = np.where(magenta(rgb), 0, 255).astype(np.uint8)
    return Image.fromarray(np.dstack([rgb, alpha]), "RGBA")


def piece(rgb: np.ndarray, box: tuple[int, int, int, int]) -> Image.Image:
    """One loose piece: the magenta round it (and pure magenta inside) transparent, cropped."""
    c = rgb[box[1] : box[3], box[0] : box[2]].astype(int)
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    bg = (r > 150) & (b > 150) & (g < np.minimum(r, b) - 60)
    pure = (r > 190) & (b > 190) & (g < 90)
    m = Image.new("L", (c.shape[1] + 2, c.shape[0] + 2), 255)
    m.paste(Image.fromarray(np.where(bg, 255, 0).astype(np.uint8)), (1, 1))
    ImageDraw.floodfill(m, (0, 0), 128)
    gone = (np.asarray(m)[1:-1, 1:-1] == 128) | pure
    alpha = np.where(gone, 0, 255).astype(np.uint8)
    img = Image.fromarray(np.dstack([c.astype(np.uint8), alpha]), "RGBA")
    return img.crop(img.getbbox())


def dark_piece(a: np.ndarray, box: tuple[int, int, int, int], tol: int) -> Image.Image:
    """A piece on the dark sheet: the background reached from outside goes, and so do wide flat
    patches of it inside (the holes of handles); then only the piece joined to the box's middle
    is kept (dilated, so the ficus's loose leaves stay with it)."""
    c = a[box[1] : box[3], box[0] : box[2]].astype(int)
    d = np.abs(c - DARK_BG).sum(axis=2)
    m = Image.new("L", (c.shape[1] + 2, c.shape[0] + 2), 255)
    m.paste(Image.fromarray(np.where(d < tol, 255, 0).astype(np.uint8)), (1, 1))
    ImageDraw.floodfill(m, (0, 0), 128)
    gone = np.asarray(m)[1:-1, 1:-1] == 128
    flat = Image.fromarray(np.where((d < 9) & ~gone, 255, 0).astype(np.uint8)).copy()
    h, w = d.shape
    for y in range(0, h, 6):
        for x in range(0, w, 6):
            if flat.getpixel((x, y)) == 255:
                ImageDraw.floodfill(flat, (x, y), 100)
                region = np.asarray(flat) == 100
                if region.sum() > 250:
                    gone |= region
                flat = Image.fromarray(
                    np.where(region, 50, np.asarray(flat)).astype(np.uint8)
                ).copy()
    alpha = np.where(gone, 0, 255).astype(np.uint8)
    big = Image.fromarray(alpha).filter(ImageFilter.MaxFilter(15))
    big = big.point(lambda v: 255 if v > 0 else 0).copy()
    ys, xs = np.where(np.asarray(big) > 0)
    i = int(np.argmin((ys - h // 2) ** 2 + (xs - w // 2) ** 2))
    ImageDraw.floodfill(big, (int(xs[i]), int(ys[i])), 128)
    alpha = np.where(np.asarray(big) == 128, alpha, 0).astype(np.uint8)
    img = Image.fromarray(np.dstack([c.astype(np.uint8), alpha]), "RGBA")
    return img.crop(img.getbbox())


def pieces(sheet: Path, out: Path) -> dict[str, list[int]]:
    rgb = np.asarray(Image.open(sheet).convert("RGB"))
    sizes: dict[str, list[int]] = {}
    for name, box in PIECES.items():
        p = piece(rgb, box)
        if p.width > 512:
            p = p.resize((512, round(p.height * 512 / p.width)), Image.LANCZOS)
        if name in MIRRORED:
            p = p.transpose(Image.FLIP_LEFT_RIGHT)
        p.save(out / f"{name}.webp", quality=92)
        sizes[name] = list(p.size)
    panel = keyed(Image.open(sheet.parent / "interruptor.png"))
    # Mirrored to lean the other way on its wall (marcos, 2026-11-30: "espeja el interruptor").
    panel = weathered(panel.crop(panel.getbbox())).transpose(Image.FLIP_LEFT_RIGHT)
    panel = panel.resize((384, round(panel.height * 384 / panel.width)), Image.LANCZOS)
    panel.save(out / "panel.webp", quality=92)
    sizes["panel"] = list(panel.size)
    dark = np.asarray(Image.open(sheet.parent / "piezas-2.jpg").convert("RGB"))
    for name, (box, tol) in PIECES_DARK.items():
        p = dark_piece(dark, box, tol)
        if p.width > 640:
            p = p.resize((640, round(p.height * 640 / p.width)), Image.LANCZOS)
        p.save(out / f"{name}.webp", quality=92)
        sizes[name] = list(p.size)
    return sizes


def weathered(img: Image.Image, seed: int = 7) -> Image.Image:
    """A clean, flat picture made to sit with the painted ones: colours pulled towards the
    cabin's violet and a little duller, a light from the top left, soft grime in patches,
    fine specks and darker edges (marcos's flat switch panel, 2026-11-30: "ensucialo")."""
    rgba = np.asarray(img.convert("RGBA")).astype(float) / 255
    rgb, a = rgba[..., :3], rgba[..., 3]
    h, w = a.shape
    grey = rgb.mean(axis=2, keepdims=True)
    rgb = grey + (rgb - grey) * 0.72
    rgb = rgb * np.array([0.86, 0.8, 0.95])
    rng = np.random.default_rng(seed)

    def noise(cells: int) -> np.ndarray:
        small = Image.fromarray((rng.random((cells, cells)) * 255).astype(np.uint8))
        return np.asarray(small.resize((w, h), Image.BICUBIC)).astype(float) / 255

    yy, xx = np.mgrid[0:h, 0:w]
    light = 1.05 - 0.22 * ((xx / w) * 0.5 + (yy / h) * 0.5)
    grime = 1 - 0.22 * np.clip(noise(6) * 1.4 - 0.45, 0, 1) - 0.08 * noise(24)
    specks = 1 - 0.18 * (rng.random((h, w)) > 0.985)
    inside = Image.fromarray((a * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(w / 40)
    )
    edge = 0.75 + 0.25 * np.asarray(inside).astype(float) / 255
    k = (light * grime * specks * edge)[..., None]
    out = np.clip(rgb * k, 0, 1)
    return Image.fromarray((np.dstack([out, a]) * 255).astype(np.uint8), "RGBA")


def tiles(sheet: Path, out: Path) -> None:
    img = Image.open(sheet).convert("RGB")
    lum = np.asarray(img).mean(axis=2)

    def spans(profile: np.ndarray) -> list[tuple[int, int]]:
        light = profile >= 28
        out_: list[tuple[int, int]] = []
        start = None
        for i, v in enumerate(light):
            if v and start is None:
                start = i
            if not v and start is not None:
                out_.append((start, i))
                start = None
        if start is not None:
            out_.append((start, len(light)))
        return [s for s in out_ if s[1] - s[0] > 100]

    cols = spans(lum.mean(axis=0))
    rows = spans(lum.mean(axis=1))
    names = [["wall", "ceiling"], ["floor", "metal"]]
    for j, (y0, y1) in enumerate(rows[:2]):
        for i, (x0, x1) in enumerate(cols[:2]):
            img.crop((x0, y0, x1, y1)).resize((TILE, TILE), Image.LANCZOS).save(
                out / f"{names[j][i]}.webp", quality=92
            )


def fronts(src: Path, out: Path) -> dict[str, list[float]]:
    sheets: dict[str, Image.Image] = {}
    parts = []
    for name, (file, box) in FRONTS.items():
        if file not in sheets:
            sheets[file] = keyed(Image.open(src / file))
        p = sheets[file].crop(box)
        k = FRONT_WIDTH / p.width
        parts.append(
            (name, p.resize((FRONT_WIDTH, max(1, round(p.height * k))), Image.LANCZOS))
        )
    gap = 8
    height = sum(p.height for _, p in parts) + gap * (len(parts) - 1)
    atlas = Image.new("RGBA", (FRONT_WIDTH, height), (0, 0, 0, 0))
    boxes: dict[str, list[float]] = {}
    y = 0
    for name, p in parts:
        atlas.paste(p, (0, y))
        boxes[name] = [
            0.0,
            round(y / height, 5),
            1.0,
            round((y + p.height) / height, 5),
        ]
        y += p.height + gap
    atlas.save(out / "fronts.webp", quality=92)
    return boxes


def window(frame: Path, out: Path) -> list[float]:
    rgb = np.asarray(Image.open(frame).convert("RGB")).astype(int)
    white = (rgb.min(axis=2) > 225) & (rgb.max(axis=2) - rgb.min(axis=2) < 25)
    alpha = np.where(white, 0, 255).astype(np.uint8)
    img = Image.fromarray(np.dstack([rgb.astype(np.uint8), alpha]), "RGBA")
    img = img.crop(img.getbbox())
    a = np.asarray(img)[..., 3] > 0
    h, w = a.shape
    row, col = a[h // 2], a[:, w // 2]
    x0 = w // 2
    while x0 > 0 and not row[x0 - 1]:
        x0 -= 1
    x1 = w // 2
    while x1 < w - 1 and not row[x1]:
        x1 += 1
    y0 = h // 2
    while y0 > 0 and not col[y0 - 1]:
        y0 -= 1
    y1 = h // 2
    while y1 < h - 1 and not col[y1]:
        y1 += 1
    scale = 1600 / w
    img.resize((1600, round(h * scale)), Image.LANCZOS).save(
        out / "window.webp", quality=92
    )
    return [round(x0 / w, 4), round(y0 / h, 4), round(x1 / w, 4), round(y1 / h, 4)]


def main() -> None:
    src, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    tiles(src / "texturas.jpg", out)
    boxes = fronts(src, out)
    shelf = Image.open(src / "biblioteca.jpg").convert("RGB").crop(SHELF)
    shelf.resize((1024, round(shelf.height * 1024 / shelf.width)), Image.LANCZOS).save(
        out / "shelf.webp", quality=92
    )
    glass = window(src / "ventana-marco-fina.jpg", out)
    sizes = pieces(src / "piezas.jpg", out)
    Image.open(src / "portal-remolino.jpg").convert("RGB").resize(
        (1024, 1024), Image.LANCZOS
    ).save(out / "swirl.webp", quality=92)
    print(
        json.dumps(
            {
                "fronts": boxes,
                "glass": glass,
                "pieces_px": sizes,
                "shelf_px": shelf.size,
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
