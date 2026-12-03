"""Build the redesigned floating studio kitchen + tall slanted-back fridge + panoramic
glass-lid pecera + stretched aligned desayunador + upper floating hydroponic shelf in
Blender 5.3, bake shared Cycles AO, and export kitchen.glb.

Run headless:
    /home/marcos/.local/bin/blender --background --python scripts/studio/build_kitchen.py

Outputs:
    studio/assets/kitchen/kitchen.glb
    studio/assets/kitchen/kitchen_ao.webp
    /mnt/ai-models/outputs/clean/kitchen.blend
"""

from __future__ import annotations

import math
import random
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector


REPO_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "studio" / "assets" / "kitchen"
GLB_PATH = OUT_DIR / "kitchen.glb"
AO_PNG_TMP = Path("/tmp/kitchen_ao_bake.png")
AO_WEBP_PATH = OUT_DIR / "kitchen_ao.webp"
BLEND_PATH = Path("/mnt/ai-models/outputs/clean/kitchen.blend")

BEVEL_WIDTH = 0.005
SMALL_BEVEL_WIDTH = 0.0022
AO_SIZE = 2048
AO_SAMPLES = 48

BACK_TILT_TAN = math.tan(math.radians(20.0))
BACK_SILL = 1.05


def by_wall(bz: float) -> float:
    """Distance forward into room of the back wall plane at height bz (sill=1.05 m, tilt=20 deg)."""
    return max(0.0, bz - BACK_SILL) * BACK_TILT_TAN


def g2b(lx: float, ly: float, lz: float) -> Vector:
    """Convert Godot local coords (lx, ly, lz) -> Blender (bx, by, bz) for export_yup=True."""
    return Vector((lx, -lz, ly))


def srgb_chan(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_lin(hex_str: str) -> tuple[float, float, float]:
    h = hex_str.lstrip("#")
    return (
        srgb_chan(int(h[0:2], 16) / 255.0),
        srgb_chan(int(h[2:4], 16) / 255.0),
        srgb_chan(int(h[4:6], 16) / 255.0),
    )


def lerp_rgb(
    a: tuple[float, float, float],
    b: tuple[float, float, float],
    t: float,
) -> tuple[float, float, float]:
    t = max(0.0, min(1.0, t))
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_slanted_back_box_bm(
    x0: float,
    x1: float,
    yb0: float,
    yb1: float,
    yf0: float,
    z0: float,
    z1: float,
    zone: float = 0.0,
    yf1: float | None = None,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    """Create a box whose back Y slopes yb0->yb1 and front Y slopes yf0->yf1 (flat if yf1 is None)."""
    front_top_y = yf0 if yf1 is None else yf1
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")
    verts = [
        bm.verts.new((x0, yb0, z0)),
        bm.verts.new((x1, yb0, z0)),
        bm.verts.new((x1, yf0, z0)),
        bm.verts.new((x0, yf0, z0)),
        bm.verts.new((x0, yb1, z1)),
        bm.verts.new((x1, yb1, z1)),
        bm.verts.new((x1, front_top_y, z1)),
        bm.verts.new((x0, front_top_y, z1)),
    ]
    faces_idx = [
        (0, 3, 2, 1),  # -Z bottom
        (4, 5, 6, 7),  # +Z top
        (0, 1, 5, 4),  # -Y back
        (2, 3, 7, 6),  # +Y front
        (0, 4, 7, 3),  # -X right
        (1, 2, 6, 5),  # +X left
    ]
    for idxs in faces_idx:
        f = bm.faces.new([verts[i] for i in idxs])
        f[zone_layer] = zone
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer


def make_box_bm(
    x0: float,
    x1: float,
    y0: float,
    y1: float,
    z0: float,
    z1: float,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    return make_slanted_back_box_bm(x0, x1, y0, y0, y1, z0, z1, zone=zone)


def make_slab_with_hole_bm(
    x_cuts: tuple[float, float, float, float],
    y_cuts: tuple[float, float, float, float],
    z0: float,
    z1: float,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    """Create a watertight rectangular slab with a clean rectangular cutout (center cell omitted)."""
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")

    bot = [[bm.verts.new((x, y, z0)) for x in x_cuts] for y in y_cuts]
    top = [[bm.verts.new((x, y, z1)) for x in x_cuts] for y in y_cuts]

    def add_quad(
        v0: bmesh.types.BMVert,
        v1: bmesh.types.BMVert,
        v2: bmesh.types.BMVert,
        v3: bmesh.types.BMVert,
    ) -> None:
        f = bm.faces.new([v0, v1, v2, v3])
        f[zone_layer] = zone

    for j in range(3):
        for i in range(3):
            if i == 1 and j == 1:
                continue
            add_quad(top[j][i], top[j][i + 1], top[j + 1][i + 1], top[j + 1][i])
            add_quad(bot[j][i], bot[j + 1][i], bot[j + 1][i + 1], bot[j][i + 1])

    for i in range(3):
        add_quad(bot[0][i], bot[0][i + 1], top[0][i + 1], top[0][i])
        add_quad(bot[3][i + 1], bot[3][i], top[3][i], top[3][i + 1])
    for j in range(3):
        add_quad(bot[j + 1][0], bot[j][0], top[j][0], top[j + 1][0])
        add_quad(bot[j][3], bot[j + 1][3], top[j + 1][3], top[j][3])

    add_quad(bot[1][2], bot[1][1], top[1][1], top[1][2])
    add_quad(bot[2][1], bot[2][2], top[2][2], top[2][1])
    add_quad(bot[1][1], bot[2][1], top[2][1], top[1][1])
    add_quad(bot[2][2], bot[1][2], top[1][2], top[2][2])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer


def make_rounded_wing_bm(
    x0: float,
    x1: float,
    y0: float,
    y1: float,
    radius: float,
    z0: float,
    z1: float,
    arc_segs: int = 12,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    """Create a solid cantilevered desayunador slab with rounded front (+Y) corners."""
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")

    y_arc = y1 - radius
    rc_right = (x1 - radius, y_arc)
    rc_left = (x0 + radius, y_arc)

    pts: list[tuple[float, float]] = [(x0, y0), (x1, y0)]
    for k in range(arc_segs + 1):
        a = (k / arc_segs) * (math.pi * 0.5)
        pts.append((rc_right[0] + radius * math.cos(a), rc_right[1] + radius * math.sin(a)))
    for k in range(arc_segs + 1):
        a = math.pi * 0.5 + (k / arc_segs) * (math.pi * 0.5)
        pts.append((rc_left[0] + radius * math.cos(a), rc_left[1] + radius * math.sin(a)))

    bot = [bm.verts.new((px, py, z0)) for px, py in pts]
    top = [bm.verts.new((px, py, z1)) for px, py in pts]

    f_top = bm.faces.new(top)
    f_top[zone_layer] = zone
    f_bot = bm.faces.new(list(reversed(bot)))
    f_bot[zone_layer] = zone

    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        f_side = bm.faces.new([bot[i], bot[j], top[j], top[i]])
        f_side[zone_layer] = zone

    res = bmesh.ops.triangulate(bm, faces=[f_top, f_bot])
    for f in res["faces"]:
        f[zone_layer] = zone

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer


def make_ring_bm(
    cx: float,
    cy: float,
    z0: float,
    z1: float,
    r_in: float,
    r_out: float,
    segs: int = 32,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")
    b_in, b_out, t_in, t_out = [], [], [], []
    for i in range(segs):
        a = 2.0 * math.pi * i / segs
        ca, sa = math.cos(a), math.sin(a)
        b_in.append(bm.verts.new((cx + ca * r_in, cy + sa * r_in, z0)))
        b_out.append(bm.verts.new((cx + ca * r_out, cy + sa * r_out, z0)))
        t_in.append(bm.verts.new((cx + ca * r_in, cy + sa * r_in, z1)))
        t_out.append(bm.verts.new((cx + ca * r_out, cy + sa * r_out, z1)))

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


def recess_axis_face(
    bm: bmesh.types.BMesh,
    zone_layer: bmesh.types.BMLayerItem,
    face_normal: Vector,
    margin_u: float,
    margin_v: float,
    depth: float,
    recess_zone: float,
) -> None:
    """Replace an axis-aligned rectangular face with a uniform-border recessed pocket."""
    face = find_face_by_normal(bm, face_normal)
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

    inner_verts = []
    rim_verts = []
    for p in pts:
        rel = p - center
        su = 1.0 if rel.dot(e0) >= 0.0 else -1.0
        sv = 1.0 if rel.dot(e1) >= 0.0 else -1.0
        inner_verts.append(bm.verts.new(center + e0 * (su * in_u) + e1 * (sv * in_v) - face_normal * depth))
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


def assemble_parts(
    name: str,
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]],
) -> bpy.types.Object:
    merged = bmesh.new()
    merged.loops.layers.float_color.new("Col")
    for bm, zl, bw in parts:
        bevel_and_bake_vertex_colors(bm, zl, bw)
        append_bmesh(merged, bm)
        bm.free()
    return create_mesh_object(name, merged, ensure_col=True)


def add_tube_polyline(
    bm: bmesh.types.BMesh,
    zone_layer: bmesh.types.BMLayerItem,
    pts: list[Vector],
    radius: float,
    zone: float,
    sides: int = 12,
    cap_ends: bool = True,
) -> None:
    """Sweep a circular tube along a 3D polyline using parallel-transport frames."""
    rings: list[list[bmesh.types.BMVert]] = []
    prev_t = (pts[1] - pts[0]).normalized()
    ref = Vector((1.0, 0.0, 0.0)) if abs(prev_t.x) < 0.85 else Vector((0.0, 1.0, 0.0))
    n = prev_t.cross(ref).normalized()
    b = prev_t.cross(n).normalized()

    for idx, p in enumerate(pts):
        if idx == 0:
            t = (pts[1] - pts[0]).normalized()
        elif idx == len(pts) - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[idx + 1] - pts[idx - 1]).normalized()
        rot_axis = prev_t.cross(t)
        if rot_axis.length > 1e-6:
            ang = prev_t.angle(t)
            q = Matrix.Rotation(ang, 3, rot_axis.normalized())
            n = (q @ n).normalized()
            b = t.cross(n).normalized()
        prev_t = t

        ring = []
        for s in range(sides):
            phi = 2.0 * math.pi * s / sides
            offset = (n * math.cos(phi) + b * math.sin(phi)) * radius
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(sides):
            s1 = (s + 1) % sides
            f = bm.faces.new([r0[s], r0[s1], r1[s1], r1[s]])
            f[zone_layer] = zone

    if cap_ends:
        f0 = bm.faces.new(list(reversed(rings[0])))
        f0[zone_layer] = zone
        f1 = bm.faces.new(rings[-1])
        f1[zone_layer] = zone

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def add_flat_ring(
    bm: bmesh.types.BMesh,
    cx: float,
    cy: float,
    z: float,
    r_in: float,
    r_out: float,
    segs: int = 36,
    thickness: float = 0.002,
) -> None:
    """Create a crisp thin glowing ring lying horizontally at height z."""
    b_in, b_out, t_in, t_out = [], [], [], []
    for i in range(segs):
        a = 2.0 * math.pi * i / segs
        ca, sa = math.cos(a), math.sin(a)
        b_in.append(bm.verts.new((cx + ca * r_in, cy + sa * r_in, z)))
        b_out.append(bm.verts.new((cx + ca * r_out, cy + sa * r_out, z)))
        t_in.append(bm.verts.new((cx + ca * r_in, cy + sa * r_in, z + thickness)))
        t_out.append(bm.verts.new((cx + ca * r_out, cy + sa * r_out, z + thickness)))

    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new([t_in[i], t_out[i], t_out[j], t_in[j]])
        bm.faces.new([b_out[i], b_in[i], b_in[j], b_out[j]])
        bm.faces.new([b_out[i], b_out[j], t_out[j], t_out[i]])
        bm.faces.new([b_in[j], b_in[i], t_in[i], t_in[j]])


def add_flat_disk(
    bm: bmesh.types.BMesh,
    cx: float,
    cy: float,
    z: float,
    r: float,
    segs: int = 20,
    thickness: float = 0.002,
) -> None:
    bot = [
        bm.verts.new((cx + math.cos(2.0 * math.pi * i / segs) * r, cy + math.sin(2.0 * math.pi * i / segs) * r, z))
        for i in range(segs)
    ]
    top = [
        bm.verts.new(
            (cx + math.cos(2.0 * math.pi * i / segs) * r, cy + math.sin(2.0 * math.pi * i / segs) * r, z + thickness)
        )
        for i in range(segs)
    ]
    bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new([bot[i], bot[j], top[j], top[i]])


def add_u_strip_rounded(
    bm: bmesh.types.BMesh,
    x0: float,
    x1: float,
    y_start: float,
    y_end: float,
    radius: float,
    width: float,
    z0: float,
    z1: float,
    arc_segs: int = 12,
) -> None:
    """Sweep a flat rectangular LED strip along a U-path with rounded front corners."""
    y_arc = y_end - radius
    pts: list[tuple[float, float]] = [(x1, y_start)]
    for k in range(arc_segs + 1):
        a = (k / arc_segs) * (math.pi * 0.5)
        pts.append((x1 - radius + radius * math.cos(a), y_arc + radius * math.sin(a)))
    for k in range(arc_segs + 1):
        a = math.pi * 0.5 + (k / arc_segs) * (math.pi * 0.5)
        pts.append((x0 + radius + radius * math.cos(a), y_arc + radius * math.sin(a)))
    pts.append((x0, y_start))

    outer_bot, outer_top, inner_bot, inner_top = [], [], [], []
    n = len(pts)
    for i, (px, py) in enumerate(pts):
        if i == 0:
            tx, ty = pts[1][0] - px, pts[1][1] - py
        elif i == n - 1:
            tx, ty = px - pts[n - 2][0], py - pts[n - 2][1]
        else:
            tx, ty = pts[i + 1][0] - pts[i - 1][0], pts[i + 1][1] - pts[i - 1][1]
        tl = math.hypot(tx, ty) or 1.0
        tx /= tl
        ty /= tl
        inx, iny = -ty, tx
        outer_bot.append(bm.verts.new((px, py, z0)))
        outer_top.append(bm.verts.new((px, py, z1)))
        inner_bot.append(bm.verts.new((px + inx * width, py + iny * width, z0)))
        inner_top.append(bm.verts.new((px + inx * width, py + iny * width, z1)))

    for i in range(n - 1):
        bm.faces.new([inner_top[i], outer_top[i], outer_top[i + 1], inner_top[i + 1]])
        bm.faces.new([outer_bot[i], inner_bot[i], inner_bot[i + 1], outer_bot[i + 1]])
        bm.faces.new([outer_bot[i], outer_bot[i + 1], outer_top[i + 1], outer_top[i]])
        bm.faces.new([inner_bot[i + 1], inner_bot[i], inner_top[i], inner_top[i + 1]])
    bm.faces.new([inner_bot[0], outer_bot[0], outer_top[0], inner_top[0]])
    bm.faces.new([outer_bot[-1], inner_bot[-1], inner_top[-1], outer_top[-1]])


# --- Architectural Kitchen, Tall Fridge, Panoramic Pecera & Upper Trough ----------------------


def build_cabinet_body() -> bpy.types.Object:
    """Floating tall fridge (-X), slimmed counter, glass-cut pecera cradle, and ceiling-integrated upper bay."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    def add_box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, zone: float = 0.0, bw: float = BEVEL_WIDTH) -> None:
        bm, zl = make_box_bm(x0, x1, y0, y1, z0, z1, zone=zone)
        parts.append((bm, zl, bw))

    def add_slanted(x0: float, x1: float, yb0: float, yb1: float, yf0: float, z0: float, z1: float, zone: float = 0.0, yf1: float | None = None, bw: float = BEVEL_WIDTH) -> None:
        bm, zl = make_slanted_back_box_bm(x0, x1, yb0, yb1, yf0, z0, z1, zone=zone, yf1=yf1)
        parts.append((bm, zl, bw))

    def add_front(x0: float, x1: float, z0: float, z1: float, y1: float = 0.630, zone: float = 0.0, inset_face: bool = True) -> None:
        fr, fz = make_box_bm(x0, x1, 0.595, y1, z0, z1, zone=zone)
        if inset_face:
            recess_axis_face(fr, fz, Vector((0.0, 1.0, 0.0)), 0.022, 0.022, 0.004, recess_zone=0.5)
        parts.append((fr, fz, 0.004))

    # 0. Continuous recessed floating belly across fridge + counter + pecera (18 cm air below).
    add_box(-2.960, 2.430, 0.045, 0.555, 0.180, 0.215, zone=1.0, bw=0.004)

    # 1. Tall floating fridge on right (-X: bx in [-2.980, -2.350], bz in [0.180, 2.000]).
    # Lower deep carcase up to sill (bz in [0.215, 1.050]).
    add_box(-2.980, -2.350, 0.015, 0.595, 0.215, 1.050, zone=0.0)
    # Upper 20-deg slanted carcase (bz in [1.050, 2.000], back slopes along wall + 1.8 cm).
    add_slanted(-2.980, -2.350, 0.018, by_wall(2.000) + 0.018, 0.595, 1.050, 2.000, zone=0.0)
    # Two deep lower drawers + one tall upper door covering the 20-deg zone.
    add_front(-2.974, -2.356, 0.198, 0.610, y1=0.635)
    add_front(-2.974, -2.356, 0.620, 1.038, y1=0.635)
    add_front(-2.974, -2.356, 1.072, 1.995, y1=0.638)

    # 2. Slimmed main floating counter (bx in [-2.350, +0.400], bz in [0.215, 0.860]).
    add_box(-2.350, 0.400, 0.015, 0.595, 0.215, 0.640, zone=0.0)
    # Upper carcase with open cutout beneath the 24 cm deep sink (bx in [-0.625, -0.075], by in [0.140, 0.590]).
    carcase_hi, chz = make_slab_with_hole_bm(
        (-2.350, -0.625, -0.075, 0.400),
        (0.015, 0.140, 0.590, 0.595),
        0.640,
        0.860,
        zone=0.0,
    )
    parts.append((carcase_hi, chz, BEVEL_WIDTH))

    add_front(-2.345, -2.005, 0.198, 0.834)
    add_box(-1.998, -1.502, 0.575, 0.598, 0.198, 0.858, zone=1.0, bw=0.003)
    add_front(-1.495, -0.655, 0.198, 0.402)
    add_front(-1.495, -0.655, 0.412, 0.618)
    add_front(-1.495, -0.655, 0.628, 0.834)
    add_front(-0.645, -0.355, 0.198, 0.834)
    add_front(-0.345, -0.055, 0.198, 0.834)
    add_front(-0.045, 0.392, 0.198, 0.511)
    add_front(-0.045, 0.392, 0.521, 0.834)

    # Matte dark drain cavity disk inside sink floor (-0.350, 0.365).
    dcav = bmesh.new()
    dcz = dcav.faces.layers.float.new("zone")
    add_flat_disk(dcav, -0.350, 0.365, 0.659, 0.038, segs=28, thickness=0.005)
    for f in dcav.faces:
        f[dcz] = 1.0
    bmesh.ops.recalc_face_normals(dcav, faces=dcav.faces)
    parts.append((dcav, dcz, 0.0005))

    # 3. Panoramic floating pecera cradle (bx in [+0.400, +2.450], bz in [0.215, 1.044]).
    add_box(0.400, 2.450, 0.015, 0.640, 0.215, 0.340, zone=0.0)
    add_front(0.440, 1.425, 0.220, 0.334, y1=0.644)
    add_front(1.435, 2.442, 0.220, 0.334, y1=0.644)
    # Lower opaque partition ONLY below counter top (bz <= 0.898) so 0.90..1.05 is clear glass!
    add_box(0.400, 0.412, 0.015, 0.640, 0.340, 0.898, zone=1.0)
    # Opaque dark aquarium rear backing wall.
    add_box(0.412, 2.435, 0.015, 0.048, 0.340, 1.044, zone=1.0)

    # 4. Ceiling-integrated symmetric upper hydroponic bay (bx in [-2.980, +2.980], bz in [2.430, 3.200]).
    # Front plane at by = 0.875 (world_z = 3.508, clearing Hydroponics z=3.500).
    uf = 0.875
    ul = 0.830
    # 4a. Top canopy flush against ceiling (bz in [3.015, 3.200]): header, front lip, recessed soffit.
    add_slanted(-2.980, 2.980, by_wall(3.050) + 0.012, by_wall(3.200) + 0.012, uf, 3.050, 3.200, zone=1.0)
    add_box(-2.980, 2.980, ul, uf, 3.015, 3.050, zone=1.0)
    add_slanted(-2.935, 2.935, by_wall(3.015) + 0.012, by_wall(3.050) + 0.012, ul, 3.015, 3.050, zone=0.5)
    # 4b. Bottom floating shelf — exact symmetric mirror of top canopy (bz in [2.430, 2.615], ZERO brackets below!).
    add_slanted(-2.980, 2.980, by_wall(2.430) + 0.012, by_wall(2.580) + 0.012, uf, 2.430, 2.580, zone=1.0)
    add_box(-2.980, 2.980, ul, uf, 2.580, 2.615, zone=1.0)
    add_slanted(-2.935, 2.935, by_wall(2.580) + 0.012, by_wall(2.615) + 0.012, ul, 2.580, 2.615, zone=0.5)
    # 4c. Outer side framing pillars connecting top canopy & bottom floating shelf at both walls.
    for x0, x1 in ((-2.980, -2.935), (2.935, 2.980)):
        add_slanted(x0, x1, by_wall(2.580) + 0.012, by_wall(3.050) + 0.012, uf, 2.580, 3.050, zone=1.0)
    # 4d. Recessed dark backing panel behind the upper bay (bz in [2.615, 3.015]).
    add_slanted(
        -2.935, 2.935,
        by_wall(2.615) + 0.012, by_wall(3.015) + 0.012,
        by_wall(2.615) + 0.028,
        2.615, 3.015,
        zone=0.5,
        yf1=by_wall(3.015) + 0.028,
    )

    return assemble_parts("CabinetBody", parts)


def build_countertop() -> bpy.types.Object:
    """Main countertop with sink cutout, stretched desayunador wing, and empty upper NFT trough."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    # 1. Main countertop (bx in [-2.350, +0.400], by in [0.012, 0.660], bz in [0.860, 0.900])
    # with sink cutout shifted forward to by in [0.155, 0.575] so faucet clears lowered 1.05 m window.
    main_top, mtz = make_slab_with_hole_bm(
        (-2.350, -0.610, -0.090, 0.400),
        (0.012, 0.155, 0.575, 0.660),
        0.860,
        0.900,
        zone=0.0,
    )
    parts.append((main_top, mtz, BEVEL_WIDTH))

    # 2. Stretched cantilevered desayunador wing (bx in [+0.400, +1.250], by in [0.660, 2.499], bz in [0.990, 1.050]).
    # Meets the pecera flush at by = 0.660 and aligns world_z = 1.884 m (midpoint with hydroponics).
    wing, wz = make_rounded_wing_bm(
        x0=0.400,
        x1=1.250,
        y0=0.660,
        y1=2.499,
        radius=0.140,
        z0=0.990,
        z1=1.050,
        arc_segs=12,
        zone=0.0,
    )
    parts.append((wing, wz, BEVEL_WIDTH))

    # 3. Empty satin hydroponic NFT trough inside the upper bay's lower recessed deck (bz in [2.615, 2.690]).
    trough_body, tbz = make_box_bm(-2.840, 2.840, 0.608, 0.822, 2.615, 2.685, zone=0.0)
    parts.append((trough_body, tbz, 0.004))
    trough_deck, tdz = make_box_bm(-2.815, 2.815, 0.610, 0.808, 2.678, 2.690, zone=1.0)
    parts.append((trough_deck, tdz, 0.003))
    for i in range(28):
        cx = -2.64 + i * (5.28 / 27.0)
        pot_ring, prz = make_ring_bm(cx, 0.710, 2.688, 2.696, 0.025, 0.037, segs=18, zone=1.0)
        parts.append((pot_ring, prz, 0.0015))

    return assemble_parts("Countertop", parts)


def build_brushed_metal() -> bpy.types.Object:
    """Cantilever ribs, pecera titanium frame, fridge hardware, gola channels, sink, faucet, extractor, oven, canopy light housing."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    def add_box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, zone: float = 0.0, bw: float = SMALL_BEVEL_WIDTH) -> None:
        bm, zl = make_box_bm(x0, x1, y0, y1, z0, z1, zone=zone)
        parts.append((bm, zl, bw))

    # 1. Two tapered cantilever keel ribs + cross-beam under stretched desayunador wing.
    add_box(0.400, 1.250, 0.610, 0.660, 0.940, 0.990, zone=0.8)
    for rx in (0.560, 1.090):
        bm = bmesh.new()
        zl = bm.faces.layers.float.new("zone")
        x0, x1 = rx - 0.018, rx + 0.018
        y0, y1 = 0.645, 2.315
        z_top, z_b0, z_b1 = 0.990, 0.905, 0.968
        verts = [
            bm.verts.new((x0, y0, z_b0)), bm.verts.new((x1, y0, z_b0)),
            bm.verts.new((x1, y1, z_b1)), bm.verts.new((x0, y1, z_b1)),
            bm.verts.new((x0, y0, z_top)), bm.verts.new((x1, y0, z_top)),
            bm.verts.new((x1, y1, z_top)), bm.verts.new((x0, y1, z_top)),
        ]
        for idxs in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)]:
            f = bm.faces.new([verts[i] for i in idxs])
            f[zl] = 0.0
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        parts.append((bm, zl, SMALL_BEVEL_WIDTH))

    # 2. Rear wall-anchor brackets under floating belly.
    for bx in (-2.65, -1.75, -0.35, 0.85, 1.95):
        add_box(bx - 0.032, bx + 0.032, 0.015, 0.210, 0.175, 0.215, zone=0.8)

    # 3. Fridge horizontal gola channels & vertical edge handle.
    add_box(-2.974, -2.356, 0.596, 0.625, 0.610, 0.620, zone=0.0)
    add_box(-2.974, -2.356, 0.596, 0.628, 1.038, 1.072, zone=0.8)
    add_box(-2.362, -2.346, 0.618, 0.650, 1.150, 1.650, zone=0.0)

    # 4. Countertop gola channels & vertical module dividers.
    for gx0, gx1 in ((-2.345, -2.005), (-1.495, 0.392)):
        add_box(gx0, gx1, 0.596, 0.620, 0.836, 0.859, zone=0.0)
    for vx in (-2.002, -1.498, -0.650, -0.050):
        add_box(vx - 0.004, vx + 0.004, 0.596, 0.625, 0.198, 0.835, zone=0.8, bw=0.0015)

    # 5. Deep 24 cm dark titanium sink basin + circular drain & crossbars (centered at bx = -0.350, by = 0.365).
    flange, flz = make_slab_with_hole_bm(
        (-0.622, -0.604, -0.096, -0.078),
        (0.143, 0.161, 0.569, 0.587),
        0.896,
        0.903,
        zone=0.8,
    )
    parts.append((flange, flz, 0.0015))
    add_box(-0.606, -0.094, 0.159, 0.571, 0.650, 0.662, zone=0.8, bw=0.0015)
    for wbox in [
        (-0.612, -0.602, 0.157, 0.573, 0.662, 0.896),
        (-0.098, -0.088, 0.157, 0.573, 0.662, 0.896),
        (-0.602, -0.098, 0.153, 0.163, 0.662, 0.896),
        (-0.602, -0.098, 0.567, 0.577, 0.662, 0.896),
    ]:
        add_box(*wbox, zone=0.8, bw=0.0015)

    drain_ring, drrz = make_ring_bm(-0.350, 0.365, 0.662, 0.666, 0.036, 0.056, segs=32, zone=0.0)
    parts.append((drain_ring, drrz, 0.001))
    for bar_box in [
        (-0.390, -0.310, 0.362, 0.368, 0.664, 0.667),
        (-0.353, -0.347, 0.325, 0.405, 0.664, 0.667),
        (-0.364, -0.336, 0.351, 0.379, 0.664, 0.668),
    ]:
        add_box(*bar_box, zone=0.0, bw=0.0008)

    # 6. Sleek gooseneck faucet shifted forward to (-0.350, 0.148) to clear lowered 1.05 m window frame.
    f_base = bmesh.new()
    fbz = f_base.faces.layers.float.new("zone")
    add_tube_polyline(
        f_base, fbz,
        [Vector((-0.350, 0.148, 0.900)), Vector((-0.350, 0.148, 0.930))],
        radius=0.020, zone=0.0, sides=20,
    )
    parts.append((f_base, fbz, 0.0012))

    neck = bmesh.new()
    nz = neck.faces.layers.float.new("zone")
    neck_pts: list[Vector] = [Vector((-0.350, 0.148, 0.926)), Vector((-0.350, 0.148, 1.005))]
    for i in range(15):
        th = math.pi - (i / 14.0) * math.pi
        neck_pts.append(Vector((-0.350, 0.233 + 0.085 * math.cos(th), 1.010 + 0.085 * math.sin(th))))
    neck_pts.append(Vector((-0.350, 0.318, 0.990)))
    add_tube_polyline(neck, nz, neck_pts, radius=0.010, zone=0.0, sides=16)
    parts.append((neck, nz, 0.0008))
    add_box(-0.322, -0.294, 0.140, 0.156, 0.916, 0.958, zone=0.0, bw=0.0015)

    # 7. Linear downdraft extractor grille + oven frame centered at bx = -1.750.
    ex_frame, exz = make_slab_with_hole_bm(
        (-1.975, -1.955, -1.545, -1.525),
        (0.053, 0.067, 0.113, 0.127),
        0.898,
        0.906,
        zone=0.8,
    )
    parts.append((ex_frame, exz, 0.0012))
    for i in range(3):
        ly = 0.073 + i * 0.013
        add_box(-1.955, -1.545, ly, ly + 0.005, 0.901, 0.905, zone=0.0, bw=0.001)

    for obox in [
        (-1.975, -1.950, 0.595, 0.633, 0.202, 0.855),
        (-1.550, -1.525, 0.595, 0.633, 0.202, 0.855),
        (-1.950, -1.550, 0.595, 0.633, 0.202, 0.230),
        (-1.950, -1.550, 0.595, 0.633, 0.835, 0.855),
    ]:
        add_box(*obox, zone=0.8)
    add_box(-1.910, -1.590, 0.642, 0.662, 0.728, 0.744, zone=0.0)
    for sx in (-1.890, -1.610):
        add_box(sx - 0.008, sx + 0.008, 0.633, 0.644, 0.731, 0.741, zone=0.8, bw=0.001)

    # 8. Panoramic Pecera brushed-titanium perimeter frame + glass-seating gasket at bx = 0.405 + flush lid bezel.
    add_box(0.400, 2.450, 0.630, 0.660, 0.334, 0.352, zone=0.8, bw=0.0015)
    add_box(0.398, 0.414, 0.040, 0.648, 0.896, 0.906, zone=0.8, bw=0.0015)
    add_box(2.415, 2.450, 0.015, 0.660, 0.340, 1.044, zone=0.8, bw=0.0015)
    lid_rim, lrz = make_slab_with_hole_bm(
        (0.400, 0.426, 2.424, 2.450),
        (0.015, 0.041, 0.634, 0.660),
        1.042,
        1.050,
        zone=0.0,
    )
    parts.append((lid_rim, lrz, 0.0015))
    for cz in (0.48, 0.88):
        add_box(2.450, 2.468, 0.18, 0.24, cz - 0.018, cz + 0.018, zone=0.8, bw=0.0012)

    # 9. Recessed grow-light bar housing inside the upper bay's top canopy soffit (matches Hydroponics canopy).
    add_box(-2.820, 2.820, 0.742, 0.808, 2.998, 3.015, zone=0.8, bw=0.0015)
    for ex0, ex1 in ((-2.845, -2.815), (2.815, 2.845)):
        add_box(ex0, ex1, 0.736, 0.814, 2.988, 3.015, zone=0.8, bw=0.0015)

    return assemble_parts("BrushedMetal", parts)


def build_glass_appliances() -> bpy.types.Object:
    """Obsidian domino hob slab and smoked oven glass."""
    bm = bmesh.new()
    boxes = [
        (-1.970, -1.530, 0.145, 0.605, 0.900, 0.905),
        (-1.949, -1.551, 0.618, 0.635, 0.231, 0.774),
        (-1.949, -1.551, 0.618, 0.635, 0.778, 0.834),
    ]
    for box in boxes:
        sub, _ = make_box_bm(*box, zone=0.0)
        append_bmesh(bm, sub, with_col=False)
        sub.free()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("GlassAppliances", bm, ensure_col=False)


def build_glow_cyan() -> bpy.types.Object:
    """Under-belly float LED, curved desayunador wing LED, appliance hairlines, fridge chill bar."""
    bm = bmesh.new()
    strips = [
        (-2.940, 2.410, 0.538, 0.556, 0.178, 0.183),
        (-2.940, -2.380, 0.620, 0.628, 1.052, 1.058),
        (-0.010, 0.360, 0.620, 0.628, 0.843, 0.848),
        (-1.820, -1.680, 0.634, 0.638, 0.805, 0.812),
    ]
    for box in strips:
        sub, _ = make_box_bm(*box)
        append_bmesh(bm, sub, with_col=False)
        sub.free()

    add_u_strip_rounded(
        bm,
        x0=0.428,
        x1=1.222,
        y_start=0.665,
        y_end=2.471,
        radius=0.112,
        width=0.014,
        z0=0.986,
        z1=0.991,
        arc_segs=12,
    )
    add_flat_ring(bm, -0.350, 0.148, 0.901, 0.020, 0.025, segs=32, thickness=0.0025)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("GlowCyan", bm, ensure_col=False)


def build_glow_pink() -> bpy.types.Object:
    """Two symmetric inline front-to-back pink induction burner rings centered at bx = -1.750."""
    bm = bmesh.new()
    for cy in (0.265, 0.455):
        add_flat_ring(bm, -1.750, cy, 0.905, 0.072, 0.080, segs=40, thickness=0.0018)
        add_flat_disk(bm, -1.750, cy, 0.905, 0.006, segs=16, thickness=0.0018)
    for cx in (-1.775, -1.725):
        add_flat_disk(bm, cx, 0.570, 0.905, 0.005, segs=16, thickness=0.0018)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("GlowPink", bm, ensure_col=False)


# --- Panoramic Pecera: Glass (Front, Top Lid, Counter Divider), Water, Lighting & Aquascape ---


def build_tank_glass() -> bpy.types.Object:
    """Low-iron front pane + clear -X counter-to-pecera divider pane + flush glass top lid."""
    bm = bmesh.new()
    for box in [
        # Front viewing pane (bx in [0.405, 2.415], bz in [0.352, 1.042]).
        (0.405, 2.415, 0.643, 0.649, 0.352, 1.042),
        # Clear -X divider pane between sink countertop and pecera (bx = 0.405, bz in [0.902, 1.042]).
        (0.402, 0.408, 0.048, 0.646, 0.902, 1.042),
        # Flush glass top lid inside titanium bezel at bz = 1.050.
        (0.426, 2.424, 0.041, 0.634, 1.045, 1.049),
    ]:
        sub, _ = make_box_bm(*box)
        append_bmesh(bm, sub, with_col=False)
        sub.free()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("TankGlass", bm, ensure_col=False)


def build_tank_water() -> bpy.types.Object:
    """Subdivided horizontal animated water surface inside the panoramic pecera."""
    bm = bmesh.new()
    nx, ny = 36, 10
    x0, x1 = 0.415, 2.413
    y0, y1 = 0.050, 0.640
    z = 0.985
    grid = [
        [bm.verts.new((x0 + (x1 - x0) * (i / nx), y0 + (y1 - y0) * (j / ny), z)) for i in range(nx + 1)]
        for j in range(ny + 1)
    ]
    for j in range(ny):
        for i in range(nx):
            bm.faces.new([grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("TankWater", bm, ensure_col=False)


def build_glow_bars() -> tuple[bpy.types.Object, bpy.types.Object]:
    """Aquarium internal top LED bar + recessed canopy grow-light bar."""
    t_bm = bmesh.new()
    sub, _ = make_box_bm(0.46, 2.38, 0.055, 0.080, 1.018, 1.028)
    append_bmesh(t_bm, sub, with_col=False)
    sub.free()
    bmesh.ops.recalc_face_normals(t_bm, faces=t_bm.faces)
    tank_light = create_mesh_object("TankLight", t_bm, ensure_col=False)

    u_bm = bmesh.new()
    sub2, _ = make_box_bm(-2.800, 2.800, 0.752, 0.798, 2.990, 2.998)
    append_bmesh(u_bm, sub2, with_col=False)
    sub2.free()
    bmesh.ops.recalc_face_normals(u_bm, faces=u_bm.faces)
    upper_light = create_mesh_object("UpperGrowLight", u_bm, ensure_col=False)
    return tank_light, upper_light


def build_aquascape() -> bpy.types.Object:
    """River-pebble gravel bed and 9 mossy river boulders inside the panoramic pecera."""
    rng = random.Random(101)
    bm = bmesh.new()
    col = bm.loops.layers.float_color.new("Col")

    nx, ny = 44, 14
    x0, x1 = 0.415, 2.410
    y0, y1 = 0.052, 0.635
    sand_lo = hex_lin("#7d857e")
    sand_hi = hex_lin("#b2b7ac")
    sand_moss = hex_lin("#6c7d5c")

    grid = []
    v_cols: dict[bmesh.types.BMVert, tuple[float, float, float, float]] = {}
    for j in range(ny + 1):
        ty = j / ny
        by = y0 + (y1 - y0) * ty
        row = []
        for i in range(nx + 1):
            bx = x0 + (x1 - x0) * (i / nx)
            dune = 0.012 * math.sin(bx * 4.5 + 0.8) + 0.006 * math.cos(bx * 11.0 - ty * 3.0)
            bz = 0.354 + (1.0 - ty) * 0.034 + dune + rng.uniform(-0.0025, 0.0025)
            v = bm.verts.new((bx, by, bz))
            row.append(v)
            c = lerp_rgb(sand_lo, sand_hi, rng.uniform(0.15, 0.90))
            if ty < 0.35 and rng.random() < 0.35:
                c = lerp_rgb(c, sand_moss, 0.35)
            v_cols[v] = (c[0], c[1], c[2], 1.0)
        grid.append(row)

    for j in range(ny):
        for i in range(nx):
            f = bm.faces.new([grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]])
            for l in f.loops:
                l[col] = v_cols[l.vert]

    stone_dark = hex_lin("#3a433d")
    stone_mid = hex_lin("#56615a")
    stone_moss = hex_lin("#4f7640")
    rocks = [
        (0.66, 0.18, 0.382, (0.14, 0.095, 0.115), 0.3),
        (0.84, 0.25, 0.374, (0.09, 0.070, 0.075), -0.5),
        (1.16, 0.16, 0.384, (0.12, 0.075, 0.088), 0.2),
        (1.48, 0.17, 0.384, (0.11, 0.070, 0.078), -0.25),
        (1.86, 0.18, 0.384, (0.16, 0.095, 0.125), 0.4),
        (2.06, 0.24, 0.374, (0.10, 0.070, 0.078), -0.6),
        (2.26, 0.20, 0.378, (0.08, 0.060, 0.065), 0.7),
        (1.68, 0.22, 0.376, (0.075, 0.055, 0.058), 0.8),
        (0.98, 0.14, 0.386, (0.10, 0.068, 0.075), -0.3),
    ]
    for rx, ry, rz, radii, yaw in rocks:
        ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        rverts = ret["verts"]
        cy, sy = math.cos(yaw), math.sin(yaw)
        for v in rverts:
            p = v.co
            n_val = 0.84 + 0.22 * math.sin(p.x * 3.1 + rx * 7.0) * math.cos(p.z * 2.7 + ry * 5.0)
            lx = p.x * radii[0] * n_val
            ly = p.y * radii[1] * n_val
            lz = max(-0.25, p.z) * radii[2] * n_val
            wx = rx + lx * cy - ly * sy
            wy = ry + lx * sy + ly * cy
            wz = rz + lz * 0.85
            v.co = (wx, wy, wz)
            t_top = max(0.0, min(1.0, (wz - rz) / max(radii[2], 0.01)))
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
        for l in f.loops:
            l[col] = fin_c

    dv = [
        bm.verts.new(g2b(0.0, height * 0.40, length * 0.14)),
        bm.verts.new(g2b(0.0, height * 0.82, length * 0.02)),
        bm.verts.new(g2b(0.0, height * 0.68, -length * 0.14)),
        bm.verts.new(g2b(0.0, height * 0.28, -length * 0.12)),
    ]
    f = bm.faces.new(dv)
    for l in f.loops:
        l[col] = fin_c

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


# --- UV Atlas, Cycles AO Bake & Export --------------------------------------------------------


def smart_uv_and_remap(obj: bpy.types.Object, u0: float, u1: float, v0: float, v1: float) -> None:
    """Smart UV Project an object and remap its UVs into a non-overlapping atlas region."""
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

    ao_img = bpy.data.images.new("KitchenAO", width=AO_SIZE, height=AO_SIZE, alpha=False)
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
            f"{obj.name:16s}: {len(mesh.vertices):5d} verts, {tris:5d} tris, "
            f"Godot X=[{min(xs):.3f}, {max(xs):.3f}], "
            f"Y=[{min(zs):.3f}, {max(zs):.3f}], "
            f"Z=[{-max(ys):.3f}, {-min(ys):.3f}]"
        )


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    BLEND_PATH.parent.mkdir(parents=True, exist_ok=True)

    reset_scene()

    body = build_cabinet_body()
    top = build_countertop()
    metal = build_brushed_metal()
    glass = build_glass_appliances()
    cyan = build_glow_cyan()
    pink = build_glow_pink()

    tank_glass = build_tank_glass()
    tank_water = build_tank_water()
    tank_light, upper_light = build_glow_bars()
    aquascape = build_aquascape()
    fish_koi = build_fish_mesh("FishKoi", 0.120, 0.036, 0.022, "#ff681c", "#fff0dc", "#ffffff", calico=True)
    fish_small = build_fish_mesh("FishSmall", 0.075, 0.024, 0.015, "#ff8b26", "#ffe8c6", "#ffbe55", calico=False)

    smart_uv_and_remap(body, 0.005, 0.495, 0.005, 0.995)
    smart_uv_and_remap(top, 0.505, 0.995, 0.005, 0.495)
    smart_uv_and_remap(metal, 0.505, 0.995, 0.505, 0.995)

    non_ao = [cyan, pink, tank_glass, tank_water, tank_light, upper_light, aquascape, fish_koi, fish_small]
    for obj in non_ao:
        obj.hide_render = True
    bake_shared_ao([body, top, metal])
    for obj in non_ao:
        obj.hide_render = False

    convert_ao_to_webp()
    all_objs = [body, top, metal, glass, cyan, pink, tank_glass, tank_water, tank_light, upper_light, aquascape, fish_koi, fish_small]
    verify_and_log(all_objs, {"CabinetBody", "Countertop", "BrushedMetal"})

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
