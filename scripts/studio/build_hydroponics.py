"""Build the floor-standing aquaponic / hydroponic wall module in Blender 5.3,
bake shared Cycles AO for architectural surfaces, and export hydroponics.glb.

Run headless:
    /home/marcos/.local/bin/blender --background --python scripts/studio/build_hydroponics.py

Outputs:
    studio/assets/hydroponics/hydroponics.glb
    studio/assets/hydroponics/hydroponics_ao.webp
    /mnt/ai-models/outputs/clean/hydroponics.blend
"""

from __future__ import annotations

import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector


REPO_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "studio" / "assets" / "hydroponics"
GLB_PATH = OUT_DIR / "hydroponics.glb"
AO_PNG_TMP = Path("/tmp/hydroponics_ao_bake.png")
AO_WEBP_PATH = OUT_DIR / "hydroponics_ao.webp"
BLEND_PATH = Path("/mnt/ai-models/outputs/clean/hydroponics.blend")

BEVEL_WIDTH = 0.005
SMALL_BEVEL_WIDTH = 0.0022
AO_SIZE = 2048
AO_SAMPLES = 48


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def g2b(lx: float, ly: float, lz: float) -> Vector:
    """Convert Godot local coords (lx, ly, lz) -> Blender (bx, by, bz) for export_yup=True."""
    return Vector((lx, -lz, ly))


def srgb_chan(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_lin(hex_str: str) -> tuple[float, float, float]:
    h = hex_str.lstrip("#")
    r = srgb_chan(int(h[0:2], 16) / 255.0)
    g = srgb_chan(int(h[2:4], 16) / 255.0)
    b = srgb_chan(int(h[4:6], 16) / 255.0)
    return (r, g, b)


def lerp_rgb(a: tuple[float, float, float], b: tuple[float, float, float], t: float) -> tuple[float, float, float]:
    t = max(0.0, min(1.0, t))
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def make_box_godot(
    x0: float,
    x1: float,
    y0: float,
    y1: float,
    z0: float,
    z1: float,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    """Create an axis-aligned box specified in Godot local coords (x, y, z)."""
    bx0, bx1 = x0, x1
    by0, by1 = -z1, -z0
    bz0, bz1 = y0, y1
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")
    verts = [
        bm.verts.new((bx0, by0, bz0)),
        bm.verts.new((bx1, by0, bz0)),
        bm.verts.new((bx1, by1, bz0)),
        bm.verts.new((bx0, by1, bz0)),
        bm.verts.new((bx0, by0, bz1)),
        bm.verts.new((bx1, by0, bz1)),
        bm.verts.new((bx1, by1, bz1)),
        bm.verts.new((bx0, by1, bz1)),
    ]
    faces_idx = [
        (0, 3, 2, 1),
        (4, 5, 6, 7),
        (0, 1, 5, 4),
        (2, 3, 7, 6),
        (0, 4, 7, 3),
        (1, 2, 6, 5),
    ]
    for idxs in faces_idx:
        f = bm.faces.new([verts[i] for i in idxs])
        f[zone_layer] = zone
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer


def make_cylinder_godot(
    cx: float,
    cy0: float,
    cy1: float,
    cz: float,
    radius: float,
    segs: int = 16,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    """Create a vertical cylinder along Godot Y from cy0 to cy1."""
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")
    bot, top = [], []
    for i in range(segs):
        a = 2.0 * math.pi * i / segs
        dx = math.cos(a) * radius
        dz = math.sin(a) * radius
        bot.append(bm.verts.new(g2b(cx + dx, cy0, cz + dz)))
        top.append(bm.verts.new(g2b(cx + dx, cy1, cz + dz)))
    for i in range(segs):
        j = (i + 1) % segs
        f = bm.faces.new([bot[i], bot[j], top[j], top[i]])
        f[zone_layer] = zone
    fb = bm.faces.new(list(reversed(bot)))
    fb[zone_layer] = zone
    ft = bm.faces.new(top)
    ft[zone_layer] = zone
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer


def make_cylinder_x_godot(
    x0: float,
    x1: float,
    cy: float,
    cz: float,
    radius: float,
    segs: int = 12,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    """Create a horizontal cylinder along Godot X from x0 to x1."""
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")
    left, right = [], []
    for i in range(segs):
        a = 2.0 * math.pi * i / segs
        dy = math.cos(a) * radius
        dz = math.sin(a) * radius
        left.append(bm.verts.new(g2b(x0, cy + dy, cz + dz)))
        right.append(bm.verts.new(g2b(x1, cy + dy, cz + dz)))
    for i in range(segs):
        j = (i + 1) % segs
        f = bm.faces.new([left[i], left[j], right[j], right[i]])
        f[zone_layer] = zone
    fl = bm.faces.new(list(reversed(left)))
    fl[zone_layer] = zone
    fr = bm.faces.new(right)
    fr[zone_layer] = zone
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer


def make_cylinder_z_godot(
    cx: float,
    cy: float,
    z0: float,
    z1: float,
    radius: float,
    segs: int = 12,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    """Create a horizontal cylinder along Godot Z from z0 to z1."""
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")
    back, front = [], []
    for i in range(segs):
        a = 2.0 * math.pi * i / segs
        dx = math.cos(a) * radius
        dy = math.sin(a) * radius
        back.append(bm.verts.new(g2b(cx + dx, cy + dy, z0)))
        front.append(bm.verts.new(g2b(cx + dx, cy + dy, z1)))
    for i in range(segs):
        j = (i + 1) % segs
        f = bm.faces.new([back[i], back[j], front[j], front[i]])
        f[zone_layer] = zone
    fb = bm.faces.new(list(reversed(back)))
    fb[zone_layer] = zone
    ff = bm.faces.new(front)
    ff[zone_layer] = zone
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer


def make_ring_godot(
    cx: float,
    y0: float,
    y1: float,
    cz: float,
    r_in: float,
    r_out: float,
    segs: int = 20,
    zone: float = 1.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    """Create a vertical circular collar/net-pot ring in Godot XZ plane."""
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")
    b_in, b_out, t_in, t_out = [], [], [], []
    for i in range(segs):
        a = 2.0 * math.pi * i / segs
        ca, sa = math.cos(a), math.sin(a)
        b_in.append(bm.verts.new(g2b(cx + ca * r_in, y0, cz + sa * r_in)))
        b_out.append(bm.verts.new(g2b(cx + ca * r_out, y0, cz + sa * r_out)))
        t_in.append(bm.verts.new(g2b(cx + ca * r_in, y1, cz + sa * r_in)))
        t_out.append(bm.verts.new(g2b(cx + ca * r_out, y1, cz + sa * r_out)))
    for i in range(segs):
        j = (i + 1) % segs
        for verts in (
            [t_in[i], t_out[i], t_out[j], t_in[j]],
            [b_out[i], b_in[i], b_in[j], b_out[j]],
            [b_out[i], b_out[j], t_out[j], t_out[i]],
            [b_in[j], b_in[i], t_in[i], t_in[j]],
        ):
            f = bm.faces.new(verts)
            f[zone_layer] = zone
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer


def bevel_and_bake_vertex_colors(
    bm: bmesh.types.BMesh,
    zone_layer: bmesh.types.BMLayerItem,
    bevel_w: float,
    angle_deg: float = 25.0,
) -> None:
    """Bevel sharp edges with 2 segments and write Col (R=crease ink, G=zone, B=1, A=1)."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    thresh = math.radians(angle_deg)
    sharp_edges = [
        e for e in bm.edges
        if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > thresh
    ]

    ridge_verts: set[bmesh.types.BMVert] = set()
    if sharp_edges:
        ret = bmesh.ops.bevel(
            bm,
            geom=sharp_edges,
            offset=bevel_w,
            offset_type="OFFSET",
            segments=2,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
        bevel_faces = set(ret["faces"])
        for v in ret["verts"]:
            if v.is_valid and all(f in bevel_faces for f in v.link_faces):
                ridge_verts.add(v)

    col_layer = bm.loops.layers.float_color.get("Col")
    if col_layer is None:
        col_layer = bm.loops.layers.float_color.new("Col")

    for f in bm.faces:
        z = f[zone_layer]
        for l in f.loops:
            ink = 1.0 if l.vert in ridge_verts else 0.0
            l[col_layer] = (ink, z, 1.0, 1.0)


def append_bmesh(dst: bmesh.types.BMesh, src: bmesh.types.BMesh, with_col: bool = True) -> None:
    if with_col:
        src_col = src.loops.layers.float_color["Col"]
        dst_col = dst.loops.layers.float_color.get("Col")
        if dst_col is None:
            dst_col = dst.loops.layers.float_color.new("Col")

    vert_map = {}
    for v in src.verts:
        vert_map[v] = dst.verts.new(v.co)
    for f in src.faces:
        nf = dst.faces.new([vert_map[l.vert] for l in f.loops])
        if with_col:
            for dl, sl in zip(nf.loops, f.loops):
                dl[dst_col] = sl[src_col]


def assemble_beveled_parts(
    name: str,
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]],
) -> bpy.types.Object:
    combined = bmesh.new()
    for part_bm, zone_layer, bw in parts:
        bevel_and_bake_vertex_colors(part_bm, zone_layer, bw)
        append_bmesh(combined, part_bm, with_col=True)
        part_bm.free()
    bmesh.ops.recalc_face_normals(combined, faces=combined.faces)
    return create_mesh_object(name, combined, ensure_col=True)


def create_mesh_object(name: str, bm: bmesh.types.BMesh, ensure_col: bool = False) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    if ensure_col:
        col_attr = mesh.color_attributes["Col"]
        mesh.color_attributes.active_color = col_attr
        mesh.color_attributes.render_color_index = mesh.color_attributes.find("Col")

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


# --- Architectural structure ------------------------------------------------------------------


def build_cabinet_body() -> bpy.types.Object:
    """Floor-standing base cabinet (y=0.000), aquarium back & lid, side framing, and top canopy."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    # 1. Grounded dark plinth/toe-kick touching y = 0.000
    bm, zl = make_box_godot(-1.095, 1.095, 0.000, 0.045, 0.000, 0.422, zone=1.0)
    parts.append((bm, zl, BEVEL_WIDTH))

    # 2. Base cabinet carcase (recessed behind doors for clean 8 mm shadow gaps)
    bm, zl = make_box_godot(-1.100, 1.100, 0.045, 0.405, 0.000, 0.415, zone=0.5)
    parts.append((bm, zl, BEVEL_WIDTH))

    # 3. Three flush wide base cabinet doors (zone 0.0)
    door_xs = [(-1.062, -0.359), (-0.351, 0.351), (0.359, 1.062)]
    for x0, x1 in door_xs:
        bm, zl = make_box_godot(x0, x1, 0.052, 0.398, 0.415, 0.438, zone=0.0)
        parts.append((bm, zl, BEVEL_WIDTH))

    # 4. Tank bed platform deck (y = 0.405..0.425)
    bm, zl = make_box_godot(-1.100, 1.100, 0.405, 0.425, 0.000, 0.440, zone=1.0)
    parts.append((bm, zl, BEVEL_WIDTH))

    # 5. Aquarium opaque dark rear backing wall & manifold lid
    bm, zl = make_box_godot(-1.055, 1.055, 0.425, 0.960, 0.000, 0.036, zone=1.0)
    parts.append((bm, zl, BEVEL_WIDTH))
    bm, zl = make_box_godot(-1.060, 1.060, 0.955, 0.985, 0.000, 0.425, zone=1.0)
    parts.append((bm, zl, BEVEL_WIDTH))

    # 6. Side enclosure pillars framing the hydroponic bay (no side plants!)
    for x0, x1 in ((-1.100, -1.055), (1.055, 1.100)):
        bm, zl = make_box_godot(x0, x1, 0.425, 2.680, 0.000, 0.145, zone=1.0)
        parts.append((bm, zl, BEVEL_WIDTH))
        bm, zl = make_box_godot(x0, x1, 2.675, 2.710, 0.000, 0.395, zone=1.0)
        parts.append((bm, zl, BEVEL_WIDTH))

    # 7. Top architectural canopy / soffit header (top aligned with wall frieze y = 2.860)
    bm, zl = make_box_godot(-1.100, 1.100, 2.710, 2.860, 0.000, 0.440, zone=1.0)
    parts.append((bm, zl, BEVEL_WIDTH))
    bm, zl = make_box_godot(-1.100, 1.100, 2.675, 2.710, 0.395, 0.440, zone=1.0)
    parts.append((bm, zl, BEVEL_WIDTH))
    bm, zl = make_box_godot(-1.055, 1.055, 2.675, 2.710, 0.000, 0.395, zone=0.5)
    parts.append((bm, zl, BEVEL_WIDTH))

    return assemble_beveled_parts("CabinetBody", parts)


def build_back_panel() -> bpy.types.Object:
    """Clean light-reflective modular backing behind the 5 hydroponic shelves."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    # Recessed seam sheet
    bm, zl = make_box_godot(-1.055, 1.055, 0.985, 2.675, 0.000, 0.016, zone=0.5)
    parts.append((bm, zl, BEVEL_WIDTH))

    # 3 vertical x 2 horizontal modular acoustic/reflective panels
    col_xs = [(-1.053, -0.354), (-0.348, 0.348), (0.354, 1.053)]
    row_ys = [(0.988, 1.825), (1.833, 2.672)]
    for x0, x1 in col_xs:
        for y0, y1 in row_ys:
            bm, zl = make_box_godot(x0, x1, y0, y1, 0.016, 0.028, zone=0.0)
            parts.append((bm, zl, 0.004))

    return assemble_beveled_parts("BackPanel", parts)


SHELF_Y_BOTS = (1.315, 1.655, 1.995, 2.335)


def build_troughs() -> bpy.types.Object:
    """5 horizontal hydroponic NFT troughs (Row 0 on tank deck + Rows 1-4 elevated)."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    # Row 0 (tank deck tray): y = 0.985..1.065, z = 0.050..0.370
    bm, zl = make_box_godot(-0.990, 0.990, 0.985, 1.065, 0.050, 0.370, zone=0.0)
    parts.append((bm, zl, 0.004))
    bm, zl = make_box_godot(-0.975, 0.975, 1.058, 1.072, 0.065, 0.355, zone=1.0)
    parts.append((bm, zl, 0.003))
    for i in range(11):
        cx = -0.85 + i * 0.17
        bm, zl = make_ring_godot(cx, 1.068, 1.077, 0.21, 0.028, 0.042, segs=18, zone=1.0)
        parts.append((bm, zl, 0.0015))

    # Rows 1-4 (elevated troughs): y_bot..y_bot+0.080, z = 0.050..0.290
    for yb in SHELF_Y_BOTS:
        yt = yb + 0.080
        # Recessed underside return pan
        bm, zl = make_box_godot(-0.985, 0.985, yb, yb + 0.014, 0.055, 0.250, zone=0.5)
        parts.append((bm, zl, 0.003))
        # Main clean satin front channel
        bm, zl = make_box_godot(-0.990, 0.990, yb + 0.012, yt, 0.050, 0.290, zone=0.0)
        parts.append((bm, zl, 0.004))
        # Dark perforated hydro grow deck
        bm, zl = make_box_godot(-0.975, 0.975, yt - 0.008, yt + 0.004, 0.065, 0.275, zone=1.0)
        parts.append((bm, zl, 0.003))
        # 14 dark net-pot collars
        for i in range(14):
            cx = -0.88 + i * (1.76 / 13.0)
            bm, zl = make_ring_godot(cx, yt + 0.002, yt + 0.009, 0.17, 0.025, 0.037, segs=18, zone=1.0)
            parts.append((bm, zl, 0.0015))

    return assemble_beveled_parts("Troughs", parts)


GROW_BAR_SPECS = [
    # (y_housing_center, z_housing_center) — one dedicated bar per planting shelf!
    (1.300, 0.225),  # Bar 0 under Row 1 (lights Row 0)
    (1.640, 0.185),  # Bar 1 under Row 2 (lights Row 1)
    (1.980, 0.185),  # Bar 2 under Row 3 (lights Row 2)
    (2.320, 0.185),  # Bar 3 under Row 4 (lights Row 3)
    (2.662, 0.205),  # Bar 4 under Canopy (lights Row 4)
]


def build_brushed_metal() -> bpy.types.Object:
    """Clean vertical water pipes (no side plants), shelf brackets, door trim, aquarium trim, and 6 LED housings."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    # 1. Left & right vertical recirculation pipes + wall brackets + collars
    for side_s in (-1.0, 1.0):
        px = side_s * 1.025
        # Primary feed pipe (Ø 34 mm)
        bm, zl = make_cylinder_godot(px, 0.425, 2.675, 0.170, 0.017, segs=16, zone=0.0)
        parts.append((bm, zl, SMALL_BEVEL_WIDTH))
        # Secondary slim return riser (Ø 18 mm)
        bm, zl = make_cylinder_godot(px, 0.425, 2.675, 0.085, 0.009, segs=14, zone=0.0)
        parts.append((bm, zl, SMALL_BEVEL_WIDTH))

        # Anodized collars at tank deck & canopy
        for cy in (0.438, 0.945, 2.660):
            bm, zl = make_cylinder_godot(px, cy - 0.012, cy + 0.012, 0.170, 0.022, segs=16, zone=0.5)
            parts.append((bm, zl, SMALL_BEVEL_WIDTH))
            bm, zl = make_cylinder_godot(px, cy - 0.010, cy + 0.010, 0.085, 0.014, segs=14, zone=0.5)
            parts.append((bm, zl, SMALL_BEVEL_WIDTH))

        # Wall standoffs at mid-height and top
        for cy in (0.680, 1.520, 2.200):
            bm, zl = make_cylinder_z_godot(px, cy, 0.030, 0.170, 0.008, segs=10, zone=0.5)
            parts.append((bm, zl, SMALL_BEVEL_WIDTH))

        # Cantilever shelf support brackets & horizontal feeder stubs at every trough height
        for ty in (1.025, 1.362, 1.702, 2.042, 2.382):
            bm, zl = make_cylinder_godot(px, ty - 0.016, ty + 0.016, 0.170, 0.023, segs=16, zone=0.5)
            parts.append((bm, zl, SMALL_BEVEL_WIDTH))
            if side_s < 0.0:
                x_in0, x_in1 = px, -0.985
            else:
                x_in0, x_in1 = 0.985, px
            bm, zl = make_cylinder_x_godot(x_in0, x_in1, ty, 0.170, 0.010, segs=12, zone=0.0)
            parts.append((bm, zl, SMALL_BEVEL_WIDTH))
            # Support arm from back panel forward under trough
            bx0, bx1 = (side_s * 1.005 - 0.012, side_s * 1.005 + 0.012)
            bm, zl = make_box_godot(bx0, bx1, ty - 0.042, ty - 0.026, 0.026, 0.240, zone=0.5)
            parts.append((bm, zl, SMALL_BEVEL_WIDTH))

    # Compact manifold gauge/valve block on right feed pipe
    bm, zl = make_box_godot(1.000, 1.050, 1.130, 1.210, 0.148, 0.195, zone=0.5)
    parts.append((bm, zl, SMALL_BEVEL_WIDTH))
    bm, zl = make_cylinder_x_godot(0.996, 1.002, 1.170, 0.172, 0.016, segs=16, zone=0.0)
    parts.append((bm, zl, 0.001))

    # 2. Thin brushed-titanium pull strips on top of the 3 base cabinet doors
    for x0, x1 in ((-1.050, -0.371), (-0.339, 0.339), (0.371, 1.050)):
        bm, zl = make_box_godot(x0, x1, 0.386, 0.396, 0.436, 0.443, zone=0.0)
        parts.append((bm, zl, 0.0018))

    # 3. Slim anodized aquarium perimeter trim (top, bottom, front corner posts)
    bm, zl = make_box_godot(-1.048, 1.048, 0.422, 0.435, 0.032, 0.424, zone=0.5)
    parts.append((bm, zl, SMALL_BEVEL_WIDTH))
    bm, zl = make_box_godot(-1.048, 1.048, 0.946, 0.960, 0.032, 0.424, zone=0.5)
    parts.append((bm, zl, SMALL_BEVEL_WIDTH))
    for cx in (-1.040, 1.040):
        bm, zl = make_box_godot(cx - 0.008, cx + 0.008, 0.430, 0.950, 0.408, 0.424, zone=0.5)
        parts.append((bm, zl, SMALL_BEVEL_WIDTH))

    # 4. 5 slim per-shelf LED grow-light fixture housings + 1 aquarium LED housing
    for yc, zc in GROW_BAR_SPECS + [(0.942, 0.225)]:
        bm, zl = make_box_godot(-0.970, 0.970, yc - 0.008, yc + 0.009, zc - 0.018, zc + 0.018, zone=0.5)
        parts.append((bm, zl, 0.0018))
        # Titanium end caps
        for ex0, ex1 in ((-0.978, -0.968), (0.968, 0.978)):
            bm, zl = make_box_godot(ex0, ex1, yc - 0.010, yc + 0.011, zc - 0.020, zc + 0.020, zone=0.0)
            parts.append((bm, zl, 0.0015))

    # 5. Air stone diffuser bar on tank gravel
    bm, zl = make_box_godot(-0.880, -0.760, 0.460, 0.482, 0.105, 0.135, zone=0.5)
    parts.append((bm, zl, SMALL_BEVEL_WIDTH))

    return assemble_beveled_parts("BrushedMetal", parts)


# --- Emissive light diffusers, tank glass & water ---------------------------------------------


def build_glow_bars() -> tuple[bpy.types.Object, bpy.types.Object]:
    """5 per-shelf grow-light diffuser strips + 1 aquarium tank-light diffuser strip."""
    grow_bm = bmesh.new()
    grow_zone = grow_bm.faces.layers.float.new("zone")
    for yc, zc in GROW_BAR_SPECS:
        b, _ = make_box_godot(-0.955, 0.955, yc - 0.011, yc - 0.003, zc - 0.011, zc + 0.011, zone=0.0)
        append_bmesh(grow_bm, b, with_col=False)
        b.free()
    bmesh.ops.recalc_face_normals(grow_bm, faces=grow_bm.faces)
    grow_obj = create_mesh_object("GrowLights", grow_bm, ensure_col=False)

    tank_bm = bmesh.new()
    b, _ = make_box_godot(-0.955, 0.955, 0.931, 0.939, 0.214, 0.236, zone=0.0)
    append_bmesh(tank_bm, b, with_col=False)
    b.free()
    bmesh.ops.recalc_face_normals(tank_bm, faces=tank_bm.faces)
    tank_obj = create_mesh_object("TankLight", tank_bm, ensure_col=False)

    return grow_obj, tank_obj


def build_tank_glass() -> bpy.types.Object:
    """Clean single-wall low-iron glass panes (front + left + right) with outward normals."""
    bm = bmesh.new()
    x0, x1 = -1.036, 1.036
    y0, y1 = 0.432, 0.948
    z0, z1 = 0.036, 0.415

    # Front pane facing +Z (into room)
    v = [bm.verts.new(g2b(x, y, z1)) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
    bm.faces.new(v)
    # Left pane facing -X
    v = [bm.verts.new(g2b(x0, y, z)) for z, y in ((z0, y0), (z1, y0), (z1, y1), (z0, y1))]
    bm.faces.new(v)
    # Right pane facing +X
    v = [bm.verts.new(g2b(x1, y, z)) for z, y in ((z1, y0), (z0, y0), (z0, y1), (z1, y1))]
    bm.faces.new(v)

    return create_mesh_object("TankGlass", bm, ensure_col=False)


def build_tank_water() -> bpy.types.Object:
    """Subdivided horizontal water surface at y = 0.912 m for gentle ripple shader."""
    bm = bmesh.new()
    nx, nz = 40, 10
    x0, x1 = -1.032, 1.032
    z0, z1 = 0.038, 0.412
    wy = 0.912
    grid = []
    for j in range(nz + 1):
        tz = j / nz
        z = z0 + (z1 - z0) * tz
        row = []
        for i in range(nx + 1):
            tx = i / nx
            x = x0 + (x1 - x0) * tx
            row.append(bm.verts.new(g2b(x, wy, z)))
        grid.append(row)
    for j in range(nz):
        for i in range(nx):
            bm.faces.new([grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("TankWater", bm, ensure_col=False)


# --- Vertex-colored organic helpers -----------------------------------------------------------


def get_col_layer(bm: bmesh.types.BMesh):
    layer = bm.loops.layers.float_color.get("Col")
    if layer is None:
        layer = bm.loops.layers.float_color.new("Col")
    return layer


def paint_new_faces(
    bm: bmesh.types.BMesh,
    faces: list[bmesh.types.BMFace],
    rgba: tuple[float, float, float, float],
) -> None:
    col = get_col_layer(bm)
    for f in faces:
        for l in f.loops:
            l[col] = rgba


def add_aquascape() -> bpy.types.Object:
    """River-pebble gravel bed and 7 mossy river stones (leaving front-center swimming lane open)."""
    rng = random.Random(101)
    bm = bmesh.new()
    col = get_col_layer(bm)

    # 1. Gravel bed mesh
    nx, nz = 44, 12
    x0, x1 = -1.030, 1.030
    z0, z1 = 0.038, 0.412
    sand_lo = hex_lin("#7d857e")
    sand_hi = hex_lin("#b2b7ac")
    sand_moss = hex_lin("#6c7d5c")

    grid = []
    v_cols = {}
    for j in range(nz + 1):
        tz = j / nz
        z = z0 + (z1 - z0) * tz
        row = []
        for i in range(nx + 1):
            tx = i / nx
            x = x0 + (x1 - x0) * tx
            # Slope gently higher toward back wall + rolling aquascape dunes
            dune = 0.012 * math.sin(x * 4.5 + 0.8) + 0.006 * math.cos(x * 11.0 - tz * 3.0)
            y = 0.448 + (1.0 - tz) * 0.034 + dune + rng.uniform(-0.0025, 0.0025)
            v = bm.verts.new(g2b(x, y, z))
            row.append(v)
            c = lerp_rgb(sand_lo, sand_hi, rng.uniform(0.15, 0.90))
            if tz < 0.35 and rng.random() < 0.35:
                c = lerp_rgb(c, sand_moss, 0.35)
            v_cols[v] = (c[0], c[1], c[2], 1.0)
        grid.append(row)

    for j in range(nz):
        for i in range(nx):
            f = bm.faces.new([grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]])
            for l in f.loops:
                l[col] = v_cols[l.vert]

    # 2. 7 organic sculpted river boulders along back/left/right thirds (keeping center swimming lane clear)
    stone_dark = hex_lin("#3a433d")
    stone_mid = hex_lin("#56615a")
    stone_moss = hex_lin("#4f7640")
    rocks = [
        (-0.68, 0.48, 0.14, (0.14, 0.11, 0.085), 0.3),
        (-0.52, 0.47, 0.19, (0.09, 0.07, 0.065), -0.5),
        (-0.18, 0.48, 0.11, (0.12, 0.085, 0.065), 0.2),
        (0.16, 0.48, 0.12, (0.11, 0.075, 0.065), -0.25),
        (0.56, 0.48, 0.13, (0.16, 0.125, 0.090), 0.4),
        (0.74, 0.47, 0.18, (0.10, 0.075, 0.065), -0.6),
        (0.36, 0.47, 0.16, (0.075, 0.055, 0.055), 0.8),
    ]
    for rx, ry, rz, radii, yaw in rocks:
        ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        rverts = ret["verts"]
        cy, sy = math.cos(yaw), math.sin(yaw)
        for v in rverts:
            p = v.co
            n_val = 0.84 + 0.22 * math.sin(p.x * 3.1 + rx * 7.0) * math.cos(p.z * 2.7 + ry * 5.0)
            lx = p.x * radii[0] * n_val
            ly = max(-0.25, p.y) * radii[1] * n_val
            lz = p.z * radii[2] * n_val
            wx = rx + lx * cy - lz * sy
            wz = rz + lx * sy + lz * cy
            wy = ry + ly * 0.85
            v.co = g2b(wx, wy, wz)
            t_top = max(0.0, min(1.0, (wy - ry) / max(radii[1], 0.01)))
            rc = lerp_rgb(stone_dark, stone_mid, t_top * 0.8 + rng.uniform(0.0, 0.2))
            if t_top > 0.45:
                rc = lerp_rgb(rc, stone_moss, (t_top - 0.45) * 1.15)
            v_cols[v] = (rc[0], rc[1], rc[2], 1.0)
        for v in rverts:
            for f in v.link_faces:
                for l in f.loops:
                    if l.vert in v_cols:
                        l[col] = v_cols[l.vert]

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("Aquascape", bm, ensure_col=True)


def add_curved_leaf(
    bm: bmesh.types.BMesh,
    origin: tuple[float, float, float],
    yaw: float,
    pitch: float,
    length: float,
    width: float,
    droop: float,
    ruffle: float,
    base_rgb: tuple[float, float, float],
    tip_rgb: tuple[float, float, float],
    segs: int = 4,
    sway_scale: float = 1.0,
) -> None:
    """Create a multi-segment double-sided botanical leaf with smooth curvature and vertex colors."""
    col = get_col_layer(bm)
    ox, oy, oz = origin
    cy, sy = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)

    rows = []
    row_cols = []
    for i in range(segs + 1):
        t = i / segs
        # Taper from narrow petiole to wide mid-blade to rounded/pointed tip
        w = width * math.sin(math.pi * (0.14 + 0.84 * t))
        if t < 0.18:
            w *= 0.45 + 0.55 * (t / 0.18)
        # Forward distance & vertical arc
        along = length * t
        local_r = along * cp
        local_y = along * sp - droop * (t * t) * length
        # Slight V-cup across leaf width + gentle ruffle
        cup = width * 0.14 * math.sin(math.pi * t)
        wob_l = ruffle * math.sin(t * math.pi * 3.0) * 0.5
        wob_r = -wob_l

        pts_local = [
            (-w * 0.5, local_y + cup + wob_l, local_r),
            (0.0, local_y, local_r),
            (w * 0.5, local_y + cup + wob_r, local_r),
        ]
        row = []
        for lx, ly, lz in pts_local:
            wx = ox + lx * cy + lz * sy
            wz = oz - lx * sy + lz * cy
            wy = oy + ly
            row.append(bm.verts.new(g2b(wx, wy, wz)))
        rows.append(row)
        rgb = lerp_rgb(base_rgb, tip_rgb, t)
        row_cols.append((rgb[0], rgb[1], rgb[2], min(1.0, t * sway_scale)))

    for i in range(segs):
        c0 = row_cols[i]
        c1 = row_cols[i + 1]
        for k in range(2):
            f = bm.faces.new([rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]])
            f.loops[0][col] = c0
            f.loops[1][col] = c0
            f.loops[2][col] = c1
            f.loops[3][col] = c1


def build_aquatic_plants() -> bpy.types.Object:
    """Lush Vallisneria ribbons and Amazon sword rosettes along rear/sides of the tank."""
    rng = random.Random(202)
    bm = bmesh.new()

    val_base = hex_lin("#255732")
    val_tip = hex_lin("#59a853")
    sword_base = hex_lin("#2c663a")
    sword_tip = hex_lin("#67b85e")

    # Vallisneria clusters along back wall (z in 0.06..0.13)
    for cx in (-0.92, -0.74, -0.40, -0.05, 0.30, 0.68, 0.90):
        cz = rng.uniform(0.065, 0.125)
        for _ in range(9):
            ox = cx + rng.uniform(-0.045, 0.045)
            oz = max(0.055, min(0.145, cz + rng.uniform(-0.020, 0.025)))
            add_curved_leaf(
                bm,
                (ox, 0.465, oz),
                yaw=rng.uniform(-0.9, 0.9),
                pitch=rng.uniform(1.18, 1.42),
                length=rng.uniform(0.24, 0.38),
                width=rng.uniform(0.014, 0.022),
                droop=rng.uniform(0.18, 0.35),
                ruffle=0.004,
                base_rgb=val_base,
                tip_rgb=val_tip,
                segs=5,
                sway_scale=1.0,
            )

    # Amazon sword / Java fern rosettes tucked near the stones
    for cx, cz in ((-0.60, 0.16), (-0.26, 0.13), (0.12, 0.15), (0.50, 0.16), (0.82, 0.15)):
        n_leaves = 10
        for i in range(n_leaves):
            yaw = (2.0 * math.pi * i / n_leaves) + rng.uniform(-0.2, 0.2)
            add_curved_leaf(
                bm,
                (cx + rng.uniform(-0.015, 0.015), 0.465, cz + rng.uniform(-0.015, 0.015)),
                yaw=yaw,
                pitch=rng.uniform(0.75, 1.15),
                length=rng.uniform(0.11, 0.18),
                width=rng.uniform(0.028, 0.042),
                droop=rng.uniform(0.22, 0.36),
                ruffle=0.005,
                base_rgb=sword_base,
                tip_rgb=sword_tip,
                segs=4,
                sway_scale=0.85,
            )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("AquaticPlants", bm, ensure_col=True)


def add_rosette_plant(
    bm: bmesh.types.BMesh,
    rng: random.Random,
    cx: float,
    cy: float,
    cz: float,
    radius: float,
    height: float,
    base_rgb: tuple[float, float, float],
    tip_rgb: tuple[float, float, float],
    count: int = 24,
    ruffle: float = 0.008,
) -> None:
    """Lush butterhead / red oak-leaf lettuce rosette sitting proudly above the tray."""
    golden = 2.39996323
    for i in range(count):
        t = i / max(count - 1, 1)
        yaw = i * golden + rng.uniform(-0.16, 0.16)
        # Keep inner leaves upright and outer leaves billowing upward & forward
        pitch = 1.38 - 0.80 * t + rng.uniform(-0.08, 0.08)
        len_l = radius * (0.45 + 0.68 * t) * rng.uniform(0.92, 1.10)
        wid_l = len_l * rng.uniform(0.62, 0.84)
        ox = cx + math.sin(yaw) * 0.010 * t
        oz = cz + math.cos(yaw) * 0.010 * t
        add_curved_leaf(
            bm,
            (ox, cy + 0.010 + 0.014 * (1.0 - t), oz),
            yaw=yaw,
            pitch=pitch,
            length=len_l,
            width=wid_l,
            droop=0.14 + 0.18 * t,
            ruffle=ruffle,
            base_rgb=base_rgb,
            tip_rgb=tip_rgb,
            segs=4,
            sway_scale=0.75,
        )


def add_stem_segment(
    bm: bmesh.types.BMesh,
    p0: tuple[float, float, float],
    p1: tuple[float, float, float],
    r0: float,
    r1: float,
    rgb: tuple[float, float, float],
    sides: int = 6,
) -> None:
    """Create a tapered botanical stem between p0 and p1."""
    col = get_col_layer(bm)
    v0 = Vector(p0)
    v1 = Vector(p1)
    d = (v1 - v0)
    if d.length < 1e-5:
        return
    up = d.normalized()
    ref = Vector((1.0, 0.0, 0.0)) if abs(up.x) < 0.85 else Vector((0.0, 0.0, 1.0))
    n = up.cross(ref).normalized()
    b = up.cross(n).normalized()
    bot, top = [], []
    for s in range(sides):
        a = 2.0 * math.pi * s / sides
        off = n * math.cos(a) + b * math.sin(a)
        pb = v0 + off * r0
        pt = v1 + off * r1
        bot.append(bm.verts.new(g2b(pb.x, pb.y, pb.z)))
        top.append(bm.verts.new(g2b(pt.x, pt.y, pt.z)))
    for s in range(sides):
        s1 = (s + 1) % sides
        f = bm.faces.new([bot[s], bot[s1], top[s1], top[s]])
        for k, l in enumerate(f.loops):
            sway = 0.0 if k < 2 else 0.5
            l[col] = (rgb[0], rgb[1], rgb[2], sway)


def add_basil_or_kale(
    bm: bmesh.types.BMesh,
    rng: random.Random,
    cx: float,
    cy: float,
    cz: float,
    height: float,
    spread: float,
    base_rgb: tuple[float, float, float],
    tip_rgb: tuple[float, float, float],
    stems: int = 6,
    ruffle: float = 0.005,
) -> None:
    """Upright branching sweet basil or curly kale herb cluster with visible green stems."""
    stem_rgb = lerp_rgb(base_rgb, tip_rgb, 0.28)
    for s in range(stems):
        syaw = 2.0 * math.pi * s / stems + rng.uniform(-0.35, 0.35)
        sx0 = cx + math.sin(syaw) * spread * 0.14
        sz0 = cz + math.cos(syaw) * spread * 0.14
        sx1 = cx + math.sin(syaw) * spread * 0.36
        sz1 = cz + math.cos(syaw) * spread * 0.36
        sh = height * rng.uniform(0.78, 1.0)
        add_stem_segment(bm, (sx0, cy, sz0), (sx1, cy + sh * 0.85, sz1), 0.0042, 0.0024, stem_rgb)
        for tier in range(4):
            t_h = 0.18 + 0.22 * tier
            lx = sx0 + (sx1 - sx0) * t_h
            lz = sz0 + (sz1 - sz0) * t_h
            ly = cy + sh * t_h
            for pair in range(2):
                lyaw = syaw + pair * math.pi + tier * 1.15 + rng.uniform(-0.28, 0.28)
                add_curved_leaf(
                    bm,
                    (lx, ly, lz),
                    yaw=lyaw,
                    pitch=rng.uniform(0.36, 0.88),
                    length=spread * rng.uniform(0.55, 0.78),
                    width=spread * rng.uniform(0.34, 0.48),
                    droop=0.22,
                    ruffle=ruffle,
                    base_rgb=base_rgb,
                    tip_rgb=tip_rgb,
                    segs=3,
                    sway_scale=0.85,
                )


def add_cherry_tomato_cluster(
    bm: bmesh.types.BMesh,
    rng: random.Random,
    cx: float,
    cy: float,
    cz: float,
    height: float,
    spread: float,
) -> None:
    """Compact bushy tomato foliage with stems + glossy red cherry tomato berries."""
    tom_base = hex_lin("#2c6629")
    tom_tip = hex_lin("#58a845")
    add_basil_or_kale(bm, rng, cx, cy, cz, height, spread, tom_base, tom_tip, stems=6, ruffle=0.006)

    col = get_col_layer(bm)
    berry_lo = hex_lin("#c41c18")
    berry_hi = hex_lin("#f04930")
    for _ in range(8):
        bx = cx + rng.uniform(-spread * 0.58, spread * 0.58)
        bz = cz + rng.uniform(-spread * 0.28, spread * 0.52)
        by = cy + height * rng.uniform(0.38, 0.85)
        r = rng.uniform(0.0095, 0.013)
        ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r)
        bverts = ret["verts"]
        for v in bverts:
            v.co = g2b(bx + v.co.x, by + v.co.y, bz + v.co.z)
        rgb = lerp_rgb(berry_lo, berry_hi, rng.uniform(0.25, 0.95))
        for v in bverts:
            for f in v.link_faces:
                for l in f.loops:
                    l[col] = (rgb[0], rgb[1], rgb[2], 0.35)


def add_herb_tuft(
    bm: bmesh.types.BMesh,
    rng: random.Random,
    cx: float,
    cy: float,
    cz: float,
    height: float,
    spread: float,
    base_rgb: tuple[float, float, float],
    tip_rgb: tuple[float, float, float],
) -> None:
    """Dense fresh culinary herb / microgreen tuft."""
    for i in range(24):
        yaw = rng.uniform(0.0, 2.0 * math.pi)
        r_off = rng.uniform(0.0, spread * 0.48)
        ox = cx + math.sin(yaw) * r_off
        oz = cz + math.cos(yaw) * r_off
        add_curved_leaf(
            bm,
            (ox, cy + 0.006, oz),
            yaw=yaw + rng.uniform(-0.4, 0.4),
            pitch=rng.uniform(0.70, 1.32),
            length=height * rng.uniform(0.68, 1.08),
            width=spread * rng.uniform(0.22, 0.34),
            droop=0.24,
            ruffle=0.004,
            base_rgb=base_rgb,
            tip_rgb=tip_rgb,
            segs=3,
            sway_scale=0.9,
        )


def build_edible_plants() -> bpy.types.Object:
    """Lush edible crops across all 5 shelves (strictly inside x in [-0.955, +0.955], NO side plants)."""
    rng = random.Random(42)
    bm = bmesh.new()

    green_base = hex_lin("#2e6e22")
    green_tip = hex_lin("#72bd3c")
    red_base = hex_lin("#3d6b2d")
    red_tip = hex_lin("#9e2940")
    basil_base = hex_lin("#225e26")
    basil_tip = hex_lin("#4e9e3c")
    kale_base = hex_lin("#1f543b")
    kale_tip = hex_lin("#46914c")
    herb_base = hex_lin("#347328")
    herb_tip = hex_lin("#7ec447")

    # Row 0 (tank deck tray y=1.070, z=0.21, x in [-0.89, +0.89]): lush herbs, basil & butterhead lettuce
    for i in range(16):
        cx = -0.88 + i * (1.76 / 15.0)
        cz = 0.21 + rng.uniform(-0.025, 0.025)
        if i % 3 == 0:
            add_basil_or_kale(bm, rng, cx, 1.070, cz, 0.175, 0.098, basil_base, basil_tip, stems=6)
        elif i % 3 == 1:
            add_rosette_plant(bm, rng, cx, 1.070, cz, 0.110, 0.14, green_base, green_tip, count=24)
        else:
            add_herb_tuft(bm, rng, cx, 1.070, cz, 0.165, 0.098, herb_base, herb_tip)
        if i % 2 == 0:
            add_herb_tuft(bm, rng, cx + 0.02, 1.070, 0.28, 0.125, 0.075, herb_base, herb_tip)

    # Row 1 (y=1.395, z=0.17): green lettuce left, cherry tomatoes mid, red oak-leaf lettuce right!
    for i in range(15):
        cx = -0.88 + i * (1.76 / 14.0)
        cz = 0.175 + rng.uniform(-0.015, 0.015)
        if i <= 4:
            add_rosette_plant(bm, rng, cx, 1.395, cz, 0.108, 0.15, green_base, green_tip, count=24)
        elif i <= 8:
            add_cherry_tomato_cluster(bm, rng, cx, 1.395, cz, 0.175, 0.092)
        else:
            add_rosette_plant(bm, rng, cx, 1.395, cz, 0.110, 0.15, red_base, red_tip, count=26, ruffle=0.010)

    # Row 2 (y=1.735, z=0.17): kale/arugula + cherry tomatoes + butterhead lettuce
    for i in range(15):
        cx = -0.88 + i * (1.76 / 14.0)
        cz = 0.175 + rng.uniform(-0.015, 0.015)
        if i in (4, 5, 6):
            add_cherry_tomato_cluster(bm, rng, cx, 1.735, cz, 0.175, 0.092)
        elif i % 2 == 0:
            add_basil_or_kale(bm, rng, cx, 1.735, cz, 0.175, 0.095, kale_base, kale_tip, stems=6, ruffle=0.008)
        else:
            add_rosette_plant(bm, rng, cx, 1.735, cz, 0.108, 0.14, green_base, green_tip, count=24)

    # Row 3 (y=2.075, z=0.17): green lettuce + ruby oak-leaf accent + sweet basil
    for i in range(15):
        cx = -0.88 + i * (1.76 / 14.0)
        cz = 0.175 + rng.uniform(-0.015, 0.015)
        if i in (4, 5, 6, 7):
            add_rosette_plant(bm, rng, cx, 2.075, cz, 0.110, 0.15, red_base, red_tip, count=26, ruffle=0.010)
        elif i >= 10:
            add_basil_or_kale(bm, rng, cx, 2.075, cz, 0.175, 0.095, basil_base, basil_tip, stems=6)
        else:
            add_rosette_plant(bm, rng, cx, 2.075, cz, 0.108, 0.14, green_base, green_tip, count=24)

    # Row 4 (top shelf y=2.415, z=0.17): dense crisp herbs, baby greens, and parsley/cilantro
    for i in range(16):
        cx = -0.88 + i * (1.76 / 15.0)
        cz = 0.175 + rng.uniform(-0.015, 0.015)
        if i % 2 == 0:
            add_herb_tuft(bm, rng, cx, 2.415, cz, 0.175, 0.095, herb_base, herb_tip)
        else:
            add_basil_or_kale(bm, rng, cx, 2.415, cz, 0.175, 0.092, kale_base, kale_tip, stems=6)

    # Safety clamp: keep every vertex strictly inside lx in [-0.955, +0.955] and shelf height bands
    for v in bm.verts:
        v.co.x = max(-0.955, min(0.955, v.co.x))
        # By = -lz: keep forward extent safe inside trough fronts (lz <= 0.35 on Row 0, <= 0.285 on Rows 1-4)
        max_lz = 0.345 if v.co.z < 1.30 else 0.280
        v.co.y = max(-max_lz, min(-0.058, v.co.y))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("EdiblePlants", bm, ensure_col=True)


# --- Sculpted swimming fish templates ---------------------------------------------------------


def build_fish_mesh(
    name: str,
    length: float,
    height: float,
    width: float,
    primary_hex: str,
    belly_hex: str,
    accent_hex: str,
    calico: bool = False,
) -> bpy.types.Object:
    """Sculpt a streamlined swimming fish centered at (0,0,0), nose at Godot +Z (Blender -Y), tail at Godot -Z."""
    bm = bmesh.new()
    col = get_col_layer(bm)

    c_pri = hex_lin(primary_hex)
    c_bel = hex_lin(belly_hex)
    c_acc = hex_lin(accent_hex)
    c_eye = hex_lin("#100c18")

    # Body longitudinal profile from nose (t=0, Godot +Z = +length*0.5) to tail base (t=1, Godot -Z = -length*0.32)
    z_nose = length * 0.50
    z_ped = -length * 0.30
    n_len = 12
    n_rad = 12
    rings = []
    ring_colors = []

    for i in range(n_len + 1):
        t = i / n_len
        lz = z_nose + (z_ped - z_nose) * t
        # Smooth teardrop profile: rounds at nose, fullest at t=0.30, tapers to caudal peduncle
        if t < 0.30:
            env = math.sin((t / 0.30) * math.pi * 0.5) ** 0.72
        else:
            u = (t - 0.30) / 0.70
            env = (math.cos(u * math.pi * 0.42) ** 1.15) * 0.90 + 0.12
        rx = width * 0.5 * max(0.06, env)
        ry = height * 0.5 * max(0.10, env)
        ring = []
        rcols = []
        for s in range(n_rad):
            a = 2.0 * math.pi * s / n_rad
            vx = math.cos(a) * rx
            vy = math.sin(a) * ry
            ring.append(bm.verts.new(g2b(vx, vy, lz)))
            # Color pattern: rich orange/gold dorsal, lighter warm belly, optional white/coral koi patches
            vy_norm = math.sin(a)
            base_c = lerp_rgb(c_bel, c_pri, max(0.0, min(1.0, vy_norm * 0.55 + 0.52)))
            if calico and (0.28 < t < 0.48 or 0.68 < t < 0.84) and vy_norm > -0.15:
                base_c = lerp_rgb(base_c, c_acc, 0.85)
            elif not calico and t > 0.62:
                base_c = lerp_rgb(base_c, c_acc, (t - 0.62) * 1.8)
            rcols.append((base_c[0], base_c[1], base_c[2], 1.0))
        rings.append(ring)
        ring_colors.append(rcols)

    # Nose cap
    nose_v = bm.verts.new(g2b(0.0, 0.0, z_nose + length * 0.015))
    tail_v = bm.verts.new(g2b(0.0, 0.0, z_ped - 0.002))
    for s in range(n_rad):
        s1 = (s + 1) % n_rad
        f = bm.faces.new([nose_v, rings[0][s1], rings[0][s]])
        for l in f.loops:
            l[col] = ring_colors[0][s]
    for i in range(n_len):
        for s in range(n_rad):
            s1 = (s + 1) % n_rad
            f = bm.faces.new([rings[i][s], rings[i][s1], rings[i + 1][s1], rings[i + 1][s]])
            f.loops[0][col] = ring_colors[i][s]
            f.loops[1][col] = ring_colors[i][s1]
            f.loops[2][col] = ring_colors[i + 1][s1]
            f.loops[3][col] = ring_colors[i + 1][s]
    for s in range(n_rad):
        s1 = (s + 1) % n_rad
        f = bm.faces.new([rings[-1][s], rings[-1][s1], tail_v])
        for l in f.loops:
            l[col] = ring_colors[-1][s]

    # Forked flowing caudal tail fin (Godot -Z from z_ped to -length*0.56)
    z_tail_end = -length * 0.56
    z_fork = -length * 0.45
    fin_c = (c_acc[0], c_acc[1], c_acc[2], 1.0)
    tail_pts = [
        (0.0, height * 0.10, z_ped),
        (0.0, height * 0.52, z_tail_end),
        (0.0, 0.0, z_fork),
        (0.0, -height * 0.50, z_tail_end),
        (0.0, -height * 0.10, z_ped),
    ]
    tv = [bm.verts.new(g2b(*p)) for p in tail_pts]
    for tri in ((0, 1, 2), (0, 2, 4), (4, 2, 3)):
        f = bm.faces.new([tv[tri[0]], tv[tri[1]], tv[tri[2]]])
        for l in f.loops:
            l[col] = fin_c

    # Dorsal fin
    dv = [
        bm.verts.new(g2b(0.0, height * 0.40, length * 0.14)),
        bm.verts.new(g2b(0.0, height * 0.82, length * 0.02)),
        bm.verts.new(g2b(0.0, height * 0.68, -length * 0.14)),
        bm.verts.new(g2b(0.0, height * 0.28, -length * 0.12)),
    ]
    f = bm.faces.new(dv)
    for l in f.loops:
        l[col] = fin_c

    # Paired pectoral fins
    for sx in (-1.0, 1.0):
        pv = [
            bm.verts.new(g2b(sx * width * 0.42, -height * 0.12, length * 0.22)),
            bm.verts.new(g2b(sx * width * 1.15, -height * 0.26, length * 0.06)),
            bm.verts.new(g2b(sx * width * 0.85, -height * 0.24, -length * 0.02)),
            bm.verts.new(g2b(sx * width * 0.42, -height * 0.18, length * 0.10)),
        ]
        f = bm.faces.new(pv)
        for l in f.loops:
            l[col] = fin_c

    # Eyes
    eye_r = height * 0.09
    for sx in (-1.0, 1.0):
        ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=eye_r)
        for v in ret["verts"]:
            v.co = g2b(sx * width * 0.34 + v.co.x, height * 0.10 + v.co.y, length * 0.36 + v.co.z)
        for v in ret["verts"]:
            for ef in v.link_faces:
                for l in ef.loops:
                    l[col] = (c_eye[0], c_eye[1], c_eye[2], 1.0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object(name, bm, ensure_col=True)


# --- UV Atlas, Cycles AO Bake, and GLB Export -------------------------------------------------


def smart_uv_and_remap(obj: bpy.types.Object, u0: float, u1: float, v0: float, v1: float) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.01)
    bpy.ops.object.mode_set(mode="OBJECT")

    uv_layer = obj.data.uv_layers.active.data
    du = u1 - u0
    dv = v1 - v0
    for loop_uv in uv_layer:
        u, v = loop_uv.uv
        loop_uv.uv = (u0 + u * du, v0 + v * dv)


def bake_shared_ao(objs: list[bpy.types.Object]) -> None:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = AO_SAMPLES
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.use_denoising = False

    if scene.world is None:
        scene.world = bpy.data.worlds.new("AOWorld")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
        bg.inputs["Strength"].default_value = 1.0
    scene.world.light_settings.distance = 0.45

    ao_img = bpy.data.images.new("HydroponicsAO", width=AO_SIZE, height=AO_SIZE, alpha=False)
    ao_img.colorspace_settings.name = "Non-Color"

    mat = bpy.data.materials.new("BakeMat")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    tex_node = nodes.new("ShaderNodeTexImage")
    tex_node.image = ao_img
    tex_node.select = True
    nodes.active = tex_node

    scene.render.bake.margin = 6
    scene.render.bake.margin_type = "EXTEND"

    for idx, obj in enumerate(objs):
        obj.data.materials.append(mat)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        scene.render.bake.use_clear = (idx == 0)
        bpy.ops.object.bake(type="AO")
        obj.data.materials.clear()

    ao_img.filepath_raw = str(AO_PNG_TMP)
    ao_img.file_format = "PNG"
    ao_img.save()
    bpy.data.materials.remove(mat)


def convert_ao_to_webp() -> None:
    import subprocess

    py = Path("/home/marcos/lab/comfyui/.venv/bin/python")
    if not py.is_file():
        raise RuntimeError(f"Pillow python not found at {py}")
    subprocess.run(
        [
            str(py),
            "-c",
            (
                "from PIL import Image; "
                f"im = Image.open('{AO_PNG_TMP}').convert('L'); "
                f"im.save('{AO_WEBP_PATH}', 'WEBP', quality=90, method=6)"
            ),
        ],
        check=True,
    )
    AO_PNG_TMP.unlink(missing_ok=True)


def verify_and_log(objs: list[bpy.types.Object], require_uv_names: set[str]) -> None:
    for obj in objs:
        mesh = obj.data
        if obj.name in require_uv_names:
            assert len(mesh.uv_layers) >= 1, f"Missing UV layer on {obj.name}"
        xs = [v.co.x for v in mesh.vertices]
        ys = [v.co.y for v in mesh.vertices]
        zs = [v.co.z for v in mesh.vertices]
        for val in xs + ys + zs:
            if math.isnan(val) or math.isinf(val):
                raise RuntimeError(f"NaN/Inf detected in {obj.name}")
        tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
        print(
            f"{obj.name}: {len(mesh.vertices)} verts, {tris} tris, "
            f"Godot X=[{min(xs):.3f}, {max(xs):.3f}], "
            f"Y=[{min(zs):.3f}, {max(zs):.3f}], "
            f"Z=[{-max(ys):.3f}, {-min(ys):.3f}]"
        )


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    BLEND_PATH.parent.mkdir(parents=True, exist_ok=True)

    reset_scene()

    body = build_cabinet_body()
    back = build_back_panel()
    troughs = build_troughs()
    metal = build_brushed_metal()
    grow_lights, tank_light = build_glow_bars()
    tank_glass = build_tank_glass()
    tank_water = build_tank_water()
    aquascape = add_aquascape()
    fish_koi = build_fish_mesh("FishKoi", 0.120, 0.042, 0.028, "#de4206", "#f08f18", "#f2dfd0", calico=True)
    fish_small = build_fish_mesh("FishSmall", 0.075, 0.025, 0.016, "#e85808", "#f0a629", "#c42008", calico=False)

    # 4 non-overlapping AO atlas quadrants (2048x2048)
    smart_uv_and_remap(body, 0.005, 0.495, 0.005, 0.495)
    smart_uv_and_remap(troughs, 0.505, 0.995, 0.005, 0.495)
    smart_uv_and_remap(back, 0.005, 0.495, 0.505, 0.995)
    smart_uv_and_remap(metal, 0.505, 0.995, 0.505, 0.995)

    non_ao = [
        grow_lights, tank_light, tank_glass, tank_water,
        aquascape, fish_koi, fish_small,
    ]
    for obj in non_ao:
        obj.hide_render = True
    bake_shared_ao([body, troughs, back, metal])
    for obj in non_ao:
        obj.hide_render = False

    convert_ao_to_webp()
    all_objs = [body, back, troughs, metal] + non_ao
    verify_and_log(all_objs, {"CabinetBody", "BackPanel", "Troughs", "BrushedMetal"})

    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_PATH))
    bpy.ops.export_scene.gltf(
        filepath=str(GLB_PATH),
        export_format="GLB",
        use_selection=False,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="NONE",
        export_vertex_color="ACTIVE",
        export_active_vertex_color_when_no_material=True,
        export_attributes=True,
    )
    print(f"Saved {BLEND_PATH}, {GLB_PATH}, {AO_WEBP_PATH}")


if __name__ == "__main__":
    main()
