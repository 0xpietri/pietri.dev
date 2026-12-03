"""Build the integrated floating hydroponic + technical L-module in Blender 5.3,
bake shared Cycles AO for architectural surfaces, and export hydroponics.glb.

Origin in main.tscn is (3.0, 0.0, 2.696) rotated -90 deg around Y so:
    Godot local +X = world +Z (lx=-0.812 -> world_z=1.884, lx=+0.812 -> world_z=3.508)
    Godot local +Y = world +Y (height)
    Godot local +Z = world -X (depth into room from +X wall at wx=3.0)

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
from mathutils import Vector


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

BACK_TILT_TAN = math.tan(math.radians(20.0))
BACK_SILL = 1.050
BACK_WALL_WZ = 4.383
HYDRO_ORIGIN_WZ = 2.696

# Exact world-aligned span constants (origin at wx=3.0, wz=2.696):
LX_FRONT = -0.812       # world_z = 1.884 m (front line of mesa voladora)
LX_UPPER_BACK = 0.812   # world_z = 3.508 m (front plane of Kitchen upper bay)
LX_LOWER_BACK = 1.027   # world_z = 3.723 m (front plane of prolonged pecera)
LZ_WINDOW_STOP = 0.650  # world_x = 2.350 m (4 cm clear of back window frame at 2.310 m)

CONSOLE_Y0 = 1.050
CONSOLE_Y1 = 1.390
CONSOLE_Z0 = 0.620
CONSOLE_Z1 = 0.300
SLOPE_DY = CONSOLE_Y1 - CONSOLE_Y0
SLOPE_DZ = CONSOLE_Z0 - CONSOLE_Z1
SLOPE_LEN = math.hypot(SLOPE_DY, SLOPE_DZ)

SHELF_Y_BOTS = (1.395, 1.740, 2.085)
# Centered symmetrically on [-0.812, +1.027] (midpoint = +0.1075)
HOLO_XS = (-0.508, -0.098, 0.312, 0.722)
HOLO_WIDTH = 0.366


def lx_wall(y: float) -> float:
    """Local +X coordinate of the room's 20-deg slanted back wall at height y."""
    wz = BACK_WALL_WZ - max(0.0, y - BACK_SILL) * BACK_TILT_TAN
    return wz - HYDRO_ORIGIN_WZ


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def g2b(lx: float, ly: float, lz: float) -> Vector:
    """Convert Godot local coords (lx, ly, lz) -> Blender (bx, by, bz) for export_yup=True."""
    return Vector((lx, -lz, ly))


def srgb_chan(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_lin(h: str) -> tuple[float, float, float]:
    h = h.lstrip("#")
    return (srgb_chan(int(h[0:2], 16) / 255.0), srgb_chan(int(h[2:4], 16) / 255.0), srgb_chan(int(h[4:6], 16) / 255.0))


def lerp_rgb(a: tuple[float, float, float], b: tuple[float, float, float], t: float) -> tuple[float, float, float]:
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
    for idxs in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)):
        f = bm.faces.new([verts[i] for i in idxs])
        f[zone_layer] = zone
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer


def make_slanted_x_box_godot(
    x0: float,
    x1_bot: float,
    x1_top: float,
    y0: float,
    y1: float,
    z0: float,
    z1: float,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    """Create a box whose +X end slopes from x1_bot (at y0) to x1_top (at y1)."""
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")
    verts = [
        bm.verts.new(g2b(x0, y0, z0)),
        bm.verts.new(g2b(x1_bot, y0, z0)),
        bm.verts.new(g2b(x1_bot, y0, z1)),
        bm.verts.new(g2b(x0, y0, z1)),
        bm.verts.new(g2b(x0, y1, z0)),
        bm.verts.new(g2b(x1_top, y1, z0)),
        bm.verts.new(g2b(x1_top, y1, z1)),
        bm.verts.new(g2b(x0, y1, z1)),
    ]
    for idxs in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)):
        f = bm.faces.new([verts[i] for i in idxs])
        f[zone_layer] = zone
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer


def make_l_prism_godot(
    x_front: float,
    x_inner: float,
    x_back: float,
    z_wall: float,
    z_inner: float,
    z_end: float,
    y0: float,
    y1: float,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    """Create a single seamless monolithic L-prism in Godot XZ extruded over [y0, y1].

    Arm 1 runs along +X wall: x in [x_front, x_back], z in [z_wall, z_inner].
    Arm 2 turns 90 deg along slanted back wall: x in [x_inner, x_back], z in [z_wall, z_end].
    Top and bottom caps are split cleanly into 3 convex quads so sharp bevels apply ONLY
    to the true perimeter and inner L-corner with zero seams.
    """
    pts_xz = [
        (x_front, z_wall),  # 0: A
        (x_inner, z_wall),  # 1: B
        (x_back, z_wall),   # 2: C
        (x_back, z_inner),  # 3: D
        (x_back, z_end),    # 4: E
        (x_inner, z_end),   # 5: F
        (x_inner, z_inner), # 6: G (inner L-corner)
        (x_front, z_inner), # 7: H
    ]
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")
    bot = [bm.verts.new(g2b(px, y0, pz)) for px, pz in pts_xz]
    top = [bm.verts.new(g2b(px, y1, pz)) for px, pz in pts_xz]

    for quad in ((0, 1, 6, 7), (1, 2, 3, 6), (6, 3, 4, 5)):
        ft = bm.faces.new([top[i] for i in quad])
        ft[zone_layer] = zone
        fb = bm.faces.new([bot[i] for i in reversed(quad)])
        fb[zone_layer] = zone

    n = len(pts_xz)
    for i in range(n):
        j = (i + 1) % n
        fs = bm.faces.new([bot[i], bot[j], top[j], top[i]])
        fs[zone_layer] = zone

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer


def make_sloped_console_godot(
    x0: float,
    x1: float,
    y0: float,
    y1: float,
    z_back: float,
    z_front_bot: float,
    z_front_top: float,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    """Create a prism whose front +Z face slopes from z_front_bot (at y0) to z_front_top (at y1)."""
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")
    verts = [
        bm.verts.new(g2b(x0, y0, z_back)),
        bm.verts.new(g2b(x1, y0, z_back)),
        bm.verts.new(g2b(x1, y0, z_front_bot)),
        bm.verts.new(g2b(x0, y0, z_front_bot)),
        bm.verts.new(g2b(x0, y1, z_back)),
        bm.verts.new(g2b(x1, y1, z_back)),
        bm.verts.new(g2b(x1, y1, z_front_top)),
        bm.verts.new(g2b(x0, y1, z_front_top)),
    ]
    for idxs in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)):
        f = bm.faces.new([verts[i] for i in idxs])
        f[zone_layer] = zone
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer


def find_face_by_normal(bm: bmesh.types.BMesh, target_n: Vector) -> bmesh.types.BMFace:
    best_f = None
    best_dot = -2.0
    for f in bm.faces:
        d = f.normal.dot(target_n)
        if d > best_dot:
            best_dot = d
            best_f = f
    assert best_f is not None
    return best_f


def recess_face_blender(
    bm: bmesh.types.BMesh,
    zone_layer: bmesh.types.BMLayerItem,
    blender_normal: Vector,
    margin_u: float,
    margin_v: float,
    depth: float,
    recess_zone: float,
) -> None:
    """Replace a rectangular face (given its Blender-space normal) with a chamfered recessed pocket."""
    face = find_face_by_normal(bm, blender_normal.normalized())
    outer_zone = face[zone_layer]
    loops = list(face.loops)
    assert len(loops) == 4
    outer_verts = [l.vert for l in loops]
    pts = [v.co.copy() for v in outer_verts]
    center = sum(pts, Vector((0.0, 0.0, 0.0))) / 4.0

    e0 = (pts[1] - pts[0]).normalized()
    e1 = face.normal.cross(e0).normalized()

    half_u = max(abs((p - center).dot(e0)) for p in pts)
    half_v = max(abs((p - center).dot(e1)) for p in pts)
    in_u = max(half_u - margin_u, 0.01)
    in_v = max(half_v - margin_v, 0.01)

    inner_verts, rim_verts = [], []
    for p in pts:
        rel = p - center
        su = 1.0 if rel.dot(e0) >= 0.0 else -1.0
        sv = 1.0 if rel.dot(e1) >= 0.0 else -1.0
        inner_verts.append(bm.verts.new(center + e0 * (su * in_u) + e1 * (sv * in_v) - face.normal * depth))
        rim_verts.append(bm.verts.new(center + e0 * (su * in_u) + e1 * (sv * in_v)))

    bm.faces.remove(face)

    for i in range(4):
        j = (i + 1) % 4
        f_border = bm.faces.new([outer_verts[i], outer_verts[j], rim_verts[j], rim_verts[i]])
        f_border[zone_layer] = outer_zone
        f_reveal = bm.faces.new([rim_verts[i], rim_verts[j], inner_verts[j], inner_verts[i]])
        f_reveal[zone_layer] = recess_zone

    f_back = bm.faces.new(inner_verts)
    f_back[zone_layer] = recess_zone
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def make_cylinder_godot(
    cx: float,
    cy0: float,
    cy1: float,
    cz: float,
    radius: float,
    segs: int = 16,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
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

    vert_map = {v: dst.verts.new(v.co) for v in src.verts}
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


# --- Architectural Structure ------------------------------------------------------------------


def build_cabinet_body() -> bpy.types.Object:
    """Floating pecera cradle & opaque back/corner partition, upper ceiling-integrated L-bay, and front L-pillar."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    def add_box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, zone: float = 0.0, bw: float = BEVEL_WIDTH) -> None:
        bm, zl = make_box_godot(x0, x1, y0, y1, z0, z1, zone=zone)
        parts.append((bm, zl, bw))

    def add_front(x0: float, x1: float, y0: float, y1: float, z1: float = 0.620) -> None:
        bm, zl = make_box_godot(x0, x1, y0, y1, 0.594, z1, zone=0.0)
        recess_face_blender(bm, zl, Vector((0.0, -1.0, 0.0)), 0.018, 0.018, 0.004, recess_zone=0.5)
        parts.append((bm, zl, 0.0035))

    # 1. Floating panoramic pecera cradle directly under the diagonal holo console (lx in [-0.812, +1.027], y in [0.180, 1.048])
    add_box(LX_FRONT + 0.012, LX_LOWER_BACK, 0.180, 0.215, 0.045, 0.560, zone=1.0, bw=0.004)
    add_box(LX_FRONT, LX_LOWER_BACK, 0.215, 0.340, 0.000, 0.612, zone=0.0)
    add_front(-0.798, -0.205, 0.222, 0.334)
    add_front(-0.195, 0.400, 0.222, 0.334)
    add_front(0.410, 1.002, 0.222, 0.334)
    # Recessed -X end trim panel under glass corner
    bm_end, zl_end = make_box_godot(LX_FRONT, LX_FRONT + 0.008, 0.222, 0.334, 0.016, 0.608, zone=0.0)
    recess_face_blender(bm_end, zl_end, Vector((-1.0, 0.0, 0.0)), 0.018, 0.018, 0.004, recess_zone=0.5)
    parts.append((bm_end, zl_end, 0.0035))
    # Opaque dark aquarium interior backing (+X wall side) + right (+X_local) wall abutting corner drawers
    add_box(LX_FRONT + 0.008, LX_LOWER_BACK, 0.340, 1.046, 0.000, 0.036, zone=1.0)
    add_box(LX_LOWER_BACK - 0.022, LX_LOWER_BACK, 0.340, 1.046, 0.000, 0.612, zone=1.0)
    # Slim opaque cap baffle directly above pecera glass / below diagonal console
    add_box(LX_FRONT, LX_LOWER_BACK, 1.044, 1.050, 0.000, 0.604, zone=1.0, bw=0.0015)

    # 2. Top L-bay flush against ceiling (y in [2.430, 3.200], z in [0.000, 0.440], x in [-0.812, +0.812]).
    # Joins Kitchen's upper bay seamlessly at world_z = 3.508!
    add_box(LX_FRONT, LX_UPPER_BACK, 3.050, 3.200, 0.000, 0.440, zone=1.0)
    add_box(LX_FRONT, LX_UPPER_BACK, 3.015, 3.050, 0.395, 0.440, zone=1.0)
    add_box(LX_FRONT + 0.045, LX_UPPER_BACK, 3.015, 3.050, 0.000, 0.395, zone=0.5)

    add_box(LX_FRONT, LX_UPPER_BACK, 2.430, 2.580, 0.000, 0.440, zone=1.0)
    add_box(LX_FRONT, LX_UPPER_BACK, 2.580, 2.615, 0.395, 0.440, zone=1.0)
    add_box(LX_FRONT + 0.045, LX_UPPER_BACK, 2.580, 2.615, 0.000, 0.395, zone=0.5)

    add_box(LX_FRONT, LX_FRONT + 0.045, 2.580, 3.050, 0.000, 0.440, zone=1.0)

    # 3. Front framing pillar only (no rear corner pillar interrupting the L-shelves!)
    add_box(LX_FRONT, LX_FRONT + 0.045, 1.390, 2.430, 0.000, 0.145, zone=1.0)

    return assemble_beveled_parts("CabinetBody", parts)


def build_tech_metal() -> bpy.types.Object:
    """Reduced matte dark metal 43.3-deg diagonal holo console + back-corner drawer service block."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    def add_box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, zone: float = 0.0, bw: float = BEVEL_WIDTH) -> None:
        bm, zl = make_box_godot(x0, x1, y0, y1, z0, z1, zone=zone)
        parts.append((bm, zl, bw))

    # 1. Back-corner floating technical drawer chassis (y in [0.180, 1.050], lx in [+1.027, +1.669], lz in [0.000, 0.620])
    # Positioned directly beside the relocated fold-up desayunador so its drawers slide out underneath it (+Z_local / -X_world).
    x_sill = lx_wall(1.050) - 0.018
    x_top_c = lx_wall(1.390) - 0.018
    x_inner_corner = (lx_wall(1.475) - 0.028) - 0.240  # Matches Shelf 0 L-return inner edge (1.264)

    add_box(LX_LOWER_BACK, x_sill - 0.014, 0.180, 0.215, 0.045, 0.560, zone=1.0, bw=0.004)
    add_box(LX_LOWER_BACK, x_sill, 0.215, 1.050, 0.000, 0.590, zone=0.5)

    # 3 wide industrial drawers on +Z_local face opening directly underneath the fold-up desayunador
    for dy0, dy1 in ((0.228, 0.490), (0.502, 0.764), (0.776, 1.038)):
        bm_d, zl_d = make_box_godot(LX_LOWER_BACK + 0.014, x_sill - 0.014, dy0, dy1, 0.588, 0.620, zone=0.0)
        recess_face_blender(bm_d, zl_d, Vector((0.0, -1.0, 0.0)), 0.026, 0.024, 0.005, recess_zone=0.5)
        parts.append((bm_d, zl_d, 0.0035))

    # Side trim accent panel on -X_local (wz=3.723) where corner block meets pecera right wall
    add_box(LX_LOWER_BACK - 0.004, LX_LOWER_BACK + 0.010, 0.220, 1.046, 0.020, 0.610, zone=0.0, bw=0.003)

    # 2. 43.3-deg diagonal holographic console prism over the pecera (lx in [-0.812, +1.264], y in [1.050, 1.390])
    # Continues cleanly from pecera front all the way to the corner riser block at lx = 1.264.
    bm_c, zl_c = make_sloped_console_godot(
        LX_FRONT, x_inner_corner, CONSOLE_Y0, CONSOLE_Y1, 0.000, CONSOLE_Z0, CONSOLE_Z1, zone=0.5
    )
    parts.append((bm_c, zl_c, BEVEL_WIDTH))

    for ex0, ex1 in ((LX_FRONT, LX_FRONT + 0.036), (x_inner_corner - 0.036, x_inner_corner)):
        bm_ck, zl_ck = make_sloped_console_godot(
            ex0, ex1, CONSOLE_Y0 + 0.002, CONSOLE_Y1, 0.260, CONSOLE_Z0 + 0.008, CONSOLE_Z1 + 0.008, zone=0.0
        )
        parts.append((bm_ck, zl_ck, 0.0035))

    add_box(LX_FRONT, x_inner_corner, CONSOLE_Y0 + 0.002, CONSOLE_Y0 + 0.028, CONSOLE_Z0 - 0.025, CONSOLE_Z0 + 0.008, zone=0.0, bw=0.003)
    add_box(LX_FRONT, x_inner_corner, CONSOLE_Y1 - 0.022, CONSOLE_Y1, 0.000, CONSOLE_Z1 + 0.008, zone=0.0, bw=0.003)

    # 3. Upper corner service tower (y in [1.050, 1.390], lx in [1.264, x_top_c]) right under Shelf 0's back-wall L-return
    bm_up, zl_up = make_slanted_x_box_godot(x_inner_corner, x_sill, x_top_c, CONSOLE_Y0, CONSOLE_Y1, 0.000, 0.590, zone=0.5)
    parts.append((bm_up, zl_up, BEVEL_WIDTH))

    # Recessed +Z_local service hatch + louver vents facing above/behind the fold-up desayunador
    bm_h, zl_h = make_box_godot(x_inner_corner + 0.014, x_top_c - 0.014, 1.060, 1.378, 0.588, 0.620, zone=0.0)
    recess_face_blender(bm_h, zl_h, Vector((0.0, -1.0, 0.0)), 0.024, 0.024, 0.005, recess_zone=0.5)
    parts.append((bm_h, zl_h, 0.0035))
    for ly_rib in (1.135, 1.168, 1.201, 1.234):
        add_box(x_inner_corner + 0.068, x_top_c - 0.048, ly_rib - 0.007, ly_rib + 0.007, 0.612, 0.620, zone=1.0, bw=0.0012)

    # Recessed -X_local modular inspection panel (lx = 1.264) facing toward the diagonal console
    add_box(x_inner_corner - 0.012, x_inner_corner + 0.002, 1.060, 1.378, 0.312, 0.586, zone=0.0, bw=0.003)

    return assemble_beveled_parts("TechMetal", parts)


def build_back_panel() -> bpy.types.Object:
    """Modular dark plum backing behind the 3 lower L-shelves (reaching the slanted back wall) & top L-bay."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    # 1. Lower 3-shelf backing extending cleanly to the 20-deg slanted back wall (clearance 1.6 cm)
    x_bot = lx_wall(1.390) - 0.016
    x_top = lx_wall(2.430) - 0.016
    bm, zl = make_slanted_x_box_godot(LX_FRONT + 0.045, x_bot, x_top, 1.390, 2.430, 0.000, 0.016, zone=0.5)
    parts.append((bm, zl, BEVEL_WIDTH))

    for x0, x1 in ((-0.764, -0.145), (-0.139, 0.480), (0.486, 1.120)):
        bm, zl = make_box_godot(x0, x1, 1.394, 2.426, 0.016, 0.028, zone=0.0)
        parts.append((bm, zl, 0.004))
    bm_end, zl_end = make_slanted_x_box_godot(1.126, x_bot - 0.004, x_top - 0.004, 1.394, 2.426, 0.016, 0.028, zone=0.0)
    parts.append((bm_end, zl_end, 0.004))

    # 2. Top L-bay backing (x in [-0.767, +0.812], y in [2.615, 3.015])
    bm, zl = make_box_godot(LX_FRONT + 0.045, LX_UPPER_BACK, 2.615, 3.015, 0.000, 0.016, zone=0.5)
    parts.append((bm, zl, BEVEL_WIDTH))
    for x0, x1 in ((-0.764, -0.256), (-0.250, 0.250), (0.256, LX_UPPER_BACK - 0.002)):
        bm, zl = make_box_godot(x0, x1, 2.618, 3.012, 0.016, 0.028, zone=0.0)
        parts.append((bm, zl, 0.004))

    return assemble_beveled_parts("BackPanel", parts)


def build_troughs() -> bpy.types.Object:
    """3 monolithic L-shaped lower NFT troughs reaching the window + 1 top L-bay trough meeting Kitchen flush."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    # 3 lower L-shaped troughs (y_bot..y_bot+0.080), turning along slanted back wall up to window (lz=0.650)
    for yb in SHELF_Y_BOTS:
        yt = yb + 0.080
        x_back = lx_wall(yt) - 0.028
        x_inner = x_back - 0.240

        # Nested underside L return pan
        bm_pan, zl_pan = make_l_prism_godot(
            -0.750, x_inner + 0.035, x_back - 0.005,
            0.055, 0.250, LZ_WINDOW_STOP - 0.006,
            yb, yb + 0.014, zone=0.5,
        )
        parts.append((bm_pan, zl_pan, 0.003))

        # Main monolithic L-shaped satin front channel
        bm_ch, zl_ch = make_l_prism_godot(
            -0.755, x_inner, x_back,
            0.050, 0.290, LZ_WINDOW_STOP,
            yb + 0.012, yt, zone=0.0,
        )
        parts.append((bm_ch, zl_ch, 0.004))

        # Dark perforated hydro grow L-deck
        bm_dk, zl_dk = make_l_prism_godot(
            -0.740, x_inner + 0.015, x_back - 0.015,
            0.065, 0.275, LZ_WINDOW_STOP - 0.015,
            yt - 0.008, yt + 0.004, zone=1.0,
        )
        parts.append((bm_dk, zl_dk, 0.003))

        # Net-pot collars along +X wall arm (avoiding corner overlap with return arm)
        x_pot_end = x_inner + 0.120
        n_wall_pots = 14
        for i in range(n_wall_pots):
            cx = -0.66 + i * ((x_pot_end - (-0.66)) / (n_wall_pots - 1))
            bm, zl = make_ring_godot(cx, yt + 0.002, yt + 0.009, 0.17, 0.025, 0.037, segs=18, zone=1.0)
            parts.append((bm, zl, 0.0015))

        # Net-pot collars along back-wall L-return arm up to window
        cx_ret = (x_inner + x_back) * 0.5
        for cz_ret in (0.315, 0.445, 0.575):
            bm, zl = make_ring_godot(cx_ret, yt + 0.002, yt + 0.009, cz_ret, 0.025, 0.037, segs=18, zone=1.0)
            parts.append((bm, zl, 0.0015))

    # Top L-bay NFT trough meeting Kitchen's upper trough flush at wz = 3.561 (lx = +0.865, lz in [0.095, 0.309])
    bm, zl = make_box_godot(-0.755, 0.865, 2.615, 2.685, 0.095, 0.309, zone=0.0)
    parts.append((bm, zl, 0.004))
    bm, zl = make_box_godot(-0.740, 0.855, 2.678, 2.690, 0.109, 0.295, zone=1.0)
    parts.append((bm, zl, 0.003))
    for i in range(12):
        cx = -0.65 + i * (1.42 / 11.0)
        bm, zl = make_ring_godot(cx, 2.688, 2.696, 0.202, 0.025, 0.037, segs=18, zone=1.0)
        parts.append((bm, zl, 0.0015))

    return assemble_beveled_parts("Troughs", parts)


def _lower_bar_specs() -> list[tuple[float, float]]:
    """Return (y_center, x_return_center) for the 3 monolithic L-shaped lower grow bars."""
    return [
        (1.722, (lx_wall(1.820) - 0.028) - 0.120),
        (2.067, (lx_wall(2.165) - 0.028) - 0.120),
        (2.412, 1.040),  # Centered under Kitchen's floating upper shelf (wz=3.736) above Shelf 2
    ]


def build_brushed_metal() -> bpy.types.Object:
    """Front recirculation pipes, shelf brackets, drawer pulls, emitter bezels, and connected L-light housings."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    def add_box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, zone: float = 0.0, bw: float = SMALL_BEVEL_WIDTH) -> None:
        bm, zl = make_box_godot(x0, x1, y0, y1, z0, z1, zone=zone)
        parts.append((bm, zl, bw))

    # 1. Rear wall-anchor brackets under floating belly (pecera + corner technical module)
    for bx in (-0.55, 0.15, 0.80, 1.38):
        add_box(bx - 0.032, bx + 0.032, 0.175, 0.215, 0.015, 0.210, zone=0.8)

    # 2. Front vertical recirculation pipes + brackets (clean unobstructed L-corner on back wall!)
    px = -0.788
    bm, zl = make_cylinder_godot(px, 1.385, 2.435, 0.170, 0.016, segs=16, zone=0.0)
    parts.append((bm, zl, SMALL_BEVEL_WIDTH))
    bm, zl = make_cylinder_godot(px, 1.385, 2.435, 0.085, 0.009, segs=14, zone=0.0)
    parts.append((bm, zl, SMALL_BEVEL_WIDTH))
    for cy in (1.402, 2.420):
        bm, zl = make_cylinder_godot(px, cy - 0.012, cy + 0.012, 0.170, 0.022, segs=16, zone=0.5)
        parts.append((bm, zl, SMALL_BEVEL_WIDTH))
    for cy in (1.65, 2.15):
        bm, zl = make_cylinder_z_godot(px, cy, 0.030, 0.170, 0.008, segs=10, zone=0.5)
        parts.append((bm, zl, SMALL_BEVEL_WIDTH))

    for yb in SHELF_Y_BOTS:
        ty = yb + 0.045
        bm, zl = make_cylinder_godot(px, ty - 0.015, ty + 0.015, 0.170, 0.022, segs=16, zone=0.5)
        parts.append((bm, zl, SMALL_BEVEL_WIDTH))
        bm, zl = make_cylinder_x_godot(px, -0.750, ty, 0.170, 0.010, segs=12, zone=0.0)
        parts.append((bm, zl, SMALL_BEVEL_WIDTH))
        add_box(-0.782, -0.758, ty - 0.040, ty - 0.024, 0.026, 0.240, zone=0.5)

        # Cantilevered under-brackets supporting the back-wall L-return (clearing slanted back wall by 2 cm)
        x_wall_safe = lx_wall(yb) - 0.020
        x_inner = (lx_wall(yb + 0.080) - 0.028) - 0.240
        for bzc in (0.40, 0.57):
            add_box(x_inner + 0.035, x_wall_safe, yb - 0.016, yb, bzc - 0.012, bzc + 0.012, zone=0.5, bw=0.0015)

    # 3. Brushed-titanium pecera perimeter rim + corner drawer pulls & quick-release latches
    add_box(LX_FRONT, LX_LOWER_BACK - 0.018, 0.334, 0.352, 0.594, 0.620, zone=0.8, bw=0.0015)
    add_box(LX_FRONT, LX_FRONT + 0.024, 0.334, 0.352, 0.015, 0.620, zone=0.8, bw=0.0015)
    add_box(LX_FRONT, LX_LOWER_BACK - 0.018, 1.040, 1.050, 0.594, 0.620, zone=0.8, bw=0.0015)
    add_box(LX_FRONT, LX_FRONT + 0.024, 1.040, 1.050, 0.028, 0.620, zone=0.8, bw=0.0015)

    for dy in (0.435, 0.708, 0.982):
        add_box(1.220, 1.480, dy, dy + 0.016, 0.620, 0.635, zone=0.0, bw=0.0012)
    add_box(1.300, 1.440, 1.320, 1.336, 0.620, 0.634, zone=0.0, bw=0.0012)
    for cz in (1.078, 1.356):
        add_box(1.280, 1.306, cz - 0.010, cz + 0.010, 0.618, 0.628, zone=0.8, bw=0.001)

    # 4. 4 centered holographic emitter bezel housings along the lower rim of the 43.3-deg sloped console
    t_up = Vector((0.0, SLOPE_DY / SLOPE_LEN, -SLOPE_DZ / SLOPE_LEN))
    n_out = Vector((0.0, SLOPE_DZ / SLOPE_LEN, SLOPE_DY / SLOPE_LEN))
    p_base = Vector((0.0, CONSOLE_Y0, CONSOLE_Z0))
    for cx in HOLO_XS:
        hw = HOLO_WIDTH * 0.48
        s0, s1 = 0.018, 0.048
        d0, d1 = -0.002, 0.010
        bm = bmesh.new()
        zl = bm.faces.layers.float.new("zone")
        pts = [
            p_base + t_up * s0 + n_out * d0,
            p_base + t_up * s1 + n_out * d0,
            p_base + t_up * s1 + n_out * d1,
            p_base + t_up * s0 + n_out * d1,
        ]
        vl = [bm.verts.new(g2b(cx - hw, p.y, p.z)) for p in pts]
        vr = [bm.verts.new(g2b(cx + hw, p.y, p.z)) for p in pts]
        for i in range(4):
            j = (i + 1) % 4
            f = bm.faces.new([vl[i], vl[j], vr[j], vr[i]])
            f[zl] = 0.5
        fl = bm.faces.new(list(reversed(vl)))
        fl[zl] = 0.0
        fr = bm.faces.new(vr)
        fr[zl] = 0.0
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        parts.append((bm, zl, 0.0012))

    # 5. 3 monolithic L-shaped lower grow-light housings
    hw_h = 0.018
    for yc, xc_ret in _lower_bar_specs():
        bm_lh, zl_lh = make_l_prism_godot(
            -0.740, xc_ret - hw_h, xc_ret + hw_h,
            0.170 - hw_h, 0.170 + hw_h, LZ_WINDOW_STOP - 0.018,
            yc - 0.008, yc + 0.009, zone=0.5,
        )
        parts.append((bm_lh, zl_lh, 0.0018))
        # Front (-X) & window-end (+Z) titanium end caps
        add_box(-0.748, -0.738, yc - 0.010, yc + 0.011, 0.170 - 0.020, 0.170 + 0.020, zone=0.0, bw=0.0015)
        add_box(xc_ret - 0.020, xc_ret + 0.020, yc - 0.010, yc + 0.011, LZ_WINDOW_STOP - 0.020, LZ_WINDOW_STOP - 0.010, zone=0.0, bw=0.0015)

    # 6. Top L-bay grow-light housing meeting Kitchen's upper housing flush at wz=3.575 (lx=+0.879, lz=[0.202, 0.268])
    add_box(-0.740, 0.879, 2.998, 3.015, 0.202, 0.268, zone=0.5, bw=0.0015)
    add_box(-0.748, -0.738, 2.988, 3.015, 0.196, 0.274, zone=0.0, bw=0.0015)

    return assemble_beveled_parts("BrushedMetal", parts)


# --- Emissive Bars, Underglow & Holograms -----------------------------------------------------


def build_glow_bars() -> bpy.types.Object:
    """3 monolithic L-shaped lower grow-light diffusers + 1 top L-bay diffuser mitering flush with Kitchen."""
    grow_bm = bmesh.new()

    hw_d = 0.011
    for yc, xc_ret in _lower_bar_specs():
        b_l, _ = make_l_prism_godot(
            -0.730, xc_ret - hw_d, xc_ret + hw_d,
            0.170 - hw_d, 0.170 + hw_d, LZ_WINDOW_STOP - 0.025,
            yc - 0.011, yc - 0.003, zone=0.0,
        )
        append_bmesh(grow_bm, b_l, with_col=False)
        b_l.free()

    # Top L-bay diffuser meeting Kitchen's UpperGrowLight flush at wz = 3.585 (lx = +0.889, lz = [0.212, 0.258])
    b_top, _ = make_box_godot(-0.730, 0.889, 2.990, 2.998, 0.212, 0.258, zone=0.0)
    append_bmesh(grow_bm, b_top, with_col=False)
    b_top.free()

    bmesh.ops.recalc_face_normals(grow_bm, faces=grow_bm.faces)
    return create_mesh_object("GrowLights", grow_bm, ensure_col=False)


def build_glow_cyan() -> bpy.types.Object:
    """Under-belly continuous cyan LED strip, 4 centered holo emitter bars, and corner fluid-level gauge slits."""
    bm = bmesh.new()

    b_under, _ = make_box_godot(LX_FRONT + 0.020, 1.635, 0.178, 0.183, 0.542, 0.560, zone=0.0)
    append_bmesh(bm, b_under, with_col=False)
    b_under.free()

    for gx0, gx1, gy0, gy1 in (
        (1.062, 1.070, 0.270, 0.995),
        (1.482, 1.490, 1.100, 1.335),
    ):
        b_gauge, _ = make_box_godot(gx0, gx1, gy0, gy1, 0.614, 0.622, zone=0.0)
        append_bmesh(bm, b_gauge, with_col=False)
        b_gauge.free()

    t_up = Vector((0.0, SLOPE_DY / SLOPE_LEN, -SLOPE_DZ / SLOPE_LEN))
    n_out = Vector((0.0, SLOPE_DZ / SLOPE_LEN, SLOPE_DY / SLOPE_LEN))
    p_base = Vector((0.0, CONSOLE_Y0, CONSOLE_Z0))
    for cx in HOLO_XS:
        hw = HOLO_WIDTH * 0.44
        s0, s1 = 0.025, 0.041
        d0, d1 = 0.008, 0.012
        pts = [
            p_base + t_up * s0 + n_out * d0,
            p_base + t_up * s1 + n_out * d0,
            p_base + t_up * s1 + n_out * d1,
            p_base + t_up * s0 + n_out * d1,
        ]
        vl = [bm.verts.new(g2b(cx - hw, p.y, p.z)) for p in pts]
        vr = [bm.verts.new(g2b(cx + hw, p.y, p.z)) for p in pts]
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new([vl[i], vl[j], vr[j], vr[i]])
        bm.faces.new(list(reversed(vl)))
        bm.faces.new(vr)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("GlowCyan", bm, ensure_col=False)


def build_holograms() -> list[bpy.types.Object]:
    """4 centered side-by-side floating telemetry hologram panels + projection beams over the 43.3-deg slope."""
    t_up = Vector((0.0, SLOPE_DY / SLOPE_LEN, -SLOPE_DZ / SLOPE_LEN))
    n_out = Vector((0.0, SLOPE_DZ / SLOPE_LEN, SLOPE_DY / SLOPE_LEN))
    p_base = Vector((0.0, CONSOLE_Y0, CONSOLE_Z0))

    s_bot, s_top = 0.085, 0.415  # height along slope = 0.330 m (aspect = 0.366 / 0.330 = 1.109)
    hover = 0.032
    p_bot = p_base + t_up * s_bot + n_out * hover
    p_top = p_base + t_up * s_top + n_out * hover
    p_emit = p_base + t_up * 0.033 + n_out * 0.011

    objs: list[bpy.types.Object] = []
    hw = HOLO_WIDTH * 0.5
    for idx, cx in enumerate(HOLO_XS):
        bm = bmesh.new()
        uv_layer = bm.loops.layers.uv.new("UVMap")
        v00 = bm.verts.new(g2b(cx - hw, p_bot.y, p_bot.z))
        v10 = bm.verts.new(g2b(cx + hw, p_bot.y, p_bot.z))
        v11 = bm.verts.new(g2b(cx + hw, p_top.y, p_top.z))
        v01 = bm.verts.new(g2b(cx - hw, p_top.y, p_top.z))
        f = bm.faces.new([v00, v10, v11, v01])
        for loop, uv in zip(f.loops, ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))):
            loop[uv_layer].uv = uv
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        objs.append(create_mesh_object(f"HoloPanel{idx}", bm, ensure_col=False))

    beam_bm = bmesh.new()
    beam_uv = beam_bm.loops.layers.uv.new("UVMap")
    hw_emit = hw * 0.90
    segs = 8
    for cx in HOLO_XS:
        bot_row, top_row, us = [], [], []
        for i in range(segs + 1):
            u = i / segs
            x_e = cx + (u - 0.5) * 2.0 * hw_emit
            x_p = cx + (u - 0.5) * 2.0 * hw
            bot_row.append(beam_bm.verts.new(g2b(x_e, p_emit.y, p_emit.z)))
            top_row.append(beam_bm.verts.new(g2b(x_p, p_bot.y, p_bot.z)))
            us.append(u)
        for i in range(segs):
            f = beam_bm.faces.new([bot_row[i], bot_row[i + 1], top_row[i + 1], top_row[i]])
            for loop, uv in zip(f.loops, ((us[i], 0.0), (us[i + 1], 0.0), (us[i + 1], 1.0), (us[i], 1.0))):
                loop[beam_uv].uv = uv
    bmesh.ops.recalc_face_normals(beam_bm, faces=beam_bm.faces)
    objs.append(create_mesh_object("HoloBeams", beam_bm, ensure_col=False))
    return objs


# --- Relocated Pecera (+X Wall Under Diagonal Console): Glass, Water, Light, Aquascape & Fish ---


def build_tank_glass() -> bpy.types.Object:
    """Two-sided rimless low-iron pecera viewing panes (+Z_local room-facing & -X_local desk-facing)."""
    bm = bmesh.new()
    for box in (
        (-0.800, 1.005, 0.352, 1.042, 0.604, 0.610),
        (-0.800, -0.794, 0.352, 1.042, 0.036, 0.608),
    ):
        sub, _ = make_box_godot(*box)
        append_bmesh(bm, sub, with_col=False)
        sub.free()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("TankGlass", bm, ensure_col=False)


def build_tank_water() -> bpy.types.Object:
    """Subdivided horizontal animated water surface inside the moved +X pecera."""
    bm = bmesh.new()
    nx, nz = 40, 12
    x0, x1 = -0.792, 1.002
    z0, z1 = 0.038, 0.602
    y = 0.985
    grid = [
        [bm.verts.new(g2b(x0 + (x1 - x0) * (i / nx), y, z0 + (z1 - z0) * (j / nz))) for i in range(nx + 1)]
        for j in range(nz + 1)
    ]
    for j in range(nz):
        for i in range(nx):
            bm.faces.new([grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1]])
    return create_mesh_object("TankWater", bm, ensure_col=False)


def build_tank_light() -> bpy.types.Object:
    """Internal aquarium overhead LED grow bar tucked behind top trim."""
    bm, _ = make_box_godot(-0.74, 0.96, 1.018, 1.028, 0.048, 0.072)
    return create_mesh_object("TankLight", bm, ensure_col=False)


def build_aquascape() -> bpy.types.Object:
    """River-pebble gravel bed and 9 mossy river boulders inside the moved +X pecera."""
    rng = random.Random(202)
    bm = bmesh.new()
    col = bm.loops.layers.float_color.new("Col")

    nx, nz = 44, 14
    x0, x1 = -0.790, 1.000
    z0, z1 = 0.040, 0.598
    sand_lo = hex_lin("#7d857e")
    sand_hi = hex_lin("#b2b7ac")
    sand_moss = hex_lin("#6c7d5c")

    grid = []
    v_cols: dict[bmesh.types.BMVert, tuple[float, float, float, float]] = {}
    for j in range(nz + 1):
        tz = j / nz
        lz = z0 + (z1 - z0) * tz
        row = []
        for i in range(nx + 1):
            tx = i / nx
            lx = x0 + (x1 - x0) * tx
            dune = 0.011 * math.sin(lx * 4.5 + 0.8) + 0.006 * math.cos(lx * 10.5 - tz * 3.0)
            # Slope gently down toward the two glass faces (+Z and -X), strictly above the y=0.340 cradle floor.
            ly = max(0.354, 0.366 + (1.0 - tz) * tx * 0.026 + dune + rng.uniform(-0.002, 0.002))
            v = bm.verts.new(g2b(lx, ly, lz))
            row.append(v)
            c = lerp_rgb(sand_lo, sand_hi, rng.uniform(0.15, 0.90))
            if tz < 0.35 and rng.random() < 0.35:
                c = lerp_rgb(c, sand_moss, 0.35)
            v_cols[v] = (c[0], c[1], c[2], 1.0)
        grid.append(row)

    for j in range(nz):
        for i in range(nx):
            f = bm.faces.new([grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1]])
            for lp in f.loops:
                lp[col] = v_cols[lp.vert]

    stone_dark = hex_lin("#3a433d")
    stone_mid = hex_lin("#56615a")
    stone_moss = hex_lin("#4f7640")
    rocks = [
        (-0.62, 0.382, 0.20, (0.12, 0.095, 0.088), 0.3),
        (-0.42, 0.374, 0.28, (0.085, 0.070, 0.068), -0.5),
        (-0.18, 0.384, 0.17, (0.11, 0.085, 0.075), 0.2),
        (0.06, 0.380, 0.22, (0.095, 0.072, 0.068), -0.3),
        (0.32, 0.384, 0.18, (0.14, 0.105, 0.090), 0.4),
        (0.50, 0.376, 0.27, (0.09, 0.072, 0.065), -0.6),
        (0.68, 0.378, 0.19, (0.11, 0.082, 0.075), 0.5),
        (0.84, 0.382, 0.24, (0.095, 0.072, 0.068), -0.35),
        (0.18, 0.376, 0.26, (0.072, 0.056, 0.054), 0.7),
    ]
    for rx, ry, rz, radii, yaw in rocks:
        ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        rverts = ret["verts"]
        cy, sy = math.cos(yaw), math.sin(yaw)
        for v in rverts:
            p = v.co
            n_val = 0.84 + 0.22 * math.sin(p.x * 3.1 + rx * 7.0) * math.cos(p.z * 2.7 + rz * 5.0)
            px = p.x * radii[0] * n_val
            py = max(-0.25, p.z) * radii[1] * n_val * 0.85
            pz = p.y * radii[2] * n_val
            wx = rx + px * cy - pz * sy
            wz = rz + px * sy + pz * cy
            wy = ry + py
            v.co = g2b(wx, wy, wz)
            t_top = max(0.0, min(1.0, (wy - ry) / max(radii[1], 0.01)))
            rc = lerp_rgb(stone_dark, stone_mid, t_top * 0.8 + rng.uniform(0.0, 0.2))
            if t_top > 0.45:
                rc = lerp_rgb(rc, stone_moss, (t_top - 0.45) * 1.15)
            v_cols[v] = (rc[0], rc[1], rc[2], 1.0)
        for v in rverts:
            for f in v.link_faces:
                for lp in f.loops:
                    if lp.vert in v_cols:
                        lp[col] = v_cols[lp.vert]

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("Aquascape", bm, ensure_col=True)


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
    """Sculpt a streamlined swimming fish centered at (0,0,0), nose at Godot +Z, tail at Godot -Z."""
    bm = bmesh.new()
    col = bm.loops.layers.float_color.new("Col")

    c_pri = hex_lin(primary_hex)
    c_bel = hex_lin(belly_hex)
    c_acc = hex_lin(accent_hex)
    c_eye = hex_lin("#100c18")

    z_nose = length * 0.50
    z_ped = -length * 0.30
    n_len, n_rad = 12, 12
    rings, ring_colors = [], []

    for i in range(n_len + 1):
        t = i / n_len
        lz = z_nose + (z_ped - z_nose) * t
        if t < 0.30:
            env = math.sin((t / 0.30) * math.pi * 0.5) ** 0.72
        else:
            u = (t - 0.30) / 0.70
            env = (math.cos(u * math.pi * 0.42) ** 1.15) * 0.90 + 0.12
        rx = width * 0.5 * max(0.06, env)
        ry = height * 0.5 * max(0.10, env)
        ring, rcols = [], []
        for s in range(n_rad):
            a = 2.0 * math.pi * s / n_rad
            ring.append(bm.verts.new(g2b(math.cos(a) * rx, math.sin(a) * ry, lz)))
            vy_norm = math.sin(a)
            base_c = lerp_rgb(c_bel, c_pri, max(0.0, min(1.0, vy_norm * 0.55 + 0.52)))
            if calico and (0.28 < t < 0.48 or 0.68 < t < 0.84) and vy_norm > -0.15:
                base_c = lerp_rgb(base_c, c_acc, 0.85)
            elif not calico and t > 0.62:
                base_c = lerp_rgb(base_c, c_acc, (t - 0.62) * 1.8)
            rcols.append((base_c[0], base_c[1], base_c[2], 1.0))
        rings.append(ring)
        ring_colors.append(rcols)

    nose_v = bm.verts.new(g2b(0.0, 0.0, z_nose + length * 0.015))
    tail_v = bm.verts.new(g2b(0.0, 0.0, z_ped - 0.002))
    for s in range(n_rad):
        s1 = (s + 1) % n_rad
        f = bm.faces.new([nose_v, rings[0][s1], rings[0][s]])
        for lp in f.loops:
            lp[col] = ring_colors[0][s]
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
        for lp in f.loops:
            lp[col] = ring_colors[-1][s]

    fin_c = (c_acc[0], c_acc[1], c_acc[2], 1.0)
    tail_pts = [
        (0.0, height * 0.10, z_ped),
        (0.0, height * 0.52, -length * 0.56),
        (0.0, 0.0, -length * 0.45),
        (0.0, -height * 0.50, -length * 0.56),
        (0.0, -height * 0.10, z_ped),
    ]
    tv = [bm.verts.new(g2b(*p)) for p in tail_pts]
    for tri in ((0, 1, 2), (0, 2, 4), (4, 2, 3)):
        f = bm.faces.new([tv[tri[0]], tv[tri[1]], tv[tri[2]]])
        for lp in f.loops:
            lp[col] = fin_c

    dv = [
        bm.verts.new(g2b(0.0, height * 0.40, length * 0.14)),
        bm.verts.new(g2b(0.0, height * 0.82, length * 0.02)),
        bm.verts.new(g2b(0.0, height * 0.68, -length * 0.14)),
        bm.verts.new(g2b(0.0, height * 0.28, -length * 0.12)),
    ]
    f = bm.faces.new(dv)
    for lp in f.loops:
        lp[col] = fin_c

    for sx in (-1.0, 1.0):
        pv = [
            bm.verts.new(g2b(sx * width * 0.42, -height * 0.12, length * 0.22)),
            bm.verts.new(g2b(sx * width * 1.15, -height * 0.26, length * 0.06)),
            bm.verts.new(g2b(sx * width * 0.85, -height * 0.24, -length * 0.02)),
            bm.verts.new(g2b(sx * width * 0.42, -height * 0.18, length * 0.10)),
        ]
        f = bm.faces.new(pv)
        for lp in f.loops:
            lp[col] = fin_c

    eye_r = height * 0.09
    for sx in (-1.0, 1.0):
        ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=eye_r)
        for v in ret["verts"]:
            v.co = g2b(sx * width * 0.34 + v.co.x, height * 0.10 + v.co.y, length * 0.36 + v.co.z)
        for v in ret["verts"]:
            for ef in v.link_faces:
                for lp in ef.loops:
                    lp[col] = (c_eye[0], c_eye[1], c_eye[2], 1.0)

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
    du, dv = u1 - u0, v1 - v0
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
            f"{obj.name:14s}: {len(mesh.vertices):5d} verts, {tris:5d} tris, "
            f"Godot X=[{min(xs):.3f}, {max(xs):.3f}], "
            f"Y=[{min(zs):.3f}, {max(zs):.3f}], "
            f"Z=[{-max(ys):.3f}, {-min(ys):.3f}]"
        )


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    BLEND_PATH.parent.mkdir(parents=True, exist_ok=True)

    reset_scene()

    body = build_cabinet_body()
    tech = build_tech_metal()
    back = build_back_panel()
    troughs = build_troughs()
    metal = build_brushed_metal()
    grow_lights = build_glow_bars()
    glow_cyan = build_glow_cyan()
    holo_objs = build_holograms()
    tank_glass = build_tank_glass()
    tank_water = build_tank_water()
    tank_light = build_tank_light()
    aquascape = build_aquascape()
    fish_koi = build_fish_mesh("FishKoi", 0.120, 0.036, 0.022, "#ff681c", "#fff0dc", "#ffffff", calico=True)
    fish_small = build_fish_mesh("FishSmall", 0.075, 0.024, 0.015, "#ff8b26", "#ffe8c6", "#ffbe55", calico=False)

    smart_uv_and_remap(tech, 0.005, 0.495, 0.005, 0.495)
    smart_uv_and_remap(troughs, 0.505, 0.995, 0.005, 0.495)
    smart_uv_and_remap(back, 0.005, 0.495, 0.505, 0.995)
    smart_uv_and_remap(metal, 0.505, 0.745, 0.505, 0.995)
    smart_uv_and_remap(body, 0.755, 0.995, 0.505, 0.995)

    non_ao = [
        grow_lights,
        glow_cyan,
        tank_glass,
        tank_water,
        tank_light,
        aquascape,
        fish_koi,
        fish_small,
    ] + holo_objs
    for obj in non_ao:
        obj.hide_render = True
    bake_shared_ao([tech, troughs, back, metal, body])
    for obj in non_ao:
        obj.hide_render = False

    convert_ao_to_webp()
    ao_names = {"TechMetal", "Troughs", "BackPanel", "BrushedMetal", "CabinetBody"}
    all_objs = [body, tech, back, troughs, metal] + non_ao
    verify_and_log(all_objs, ao_names | {o.name for o in holo_objs})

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
