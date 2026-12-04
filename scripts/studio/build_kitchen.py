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
    """Floating tall fridge (-X), slimmed counter, fold-up desayunador frame, and ceiling-integrated upper bay."""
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

    # 0. Continuous recessed floating belly ONLY under fridge + main counter (bx <= 0.395);
    # the vacated pecera bay (+0.400..+2.376) stays completely open beneath the fold-up desayunador.
    add_box(-2.960, 0.395, 0.045, 0.555, 0.180, 0.215, zone=1.0, bw=0.004)

    # 1. Tall floating fridge on right (-X: bx in [-2.980, -2.350], bz in [0.180, 2.000]).
    # Lower deep carcase up to sill (bz in [0.215, 1.050]).
    add_box(-2.980, -2.350, 0.015, 0.595, 0.215, 1.050, zone=0.0)
    # Upper 20-deg slanted carcase (bz in [1.050, 2.000], back slopes along wall + 1.8 cm).
    add_slanted(-2.980, -2.350, 0.018, by_wall(2.000) + 0.018, 0.595, 1.050, 2.000, zone=0.0)
    # Two deep lower drawers (clean 18 mm gap at 0.606..0.624) + one tall upper door covering the 20-deg zone.
    add_front(-2.974, -2.356, 0.198, 0.606, y1=0.635)
    add_front(-2.974, -2.356, 0.624, 1.038, y1=0.635)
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

    # 3. Slim dark underside stiffening frame + wall-hinge rail beneath the fold-up desayunador.
    add_box(0.412, 2.365, 0.015, 0.048, 0.955, 0.990, zone=1.0, bw=0.003)
    for rx in (0.640, 1.380, 2.120):
        add_box(rx - 0.018, rx + 0.018, 0.048, 0.585, 0.968, 0.990, zone=1.0, bw=0.002)

    # 4. Ceiling-integrated symmetric upper hydroponic bay (bx in [-2.980, +3.000], bz in [2.430, 3.200]).
    # Front plane at by = 0.875 (world_z = 3.508, open on +X to join Hydroponics L-bay flush at z=3.508).
    uf = 0.875
    ul = 0.830
    # 4a. Top canopy flush against ceiling (bz in [3.015, 3.200]): header, front lip, recessed soffit.
    add_slanted(-2.980, 3.000, by_wall(3.050) + 0.012, by_wall(3.200) + 0.012, uf, 3.050, 3.200, zone=1.0)
    add_box(-2.980, 3.000, ul, uf, 3.015, 3.050, zone=1.0)
    add_slanted(-2.935, 3.000, by_wall(3.015) + 0.012, by_wall(3.050) + 0.012, ul, 3.015, 3.050, zone=0.5)
    # 4b. Bottom floating shelf — slimmed 7 cm bottom slab (bz in [2.510, 2.615], ZERO brackets below!).
    add_slanted(-2.980, 3.000, by_wall(2.510) + 0.012, by_wall(2.580) + 0.012, uf, 2.510, 2.580, zone=1.0)
    add_box(-2.980, 3.000, ul, uf, 2.580, 2.615, zone=1.0)
    add_slanted(-2.935, 3.000, by_wall(2.580) + 0.012, by_wall(2.615) + 0.012, ul, 2.580, 2.615, zone=0.5)
    # 4c. Outer side framing pillar ONLY on -X wall (the +X end opens into Hydroponics L-extension).
    add_slanted(-2.980, -2.935, by_wall(2.580) + 0.012, by_wall(3.050) + 0.012, uf, 2.580, 3.050, zone=1.0)
    # 4d. Recessed dark backing panel behind the upper bay (bz in [2.615, 3.015]).
    add_slanted(
        -2.935, 3.000,
        by_wall(2.615) + 0.012, by_wall(3.015) + 0.012,
        by_wall(2.615) + 0.028,
        2.615, 3.015,
        zone=0.5,
        yf1=by_wall(3.015) + 0.028,
    )

    return assemble_parts("CabinetBody", parts)


def build_countertop() -> bpy.types.Object:
    """Main countertop with sink cutout, relocated fold-up desayunador bar, and empty upper NFT trough."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    # 1. Main countertop (bx in [-2.350, +0.397], by in [0.012, 0.660], bz in [0.860, 0.900])
    # with sink cutout shifted forward to by in [0.155, 0.575] so faucet clears lowered 1.05 m window,
    # leaving a crisp 3 mm fold reveal before the independent desayunador at bx = 0.400.
    main_top, mtz = make_slab_with_hole_bm(
        (-2.350, -0.610, -0.090, 0.397),
        (0.012, 0.155, 0.575, 0.660),
        0.860,
        0.900,
        zone=0.0,
    )
    parts.append((main_top, mtz, BEVEL_WIDTH))

    # 2. Relocated fold-up desayunador bar (bx in [+0.400, +2.376], by in [0.015, 0.660], bz in [0.990, 1.050]).
    # Occupies the vacated pecera bay at stepped bar height and counter depth, open underneath for stools & corner drawers.
    bar_top, btz = make_box_bm(0.400, 2.376, 0.015, 0.660, 0.990, 1.050, zone=0.0)
    parts.append((bar_top, btz, BEVEL_WIDTH))

    # 2b. Counter-attached vertical end-riser (bx in [0.352, 0.397], bz in [0.900, 1.050])
    # flush with the fold-up bar height across a 3 mm reveal and holding a sculpted -X/+Y cove LED pocket.
    for rbox, rzone, rbw in [
        ((0.352, 0.397, 0.012, 0.660, 0.900, 0.928), 0.0, 0.0025),
        ((0.352, 0.397, 0.012, 0.660, 1.018, 1.050), 0.0, 0.0025),
        ((0.366, 0.397, 0.012, 0.644, 0.928, 1.018), 0.5, 0.0020),
        ((0.352, 0.366, 0.012, 0.048, 0.928, 1.018), 0.5, 0.0020),
    ]:
        rbm, rzl = make_box_bm(*rbox, zone=rzone)
        parts.append((rbm, rzl, rbw))

    # 3. Empty satin hydroponic NFT trough inside the upper bay's lower recessed deck (bz in [2.615, 2.690]).
    # Extends to bx = +2.905 to miter cleanly with Hydroponics' top L-bay trough at wz = 3.561.
    trough_body, tbz = make_box_bm(-2.840, 2.905, 0.608, 0.822, 2.615, 2.685, zone=0.0)
    parts.append((trough_body, tbz, 0.004))
    trough_deck, tdz = make_box_bm(-2.815, 2.890, 0.610, 0.808, 2.678, 2.690, zone=1.0)
    parts.append((trough_deck, tdz, 0.003))
    for i in range(28):
        cx = -2.64 + i * (5.36 / 27.0)
        pot_ring, prz = make_ring_bm(cx, 0.710, 2.688, 2.696, 0.025, 0.037, segs=18, zone=1.0)
        parts.append((pot_ring, prz, 0.0015))

    return assemble_parts("Countertop", parts)


def build_brushed_metal() -> bpy.types.Object:
    """Cantilever ribs, pecera titanium frame, fridge hardware, gola channels, sink, faucet, extractor, oven, canopy light housing."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    def add_box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, zone: float = 0.0, bw: float = SMALL_BEVEL_WIDTH) -> None:
        bm, zl = make_box_bm(x0, x1, y0, y1, z0, z1, zone=zone)
        parts.append((bm, zl, bw))

    # 1. Brushed-titanium counter-attached end-riser cove backing & trim + rear pivot rail under fold-up desayunador.
    add_box(0.404, 2.374, 0.015, 0.042, 0.946, 0.960, zone=0.8)
    add_box(0.362, 0.366, 0.050, 0.648, 0.929, 1.017, zone=0.8, bw=0.001)
    add_box(0.362, 0.395, 0.644, 0.648, 0.929, 1.017, zone=0.8, bw=0.001)
    for rtrim in [
        (0.355, 0.362, 0.050, 0.654, 1.011, 1.017),
        (0.355, 0.362, 0.050, 0.654, 0.929, 0.935),
        (0.355, 0.396, 0.648, 0.656, 1.011, 1.017),
        (0.355, 0.396, 0.648, 0.656, 0.929, 0.935),
    ]:
        add_box(*rtrim, zone=0.8, bw=0.0008)

    # 2. Rear wall-anchor brackets under floating main counter & fridge belly.
    for bx in (-2.65, -1.75, -0.35):
        add_box(bx - 0.032, bx + 0.032, 0.015, 0.210, 0.175, 0.215, zone=0.8)

    # 3. Fridge horizontal gola channels (recessed behind fixed chill bars) & vertical edge handle.
    add_box(-2.974, -2.356, 0.596, 0.622, 0.606, 0.624, zone=0.0)
    add_box(-2.974, -2.356, 0.596, 0.624, 1.038, 1.072, zone=0.8)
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

    # 8. Small brushed-titanium flip-up hinges along rear wall seam of fold-up desayunador (visagras chiquitas).
    for hx in (0.640, 1.380, 2.120):
        # Wall-side hinge plate + raised barrel knuckle + top bar strap leaf.
        add_box(hx - 0.044, hx + 0.044, 0.018, 0.032, 0.962, 1.054, zone=0.8, bw=0.0012)
        add_box(hx - 0.042, hx + 0.042, 0.032, 0.088, 1.049, 1.057, zone=0.0, bw=0.0012)
        add_box(hx - 0.046, hx + 0.046, 0.020, 0.038, 1.046, 1.063, zone=0.8, bw=0.0024)

    # 9. Recessed grow-light bar housing inside the upper bay's top canopy soffit (miters flush with Hydroponics at wz=3.575).
    add_box(-2.820, 2.798, 0.742, 0.808, 2.998, 3.015, zone=0.8, bw=0.0015)
    add_box(-2.845, -2.815, 0.736, 0.814, 2.988, 3.015, zone=0.8, bw=0.0015)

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
    """Under-belly float LED, fold-up desayunador underside LED hairline, and appliance hairlines."""
    bm = bmesh.new()
    strips = [
        (-2.940, 0.380, 0.538, 0.556, 0.178, 0.183),
        (0.422, 2.345, 0.632, 0.648, 0.985, 0.990),
        (-0.010, 0.360, 0.620, 0.628, 0.843, 0.848),
        (-1.820, -1.680, 0.634, 0.638, 0.805, 0.812),
    ]
    for box in strips:
        sub, _ = make_box_bm(*box)
        append_bmesh(bm, sub, with_col=False)
        sub.free()

    add_flat_ring(bm, -0.350, 0.148, 0.901, 0.020, 0.025, segs=32, thickness=0.0025)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("GlowCyan", bm, ensure_col=False)


def build_glow_riser() -> bpy.types.Object:
    """Recessed L-wrapped cyan cove LED strips inside the counter-attached end-riser."""
    bm = bmesh.new()
    for box in [
        (0.356, 0.362, 0.056, 0.651, 0.966, 0.980),
        (0.356, 0.394, 0.648, 0.654, 0.966, 0.980),
    ]:
        sub, _ = make_box_bm(*box)
        append_bmesh(bm, sub, with_col=False)
        sub.free()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("GlowRiser", bm, ensure_col=False)


def build_glow_fridge() -> bpy.types.Object:
    """Strictly 2 fixed, proud non-overlapping LED chill bars in the tall fridge gola channels."""
    bm = bmesh.new()
    strips = [
        (-2.940, -2.380, 0.630, 0.638, 1.050, 1.060),
        (-2.940, -2.380, 0.628, 0.636, 0.610, 0.620),
    ]
    for box in strips:
        sub, _ = make_box_bm(*box)
        append_bmesh(bm, sub, with_col=False)
        sub.free()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("GlowFridge", bm, ensure_col=False)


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


def build_upper_grow_light() -> bpy.types.Object:
    """Recessed canopy grow-light bar inside the upper hydroponic shelf."""
    u_bm = bmesh.new()
    sub2, _ = make_box_bm(-2.800, 2.788, 0.752, 0.798, 2.990, 2.998)
    append_bmesh(u_bm, sub2, with_col=False)
    sub2.free()
    bmesh.ops.recalc_face_normals(u_bm, faces=u_bm.faces)
    return create_mesh_object("UpperGrowLight", u_bm, ensure_col=False)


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
    riser_glow = build_glow_riser()
    fridge_glow = build_glow_fridge()
    pink = build_glow_pink()

    upper_light = build_upper_grow_light()

    smart_uv_and_remap(body, 0.005, 0.495, 0.005, 0.995)
    smart_uv_and_remap(top, 0.505, 0.995, 0.005, 0.495)
    smart_uv_and_remap(metal, 0.505, 0.995, 0.505, 0.995)

    non_ao = [glass, cyan, riser_glow, fridge_glow, pink, upper_light]
    for obj in non_ao:
        obj.hide_render = True
    bake_shared_ao([body, top, metal])
    for obj in non_ao:
        obj.hide_render = False

    convert_ao_to_webp()
    all_objs = [body, top, metal, glass, cyan, riser_glow, fridge_glow, pink, upper_light]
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
