"""Build the unified studio holographic workstation in Blender 5.3:
- Creative compact CNC-machined brushed-titanium 'pietri' console (cantilevered wedge profile,
  45-deg top chamfer, recessed dark anodized front nameplate fascia, side cooling fins,
  machined rear optical hood, floating shadow-reveal plinth) positioned further back on desk
- One continuous top cyan emitter strip + ONE uniform soft halo sheet beneath all 3 wings
- Larger ~35" curved 16:9 Pop!_OS center display + thin curved holographic frame
- One unified 9:16 left hologram + 3 stacked modular right holograms aligned to exact same height
- Real 3D volumetric holographic objects alternating cyan, pink, and lilac

Run headless:
    /home/marcos/.local/bin/blender --background --python scripts/studio/build_monitors.py

Outputs:
    studio/assets/monitors/monitors.glb
    studio/assets/monitors/monitors_ao.webp
    /mnt/ai-models/outputs/clean/monitors.blend
"""

from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector


REPO_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "studio" / "assets" / "monitors"
GLB_PATH = OUT_DIR / "monitors.glb"
AO_PNG_TMP = Path("/tmp/monitors_ao_bake.png")
AO_WEBP_PATH = OUT_DIR / "monitors_ao.webp"
BLEND_PATH = Path("/mnt/ai-models/outputs/clean/monitors.blend")

# Compact CNC-machined brushed-titanium 'pietri' console, positioned further back on desk
CONSOLE_Y = 0.045
FRONT_TILT_RAD = math.radians(16.0)
EMITTER_X0 = -0.114
EMITTER_X1 = 0.114
EMITTER_Y0 = CONSOLE_Y - 0.005
EMITTER_Y1 = CONSOLE_Y + 0.005

# Exact aligned vertical span across all 3 wings
WING_Z0 = 0.148
WING_Z1 = 0.58675
WING_H = WING_Z1 - WING_Z0  # 0.43875 m

# Center curved ~35" 16:9 solid Pop!_OS display nested cleanly inside thin holographic frame
FRAME_W = 0.782
SCR_W = 0.770
SCR_H = 0.433125  # exact 16:9
CURVE_R = 2.40
SCR_Z0 = WING_Z0 + (WING_H - SCR_H) * 0.5
SCR_Z1 = SCR_Z0 + SCR_H

# Flanking holographic wings (left: 1 unified 9:16; right: 3 stacked modules with 1.8 cm gaps)
HOLO_W = 0.2468  # 0.2468 / 0.43875 = 0.5625 (9:16 exact)
HOLO_X = 0.538
HOLO_Y = -0.072
HOLO_YAW_DEG = 19.0
RIGHT_MODULES = [
    ("HoloRightTop", 0.418, WING_Z1),
    ("HoloRightMid", 0.283, 0.400),
    ("HoloRightBot", WING_Z0, 0.265),
]

BEVEL_MAIN = 0.0018
BEVEL_FINE = 0.0012
AO_SIZE = 1024
AO_SAMPLES = 48


def srgb_to_linear(c: tuple[float, float, float]) -> tuple[float, float, float]:
    out = []
    for v in c:
        out.append(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4)
    return (out[0], out[1], out[2])


COL_CYAN = srgb_to_linear((0.498, 0.973, 1.0))    # #7ff8ff
COL_PINK = srgb_to_linear((1.0, 0.435, 0.690))    # #ff6fb0
COL_LILAC = srgb_to_linear((0.784, 0.612, 1.0))   # #c89cff


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def y_curve(theta: float) -> float:
    return -(CURVE_R - CURVE_R * math.cos(theta))


def wing_xform(side: float) -> Matrix:
    yaw = math.radians(-side * HOLO_YAW_DEG)
    return Matrix.Translation((side * HOLO_X, HOLO_Y, 0.0)) @ Euler((0.0, 0.0, yaw), "XYZ").to_matrix().to_4x4()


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


def recess_quad_face(
    bm: bmesh.types.BMesh,
    zone_layer: bmesh.types.BMLayerItem,
    face: bmesh.types.BMFace,
    margin_u: float,
    margin_v: float,
    depth: float,
    recess_zone: float,
) -> None:
    """Replace a planar quad face with a uniform-border recessed pocket along its normal."""
    outer_zone = face[zone_layer]
    face_n = face.normal.copy()
    loops = list(face.loops)
    assert len(loops) == 4
    outer_verts = [l.vert for l in loops]
    pts = [v.co.copy() for v in outer_verts]
    center = sum(pts, Vector((0.0, 0.0, 0.0))) / 4.0

    # Align local U horizontally along X if possible, else along longest edge
    e0 = (pts[1] - pts[0]).normalized()
    e1 = face_n.cross(e0).normalized()

    half_u = max(abs((p - center).dot(e0)) for p in pts)
    half_v = max(abs((p - center).dot(e1)) for p in pts)
    in_u = max(half_u - margin_u, 0.003)
    in_v = max(half_v - margin_v, 0.002)

    rim_verts = []
    inner_verts = []
    for p in pts:
        rel = p - center
        su = 1.0 if rel.dot(e0) >= 0.0 else -1.0
        sv = 1.0 if rel.dot(e1) >= 0.0 else -1.0
        co_rim = center + e0 * (su * in_u) + e1 * (sv * in_v)
        rim_verts.append(bm.verts.new(co_rim))
        inner_verts.append(bm.verts.new(co_rim - face_n * depth))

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
    angle_deg: float = 22.0,
) -> None:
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


def append_bmesh(dst: bmesh.types.BMesh, src: bmesh.types.BMesh) -> None:
    src_col = src.loops.layers.float_color["Col"]
    dst_col = dst.loops.layers.float_color.get("Col")
    if dst_col is None:
        dst_col = dst.loops.layers.float_color.new("Col")

    vert_map = {v: dst.verts.new(v.co) for v in src.verts}
    for f in src.faces:
        nf = dst.faces.new([vert_map[l.vert] for l in f.loops])
        for dl, sl in zip(nf.loops, f.loops):
            dl[dst_col] = sl[src_col]


def build_sculpted_chassis_bm() -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem]:
    """Build swept aerospace brushed-titanium chassis with 16-deg front fascia, 45-deg top chamfer,
    recessed dark anodized nameplate pocket, and recessed top optical emitter well."""
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")

    dy_tilt = 0.023 * math.tan(FRONT_TILT_RAD)  # 0.006595 m
    y_f0 = CONSOLE_Y - 0.041
    y_b0 = CONSOLE_Y + 0.039
    y_f1 = CONSOLE_Y - 0.039
    y_b1 = CONSOLE_Y + 0.041
    y_f2 = y_f1 + dy_tilt
    y_b2 = CONSOLE_Y + 0.040
    y_f3 = y_f2 + 0.0035
    y_b3 = y_b2 - 0.0035

    rings = [
        (-0.138, 0.138, y_f0, y_b0, 0.007),  # Ring 0: bottom overhang deck
        (-0.142, 0.142, y_f1, y_b1, 0.014),  # Ring 1: mid machined belt ridge
        (-0.136, 0.136, y_f2, y_b2, 0.037),  # Ring 2: upper chamfer base
        (-0.1325, 0.1325, y_f3, y_b3, 0.041),  # Ring 3: top brushed deck
    ]

    ring_verts = []
    for x0, x1, yf, yb, z in rings:
        ring_verts.append([
            bm.verts.new((x0, yf, z)),  # 0 front-left
            bm.verts.new((x1, yf, z)),  # 1 front-right
            bm.verts.new((x1, yb, z)),  # 2 back-right
            bm.verts.new((x0, yb, z)),  # 3 back-left
        ])

    # Bottom cap
    f_bot = bm.faces.new([ring_verts[0][0], ring_verts[0][3], ring_verts[0][2], ring_verts[0][1]])
    f_bot[zone_layer] = 0.0

    # Side bands between rings
    front_fascia_face = None
    left_side_face = None
    right_side_face = None
    for r in range(3):
        for side_i in range(4):
            side_j = (side_i + 1) % 4
            f = bm.faces.new([
                ring_verts[r][side_i], ring_verts[r][side_j],
                ring_verts[r + 1][side_j], ring_verts[r + 1][side_i],
            ])
            f[zone_layer] = 0.0
            if r == 1 and side_i == 0:
                front_fascia_face = f
            elif r == 1 and side_i == 3:
                left_side_face = f
            elif r == 1 and side_i == 1:
                right_side_face = f

    # Top deck subdivided cleanly into 3x3 grid for the recessed optical well
    txs = [-0.1325, EMITTER_X0 - 0.002, EMITTER_X1 + 0.002, 0.1325]
    tys = [y_f3, EMITTER_Y0 - 0.003, EMITTER_Y1 + 0.003, y_b3]
    top_grid: list[list[bmesh.types.BMVert]] = []
    for iy, ty in enumerate(tys):
        row = []
        for ix, tx in enumerate(txs):
            if iy == 0 and ix == 0:
                row.append(ring_verts[3][0])
            elif iy == 0 and ix == 3:
                row.append(ring_verts[3][1])
            elif iy == 3 and ix == 3:
                row.append(ring_verts[3][2])
            elif iy == 3 and ix == 0:
                row.append(ring_verts[3][3])
            else:
                row.append(bm.verts.new((tx, ty, 0.041)))
        top_grid.append(row)

    trough_z = 0.036
    for iy in range(3):
        for ix in range(3):
            if iy == 1 and ix == 1:
                rim = [top_grid[iy][ix], top_grid[iy][ix + 1], top_grid[iy + 1][ix + 1], top_grid[iy + 1][ix]]
                tv = [bm.verts.new((v.co.x, v.co.y, trough_z)) for v in rim]
                for k in range(4):
                    k1 = (k + 1) % 4
                    fw = bm.faces.new([rim[k], rim[k1], tv[k1], tv[k]])
                    fw[zone_layer] = 1.0
                fb = bm.faces.new(tv)
                fb[zone_layer] = 1.0
            else:
                ft = bm.faces.new([top_grid[iy][ix], top_grid[iy][ix + 1], top_grid[iy + 1][ix + 1], top_grid[iy + 1][ix]])
                ft[zone_layer] = 0.0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    # Cut recessed dark anodized nameplate fascia on the 16-deg tilted front face
    assert front_fascia_face is not None
    recess_quad_face(bm, zone_layer, front_fascia_face, margin_u=0.056, margin_v=0.0022, depth=0.0024, recess_zone=0.5)

    # Cut recessed dark anodized horizontal accent channels on both end-caps
    assert left_side_face is not None and right_side_face is not None
    recess_quad_face(bm, zone_layer, left_side_face, margin_u=0.011, margin_v=0.0065, depth=0.0018, recess_zone=0.5)
    recess_quad_face(bm, zone_layer, right_side_face, margin_u=0.011, margin_v=0.0065, depth=0.0018, recess_zone=0.5)

    return bm, zone_layer


def build_hardware_bmesh() -> bmesh.types.BMesh:
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    # 1. Floating cantilevered dark-rubber pedestal plinth (inset 1.4 cm sides, 1.0 cm front/back)
    plinth, pz = make_box_bm(
        -0.128, 0.128,
        CONSOLE_Y - 0.031, CONSOLE_Y + 0.031,
        0.000, 0.007,
        zone=1.0,
    )
    parts.append((plinth, pz, BEVEL_FINE))

    # 2. Swept aerospace brushed-titanium chassis
    chassis, cz = build_sculpted_chassis_bm()
    parts.append((chassis, cz, BEVEL_MAIN))

    # 3. Sculpted rear metallic optical hood lip framing the light emitter
    hood, hz = make_box_bm(
        -0.122, 0.122,
        CONSOLE_Y + 0.012, CONSOLE_Y + 0.032,
        0.0405, 0.0445,
        zone=0.0,
    )
    parts.append((hood, hz, BEVEL_FINE))

    # 4. Left & right machined side optic cheek collars
    for side in (-1.0, 1.0):
        x_in, x_out = (0.118, 0.128) if side > 0 else (-0.128, -0.118)
        cheek, ckz = make_box_bm(
            x_in, x_out,
            CONSOLE_Y - 0.010, CONSOLE_Y + 0.012,
            0.0405, 0.0432,
            zone=0.0,
        )
        parts.append((cheek, ckz, BEVEL_FINE))

    # 5. Subtle anodized calibrator accent bars flanking the front nameplate on the 16-deg face
    n_front = Vector((0.0, -math.cos(FRONT_TILT_RAD), math.sin(FRONT_TILT_RAD)))
    for side in (-1.0, 1.0):
        px = side * 0.108
        pin, pnz = make_box_bm(px - 0.006, px + 0.006, -0.0012, 0.0015, -0.0014, 0.0014, zone=0.5)
        y_mid = CONSOLE_Y - 0.039 + 0.5 * (0.023 * math.tan(FRONT_TILT_RAD))
        xf_pin = (
            Matrix.Translation(Vector((0.0, y_mid, 0.0255)) + n_front * 0.0002)
            @ Euler((-FRONT_TILT_RAD, 0.0, 0.0), "XYZ").to_matrix().to_4x4()
        )
        for v in pin.verts:
            v.co = xf_pin @ v.co
        parts.append((pin, pnz, 0.0005))

    merged = bmesh.new()
    merged.loops.layers.float_color.new("Col")
    for bm, zl, bw in parts:
        bevel_and_bake_vertex_colors(bm, zl, bw)
        append_bmesh(merged, bm)
        bm.free()
    return merged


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


def build_curved_quad(
    name: str,
    width: float,
    z0: float,
    z1: float,
    y_offset: float,
    segs: int = 32,
) -> bpy.types.Object:
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    half_ang = (width * 0.5) / CURVE_R

    bot_v, top_v, us = [], [], []
    for i in range(segs + 1):
        u = i / segs
        th = -half_ang + u * (2.0 * half_ang)
        x = CURVE_R * math.sin(th)
        y = y_curve(th) + y_offset
        bot_v.append(bm.verts.new((x, y, z0)))
        top_v.append(bm.verts.new((x, y, z1)))
        us.append(u)

    for i in range(segs):
        f = bm.faces.new([bot_v[i], bot_v[i + 1], top_v[i + 1], top_v[i]])
        for loop, uv in zip(f.loops, [(us[i], 0.0), (us[i + 1], 0.0), (us[i + 1], 1.0), (us[i], 1.0)]):
            loop[uv_layer].uv = uv

    return create_mesh_object(name, bm)


def build_brand_badge() -> bpy.types.Object:
    """Lowercase 'pietri' quad seated 0.8 mm proud inside the 16-deg recessed anodized fascia."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    up_front = Vector((0.0, math.sin(FRONT_TILT_RAD), math.cos(FRONT_TILT_RAD)))
    n_front = Vector((0.0, -math.cos(FRONT_TILT_RAD), math.sin(FRONT_TILT_RAD)))
    y_mid = CONSOLE_Y - 0.039 + 0.5 * (0.023 * math.tan(FRONT_TILT_RAD))
    center = Vector((0.0, y_mid, 0.0255)) - n_front * 0.0016  # 2.4 mm recess + 0.8 mm proud

    hw = 0.049   # width 0.098 m
    hh = 0.0092  # height 0.0184 m (5.326:1 matching 768x144 pietri_logo.webp)
    right = Vector((1.0, 0.0, 0.0)) * hw
    up = up_front * hh

    v0 = bm.verts.new(center - right - up)
    v1 = bm.verts.new(center + right - up)
    v2 = bm.verts.new(center + right + up)
    v3 = bm.verts.new(center - right + up)
    f = bm.faces.new([v0, v1, v2, v3])
    for loop, uv in zip(f.loops, [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
        loop[uv_layer].uv = uv
    return create_mesh_object("BrandBadge", bm)


def build_emitter_glow() -> bpy.types.Object:
    bm, _ = make_box_bm(EMITTER_X0, EMITTER_X1, EMITTER_Y0, EMITTER_Y1, 0.037, 0.040)
    return create_mesh_object("EmitterGlow", bm)


def build_panel_quad(name: str, side: float, z0: float, z1: float) -> bpy.types.Object:
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    hw = HOLO_W * 0.5
    xf = wing_xform(side)
    v0 = bm.verts.new(xf @ Vector((-hw, 0.0, z0)))
    v1 = bm.verts.new(xf @ Vector((hw, 0.0, z0)))
    v2 = bm.verts.new(xf @ Vector((hw, 0.0, z1)))
    v3 = bm.verts.new(xf @ Vector((-hw, 0.0, z1)))
    f = bm.faces.new([v0, v1, v2, v3])
    for loop, uv in zip(f.loops, [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
        loop[uv_layer].uv = uv
    return create_mesh_object(name, bm)


def build_unified_beam() -> bpy.types.Object:
    """ONE single smooth continuous halo sheet sweeping from the emitter bar beneath all 3 wings."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    hw = HOLO_W * 0.5
    xf_l = wing_xform(-1.0)
    xf_r = wing_xform(1.0)

    top_pts: list[Vector] = []
    for i in range(6):
        t = i / 6.0
        lx = -hw + t * HOLO_W
        top_pts.append(xf_l @ Vector((lx, 0.0, WING_Z0)))
    top_pts.append(xf_l @ Vector((hw, 0.0, WING_Z0)))

    half_frame_ang = (FRAME_W * 0.5) / CURVE_R
    for i in range(12):
        t = i / 11.0
        th = -half_frame_ang + t * (2.0 * half_frame_ang)
        top_pts.append(Vector((CURVE_R * math.sin(th), y_curve(th) + 0.0012, WING_Z0)))

    for i in range(7):
        t = i / 6.0
        rx = -hw + t * HOLO_W
        top_pts.append(xf_r @ Vector((rx, 0.0, WING_Z0)))

    arc = [0.0]
    for i in range(1, len(top_pts)):
        arc.append(arc[-1] + (top_pts[i] - top_pts[i - 1]).length)
    total_len = arc[-1]
    us = [a / total_len for a in arc]

    bot_vs = []
    top_vs = []
    for u, tp in zip(us, top_pts):
        bx = EMITTER_X0 + u * (EMITTER_X1 - EMITTER_X0)
        bot_vs.append(bm.verts.new((bx, CONSOLE_Y, 0.0405)))
        top_vs.append(bm.verts.new(tp))

    for i in range(len(top_pts) - 1):
        f = bm.faces.new([bot_vs[i], bot_vs[i + 1], top_vs[i + 1], top_vs[i]])
        for loop, uv in zip(f.loops, [(us[i], 0.0), (us[i + 1], 0.0), (us[i + 1], 1.0), (us[i], 1.0)]):
            loop[uv_layer].uv = uv

    return create_mesh_object("HoloBeam", bm)


# --- 3D Volumetric Hologram Helpers ------------------------------------------------------------

def paint_new_faces(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    faces: list[bmesh.types.BMFace],
    rgb: tuple[float, float, float],
    alpha: float,
) -> None:
    rgba = (rgb[0], rgb[1], rgb[2], alpha)
    for f in faces:
        for l in f.loops:
            l[col_layer] = rgba


def add_uv_sphere(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    radius: float,
    xform: Matrix,
    rgb: tuple[float, float, float],
    alpha: float,
    u_segs: int = 20,
    v_segs: int = 12,
) -> None:
    before = set(bm.faces)
    bmesh.ops.create_uvsphere(bm, u_segments=u_segs, v_segments=v_segs, radius=radius, matrix=xform)
    paint_new_faces(bm, col_layer, [f for f in bm.faces if f not in before], rgb, alpha)


def add_torus_ring(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    major_r: float,
    minor_r: float,
    xform: Matrix,
    rgb: tuple[float, float, float],
    alpha: float,
    major_segs: int = 44,
    minor_segs: int = 6,
) -> None:
    rings: list[list[bmesh.types.BMVert]] = []
    for i in range(major_segs):
        phi = 2.0 * math.pi * i / major_segs
        cp, sp = math.cos(phi), math.sin(phi)
        ring = []
        for j in range(minor_segs):
            psi = 2.0 * math.pi * j / minor_segs
            r = major_r + minor_r * math.cos(psi)
            z = minor_r * math.sin(psi)
            ring.append(bm.verts.new(xform @ Vector((r * cp, r * sp, z))))
        rings.append(ring)

    new_faces = []
    for i in range(major_segs):
        i1 = (i + 1) % major_segs
        for j in range(minor_segs):
            j1 = (j + 1) % minor_segs
            new_faces.append(bm.faces.new([rings[i][j], rings[i1][j], rings[i1][j1], rings[i][j1]]))
    paint_new_faces(bm, col_layer, new_faces, rgb, alpha)


def add_annulus_ribbon(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    r_in: float,
    r_out: float,
    half_thick: float,
    xform: Matrix,
    rgb: tuple[float, float, float],
    alpha: float,
    segs: int = 44,
) -> None:
    rings: list[list[bmesh.types.BMVert]] = []
    profile = [(r_in, -half_thick), (r_out, -half_thick), (r_out, half_thick), (r_in, half_thick)]
    for i in range(segs):
        phi = 2.0 * math.pi * i / segs
        cp, sp = math.cos(phi), math.sin(phi)
        rings.append([bm.verts.new(xform @ Vector((r * cp, r * sp, z))) for r, z in profile])
    new_faces = []
    for i in range(segs):
        i1 = (i + 1) % segs
        for j in range(4):
            j1 = (j + 1) % 4
            new_faces.append(bm.faces.new([rings[i][j], rings[i1][j], rings[i1][j1], rings[i][j1]]))
    paint_new_faces(bm, col_layer, new_faces, rgb, alpha)


def add_tube_polyline(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    pts: list[Vector],
    radius: float,
    rgb: tuple[float, float, float],
    alpha: float,
    sides: int = 6,
) -> None:
    rings: list[list[bmesh.types.BMVert]] = []
    n = len(pts)
    for idx, p in enumerate(pts):
        if idx == 0:
            tan = (pts[1] - pts[0]).normalized()
        elif idx == n - 1:
            tan = (pts[-1] - pts[-2]).normalized()
        else:
            tan = (pts[idx + 1] - pts[idx - 1]).normalized()
        up = Vector((0.0, -1.0, 0.0)) if abs(tan.y) < 0.9 else Vector((0.0, 0.0, 1.0))
        binorm = tan.cross(up).normalized()
        norm = binorm.cross(tan).normalized()
        ring = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            ring.append(bm.verts.new(p + (binorm * math.cos(ang) + norm * math.sin(ang)) * radius))
        rings.append(ring)

    new_faces = []
    for idx in range(n - 1):
        for s in range(sides):
            s1 = (s + 1) % sides
            new_faces.append(bm.faces.new([rings[idx][s], rings[idx + 1][s], rings[idx + 1][s1], rings[idx][s1]]))
    paint_new_faces(bm, col_layer, new_faces, rgb, alpha)


def add_colored_box(
    bm: bmesh.types.BMesh,
    col_layer: bmesh.types.BMLayerItem,
    x0: float,
    x1: float,
    y0: float,
    y1: float,
    z0: float,
    z1: float,
    xform: Matrix,
    rgb: tuple[float, float, float],
    alpha: float,
) -> None:
    before = set(bm.faces)
    bmesh.ops.create_cube(
        bm,
        size=1.0,
        matrix=xform @ Matrix.Translation(((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5))
        @ Matrix.Diagonal((x1 - x0, y1 - y0, z1 - z0, 1.0)),
    )
    paint_new_faces(bm, col_layer, [f for f in bm.faces if f not in before], rgb, alpha)


def build_holo_vol_left() -> bpy.types.Object:
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    add_uv_sphere(bm, col_layer, 0.032, Matrix.Identity(4), COL_CYAN, alpha=0.45)
    for lat in (-35.0, 0.0, 35.0):
        rad = math.radians(lat)
        add_torus_ring(
            bm, col_layer, 0.033 * math.cos(rad), 0.0009,
            Matrix.Translation((0.0, 0.0, 0.033 * math.sin(rad))), COL_CYAN, alpha=1.0, major_segs=32,
        )

    ring_tilt = Euler((math.radians(66.0), math.radians(-18.0), 0.0), "XYZ").to_matrix().to_4x4()
    add_annulus_ribbon(bm, col_layer, 0.044, 0.055, 0.0009, ring_tilt, COL_PINK, alpha=0.55)
    add_annulus_ribbon(bm, col_layer, 0.058, 0.070, 0.0009, ring_tilt, COL_CYAN, alpha=0.55)
    add_torus_ring(bm, col_layer, 0.070, 0.0011, ring_tilt, COL_CYAN, alpha=1.0)
    add_torus_ring(bm, col_layer, 0.044, 0.0010, ring_tilt, COL_PINK, alpha=1.0)

    orb1 = Euler((math.radians(78.0), math.radians(24.0), 0.0), "XYZ").to_matrix().to_4x4()
    add_torus_ring(bm, col_layer, 0.084, 0.0009, orb1, COL_LILAC, alpha=1.0)
    m1_pos = orb1 @ Vector((0.084 * math.cos(0.7), 0.084 * math.sin(0.7), 0.0))
    add_uv_sphere(bm, col_layer, 0.0055, Matrix.Translation(m1_pos), COL_LILAC, alpha=1.0, u_segs=12, v_segs=8)

    orb2 = Euler((math.radians(52.0), math.radians(-32.0), 0.0), "XYZ").to_matrix().to_4x4()
    add_torus_ring(bm, col_layer, 0.094, 0.0009, orb2, COL_CYAN, alpha=1.0)
    m2_pos = orb2 @ Vector((0.094 * math.cos(2.6), 0.094 * math.sin(2.6), 0.0))
    add_uv_sphere(bm, col_layer, 0.0065, Matrix.Translation(m2_pos), COL_PINK, alpha=1.0, u_segs=12, v_segs=8)
    m3_pos = ring_tilt @ Vector((0.064 * math.cos(-1.1), 0.064 * math.sin(-1.1), 0.0))
    add_uv_sphere(bm, col_layer, 0.0045, Matrix.Translation(m3_pos), COL_CYAN, alpha=1.0, u_segs=10, v_segs=6)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = create_mesh_object("HoloVolLeft", bm, ensure_col=True)
    obj.matrix_world = wing_xform(-1.0) @ Matrix.Translation((0.0, -0.022, 0.445))
    return obj


def build_holo_vol_right_top() -> bpy.types.Object:
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")

    r_globe = 0.042
    add_uv_sphere(bm, col_layer, 0.032, Matrix.Identity(4), COL_CYAN, alpha=0.30, u_segs=18, v_segs=10)

    for lat in (-50.0, -25.0, 0.0, 25.0, 50.0):
        rad = math.radians(lat)
        add_torus_ring(
            bm, col_layer, r_globe * math.cos(rad), 0.0010,
            Matrix.Translation((0.0, 0.0, r_globe * math.sin(rad))),
            COL_PINK if lat == 0.0 else COL_CYAN, alpha=1.0, major_segs=36,
        )

    for lon in (0.0, 45.0, 90.0, 135.0):
        mxf = Euler((math.pi * 0.5, 0.0, math.radians(lon)), "XYZ").to_matrix().to_4x4()
        add_torus_ring(bm, col_layer, r_globe, 0.0009, mxf, COL_CYAN, alpha=1.0, major_segs=36)

    add_tube_polyline(bm, col_layer, [Vector((0.0, 0.0, -0.058)), Vector((0.0, 0.0, 0.058))], 0.0011, COL_PINK, alpha=1.0)

    ring_xf = Euler((math.radians(74.0), math.radians(15.0), 0.0), "XYZ").to_matrix().to_4x4()
    add_torus_ring(bm, col_layer, 0.058, 0.0011, ring_xf, COL_LILAC, alpha=1.0)
    moon_p = ring_xf @ Vector((0.058 * math.cos(-0.6), 0.058 * math.sin(-0.6), 0.0))
    add_uv_sphere(bm, col_layer, 0.0052, Matrix.Translation(moon_p), COL_LILAC, alpha=1.0, u_segs=12, v_segs=8)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = create_mesh_object("HoloVolRightTop", bm, ensure_col=True)
    obj.matrix_world = (
        wing_xform(1.0)
        @ Matrix.Translation((0.0, -0.020, 0.498))
        @ Euler((math.radians(14.0), math.radians(-16.0), 0.0), "XYZ").to_matrix().to_4x4()
    )
    return obj


def build_holo_vol_right_mid() -> bpy.types.Object:
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")
    xf = wing_xform(1.0)

    n_bars = 16
    span_x = 0.196
    bar_w = 0.0080
    base_z = 0.296
    max_h = 0.068
    palette = (COL_CYAN, COL_PINK, COL_LILAC)

    for i in range(n_bars):
        t = i / (n_bars - 1)
        cx = -span_x * 0.5 + t * span_x
        val = 0.24 + 0.72 * abs(math.sin(t * 7.1 + 0.3) * 0.65 + math.cos(t * 14.5) * 0.35)
        val = min(max(val, 0.20), 0.98)
        bh = val * max_h
        depth = 0.007 + 0.009 * val
        col = palette[i % 3]
        add_colored_box(
            bm, col_layer,
            cx - bar_w * 0.5, cx + bar_w * 0.5,
            -depth, -0.002,
            base_z, base_z + bh,
            xf, col, alpha=0.55,
        )
        cap_z = base_z + bh + 0.003
        add_colored_box(
            bm, col_layer,
            cx - bar_w * 0.5, cx + bar_w * 0.5,
            -depth - 0.001, -0.002,
            cap_z, cap_z + 0.0028,
            xf, col, alpha=1.0,
        )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("HoloVolRightMid", bm, ensure_col=True)


def build_holo_vol_right_bot() -> bpy.types.Object:
    bm = bmesh.new()
    col_layer = bm.loops.layers.float_color.new("Col")
    xf = wing_xform(1.0)

    n_pts = 56
    span_x = 0.200
    z_mid = 0.206
    amp = 0.026

    pts1: list[Vector] = []
    pts2: list[Vector] = []
    for i in range(n_pts):
        t = i / (n_pts - 1)
        lx = -span_x * 0.5 + t * span_x
        env = 0.28 + 0.72 * math.sin(math.pi * t) ** 0.55
        lz1 = z_mid + env * amp * (0.68 * math.sin(t * 22.0) + 0.32 * math.sin(t * 48.0))
        lz2 = z_mid + env * amp * (0.52 * math.cos(t * 17.0 + 0.8) + 0.36 * math.sin(t * 35.0))
        pts1.append(xf @ Vector((lx, -0.008, lz1)))
        pts2.append(xf @ Vector((lx, -0.015, lz2)))

    add_tube_polyline(bm, col_layer, pts1, 0.0017, COL_CYAN, alpha=1.0)
    add_tube_polyline(bm, col_layer, pts2, 0.0015, COL_PINK, alpha=1.0)

    for idx, col in ((13, COL_LILAC), (28, COL_CYAN), (42, COL_PINK)):
        add_uv_sphere(bm, col_layer, 0.0040, Matrix.Translation(pts1[idx]), col, alpha=1.0, u_segs=10, v_segs=6)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return create_mesh_object("HoloVolRightBot", bm, ensure_col=True)


def unwrap_and_bake_ao(obj: bpy.types.Object) -> None:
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
    scene.world.light_settings.distance = 0.25

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.008)
    bpy.ops.object.mode_set(mode="OBJECT")

    ao_img = bpy.data.images.new("MonitorsAO", width=AO_SIZE, height=AO_SIZE, alpha=False)
    ao_img.colorspace_settings.name = "Non-Color"
    mat = bpy.data.materials.new("BakeMat")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    tex_node = nodes.new("ShaderNodeTexImage")
    tex_node.image = ao_img
    tex_node.select = True
    nodes.active = tex_node
    obj.data.materials.append(mat)

    scene.render.bake.margin = 8
    scene.render.bake.margin_type = "EXTEND"
    bpy.ops.object.bake(type="AO")

    ao_img.filepath_raw = str(AO_PNG_TMP)
    ao_img.file_format = "PNG"
    ao_img.save()

    obj.data.materials.clear()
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


def verify_and_log(hardware: bpy.types.Object) -> None:
    mesh = hardware.data
    col_attr = mesh.color_attributes.get("Col")
    assert col_attr is not None, "Missing Col vertex color attribute on Hardware"
    assert len(mesh.uv_layers) >= 1, "Missing UV layer on Hardware"

    xs = [v.co.x for v in mesh.vertices]
    ys = [v.co.y for v in mesh.vertices]
    zs = [v.co.z for v in mesh.vertices]
    for val in xs + ys + zs:
        if math.isnan(val) or math.isinf(val):
            raise RuntimeError("NaN/Inf vertex coordinate detected")

    crease_hits = sum(1 for d in col_attr.data if d.color[0] > 0.5)
    total_corners = len(col_attr.data)
    tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
    print(
        f"Hardware mesh: {len(mesh.vertices)} verts, {tris} tris, "
        f"crease corners {crease_hits}/{total_corners} ({100.0 * crease_hits / total_corners:.1f}%)"
    )
    print(
        "Hardware Godot bounds: "
        f"X=[{min(xs):.3f}, {max(xs):.3f}], "
        f"Y=[{min(zs):.3f}, {max(zs):.3f}], "
        f"Z=[{-max(ys):.3f}, {-min(ys):.3f}]"
    )


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    BLEND_PATH.parent.mkdir(parents=True, exist_ok=True)

    reset_scene()

    hw_bm = build_hardware_bmesh()
    hardware = create_mesh_object("Hardware", hw_bm, ensure_col=True)
    unwrap_and_bake_ao(hardware)
    convert_ao_to_webp()
    verify_and_log(hardware)

    build_brand_badge()
    build_emitter_glow()
    build_curved_quad("ScreenCenter", SCR_W, SCR_Z0, SCR_Z1, y_offset=0.0, segs=32)
    build_curved_quad("ScreenCenterFrame", FRAME_W, WING_Z0, WING_Z1, y_offset=0.0012, segs=32)
    build_panel_quad("HoloLeft", -1.0, WING_Z0, WING_Z1)
    for mod_name, z0, z1 in RIGHT_MODULES:
        build_panel_quad(mod_name, 1.0, z0, z1)
    build_unified_beam()
    build_holo_vol_left()
    build_holo_vol_right_top()
    build_holo_vol_right_mid()
    build_holo_vol_right_bot()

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
