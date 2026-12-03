"""Build the futuristic Option B cantilever bar stool in Blender 5.3,
bake shared Cycles AO, and export stool.glb.

Run headless:
    /home/marcos/.local/bin/blender --background --python scripts/studio/build_stool.py

Outputs:
    studio/assets/stool/stool.glb
    studio/assets/stool/stool_ao.webp
    /mnt/ai-models/outputs/clean/stool.blend
"""

from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector


REPO_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "studio" / "assets" / "stool"
GLB_PATH = OUT_DIR / "stool.glb"
AO_PNG_TMP = Path("/tmp/stool_ao_bake.png")
AO_WEBP_PATH = OUT_DIR / "stool_ao.webp"
BLEND_PATH = Path("/mnt/ai-models/outputs/clean/stool.blend")

SMALL_BEVEL_WIDTH = 0.0022
AO_SIZE = 1024
AO_SAMPLES = 48


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_col_layer(bm: bmesh.types.BMesh) -> bmesh.types.BMLayerItem:
    layer = bm.loops.layers.float_color.get("Col")
    if layer is None:
        layer = bm.loops.layers.float_color.new("Col")
    return layer


def append_bmesh(dst: bmesh.types.BMesh, src: bmesh.types.BMesh) -> None:
    src_col = src.loops.layers.float_color["Col"]
    dst_col = set_col_layer(dst)
    vert_map = {v: dst.verts.new(v.co) for v in src.verts}
    for f in src.faces:
        nf = dst.faces.new([vert_map[l.vert] for l in f.loops])
        nf.smooth = f.smooth
        for dl, sl in zip(nf.loops, f.loops):
            dl[dst_col] = sl[src_col]


def create_mesh_object(name: str, bm: bmesh.types.BMesh) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    col_attr = mesh.color_attributes["Col"]
    mesh.color_attributes.active_color = col_attr
    mesh.color_attributes.render_color_index = mesh.color_attributes.find("Col")

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def make_box_beveled(
    x0: float,
    x1: float,
    y0: float,
    y1: float,
    z0: float,
    z1: float,
    zone: float = 0.0,
    bevel_w: float = SMALL_BEVEL_WIDTH,
) -> bmesh.types.BMesh:
    bm = bmesh.new()
    zl = bm.faces.layers.float.new("zone")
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
    for idxs in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)]:
        f = bm.faces.new([verts[i] for i in idxs])
        f[zl] = zone
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    sharp_edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(25.0)]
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

    col_layer = set_col_layer(bm)
    for f in bm.faces:
        z = f[zl]
        for l in f.loops:
            ink = 1.0 if l.vert in ridge_verts else 0.0
            l[col_layer] = (ink, z, 1.0, 1.0)
    return bm


def make_cylinder_beveled(
    p0: Vector,
    p1: Vector,
    radius: float,
    zone: float = 0.0,
    sides: int = 20,
    bevel_w: float = 0.0014,
) -> bmesh.types.BMesh:
    bm = bmesh.new()
    zl = bm.faces.layers.float.new("zone")
    axis = (p1 - p0).normalized()
    ref = Vector((1.0, 0.0, 0.0)) if abs(axis.x) < 0.85 else Vector((0.0, 1.0, 0.0))
    u = axis.cross(ref).normalized()
    v = axis.cross(u).normalized()

    r0 = [bm.verts.new(p0 + (u * math.cos(2.0 * math.pi * i / sides) + v * math.sin(2.0 * math.pi * i / sides)) * radius) for i in range(sides)]
    r1 = [bm.verts.new(p1 + (u * math.cos(2.0 * math.pi * i / sides) + v * math.sin(2.0 * math.pi * i / sides)) * radius) for i in range(sides)]

    for i in range(sides):
        j = (i + 1) % sides
        f = bm.faces.new([r0[i], r0[j], r1[j], r1[i]])
        f[zl] = zone
        f.smooth = True

    f_bot = bm.faces.new(list(reversed(r0)))
    f_bot[zl] = zone
    f_top = bm.faces.new(r1)
    f_top[zl] = zone
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    cap_edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(40.0)]
    ridge_verts: set[bmesh.types.BMVert] = set()
    if cap_edges:
        ret = bmesh.ops.bevel(
            bm,
            geom=cap_edges,
            offset=bevel_w,
            offset_type="OFFSET",
            segments=2,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
        bevel_faces = set(ret["faces"])
        for vt in ret["verts"]:
            if vt.is_valid and all(fc in bevel_faces for fc in vt.link_faces):
                ridge_verts.add(vt)

    col_layer = set_col_layer(bm)
    for f in bm.faces:
        z = f[zl]
        for l in f.loops:
            ink = 1.0 if l.vert in ridge_verts else 0.0
            l[col_layer] = (ink, z, 1.0, 1.0)
    return bm


def catmull_rom_chain(ctrl: list[Vector], samples_per_seg: int = 10) -> list[Vector]:
    """Sample a smooth C1 Catmull-Rom spline through control points."""
    pts = [ctrl[0] + (ctrl[0] - ctrl[1])] + ctrl + [ctrl[-1] + (ctrl[-1] - ctrl[-2])]
    out: list[Vector] = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[i + 2]
        n_step = samples_per_seg if i < len(pts) - 3 else samples_per_seg + 1
        for k in range(n_step):
            t = k / samples_per_seg
            t2 = t * t
            t3 = t2 * t
            pos = 0.5 * (
                (2.0 * p1)
                + (-p0 + p2) * t
                + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
            )
            out.append(pos)
    return out


def rounded_rect_profile(half_w: float, half_h: float, radius: float, segs_per_corner: int = 4) -> list[tuple[float, float]]:
    """2D stadium/rounded-rectangle perimeter points (u, v)."""
    r = min(radius, half_w * 0.95, half_h * 0.95)
    pts: list[tuple[float, float]] = []
    corners = [
        (half_w - r, half_h - r, 0.0),
        (-(half_w - r), half_h - r, math.pi * 0.5),
        (-(half_w - r), -(half_h - r), math.pi),
        (half_w - r, -(half_h - r), math.pi * 1.5),
    ]
    for cx, cy, a0 in corners:
        for i in range(segs_per_corner + 1):
            a = a0 + (i / segs_per_corner) * (math.pi * 0.5)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def sweep_profile(
    pts: list[Vector],
    profile_2d: list[tuple[float, float]],
    init_up: Vector,
    zone: float = 0.0,
    closed_loop: bool = False,
    cap_ends: bool = True,
    ink_ends: bool = False,
) -> bmesh.types.BMesh:
    """Sweep a 2D profile along a 3D polyline using Bishop parallel-transport frames."""
    bm = bmesh.new()
    col_layer = set_col_layer(bm)

    n_pts = len(pts)
    tangents: list[Vector] = []
    for i in range(n_pts):
        if closed_loop:
            t = (pts[(i + 1) % n_pts] - pts[(i - 1) % n_pts]).normalized()
        elif i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == n_pts - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()
        tangents.append(t)

    prev_t = tangents[0]
    b_vec = init_up - prev_t * init_up.dot(prev_t)
    if b_vec.length < 1e-5:
        b_vec = Vector((0.0, 1.0, 0.0)) - prev_t * prev_t.y
    b_vec.normalize()
    n_vec = b_vec.cross(prev_t).normalized()

    rings: list[list[bmesh.types.BMVert]] = []
    for i, p in enumerate(pts):
        t = tangents[i]
        rot_axis = prev_t.cross(t)
        if rot_axis.length > 1e-6:
            ang = prev_t.angle(t)
            q = Matrix.Rotation(ang, 3, rot_axis.normalized())
            n_vec = (q @ n_vec).normalized()
            b_vec = t.cross(n_vec).normalized()
        prev_t = t

        ring = [bm.verts.new(p + n_vec * u + b_vec * v) for u, v in profile_2d]
        rings.append(ring)

    m = len(profile_2d)
    end_verts: set[bmesh.types.BMVert] = set()
    if not closed_loop and ink_ends:
        end_verts.update(rings[0])
        end_verts.update(rings[-1])

    ring_count = len(rings) if closed_loop else len(rings) - 1
    for i in range(ring_count):
        r0 = rings[i]
        r1 = rings[(i + 1) % len(rings)]
        for s in range(m):
            s1 = (s + 1) % m
            f = bm.faces.new([r0[s], r0[s1], r1[s1], r1[s]])
            f.smooth = True
            for l in f.loops:
                ink = 1.0 if l.vert in end_verts else 0.0
                l[col_layer] = (ink, zone, 1.0, 1.0)

    if not closed_loop and cap_ends:
        f0 = bm.faces.new(list(reversed(rings[0])))
        f0.smooth = False
        for l in f0.loops:
            l[col_layer] = (1.0 if ink_ends else 0.0, zone, 1.0, 1.0)
        f1 = bm.faces.new(rings[-1])
        f1.smooth = False
        for l in f1.loops:
            l[col_layer] = (1.0 if ink_ends else 0.0, zone, 1.0, 1.0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def make_arc_points(center: Vector, r_vec_a: Vector, r_vec_b: Vector, segs: int) -> list[Vector]:
    """Quarter/arbitrary arc from center + r_vec_a to center + r_vec_b."""
    pts: list[Vector] = []
    for k in range(segs + 1):
        th = (k / segs) * (math.pi * 0.5)
        pts.append(center + r_vec_a * math.cos(th) + r_vec_b * math.sin(th))
    return pts


def build_brushed_metal() -> bpy.types.Object:
    """Option B continuous C-cantilever brushed-titanium sled frame + swept backrest cradle."""
    parts: list[bmesh.types.BMesh] = []

    rail_prof = rounded_rect_profile(half_w=0.0115, half_h=0.0145, radius=0.007, segs_per_corner=4)
    z_floor = 0.0185  # sits cleanly on 4 mm glides (bottom = 0.000)
    z_seat_rail = 0.642

    # 1. Continuous U-sled floor runner + twin front columns + cantilevered under-seat rails.
    # Build one continuous symmetric path from right rear cradle -> floor -> left rear cradle?
    # Better: build the closed continuous floor-to-seat U-frame in 3 smooth connected paths:
    # A) Continuous floor runner U (right front -> right rear corner -> rear tie -> left rear corner -> left front)
    #    Wait: making each side rail + rear tie ONE continuous path gives zero visible seams!
    path_pts: list[Vector] = []

    # Start at right under-seat rear tip (+0.194, +0.180, 0.642) -> forward to front bend -> down column ->
    # floor runner -> right rear U-bend -> rear tie -> left rear U-bend -> left floor runner -> up left column ->
    # left under-seat rail!
    # Right side (going forward along under-seat rail, down front column, back along floor):
    x_seat = 0.194
    x_floor = 0.212
    r_top = 0.068
    r_bot = 0.074
    r_rear = 0.072

    # Under-seat right rail (from by=+0.175 forward to by=-0.105)
    for k in range(7):
        by = 0.175 - (k / 6.0) * 0.280
        path_pts.append(Vector((x_seat, by, z_seat_rail)))

    # Top-front bend (center at y=-0.105, z=z_seat_rail - r_top)
    top_c = Vector((x_seat, -0.105, z_seat_rail - r_top))
    arc_top_r = make_arc_points(top_c, Vector((0.0, 0.0, r_top)), Vector((0.0, -r_top, 0.0)), 10)
    path_pts.extend(arc_top_r[1:])

    # Front angled column from (x_seat, -0.173, 0.574) down to (x_floor, -0.220, z_floor + r_bot)
    col_start = Vector((x_seat, -0.173, z_seat_rail - r_top))
    col_end = Vector((x_floor, -0.218, z_floor + r_bot))
    for k in range(1, 10):
        t = k / 10.0
        # Slight smooth S-flare in X and Y
        s_t = t * t * (3.0 - 2.0 * t)
        px = col_start.x + (col_end.x - col_start.x) * s_t
        py = col_start.y + (col_end.y - col_start.y) * t
        pz = col_start.z + (col_end.z - col_start.z) * t
        path_pts.append(Vector((px, py, pz)))

    # Bottom-front bend on right side (from front column into floor runner)
    bot_c = Vector((x_floor, -0.144, z_floor + r_bot))
    arc_bot_r = make_arc_points(bot_c, Vector((0.0, -r_bot, 0.0)), Vector((0.0, 0.0, -r_bot)), 10)
    path_pts.extend(arc_bot_r)

    # Right floor runner back to rear corner
    for k in range(1, 7):
        by = -0.144 + (k / 6.0) * (0.235 - r_rear + 0.144)
        path_pts.append(Vector((x_floor, by, z_floor)))

    # Right rear U-corner (into horizontal rear tie bar at by = +0.235)
    rr_c = Vector((x_floor - r_rear, 0.235 - r_rear, z_floor))
    arc_rr = make_arc_points(rr_c, Vector((r_rear, 0.0, 0.0)), Vector((0.0, r_rear, 0.0)), 10)
    path_pts.extend(arc_rr[1:])

    # Rear tie bar across X from +(x_floor - r_rear) to -(x_floor - r_rear)
    x_span = x_floor - r_rear
    for k in range(1, 9):
        px = x_span - (k / 8.0) * (2.0 * x_span)
        path_pts.append(Vector((px, 0.235, z_floor)))

    # Left rear U-corner
    lr_c = Vector((-x_floor + r_rear, 0.235 - r_rear, z_floor))
    arc_lr = make_arc_points(lr_c, Vector((0.0, r_rear, 0.0)), Vector((-r_rear, 0.0, 0.0)), 10)
    path_pts.extend(arc_lr[1:])

    # Left floor runner forward
    for k in range(1, 7):
        by = (0.235 - r_rear) - (k / 6.0) * (0.235 - r_rear + 0.144)
        path_pts.append(Vector((-x_floor, by, z_floor)))

    # Left bottom-front bend
    bot_cl = Vector((-x_floor, -0.144, z_floor + r_bot))
    arc_bot_l = make_arc_points(bot_cl, Vector((0.0, 0.0, -r_bot)), Vector((0.0, -r_bot, 0.0)), 10)
    path_pts.extend(arc_bot_l[1:])

    # Left angled front column going up
    l_col_start = Vector((-x_floor, -0.218, z_floor + r_bot))
    l_col_end = Vector((-x_seat, -0.173, z_seat_rail - r_top))
    for k in range(1, 10):
        t = k / 10.0
        s_t = t * t * (3.0 - 2.0 * t)
        px = l_col_start.x + (l_col_end.x - l_col_start.x) * s_t
        py = l_col_start.y + (l_col_end.y - l_col_start.y) * t
        pz = l_col_start.z + (l_col_end.z - l_col_start.z) * t
        path_pts.append(Vector((px, py, pz)))

    # Left top-front bend
    top_cl = Vector((-x_seat, -0.105, z_seat_rail - r_top))
    arc_top_l = make_arc_points(top_cl, Vector((0.0, -r_top, 0.0)), Vector((0.0, 0.0, r_top)), 10)
    path_pts.extend(arc_top_l)

    # Left under-seat rail back to rear tip
    for k in range(1, 7):
        by = -0.105 + (k / 6.0) * 0.280
        path_pts.append(Vector((-x_seat, by, z_seat_rail)))

    # Deduplicate near-identical consecutive points so tangents stay clean.
    clean_pts: list[Vector] = [path_pts[0]]
    for p in path_pts[1:]:
        if (p - clean_pts[-1]).length > 1e-4:
            clean_pts.append(p)

    parts.append(sweep_profile(clean_pts, rail_prof, init_up=Vector((0.0, 0.0, 1.0)), zone=0.0, cap_ends=True))

    # 2. Swept rear backrest cradle arms rising from both under-seat rear tips up behind the backrest.
    arm_prof = rounded_rect_profile(half_w=0.010, half_h=0.012, radius=0.006, segs_per_corner=4)
    for s in (-1.0, 1.0):
        arm_ctrl = [
            Vector((s * x_seat, 0.165, z_seat_rail)),
            Vector((s * 0.205, 0.215, 0.660)),
            Vector((s * 0.230, 0.242, 0.745)),
            Vector((s * 0.228, 0.228, 0.835)),
            Vector((s * 0.210, 0.205, 0.885)),
        ]
        arm_pts = catmull_rom_chain(arm_ctrl, samples_per_seg=8)
        parts.append(sweep_profile(arm_pts, arm_prof, init_up=Vector((0.0, 1.0, 0.0)), zone=0.0, cap_ends=True, ink_ends=True))

        # Dark anodized collar ring where each cradle arm meets the backrest rear shell.
        collar = make_cylinder_beveled(
            Vector((s * 0.210, 0.205, 0.885)),
            Vector((s * 0.195, 0.188, 0.892)),
            radius=0.0155,
            zone=0.8,
            sides=20,
        )
        parts.append(collar)

    # Horizontal curved titanium spine bridge linking both backrest cradle arms behind the lumbar zone.
    spine_pts: list[Vector] = []
    for k in range(25):
        ang = -0.78 + (k / 24.0) * 1.56
        sx = 0.278 * math.sin(ang)
        sy = 0.005 + 0.270 * math.cos(ang)
        sz = 0.865
        spine_pts.append(Vector((sx, sy, sz)))
    spine_prof = rounded_rect_profile(half_w=0.009, half_h=0.014, radius=0.005, segs_per_corner=4)
    parts.append(sweep_profile(spine_pts, spine_prof, init_up=Vector((0.0, 0.0, 1.0)), zone=0.0, cap_ends=True))

    # Central lumbar pad bracket connecting spine bridge cleanly into rear backrest shell.
    lumbar_mount = make_cylinder_beveled(
        Vector((0.0, 0.272, 0.865)),
        Vector((0.0, 0.238, 0.865)),
        radius=0.018,
        zone=0.8,
        sides=22,
    )
    parts.append(lumbar_mount)

    # 3. Under-seat brushed-titanium crossbars + dark anodized cushion support pads.
    cross_prof = rounded_rect_profile(half_w=0.009, half_h=0.010, radius=0.004, segs_per_corner=3)
    for by in (-0.065, 0.115):
        cb_pts = [Vector((-x_seat, by, z_seat_rail)), Vector((0.0, by, z_seat_rail)), Vector((x_seat, by, z_seat_rail))]
        parts.append(sweep_profile(cb_pts, cross_prof, init_up=Vector((0.0, 0.0, 1.0)), zone=0.0, cap_ends=True))
        for sx in (-0.155, 0.155):
            pad = make_cylinder_beveled(
                Vector((sx, by, z_seat_rail + 0.008)),
                Vector((sx, by, 0.660)),
                radius=0.016,
                zone=0.8,
                sides=18,
            )
            parts.append(pad)

    # 4. Integrated cantilevered footrest at z = 0.285 m with dark anodized anti-slip tread.
    foot_prof = rounded_rect_profile(half_w=0.010, half_h=0.011, radius=0.005, segs_per_corner=4)
    z_foot = 0.285
    # Column Y at z_foot along the front column interpolation:
    t_foot = (z_foot - col_end.z) / (col_start.z - col_end.z)
    s_tf = t_foot * t_foot * (3.0 - 2.0 * t_foot)
    fx_col = col_end.x + (col_start.x - col_end.x) * s_tf
    fy_col = col_end.y + (col_start.y - col_end.y) * t_foot

    r_foot = 0.036
    foot_pts: list[Vector] = [Vector((-fx_col, fy_col, z_foot))]
    for k in range(1, 5):
        by = fy_col - (k / 4.0) * 0.026
        foot_pts.append(Vector((-fx_col, by, z_foot)))
    fl_c = Vector((-fx_col + r_foot, fy_col - 0.026, z_foot))
    foot_pts.extend(make_arc_points(fl_c, Vector((-r_foot, 0.0, 0.0)), Vector((0.0, -r_foot, 0.0)), 8)[1:])
    x_fspan = fx_col - r_foot
    y_fbar = fy_col - 0.026 - r_foot
    for k in range(1, 9):
        px = -x_fspan + (k / 8.0) * (2.0 * x_fspan)
        foot_pts.append(Vector((px, y_fbar, z_foot)))
    fr_c = Vector((fx_col - r_foot, fy_col - 0.026, z_foot))
    foot_pts.extend(make_arc_points(fr_c, Vector((0.0, -r_foot, 0.0)), Vector((r_foot, 0.0, 0.0)), 8)[1:])
    for k in range(1, 5):
        by = (fy_col - 0.026) + (k / 4.0) * 0.026
        foot_pts.append(Vector((fx_col, by, z_foot)))

    clean_foot: list[Vector] = [foot_pts[0]]
    for p in foot_pts[1:]:
        if (p - clean_foot[-1]).length > 1e-4:
            clean_foot.append(p)
    parts.append(sweep_profile(clean_foot, foot_prof, init_up=Vector((0.0, 0.0, 1.0)), zone=0.0, cap_ends=True))

    # Anti-slip anodized tread bar on top of the footrest bar.
    tread = make_box_beveled(-0.145, 0.145, y_fbar - 0.008, y_fbar + 0.008, z_foot + 0.008, z_foot + 0.013, zone=0.8, bevel_w=0.0012)
    parts.append(tread)

    # 5. Four low-profile dark anodized floor glides grounding the frame cleanly at z = 0.000.
    for gx in (-x_floor, x_floor):
        for gy in (-0.125, 0.145):
            glide = make_cylinder_beveled(
                Vector((gx, gy, 0.000)),
                Vector((gx, gy, 0.0065)),
                radius=0.015,
                zone=0.8,
                sides=18,
                bevel_w=0.001,
            )
            parts.append(glide)

    merged = bmesh.new()
    set_col_layer(merged)
    for bm in parts:
        append_bmesh(merged, bm)
        bm.free()
    bmesh.ops.recalc_face_normals(merged, faces=merged.faces)
    return create_mesh_object("BrushedMetal", merged)


def seat_outline_point(theta: float) -> tuple[float, float]:
    """Smooth D-shaped squircle contour for a plush 46 x 43 cm seat cushion."""
    # Superellipse blend: rounder at rear (+Y), gently squared rounded corners at front (-Y).
    ct = math.cos(theta)
    st = math.sin(theta)
    exp = 2.65 if st < 0.0 else 2.25
    sx = math.copysign(abs(ct) ** (2.0 / exp), ct)
    sy = math.copysign(abs(st) ** (2.0 / exp), st)
    return 0.230 * sx, 0.212 * sy - 0.005


def build_seat_cushion_bm() -> bmesh.types.BMesh:
    """Thick, plush pillowed seat cushion with tailored upper & lower piping seams."""
    bm = bmesh.new()
    col_layer = set_col_layer(bm)

    n_u = 64
    # Cross-section profile from center-bottom -> outer edge -> dome -> center-top:
    # Each entry: (radial_scale, z_abs, crown_add, zone, is_piping)
    # Bottom at z = 0.655, lower piping at 0.666, lush sidewall, upper piping at 0.739, plush dome to 0.755.
    prof = [
        (0.00, 0.655, 0.000, 1.0, False),
        (0.45, 0.655, 0.000, 1.0, False),
        (0.84, 0.656, 0.000, 1.0, False),
        (0.95, 0.662, 0.000, 0.5, True),   # lower piping seam
        (0.985, 0.674, 0.000, 0.0, False),
        (1.015, 0.696, 0.000, 0.0, False),
        (1.022, 0.716, 0.000, 0.0, False),
        (1.005, 0.733, 0.000, 0.0, False),
        (0.975, 0.742, 0.000, 0.5, True),  # upper piping seam
        (0.88, 0.746, 0.005, 0.0, False),
        (0.65, 0.746, 0.009, 0.0, False),
        (0.35, 0.746, 0.011, 0.0, False),
        (0.00, 0.746, 0.011, 0.0, False),
    ]

    # Precompute base outline points
    outline = [seat_outline_point(2.0 * math.pi * i / n_u) for i in range(n_u)]

    bot_pole = bm.verts.new((0.0, -0.005, 0.655))
    top_pole = bm.verts.new((0.0, -0.005, 0.746 + 0.011))

    rings: list[list[bmesh.types.BMVert]] = []
    ring_meta: list[tuple[float, bool]] = []

    for r_scale, z_base, crown, zone, is_pipe in prof[1:-1]:
        ring: list[bmesh.types.BMVert] = []
        for ox, oy in outline:
            px = ox * r_scale
            py = -0.005 + (oy + 0.005) * r_scale
            # Subtle waterfall softness along front edge (oy < -0.10)
            waterfall = max(0.0, (-py - 0.12) / 0.10) * 0.004 if z_base > 0.735 else 0.0
            ring.append(bm.verts.new((px, py, z_base + crown - waterfall)))
        rings.append(ring)
        ring_meta.append((zone, is_pipe))

    # Bottom fan around bot_pole
    r_first = rings[0]
    for i in range(n_u):
        j = (i + 1) % n_u
        f = bm.faces.new([bot_pole, r_first[j], r_first[i]])
        f.smooth = True
        for l in f.loops:
            l[col_layer] = (0.0, 1.0, 1.0, 1.0)

    # Quad bands along profile
    for b_idx in range(len(rings) - 1):
        r0, r1 = rings[b_idx], rings[b_idx + 1]
        z0, p0 = ring_meta[b_idx]
        z1, p1 = ring_meta[b_idx + 1]
        for i in range(n_u):
            j = (i + 1) % n_u
            f = bm.faces.new([r0[i], r0[j], r1[j], r1[i]])
            f.smooth = True
            for l in f.loops:
                if l.vert in r0:
                    l[col_layer] = (1.0 if p0 else 0.0, z0, 1.0, 1.0)
                else:
                    l[col_layer] = (1.0 if p1 else 0.0, z1, 1.0, 1.0)

    # Top dome fan around top_pole
    r_last = rings[-1]
    z_last, p_last = ring_meta[-1]
    for i in range(n_u):
        j = (i + 1) % n_u
        f = bm.faces.new([r_last[i], r_last[j], top_pole])
        f.smooth = True
        for l in f.loops:
            if l.vert == top_pole:
                l[col_layer] = (0.0, 0.0, 1.0, 1.0)
            else:
                l[col_layer] = (1.0 if p_last else 0.0, z_last, 1.0, 1.0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def build_barrel_backrest_bm() -> bmesh.types.BMesh:
    """Wrap-around horseshoe barrel backrest with plush curved cross-section & rounded arm tips."""
    bm = bmesh.new()
    col_layer = set_col_layer(bm)

    # Sweep u across angle [-max_ang, +max_ang] around rear center (0 = +Y rear).
    # Tips end at Blender by ≈ -0.045 (Godot local_z ≈ +0.045) so armrests stay outside desayunador.
    n_u = 48
    n_v = 24
    max_ang = math.radians(102.0)

    # Cross-section profile parameter phi in [0, 2*pi):
    # (u_inward = cos, v_vert = sin) modulated for plush rounded lumbar belly & tailored piping.
    rings: list[list[bmesh.types.BMVert]] = []
    ring_end_caps: list[float] = []  # 0 at tip, 1 inside

    for iu in range(n_u + 1):
        t_u = iu / n_u
        ang = -max_ang + t_u * (2.0 * max_ang)
        # Smooth end rounding factor at both armrest tips
        edge_dist = min(t_u, 1.0 - t_u)
        tip_taper = min(1.0, edge_dist / 0.085)
        tip_scale = math.sin(tip_taper * math.pi * 0.5) if tip_taper < 1.0 else 1.0
        tip_scale = max(tip_scale, 0.08)

        # Spine curve in XY (center at (0, 0.015), rx=0.222, ry=0.215)
        sa, ca = math.sin(ang), math.cos(ang)
        cx = 0.224 * sa
        cy = 0.015 + 0.212 * ca
        # Outward unit normal in XY
        nx = 0.212 * sa
        ny = 0.224 * ca
        n_len = math.hypot(nx, ny)
        nx /= n_len
        ny /= n_len

        # Height envelope: rear center 1.015 m -> armrest tips 0.930 m; bottom 0.785 m -> 0.805 m at tips
        arm_drop = (1.0 - math.cos(ang * 0.85)) * 0.078
        z_bot = 0.784 + (1.0 - math.cos(ang * 0.85)) * 0.022
        z_top = 1.015 - arm_drop
        z_mid = 0.5 * (z_bot + z_top)
        half_h = 0.5 * (z_top - z_bot) * (0.72 + 0.28 * tip_scale)

        half_thick = 0.032 * (0.55 + 0.45 * tip_scale)

        ring: list[bmesh.types.BMVert] = []
        for iv in range(n_v):
            phi = 2.0 * math.pi * iv / n_v
            # Soft squircle cross-section with gentler lumbar puff on inner face (cos < 0)
            cp = math.cos(phi)
            sp = math.sin(phi)
            r_x = math.copysign(abs(cp) ** 0.78, cp) * half_thick
            r_z = math.copysign(abs(sp) ** 0.78, sp) * half_h
            if cp < 0.0:
                # Extra plush inward lumbar cushion curve
                r_x *= 1.15
            px = cx + nx * r_x
            py = cy + ny * r_x
            pz = z_mid + r_z
            ring.append(bm.verts.new((px, py, pz)))
        rings.append(ring)
        ring_end_caps.append(t_u)

    # Mark piping seams along top/bottom tailored rim edges (iv = 5 upper rim, iv = 19 lower rim)
    pipe_ivs = {5, 19}

    for iu in range(n_u):
        r0, r1 = rings[iu], rings[iu + 1]
        for iv in range(n_v):
            iv1 = (iv + 1) % n_v
            f = bm.faces.new([r0[iv], r1[iv], r1[iv1], r0[iv1]])
            f.smooth = True
            for l in f.loops:
                idx = r0.index(l.vert) if l.vert in r0 else r1.index(l.vert)
                is_pipe = idx in pipe_ivs and 2 <= iu <= n_u - 2
                l[col_layer] = (1.0 if is_pipe else 0.0, 0.5 if is_pipe else 0.0, 1.0, 1.0)

    # Rounded hemispherical dome caps at both armrest tips (iu = 0 and iu = n_u)
    for is_end, ring in ((False, rings[0]), (True, rings[-1])):
        center_co = sum((v.co for v in ring), Vector((0.0, 0.0, 0.0))) / len(ring)
        ang = max_ang if is_end else -max_ang
        # Tip tangent points forward-inward along the horseshoe
        tx = math.cos(ang) * (1.0 if is_end else -1.0)
        ty = -math.sin(ang) * (1.0 if is_end else -1.0)
        t_vec = Vector((tx, ty, 0.0)).normalized()
        mid_ring = [bm.verts.new(v.co.lerp(center_co, 0.55) + t_vec * 0.011) for v in ring]
        tip_pole = bm.verts.new(center_co + t_vec * 0.018)

        for iv in range(n_v):
            iv1 = (iv + 1) % n_v
            if is_end:
                f1 = bm.faces.new([ring[iv], mid_ring[iv], mid_ring[iv1], ring[iv1]])
                f2 = bm.faces.new([mid_ring[iv], tip_pole, mid_ring[iv1]])
            else:
                f1 = bm.faces.new([ring[iv1], mid_ring[iv1], mid_ring[iv], ring[iv]])
                f2 = bm.faces.new([mid_ring[iv1], tip_pole, mid_ring[iv]])
            for fc in (f1, f2):
                fc.smooth = True
                for l in fc.loops:
                    l[col_layer] = (0.0, 0.0, 1.0, 1.0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def build_upholstery() -> bpy.types.Object:
    seat_bm = build_seat_cushion_bm()
    back_bm = build_barrel_backrest_bm()
    merged = bmesh.new()
    set_col_layer(merged)
    append_bmesh(merged, seat_bm)
    append_bmesh(merged, back_bm)
    seat_bm.free()
    back_bm.free()
    bmesh.ops.recalc_face_normals(merged, faces=merged.faces)
    return create_mesh_object("Upholstery", merged)


def smart_uv_and_remap(obj: bpy.types.Object, u0: float, u1: float, v0: float, v1: float) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.015)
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
    scene.world.light_settings.distance = 0.35

    ao_img = bpy.data.images.new("StoolAO", width=AO_SIZE, height=AO_SIZE, alpha=False)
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


def verify_and_log(objs: list[bpy.types.Object]) -> None:
    for obj in objs:
        mesh = obj.data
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

    metal = build_brushed_metal()
    upholstery = build_upholstery()

    smart_uv_and_remap(metal, 0.005, 0.495, 0.005, 0.995)
    smart_uv_and_remap(upholstery, 0.505, 0.995, 0.005, 0.995)

    bake_shared_ao([metal, upholstery])
    convert_ao_to_webp()
    verify_and_log([metal, upholstery])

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
