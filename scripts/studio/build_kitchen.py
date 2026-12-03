"""Build the floating futuristic studio kitchen + cantilevered desayunador in Blender 5.3,
bake shared Cycles AO, and export kitchen.glb.

Run headless:
    /home/marcos/.local/bin/blender --background --python scripts/studio/build_kitchen.py

Outputs:
    studio/assets/kitchen/kitchen.glb
    studio/assets/kitchen/kitchen_ao.webp
    /mnt/ai-models/outputs/clean/kitchen.blend
"""

from __future__ import annotations

import math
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


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_box_bm(
    x0: float,
    x1: float,
    y0: float,
    y1: float,
    z0: float,
    z1: float,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")
    verts = [
        bm.verts.new((x0, y0, z0)),
        bm.verts.new((x1, y0, z0)),
        bm.verts.new((x1, y1, z0)),
        bm.verts.new((x0, y1, z0)),
        bm.verts.new((x0, y0, z1)),
        bm.verts.new((x1, y0, z1)),
        bm.verts.new((x1, y1, z1)),
        bm.verts.new((x0, y1, z1)),
    ]
    faces_idx = [
        (0, 3, 2, 1),  # -Z bottom
        (4, 5, 6, 7),  # +Z top
        (0, 1, 5, 4),  # -Y back
        (2, 3, 7, 6),  # +Y front
        (0, 4, 7, 3),  # -X left
        (1, 2, 6, 5),  # +X right
    ]
    for idxs in faces_idx:
        f = bm.faces.new([verts[i] for i in idxs])
        f[zone_layer] = zone
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer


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


def make_desayunador_wing_bm(
    x0: float,
    hx0: float,
    hx1: float,
    x1: float,
    y0: float,
    hy0: float,
    hy1: float,
    y1: float,
    radius: float,
    z0: float,
    z1: float,
    arc_segs: int = 12,
    zone: float = 0.0,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    """Create the cantilevered desayunador slab with a rear planter hole and rounded front corners."""
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")

    # Build rear 3x2 grid (y in [y0, hy0, hy1], x in [x0, hx0, hx1, x1]) with (1, 1) hole open.
    xs_rear = (x0, hx0, hx1, x1)
    ys_rear = (y0, hy0, hy1)
    bot_r = [[bm.verts.new((x, y, z0)) for x in xs_rear] for y in ys_rear]
    top_r = [[bm.verts.new((x, y, z1)) for x in xs_rear] for y in ys_rear]

    def q(v0, v1, v2, v3) -> None:
        f = bm.faces.new([v0, v1, v2, v3])
        f[zone_layer] = zone

    # Top & bottom faces for rear 3x2 grid (row 0 full, row 1 left+right only).
    for i in range(3):
        q(top_r[0][i], top_r[0][i + 1], top_r[1][i + 1], top_r[1][i])
        q(bot_r[0][i], bot_r[1][i], bot_r[1][i + 1], bot_r[0][i + 1])
    for i in (0, 2):
        q(top_r[1][i], top_r[1][i + 1], top_r[2][i + 1], top_r[2][i])
        q(bot_r[1][i], bot_r[2][i], bot_r[2][i + 1], bot_r[1][i + 1])

    # Back wall (y = y0)
    for i in range(3):
        q(bot_r[0][i], bot_r[0][i + 1], top_r[0][i + 1], top_r[0][i])
    # Rear side walls (y0..hy1)
    for j in range(2):
        q(bot_r[j + 1][0], bot_r[j][0], top_r[j][0], top_r[j + 1][0])
        q(bot_r[j][3], bot_r[j + 1][3], top_r[j + 1][3], top_r[j][3])
    # Planter cutout inner walls (4 sides)
    q(bot_r[1][2], bot_r[1][1], top_r[1][1], top_r[1][2])  # y = hy0
    q(bot_r[2][1], bot_r[2][2], top_r[2][2], top_r[2][1])  # y = hy1
    q(bot_r[1][1], bot_r[2][1], top_r[2][1], top_r[1][1])  # x = hx0
    q(bot_r[2][2], bot_r[1][2], top_r[1][2], top_r[2][2])  # x = hx1

    # Front rounded section (y in [hy1, y1]), welded directly onto the 4 verts at y = hy1!
    y_arc = y1 - radius
    rc_right = (x1 - radius, y_arc)
    rc_left = (x0 + radius, y_arc)

    front_top_loop: list[bmesh.types.BMVert] = [
        top_r[2][0],
        top_r[2][1],
        top_r[2][2],
        top_r[2][3],
    ]
    front_bot_loop: list[bmesh.types.BMVert] = [
        bot_r[2][0],
        bot_r[2][1],
        bot_r[2][2],
        bot_r[2][3],
    ]

    # Right rounded corner: angle 0 -> pi/2 around rc_right
    arc_pts: list[tuple[float, float]] = []
    for k in range(arc_segs + 1):
        a = (k / arc_segs) * (math.pi * 0.5)
        arc_pts.append((rc_right[0] + radius * math.cos(a), rc_right[1] + radius * math.sin(a)))
    # Left rounded corner: angle pi/2 -> pi around rc_left
    for k in range(arc_segs + 1):
        a = math.pi * 0.5 + (k / arc_segs) * (math.pi * 0.5)
        arc_pts.append((rc_left[0] + radius * math.cos(a), rc_left[1] + radius * math.sin(a)))

    arc_top = [bm.verts.new((px, py, z1)) for px, py in arc_pts]
    arc_bot = [bm.verts.new((px, py, z0)) for px, py in arc_pts]

    front_top_loop.extend(arc_top)
    front_bot_loop.extend(arc_bot)

    ft_face = bm.faces.new(front_top_loop)
    ft_face[zone_layer] = zone
    fb_face = bm.faces.new(list(reversed(front_bot_loop)))
    fb_face[zone_layer] = zone

    # Stitch front outer side walls from top_r[2][3] -> arc -> top_r[2][0].
    side_top = [top_r[2][3]] + arc_top + [top_r[2][0]]
    side_bot = [bot_r[2][3]] + arc_bot + [bot_r[2][0]]
    for i in range(len(side_top) - 1):
        q(side_bot[i], side_bot[i + 1], side_top[i + 1], side_top[i])

    # Triangulate the two flat front top/bottom faces cleanly so beveling operates on tris with 0 deg inner edges.
    res = bmesh.ops.triangulate(bm, faces=[ft_face, fb_face])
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

    hw = width * 0.5
    inner_bot, outer_bot, inner_top, outer_top = [], [], [], []
    n = len(pts)
    for i, (px, py) in enumerate(pts):
        if i == 0:
            tx, ty = 0.0, 1.0
        elif i == n - 1:
            tx, ty = 0.0, -1.0
        else:
            dx = pts[i + 1][0] - pts[i - 1][0]
            dy = pts[i + 1][1] - pts[i - 1][1]
            ln = max(math.hypot(dx, dy), 1e-6)
            tx, ty = dx / ln, dy / ln
        # Outward normal (to right of CCW path)
        nx, ny = ty, -tx
        inner_bot.append(bm.verts.new((px - nx * hw, py - ny * hw, z0)))
        outer_bot.append(bm.verts.new((px + nx * hw, py + ny * hw, z0)))
        inner_top.append(bm.verts.new((px - nx * hw, py - ny * hw, z1)))
        outer_top.append(bm.verts.new((px + nx * hw, py + ny * hw, z1)))

    for i in range(n - 1):
        bm.faces.new([inner_top[i], outer_top[i], outer_top[i + 1], inner_top[i + 1]])
        bm.faces.new([outer_bot[i], inner_bot[i], inner_bot[i + 1], outer_bot[i + 1]])
        bm.faces.new([outer_bot[i], outer_bot[i + 1], outer_top[i + 1], outer_top[i]])
        bm.faces.new([inner_bot[i + 1], inner_bot[i], inner_top[i], inner_top[i + 1]])
    bm.faces.new([inner_bot[0], outer_bot[0], outer_top[0], inner_top[0]])
    bm.faces.new([outer_bot[-1], inner_bot[-1], inner_top[-1], outer_top[-1]])


def build_cabinet_body() -> bpy.types.Object:
    """Floating cabinet carcase (hollow under sink), flush fronts, and desayunador rear niche module."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    # 1. Main carcase behind fronts (x in [-2.95, +0.60], 18 cm air below).
    # Lower carcase below sink basin floor (bz in [0.215, 0.640]).
    carcase_low, clz = make_box_bm(-2.950, 0.600, 0.015, 0.595, 0.215, 0.640, zone=0.0)
    parts.append((carcase_low, clz, BEVEL_WIDTH))

    # Upper carcase with open cutout beneath the 24 cm deep sink (x in [-0.450, +0.100], y in [0.095, 0.545]).
    carcase_hi, chz = make_slab_with_hole_bm(
        (-2.950, -0.450, 0.100, 0.600),
        (0.015, 0.095, 0.545, 0.595),
        0.640,
        0.860,
        zone=0.0,
    )
    parts.append((carcase_hi, chz, BEVEL_WIDTH))

    # Recessed floating belly under carcase (forms crisp shadow line + LED trough).
    belly, bz = make_box_bm(-2.935, 0.595, 0.045, 0.555, 0.180, 0.215, zone=1.0)
    parts.append((belly, bz, 0.004))

    # 2. Rear support module under desayunador (x in [+0.602, +1.450]) with open niche facing +X.
    bar_rear, brz = make_box_bm(0.602, 1.450, 0.025, 0.640, 0.215, 0.850, zone=0.0)
    recess_axis_face(bar_rear, brz, Vector((1.0, 0.0, 0.0)), 0.055, 0.055, 0.340, recess_zone=0.5)
    parts.append((bar_rear, brz, BEVEL_WIDTH))

    bar_belly, bbz = make_box_bm(0.597, 1.435, 0.050, 0.555, 0.180, 0.215, zone=1.0)
    parts.append((bar_belly, bbz, 0.004))

    # Shelf inside the +X storage niche of the desayunador rear module.
    niche_shelf, nsz = make_box_bm(1.115, 1.442, 0.085, 0.580, 0.515, 0.540, zone=0.5)
    parts.append((niche_shelf, nsz, 0.003))

    # Hollow upper collar around the recessed planter (bz in [0.850, 0.990], clears riser at x <= 0.650).
    planter_collar, pcz = make_slab_with_hole_bm(
        (0.652, 0.720, 1.330, 1.450),
        (0.025, 0.110, 0.560, 0.640),
        0.850,
        0.990,
        zone=0.0,
    )
    parts.append((planter_collar, pcz, BEVEL_WIDTH))

    # Recessed dark volcanic-substrate bed inside the planter trough.
    substrate, subz = make_box_bm(0.732, 1.318, 0.122, 0.548, 0.866, 0.985, zone=1.0)
    parts.append((substrate, subz, 0.004))

    # 3. Flush module fronts facing +Y into room (with 25 mm top gola gap bz in [0.835, 0.860]):
    def add_front(x0: float, x1: float, z0: float, z1: float, zone: float = 0.0, inset_face: bool = True) -> None:
        fr, fz = make_box_bm(x0, x1, 0.595, 0.630, z0, z1, zone=zone)
        if inset_face:
            recess_axis_face(fr, fz, Vector((0.0, 1.0, 0.0)), 0.022, 0.022, 0.004, recess_zone=0.5)
        parts.append((fr, fz, 0.004))

    # 3a. Compact 45 cm Dishwasher (DishDrawer double-drawer style, x in [+0.150, +0.600]).
    add_front(0.155, 0.592, 0.198, 0.511)
    add_front(0.155, 0.592, 0.521, 0.834)

    # 3b. Under-sink twin doors (x in [-0.500, +0.150]).
    add_front(-0.495, -0.180, 0.198, 0.834)
    add_front(-0.170, 0.145, 0.198, 0.834)

    # 3c. Under-counter fridge & freezer (4 push-to-open drawers in 2 x 47.5 cm columns, x in [-1.450, -0.500]).
    # Column A (x in [-0.975, -0.500]): shallow top fresh + tall bottom bottle drawer.
    add_front(-0.970, -0.505, 0.600, 0.834)
    add_front(-0.970, -0.505, 0.198, 0.590)
    # Column B (x in [-1.450, -0.975]): multi-zone upper + -18C freezer lower.
    add_front(-1.445, -0.980, 0.522, 0.834)
    add_front(-1.445, -0.980, 0.198, 0.512)

    # 3d. Storage 3-drawer bank (x in [-2.020, -1.450]).
    add_front(-2.015, -1.455, 0.198, 0.402)
    add_front(-2.015, -1.455, 0.412, 0.618)
    add_front(-2.015, -1.455, 0.628, 0.834)

    # 3e. Dark oven bay backing inset symmetrically under 44 cm cooktop (x in [-2.480, -2.020]).
    oven_back, obz = make_box_bm(-2.478, -2.022, 0.575, 0.598, 0.198, 0.858, zone=1.0)
    parts.append((oven_back, obz, 0.003))

    # 3f. Outer left-wall vertical storage / spice pull-out (x in [-2.950, -2.480]).
    add_front(-2.945, -2.485, 0.198, 0.834)

    # 3g. Matte dark drain cavity cylinder inside the 24 cm deep sink floor (-0.175, 0.320).
    dcav = bmesh.new()
    dcz = dcav.faces.layers.float.new("zone")
    add_flat_disk(dcav, -0.175, 0.320, 0.659, 0.038, segs=28, thickness=0.005)
    for f in dcav.faces:
        f[dcz] = 1.0
    bmesh.ops.recalc_face_normals(dcav, faces=dcav.faces)
    parts.append((dcav, dcz, 0.0005))

    merged = bmesh.new()
    merged.loops.layers.float_color.new("Col")
    for bm, zl, bw in parts:
        bevel_and_bake_vertex_colors(bm, zl, bw)
        append_bmesh(merged, bm)
        bm.free()

    return create_mesh_object("CabinetBody", merged, ensure_col=True)


def build_countertop() -> bpy.types.Object:
    """Seamless main countertop with sink cutout, 15 cm cascade riser, and rounded desayunador wing."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    # 1. Main countertop (x in [-2.95, +0.60], y in [0.012, 0.660], z in [0.860, 0.900])
    # with sink hole at x in [-0.435, +0.085], y in [0.110, 0.530].
    main_top, mtz = make_slab_with_hole_bm(
        (-2.950, -0.435, 0.085, 0.600),
        (0.012, 0.110, 0.530, 0.660),
        0.860,
        0.900,
        zone=0.0,
    )
    parts.append((main_top, mtz, BEVEL_WIDTH))

    # 2. 15 cm cascade riser bridging main counter (0.90) to desayunador (0.99/1.05).
    riser, rz = make_box_bm(0.600, 0.650, 0.025, 0.660, 0.860, 0.990, zone=0.5)
    parts.append((riser, rz, 0.004))

    # 3. Cantilevered flying desayunador slab with planter cutout and 14 cm rounded front corners.
    wing, wz = make_desayunador_wing_bm(
        x0=0.600,
        hx0=0.720,
        hx1=1.330,
        x1=1.450,
        y0=0.025,
        hy0=0.110,
        hy1=0.560,
        y1=1.860,
        radius=0.140,
        z0=0.990,
        z1=1.050,
        arc_segs=12,
        zone=0.0,
    )
    parts.append((wing, wz, BEVEL_WIDTH))

    merged = bmesh.new()
    merged.loops.layers.float_color.new("Col")
    for bm, zl, bw in parts:
        bevel_and_bake_vertex_colors(bm, zl, bw)
        append_bmesh(merged, bm)
        bm.free()

    return create_mesh_object("Countertop", merged, ensure_col=True)


def build_brushed_metal() -> bpy.types.Object:
    """Brushed-titanium cantilever ribs, brackets, gola channels, deep sink+drain, faucet, extractor, oven."""
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    # 1. Two tapered cantilever keel ribs under the flying desayunador wing.
    for rx in (0.760, 1.290):
        bm = bmesh.new()
        zl = bm.faces.layers.float.new("zone")
        x0, x1 = rx - 0.018, rx + 0.018
        y0, y1 = 0.250, 1.680
        z_top = 0.990
        z_b0, z_b1 = 0.918, 0.968
        verts = [
            bm.verts.new((x0, y0, z_b0)),
            bm.verts.new((x1, y0, z_b0)),
            bm.verts.new((x1, y1, z_b1)),
            bm.verts.new((x0, y1, z_b1)),
            bm.verts.new((x0, y0, z_top)),
            bm.verts.new((x1, y0, z_top)),
            bm.verts.new((x1, y1, z_top)),
            bm.verts.new((x0, y1, z_top)),
        ]
        for idxs in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)]:
            f = bm.faces.new([verts[i] for i in idxs])
            f[zl] = 0.0
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        parts.append((bm, zl, SMALL_BEVEL_WIDTH))

    # 2. Recessed rear wall-anchor brackets under carcase (anodized dark titanium).
    for bx in (-2.60, -1.55, -0.35, 0.95):
        brk, bkz = make_box_bm(bx - 0.032, bx + 0.032, 0.015, 0.210, 0.175, 0.215, zone=0.8)
        parts.append((brk, bkz, SMALL_BEVEL_WIDTH))

    # 3. Continuous recessed gola titanium channels (split around oven bay) & vertical dividers.
    for gx0, gx1 in ((-2.945, -2.485), (-2.015, 0.592)):
        gola, gz = make_box_bm(gx0, gx1, 0.596, 0.620, 0.836, 0.859, zone=0.0)
        parts.append((gola, gz, SMALL_BEVEL_WIDTH))

    for vx in (-0.975, -0.500, 0.150):
        vtrim, vtz = make_box_bm(vx - 0.004, vx + 0.004, 0.596, 0.625, 0.198, 0.835, zone=0.8)
        parts.append((vtrim, vtz, 0.0015))

    # 4. Deep 24 cm dark titanium sink basin (no drainer) + realistic circular drain & strainer.
    flange, flz = make_slab_with_hole_bm(
        (-0.447, -0.429, 0.079, 0.097),
        (0.098, 0.116, 0.524, 0.542),
        0.896,
        0.903,
        zone=0.8,
    )
    parts.append((flange, flz, 0.0015))

    # Basin floor at bz = 0.650..0.662 (23.8 cm deep from 0.900 rim) & 4 inner walls.
    s_floor, sfz = make_box_bm(-0.431, 0.081, 0.114, 0.526, 0.650, 0.662, zone=0.8)
    parts.append((s_floor, sfz, 0.0015))
    for wbox in [
        (-0.437, -0.427, 0.112, 0.528, 0.662, 0.896),
        (0.077, 0.087, 0.112, 0.528, 0.662, 0.896),
        (-0.427, 0.077, 0.108, 0.118, 0.662, 0.896),
        (-0.427, 0.077, 0.522, 0.532, 0.662, 0.896),
    ]:
        sw, swz = make_box_bm(*wbox, zone=0.8)
        parts.append((sw, swz, 0.0015))

    # Circular drain bezel ring (bright brushed titanium) centered at (-0.175, 0.320).
    drain_ring, drrz = make_ring_bm(-0.175, 0.320, 0.662, 0.666, 0.036, 0.056, segs=32, zone=0.0)
    parts.append((drain_ring, drrz, 0.001))

    # 4 radial titanium strainer crossbars + small center cap over dark drain opening.
    for bar_box in [
        (-0.215, -0.135, 0.317, 0.323, 0.664, 0.667),
        (-0.178, -0.172, 0.280, 0.360, 0.664, 0.667),
        (-0.189, -0.161, 0.306, 0.334, 0.664, 0.668),
    ]:
        sb, sbz = make_box_bm(*bar_box, zone=0.0)
        parts.append((sb, sbz, 0.0008))

    # 5. Arched gooseneck brushed-titanium faucet centered behind sink at (-0.175, 0.072).
    f_base = bmesh.new()
    fbz = f_base.faces.layers.float.new("zone")
    add_tube_polyline(
        f_base,
        fbz,
        [Vector((-0.175, 0.072, 0.900)), Vector((-0.175, 0.072, 0.932))],
        radius=0.022,
        zone=0.0,
        sides=20,
    )
    parts.append((f_base, fbz, 0.0012))

    neck = bmesh.new()
    nz = neck.faces.layers.float.new("zone")
    neck_pts: list[Vector] = [
        Vector((-0.175, 0.072, 0.928)),
        Vector((-0.175, 0.072, 1.045)),
    ]
    arc_cy = 0.172
    arc_cz = 1.065
    arc_r = 0.100
    for i in range(15):
        th = math.pi - (i / 14.0) * math.pi
        neck_pts.append(Vector((-0.175, arc_cy + arc_r * math.cos(th), arc_cz + arc_r * math.sin(th))))
    neck_pts.append(Vector((-0.175, 0.272, 1.038)))
    add_tube_polyline(neck, nz, neck_pts, radius=0.011, zone=0.0, sides=16)
    parts.append((neck, nz, 0.0008))

    lever, lvz = make_box_bm(-0.145, -0.115, 0.064, 0.080, 0.916, 0.962, zone=0.0)
    parts.append((lever, lvz, 0.0015))

    # 6. Linear downdraft extractor grille behind 44 cm domino hob (x in [-2.470, -2.030], y in [0.055, 0.125]).
    ex_frame, exz = make_slab_with_hole_bm(
        (-2.475, -2.455, -2.045, -2.025),
        (0.053, 0.067, 0.113, 0.127),
        0.898,
        0.906,
        zone=0.8,
    )
    parts.append((ex_frame, exz, 0.0012))
    for i in range(3):
        ly = 0.073 + i * 0.013
        slat, slz = make_box_bm(-2.455, -2.045, ly, ly + 0.005, 0.901, 0.905, zone=0.0)
        parts.append((slat, slz, 0.001))

    # 7. Built-in 46 cm oven dark anodized surround frame + brushed-titanium handle (x in [-2.475, -2.025]).
    for obox in [
        (-2.475, -2.450, 0.595, 0.633, 0.202, 0.855),
        (-2.050, -2.025, 0.595, 0.633, 0.202, 0.855),
        (-2.450, -2.050, 0.595, 0.633, 0.202, 0.230),
        (-2.450, -2.050, 0.595, 0.633, 0.835, 0.855),
    ]:
        ob, obfz = make_box_bm(*obox, zone=0.8)
        parts.append((ob, obfz, SMALL_BEVEL_WIDTH))

    ov_handle, ohz = make_box_bm(-2.410, -2.090, 0.642, 0.662, 0.728, 0.744, zone=0.0)
    parts.append((ov_handle, ohz, SMALL_BEVEL_WIDTH))
    for sx in (-2.390, -2.110):
        stand, stz = make_box_bm(sx - 0.008, sx + 0.008, 0.633, 0.644, 0.731, 0.741, zone=0.8)
        parts.append((stand, stz, 0.001))

    # 8. Capacitive touch panel bezel on the 15 cm cascade riser (x = 0.600, dark anodized satin).
    cbez, cbz = make_box_bm(0.594, 0.602, 0.160, 0.520, 0.942, 1.016, zone=0.8)
    parts.append((cbez, cbz, 0.0015))

    # 9. Flush brushed-titanium planter rim flange & dark anodized inner liner (x in [0.72, 1.33]).
    p_flange, pfz = make_slab_with_hole_bm(
        (0.706, 0.722, 1.328, 1.344),
        (0.096, 0.112, 0.558, 0.574),
        1.048,
        1.053,
        zone=0.0,
    )
    parts.append((p_flange, pfz, 0.0012))

    p_floor, pffz = make_box_bm(0.718, 1.332, 0.108, 0.562, 0.851, 0.865, zone=0.8)
    parts.append((p_floor, pffz, 0.0015))
    for pwbox in [
        (0.710, 0.720, 0.110, 0.560, 0.855, 1.048),
        (1.330, 1.340, 0.110, 0.560, 0.855, 1.048),
        (0.720, 1.330, 0.100, 0.110, 0.855, 1.048),
        (0.720, 1.330, 0.560, 0.570, 0.855, 1.048),
    ]:
        pw, pwz = make_box_bm(*pwbox, zone=0.8)
        parts.append((pw, pwz, 0.0015))

    merged = bmesh.new()
    merged.loops.layers.float_color.new("Col")
    for bm, zl, bw in parts:
        bevel_and_bake_vertex_colors(bm, zl, bw)
        append_bmesh(merged, bm)
        bm.free()

    return create_mesh_object("BrushedMetal", merged, ensure_col=True)


def build_glass_appliances() -> bpy.types.Object:
    """Obsidian domino hob slab, smoked oven glass, capacitive riser glass, and dark drain cavity."""
    bm = bmesh.new()

    boxes = [
        # Vertical 44 cm obsidian induction cooktop glass slab (centered at x = -2.250)
        (-2.470, -2.030, 0.145, 0.605, 0.900, 0.905),
        # Narrower 46 cm oven smoked glass door + upper control fascia (centered at x = -2.250)
        (-2.449, -2.051, 0.618, 0.635, 0.231, 0.774),
        (-2.449, -2.051, 0.618, 0.635, 0.778, 0.834),
        # Capacitive touch strip glass on 15 cm step riser (x = 0.600)
        (0.590, 0.595, 0.172, 0.508, 0.948, 1.010),
    ]
    for box in boxes:
        sub, _ = make_box_bm(*box, zone=0.0)
        append_bmesh(bm, sub, with_col=False)
        sub.free()

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("GlassAppliances", bm, ensure_col=False)


def build_glow_cyan() -> bpy.types.Object:
    """Under-belly float LED, curved desayunador wing LED, appliance hairlines, planter LED."""
    bm = bmesh.new()

    strips = [
        # Continuous floating under-belly cyan LED (x in [-2.910, +1.410], >= 17.8 cm above floor)
        (-2.910, 1.410, 0.538, 0.556, 0.178, 0.183),
        # Dishwasher status LED bar in top gola (x in [0.150, 0.600])
        (0.190, 0.560, 0.620, 0.628, 0.843, 0.848),
        # Fridge/freezer chill-line LED in top gola (x in [-1.450, -0.500])
        (-1.425, -0.525, 0.620, 0.627, 0.843, 0.847),
        # Oven minimal status/clock hairline (centered at x = -2.250)
        (-2.320, -2.180, 0.634, 0.638, 0.805, 0.812),
        # Recessed inner perimeter micro-LED inside planter lip (x in [0.72, 1.33])
        (0.721, 1.329, 0.111, 0.116, 1.028, 1.033),
        (0.721, 1.329, 0.554, 0.559, 1.028, 1.033),
        (0.721, 0.726, 0.116, 0.554, 1.028, 1.033),
        (1.324, 1.329, 0.116, 0.554, 1.028, 1.033),
    ]
    for box in strips:
        sub, _ = make_box_bm(*box)
        append_bmesh(bm, sub, with_col=False)
        sub.free()

    # Rounded underside perimeter LED loop under the flying desayunador wing.
    add_u_strip_rounded(
        bm,
        x0=0.628,
        x1=1.422,
        y_start=0.650,
        y_end=1.832,
        radius=0.112,
        width=0.014,
        z0=0.986,
        z1=0.991,
        arc_segs=12,
    )

    # Faucet base temperature LED ring at (-0.175, 0.072).
    add_flat_ring(bm, -0.175, 0.072, 0.901, 0.022, 0.027, segs=32, thickness=0.0025)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("GlowCyan", bm, ensure_col=False)


def build_glow_riser() -> bpy.types.Object:
    """Soft non-blooming cyan cove LED and capacitive touch hairline on the 15 cm step riser."""
    bm = bmesh.new()
    for box in [
        # Slim 15 cm step cove LED facing -X over dishwasher counter
        (0.594, 0.600, 0.055, 0.625, 0.905, 0.908),
        # Capacitive touch strip micro hairline
        (0.588, 0.591, 0.240, 0.440, 0.976, 0.981),
    ]:
        sub, _ = make_box_bm(*box)
        append_bmesh(bm, sub, with_col=False)
        sub.free()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("GlowRiser", bm, ensure_col=False)


def build_glow_pink() -> bpy.types.Object:
    """Two symmetric inline front-to-back pink induction burner rings on vertical domino hob."""
    bm = bmesh.new()

    # Inline front-to-back symmetric burners centered at x = -2.250 (rear deeper, front closer to cook).
    for cy in (0.265, 0.455):
        add_flat_ring(bm, -2.250, cy, 0.905, 0.072, 0.080, segs=40, thickness=0.0018)
        add_flat_disk(bm, -2.250, cy, 0.905, 0.006, segs=16, thickness=0.0018)

    # Two minimal symmetric front touch control dots.
    for cx in (-2.275, -2.225):
        add_flat_disk(bm, cx, 0.570, 0.905, 0.005, segs=16, thickness=0.0018)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("GlowPink", bm, ensure_col=False)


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
    top = build_countertop()
    metal = build_brushed_metal()
    glass = build_glass_appliances()
    cyan = build_glow_cyan()
    riser_glow = build_glow_riser()
    pink = build_glow_pink()

    # Non-overlapping atlas tiles for shared Cycles AO bake.
    smart_uv_and_remap(body, 0.005, 0.495, 0.005, 0.995)
    smart_uv_and_remap(top, 0.505, 0.995, 0.005, 0.495)
    smart_uv_and_remap(metal, 0.505, 0.995, 0.505, 0.995)

    cyan.hide_render = True
    riser_glow.hide_render = True
    pink.hide_render = True
    bake_shared_ao([body, top, metal])
    cyan.hide_render = False
    riser_glow.hide_render = False
    pink.hide_render = False

    convert_ao_to_webp()
    verify_and_log([body, top, metal, glass, cyan, riser_glow, pink], {"CabinetBody", "Countertop", "BrushedMetal"})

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
