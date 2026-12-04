"""Build the clean, unbranded Stanley-style thermos (with handle & opposite curved OLED)
and brushed-aluminum calabaza mate with yerba & ornate bombilla in Blender 5.3,
guided by local TRELLIS.2-4B AI 3D profile measurements, bake shared Cycles AO, and
export studio/assets/mate_set/mate_set.glb.

Run headless:
    /home/marcos/.local/bin/blender --background --python scripts/studio/build_mate_set.py

Inputs:
    /mnt/ai-models/outputs/raw/mate_trellis2.glb
    /mnt/ai-models/outputs/raw/termo_trellis2.glb

Outputs:
    studio/assets/mate_set/mate_set.glb
    studio/assets/mate_set/mate_set_ao.webp
    /mnt/ai-models/outputs/clean/mate_set.blend
"""

from __future__ import annotations

import math
import subprocess
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector


REPO_ROOT = Path(__file__).resolve().parents[2]
MATE_AI_GLB = Path("/mnt/ai-models/outputs/raw/mate_trellis2.glb")
TERMO_AI_GLB = Path("/mnt/ai-models/outputs/raw/termo_trellis2.glb")

OUT_DIR = REPO_ROOT / "studio" / "assets" / "mate_set"
GLB_PATH = OUT_DIR / "mate_set.glb"
AO_PNG_TMP = Path("/tmp/mate_set_ao_bake.png")
AO_WEBP_PATH = OUT_DIR / "mate_set_ao.webp"
BLEND_PATH = Path("/mnt/ai-models/outputs/clean/mate_set.blend")

AO_SIZE = 1024
AO_SAMPLES = 48

# Layout in Blender XY (export_yup=True maps (bx, by, bz) -> Godot (bx, bz, -by)).
# In MateSet local space at (1.16, 1.05, 4.02), viewer looking +Z sees +X on left, -X on right.
TERMO_BX = 0.085
TERMO_BY = -0.040
# Rotate +68 deg around +Z so LED (+Y before rot) points (-0.927, +0.375, 0) -> Godot (-0.927, 0, -0.375)
# and Handle (-Y before rot) points (+0.927, -0.375, 0) -> Godot (+0.927, 0, +0.375).
TERMO_YAW_RAD = math.radians(68.0)

MATE_BX = -0.075
MATE_BY = 0.040


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def extract_trellis_profile(glb_path: Path, label: str, n_bins: int = 24) -> dict[str, float]:
    """Import a raw TRELLIS.2 GLB temporarily to extract normalized vertical radial landmarks."""
    if not glb_path.is_file():
        print(f"[AI Profile] {label}: {glb_path} not found, using fallback ratios")
        return {}

    before_objs = set(bpy.data.objects)
    before_meshes = set(bpy.data.meshes)
    bpy.ops.import_scene.gltf(filepath=str(glb_path))
    imported = [o for o in bpy.data.objects if o not in before_objs]

    pts: list[Vector] = []
    for obj in imported:
        if obj.type == "MESH":
            mw = obj.matrix_world
            # Sample every k-th vertex so 14M-tri meshes measure instantaneously
            verts = obj.data.vertices
            step = max(1, len(verts) // 40000)
            for idx in range(0, len(verts), step):
                pts.append(mw @ verts[idx].co)

    # Clean up temporary imported assets immediately
    for obj in imported:
        bpy.data.objects.remove(obj, do_unlink=True)
    for m in list(bpy.data.meshes):
        if m not in before_meshes and m.users == 0:
            bpy.data.meshes.remove(m)

    if len(pts) < 100:
        return {}

    zs = [p.z for p in pts]
    z0, z1 = min(zs), max(zs)
    span_z = max(z1 - z0, 1e-5)

    # Estimate central axis from middle vertical band (0.25..0.55 height)
    mid_pts = [p for p in pts if 0.25 <= (p.z - z0) / span_z <= 0.55]
    if not mid_pts:
        mid_pts = pts
    cx = sum(p.x for p in mid_pts) / len(mid_pts)
    cy = sum(p.y for p in mid_pts) / len(mid_pts)

    radii_bins: list[list[float]] = [[] for _ in range(n_bins)]
    for p in pts:
        h = (p.z - z0) / span_z
        b = min(n_bins - 1, max(0, int(h * n_bins)))
        r = math.hypot(p.x - cx, p.y - cy)
        radii_bins[b].append(r)

    profile: list[float] = []
    for b in range(n_bins):
        vals = sorted(radii_bins[b])
        if vals:
            profile.append(vals[int(0.92 * (len(vals) - 1))])
        else:
            profile.append(0.0)

    max_r = max(profile) if profile else 1.0
    norm_r = [r / max(max_r, 1e-5) for r in profile]

    # Measure key landmarks
    low_slice = norm_r[1:9]
    waist_idx = 1 + low_slice.index(min(low_slice)) if low_slice else 5
    upper_mean = sum(norm_r[10:17]) / max(1, len(norm_r[10:17]))
    foot_max = max(norm_r[0:4]) if norm_r[0:4] else 0.9

    print(
        f"[AI Profile] {label}: sampled {len(pts)} pts, "
        f"foot/upper={foot_max / max(upper_mean, 1e-4):.3f}, "
        f"waist_h={(waist_idx + 0.5) / n_bins:.2f}, "
        f"waist/upper={norm_r[waist_idx] / max(upper_mean, 1e-4):.3f}"
    )
    return {
        "foot_ratio": foot_max / max(upper_mean, 1e-4),
        "waist_h": (waist_idx + 0.5) / n_bins,
        "waist_ratio": norm_r[waist_idx] / max(upper_mean, 1e-4),
    }


def write_vertex_colors(
    bm: bmesh.types.BMesh,
    zone_layer: bmesh.types.BMLayerItem,
    ridge_verts: set[bmesh.types.BMVert],
) -> None:
    """Write linear vertex color layer 'Col': R=crease ink, G=material zone, B=1, A=1."""
    col_layer = bm.loops.layers.float_color.get("Col")
    if col_layer is None:
        col_layer = bm.loops.layers.float_color.new("Col")
    for face in bm.faces:
        z = float(face[zone_layer])
        for loop in face.loops:
            r = 1.0 if loop.vert in ridge_verts else 0.0
            loop[col_layer] = (r, z, 1.0, 1.0)


def bevel_and_bake_cols(
    bm: bmesh.types.BMesh,
    zone_layer: bmesh.types.BMLayerItem,
    bevel_w: float,
    angle_deg: float = 28.0,
) -> None:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    thresh = math.radians(angle_deg)
    sharp_edges = [
        e for e in bm.edges
        if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > thresh
    ]
    ridge_verts: set[bmesh.types.BMVert] = set()
    if sharp_edges and bevel_w > 0.0:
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
    write_vertex_colors(bm, zone_layer, ridge_verts)


def merge_bmesh_into(
    dst: bmesh.types.BMesh,
    dst_col: bmesh.types.BMLayerItem,
    src: bmesh.types.BMesh,
    xform: Matrix | None = None,
) -> None:
    src_col = src.loops.layers.float_color.get("Col")
    vmap = {}
    for v in src.verts:
        co = (xform @ v.co) if xform is not None else v.co
        vmap[v] = dst.verts.new(co)
    for f in src.faces:
        try:
            nf = dst.faces.new([vmap[l.vert] for l in f.loops])
        except ValueError:
            continue
        if src_col is not None:
            for dl, sl in zip(nf.loops, f.loops):
                dl[dst_col] = sl[src_col]
        else:
            for dl in nf.loops:
                dl[dst_col] = (0.0, 0.0, 1.0, 1.0)


def create_object_from_bmesh(
    name: str,
    bm: bmesh.types.BMesh,
    smooth: bool = True,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def assemble_parts(
    name: str,
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]],
    xform: Matrix | None = None,
    smooth: bool = True,
) -> bpy.types.Object:
    master = bmesh.new()
    master_col = master.loops.layers.float_color.new("Col")
    for bm, zl, bw in parts:
        bevel_and_bake_cols(bm, zl, bw)
        merge_bmesh_into(master, master_col, bm, xform=xform)
        bm.free()
    bmesh.ops.recalc_face_normals(master, faces=master.faces)
    return create_object_from_bmesh(name, master, smooth=smooth)


def build_lathe_bm(
    profile: list[tuple[float, float, float]],
    segs: int = 64,
    cap_bottom: bool = True,
    cap_top: bool = True,
    crease_rings: set[int] | None = None,
) -> tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, set[bmesh.types.BMVert]]:
    """Build a smooth closed lathe revolution from (radius, z, zone) rings."""
    bm = bmesh.new()
    zone_layer = bm.faces.layers.float.new("zone")
    crease_rings = crease_rings or set()
    ridge_verts: set[bmesh.types.BMVert] = set()

    rings: list[list[bmesh.types.BMVert]] = []
    for r_idx, (rad, z, _) in enumerate(profile):
        ring = []
        for s in range(segs):
            a = 2.0 * math.pi * s / segs
            v = bm.verts.new((rad * math.cos(a), rad * math.sin(a), z))
            ring.append(v)
            if r_idx in crease_rings:
                ridge_verts.add(v)
        rings.append(ring)

    for r_idx in range(len(profile) - 1):
        zone = profile[r_idx][2]
        r0, r1 = rings[r_idx], rings[r_idx + 1]
        for s in range(segs):
            s1 = (s + 1) % segs
            f = bm.faces.new([r0[s], r0[s1], r1[s1], r1[s]])
            f[zone_layer] = zone

    if cap_bottom and profile[0][0] > 1e-5:
        c_bot = bm.verts.new((0.0, 0.0, profile[0][1]))
        for s in range(segs):
            s1 = (s + 1) % segs
            f = bm.faces.new([c_bot, rings[0][s1], rings[0][s]])
            f[zone_layer] = profile[0][2]

    if cap_top and profile[-1][0] > 1e-5:
        c_top = bm.verts.new((0.0, 0.0, profile[-1][1]))
        for s in range(segs):
            s1 = (s + 1) % segs
            f = bm.faces.new([c_top, rings[-1][s], rings[-1][s1]])
            f[zone_layer] = profile[-1][2]

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm, zone_layer, ridge_verts


def build_thermos_parts() -> list[bpy.types.Object]:
    """Build clean unbranded Stanley-style thermos with rear handle and opposite front LED."""
    xf = Matrix.Translation((TERMO_BX, TERMO_BY, 0.0)) @ Matrix.Rotation(TERMO_YAW_RAD, 4, "Z")

    # 1. TermoBody: painted matte navy cylinder with recessed curved 2:3 OLED pocket on +Y
    #    and matte black 32-rib cebador stopper on top.
    segs = 72
    pocket_half_ang = math.radians(34.0)
    r_recess = 0.0428

    body_bm = bmesh.new()
    bz_layer = body_bm.faces.layers.float.new("zone")
    body_ridges: set[bmesh.types.BMVert] = set()

    # Extra control rings (0.112, 0.198) isolate pocket bevel normals from the main cylinder.
    z_rings = [
        (0.028, 0.0450, 0.0),
        (0.032, 0.0450, 0.0),
        (0.112, 0.0450, 0.0),
        (0.115, 0.0450, 0.0),
        (0.118, 0.0450, 0.0),
        (0.192, 0.0450, 0.0),
        (0.195, 0.0450, 0.0),
        (0.198, 0.0450, 0.0),
        (0.214, 0.0446, 0.0),
        (0.222, 0.0432, 0.0),
        (0.230, 0.0402, 0.0),
        (0.236, 0.0362, 0.0),
        (0.240, 0.0322, 0.0),
    ]
    # Use theta centered around +Y (pi/2) so pocket edges align cleanly with angular columns
    pocket_span_cols = int(round((2.0 * pocket_half_ang / (2.0 * math.pi)) * segs))
    if pocket_span_cols % 2 == 1:
        pocket_span_cols += 1
    half_c = pocket_span_cols // 2
    center_col = segs // 4  # theta = pi/2 (+Y)

    ring_verts: list[list[bmesh.types.BMVert]] = []
    for rz_idx, (zv, rv, _) in enumerate(z_rings):
        ring = []
        in_z_pocket = 3 <= rz_idx <= 6
        in_z_inner = 4 <= rz_idx <= 5
        for s in range(segs):
            th = 2.0 * math.pi * s / segs
            dcol = abs(s - center_col)
            rad = rv
            if in_z_inner and dcol < half_c:
                rad = r_recess
            v = body_bm.verts.new((rad * math.cos(th), rad * math.sin(th), zv))
            ring.append(v)
            if in_z_pocket and (dcol == half_c or rz_idx in (3, 6)) and dcol <= half_c:
                body_ridges.add(v)
        ring_verts.append(ring)

    for rz_idx in range(len(z_rings) - 1):
        r0, r1 = ring_verts[rz_idx], ring_verts[rz_idx + 1]
        for s in range(segs):
            s1 = (s + 1) % segs
            f = body_bm.faces.new([r0[s], r0[s1], r1[s1], r1[s]])
            d0 = abs(s - center_col)
            d1 = abs(s1 - center_col)
            is_pocket_face = (3 <= rz_idx <= 5) and (d0 <= half_c and d1 <= half_c) and not (
                (d0 == half_c and d1 == half_c)
            )
            if is_pocket_face:
                f[bz_layer] = 0.5  # Dark anodized pocket surround/backing
            else:
                f[bz_layer] = 0.0

    # Cap bottom & top of body shell cleanly
    c_bot = body_bm.verts.new((0.0, 0.0, 0.028))
    c_top = body_bm.verts.new((0.0, 0.0, 0.240))
    for s in range(segs):
        s1 = (s + 1) % segs
        fb = body_bm.faces.new([c_bot, ring_verts[0][s1], ring_verts[0][s]])
        fb[bz_layer] = 0.0
        ft = body_bm.faces.new([c_top, ring_verts[-1][s], ring_verts[-1][s1]])
        ft[bz_layer] = 0.0
    bmesh.ops.recalc_face_normals(body_bm, faces=body_bm.faces)
    write_vertex_colors(body_bm, bz_layer, body_ridges)

    # Matte black vertically ribbed cebador stopper cap (bz in [0.283, 0.310])
    cap_bm = bmesh.new()
    cz_layer = cap_bm.faces.layers.float.new("zone")
    cap_ridges: set[bmesh.types.BMVert] = set()
    cap_segs = 64  # 32 vertical ribs alternating outer/inner radius
    cap_rings = [
        (0.283, 0.0258, 0.0),
        (0.286, 0.0280, 0.0008),
        (0.305, 0.0278, 0.0008),
        (0.309, 0.0268, 0.0),
        (0.310, 0.0238, 0.0),
        (0.307, 0.0225, 0.0),
    ]
    c_ring_vs: list[list[bmesh.types.BMVert]] = []
    for ci, (zv, base_r, rib_amp) in enumerate(cap_rings):
        ring = []
        for s in range(cap_segs):
            a = 2.0 * math.pi * s / cap_segs
            dr = rib_amp if (s % 2 == 0) else -rib_amp
            v = cap_bm.verts.new(((base_r + dr) * math.cos(a), (base_r + dr) * math.sin(a), zv))
            ring.append(v)
            if ci in (1, 3, 4):
                cap_ridges.add(v)
        c_ring_vs.append(ring)

    for ci in range(len(cap_rings) - 1):
        r0, r1 = c_ring_vs[ci], c_ring_vs[ci + 1]
        for s in range(cap_segs):
            s1 = (s + 1) % cap_segs
            f = cap_bm.faces.new([r0[s], r0[s1], r1[s1], r1[s]])
            f[cz_layer] = 1.0

    c_cap_bot = cap_bm.verts.new((0.0, 0.0, 0.283))
    c_cap_top = cap_bm.verts.new((0.0, 0.0, 0.307))
    for s in range(cap_segs):
        s1 = (s + 1) % cap_segs
        fb = cap_bm.faces.new([c_cap_bot, c_ring_vs[0][s1], c_ring_vs[0][s]])
        fb[cz_layer] = 1.0
        ft = cap_bm.faces.new([c_cap_top, c_ring_vs[-1][s], c_ring_vs[-1][s1]])
        ft[cz_layer] = 1.0
    bmesh.ops.recalc_face_normals(cap_bm, faces=cap_bm.faces)
    write_vertex_colors(cap_bm, cz_layer, cap_ridges)

    master_body = bmesh.new()
    master_body_col = master_body.loops.layers.float_color.new("Col")
    merge_bmesh_into(master_body, master_body_col, body_bm, xform=xf)
    merge_bmesh_into(master_body, master_body_col, cap_bm, xform=xf)
    body_bm.free()
    cap_bm.free()
    bmesh.ops.recalc_face_normals(master_body, faces=master_body.faces)
    termo_body_obj = create_object_from_bmesh("TermoBody", master_body, smooth=True)

    # 2. TermoHandle: sturdy Stanley D-handle strictly 180 deg opposite OLED (-Y before yaw)
    handle_parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    def add_hbox(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, bw: float = 0.0020) -> None:
        hbm = bmesh.new()
        hzl = hbm.faces.layers.float.new("zone")
        vs = [
            hbm.verts.new((x0, y0, z0)), hbm.verts.new((x1, y0, z0)),
            hbm.verts.new((x1, y1, z0)), hbm.verts.new((x0, y1, z0)),
            hbm.verts.new((x0, y0, z1)), hbm.verts.new((x1, y0, z1)),
            hbm.verts.new((x1, y1, z1)), hbm.verts.new((x0, y1, z1)),
        ]
        for idxs in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)]:
            f = hbm.faces.new([vs[i] for i in idxs])
            f[hzl] = 1.0
        handle_parts.append((hbm, hzl, bw))

    # Upper & lower bracket bosses gripping the cylinder (-Y side, y < 0)
    add_hbox(-0.011, 0.011, -0.072, -0.042, 0.194, 0.212, bw=0.0022)
    add_hbox(-0.011, 0.011, -0.072, -0.042, 0.068, 0.086, bw=0.0022)
    # Vertical ergonomic grip bar standing proud on -Y (y in [-0.078, -0.064], z in [0.068, 0.212])
    add_hbox(-0.0085, 0.0085, -0.078, -0.064, 0.068, 0.212, bw=0.0024)
    termo_handle_obj = assemble_parts("TermoHandle", handle_parts, xform=xf, smooth=True)

    # 3. TermoSteel: stainless base band, threaded neck collar, OLED bezel trim, handle lugs
    steel_master = bmesh.new()
    steel_col = steel_master.loops.layers.float_color.new("Col")

    # Base stainless band (bz in [0.000, 0.0295]) resting flush at bz = 0.0
    base_prof = [
        (0.0390, 0.0000, 0.0),
        (0.0432, 0.0012, 0.0),
        (0.0452, 0.0045, 0.0),
        (0.0453, 0.0275, 0.0),
        (0.0445, 0.0292, 0.5),
    ]
    bm_base, zl_base, r_base = build_lathe_bm(base_prof, segs=64, crease_rings={2, 3})
    write_vertex_colors(bm_base, zl_base, r_base)
    merge_bmesh_into(steel_master, steel_col, bm_base, xform=xf)
    bm_base.free()

    # Tapered stainless threaded neck collar (bz in [0.238, 0.286])
    neck_prof = [
        (0.0324, 0.2385, 0.5),
        (0.0326, 0.2420, 0.0),
        (0.0308, 0.2500, 0.0),
        (0.0294, 0.2545, 0.5),
        (0.0302, 0.2580, 0.0),
        (0.0282, 0.2640, 0.5),
        (0.0290, 0.2680, 0.0),
        (0.0272, 0.2740, 0.5),
        (0.0278, 0.2785, 0.0),
        (0.0266, 0.2855, 0.0),
    ]
    bm_neck, zl_neck, r_neck = build_lathe_bm(neck_prof, segs=64, crease_rings={1, 3, 5, 7, 9})
    write_vertex_colors(bm_neck, zl_neck, r_neck)
    merge_bmesh_into(steel_master, steel_col, bm_neck, xform=xf)
    bm_neck.free()

    # Thin stainless retaining bands around handle brackets on -Y
    for bz0, bz1 in ((0.072, 0.082), (0.198, 0.208)):
        lug_bm = bmesh.new()
        lzl = lug_bm.faces.layers.float.new("zone")
        lvs = [
            lug_bm.verts.new((-0.0125, -0.049, bz0)), lug_bm.verts.new((0.0125, -0.049, bz0)),
            lug_bm.verts.new((0.0125, -0.043, bz0)), lug_bm.verts.new((-0.0125, -0.043, bz0)),
            lug_bm.verts.new((-0.0125, -0.049, bz1)), lug_bm.verts.new((0.0125, -0.049, bz1)),
            lug_bm.verts.new((0.0125, -0.043, bz1)), lug_bm.verts.new((-0.0125, -0.043, bz1)),
        ]
        for idxs in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 4, 7, 3), (1, 2, 6, 5)]:
            f = lug_bm.faces.new([lvs[i] for i in idxs])
            f[lzl] = 0.0
        bevel_and_bake_cols(lug_bm, lzl, 0.0010)
        merge_bmesh_into(steel_master, steel_col, lug_bm, xform=xf)
        lug_bm.free()

    # Sleek curved titanium bezel framing the 2:3 OLED pocket on +Y
    bz_bm = bmesh.new()
    bzzl = bz_bm.faces.layers.float.new("zone")
    bez_half_ang = math.radians(33.2)
    bez_r_in = 0.0436
    bez_r_out = 0.0454
    bez_segs = 22
    for z_a, z_b in ((0.1150, 0.1180), (0.1920, 0.1950)):
        ring_a = []
        for s in range(bez_segs + 1):
            th = (math.pi * 0.5 - bez_half_ang) + (s / bez_segs) * (2.0 * bez_half_ang)
            ct, st = math.cos(th), math.sin(th)
            ring_a.append([
                bz_bm.verts.new((bez_r_in * ct, bez_r_in * st, z_a)),
                bz_bm.verts.new((bez_r_out * ct, bez_r_out * st, z_a)),
                bz_bm.verts.new((bez_r_out * ct, bez_r_out * st, z_b)),
                bz_bm.verts.new((bez_r_in * ct, bez_r_in * st, z_b)),
            ])
        for s in range(bez_segs):
            a0, a1 = ring_a[s], ring_a[s + 1]
            for k in range(4):
                k1 = (k + 1) % 4
                f = bz_bm.faces.new([a0[k], a1[k], a1[k1], a0[k1]])
                f[bzzl] = 0.5
    for side_th in (math.pi * 0.5 - bez_half_ang, math.pi * 0.5 + bez_half_ang):
        dth = math.radians(1.2)
        th0, th1 = side_th - dth, side_th + dth
        c0, s0 = math.cos(th0), math.sin(th0)
        c1, s1 = math.cos(th1), math.sin(th1)
        v_bot = [
            bz_bm.verts.new((bez_r_in * c0, bez_r_in * s0, 0.1150)),
            bz_bm.verts.new((bez_r_out * c0, bez_r_out * s0, 0.1150)),
            bz_bm.verts.new((bez_r_out * c1, bez_r_out * s1, 0.1150)),
            bz_bm.verts.new((bez_r_in * c1, bez_r_in * s1, 0.1150)),
        ]
        v_top = [
            bz_bm.verts.new((bez_r_in * c0, bez_r_in * s0, 0.1950)),
            bz_bm.verts.new((bez_r_out * c0, bez_r_out * s0, 0.1950)),
            bz_bm.verts.new((bez_r_out * c1, bez_r_out * s1, 0.1950)),
            bz_bm.verts.new((bez_r_in * c1, bez_r_in * s1, 0.1950)),
        ]
        for k in range(4):
            k1 = (k + 1) % 4
            f = bz_bm.faces.new([v_bot[k], v_bot[k1], v_top[k1], v_top[k]])
            f[bzzl] = 0.5
    bmesh.ops.recalc_face_normals(bz_bm, faces=bz_bm.faces)
    write_vertex_colors(bz_bm, bzzl, set())
    merge_bmesh_into(steel_master, steel_col, bz_bm, xform=xf)
    bz_bm.free()

    bmesh.ops.recalc_face_normals(steel_master, faces=steel_master.faces)
    termo_steel_obj = create_object_from_bmesh("TermoSteel", steel_master, smooth=True)

    # 4. TermoScreen: curved cylindrical 2:3 OLED quad inside pocket (+Y before yaw).
    #    Keep explicit outward winding (+Y) WITHOUT recalc_face_normals (which flips open strips).
    scr_bm = bmesh.new()
    uv_layer = scr_bm.loops.layers.uv.new("UVMap")
    scr_half_ang = math.radians(32.0)
    scr_r = 0.0439
    scr_z0 = 0.1180
    scr_z1 = 0.1920
    scr_segs = 22

    bot_vs, top_vs, us = [], [], []
    for i in range(scr_segs + 1):
        u = i / scr_segs
        # theta goes from pi/2 - scr_half_ang (+X) to pi/2 + scr_half_ang (-X)
        th = (math.pi * 0.5 - scr_half_ang) + u * (2.0 * scr_half_ang)
        p_bot = xf @ Vector((scr_r * math.cos(th), scr_r * math.sin(th), scr_z0))
        p_top = xf @ Vector((scr_r * math.cos(th), scr_r * math.sin(th), scr_z1))
        bot_vs.append(scr_bm.verts.new(p_bot))
        top_vs.append(scr_bm.verts.new(p_top))
        us.append(u)

    for i in range(scr_segs):
        f = scr_bm.faces.new([bot_vs[i], bot_vs[i + 1], top_vs[i + 1], top_vs[i]])
        for loop, uv in zip(f.loops, [(us[i], 0.0), (us[i + 1], 0.0), (us[i + 1], 1.0), (us[i], 1.0)]):
            loop[uv_layer].uv = uv
    termo_screen_obj = create_object_from_bmesh("TermoScreen", scr_bm, smooth=True)

    return [termo_body_obj, termo_handle_obj, termo_steel_obj, termo_screen_obj]


def add_cylinder_segment(
    bm: bmesh.types.BMesh,
    zl: bmesh.types.BMLayerItem,
    p0: Vector,
    p1: Vector,
    r0: float,
    r1: float,
    segs: int = 20,
    zone: float = 0.0,
    scale_xy: tuple[float, float] = (1.0, 1.0),
) -> None:
    d = (p1 - p0).normalized()
    ref = Vector((0.0, 1.0, 0.0)) if abs(d.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    u = d.cross(ref).normalized()
    v = d.cross(u).normalized()

    ring0, ring1 = [], []
    for s in range(segs):
        a = 2.0 * math.pi * s / segs
        ca, sa = math.cos(a) * scale_xy[0], math.sin(a) * scale_xy[1]
        offset = u * ca + v * sa
        ring0.append(bm.verts.new(p0 + offset * r0))
        ring1.append(bm.verts.new(p1 + offset * r1))

    for s in range(segs):
        s1 = (s + 1) % segs
        f = bm.faces.new([ring0[s], ring0[s1], ring1[s1], ring1[s]])
        f[zl] = zone


def build_mate_parts(mate_ai: dict[str, float]) -> list[bpy.types.Object]:
    """Build clean metallic aluminum mate with calabaza rim, yerba, and ornate bombilla."""
    xf = Matrix.Translation((MATE_BX, MATE_BY, 0.0))

    # Blend AI-measured landmarks gently within realistic cup proportions
    waist_h = max(0.20, min(0.28, mate_ai.get("waist_h", 0.24)))
    waist_z = 0.108 * waist_h

    # 1. MateMetal: straight upper brushed aluminum cylinder, pinched waist, flared pedestal foot
    cup_prof = [
        (0.0285, 0.0000, 0.0),
        (0.0322, 0.0012, 0.0),
        (0.0338, 0.0038, 0.0),
        (0.0340, 0.0115, 0.0),
        (0.0315, 0.0155, 0.0),
        (0.0270, 0.0200, 0.0),
        (0.0246, waist_z, 0.0),
        (0.0268, 0.0315, 0.0),
        (0.0325, 0.0362, 0.0),
        (0.0365, 0.0398, 0.0),
        (0.0372, 0.0435, 0.0),
        (0.0372, 0.1052, 0.0),
        (0.0364, 0.1074, 0.0),
        (0.0346, 0.1080, 0.0),
        (0.0338, 0.1062, 0.0),
        (0.0338, 0.0980, 0.5),
    ]
    bm_cup, zl_cup, r_cup = build_lathe_bm(
        cup_prof, segs=64, cap_bottom=True, cap_top=False, crease_rings={2, 13},
    )
    write_vertex_colors(bm_cup, zl_cup, r_cup)
    bmesh.ops.recalc_face_normals(bm_cup, faces=bm_cup.faces)
    mate_metal_obj = create_object_from_bmesh("MateMetal", bm_cup, smooth=True)
    mate_metal_obj.matrix_world = xf
    # Bake transform into vertices so export_apply or direct vertices match world coords
    for v in mate_metal_obj.data.vertices:
        v.co = xf @ v.co
    mate_metal_obj.matrix_world = Matrix.Identity(4)

    # 2. MateCalabaza: natural cured gourd rim & inner lining (with gentle organic unevenness)
    cal_bm = bmesh.new()
    cal_zl = cal_bm.faces.layers.float.new("zone")
    cal_segs = 56
    cal_prof = [
        (0.0342, 0.0980),
        (0.0344, 0.1052),
        (0.0332, 0.1072),
        (0.0308, 0.1070),
        (0.0294, 0.1048),
        (0.0290, 0.0940),
        (0.0282, 0.0780),
    ]
    cal_rings: list[list[bmesh.types.BMVert]] = []
    for ri, (rad, zv) in enumerate(cal_prof):
        ring = []
        for s in range(cal_segs):
            a = 2.0 * math.pi * s / cal_segs
            # Subtle organic gourd unevenness (+-0.35 mm)
            wob = 0.00035 * math.sin(a * 3.0 + 0.7) + 0.00020 * math.cos(a * 5.0 - 0.4)
            dz = 0.00045 * math.sin(a * 2.0 + 1.1) if 1 <= ri <= 4 else 0.0
            ring.append(cal_bm.verts.new(xf @ Vector(((rad + wob) * math.cos(a), (rad + wob) * math.sin(a), zv + dz))))
        cal_rings.append(ring)

    for ri in range(len(cal_prof) - 1):
        r0, r1 = cal_rings[ri], cal_rings[ri + 1]
        for s in range(cal_segs):
            s1 = (s + 1) % cal_segs
            f = cal_bm.faces.new([r0[s], r0[s1], r1[s1], r1[s]])
            f[cal_zl] = 0.0
    bmesh.ops.recalc_face_normals(cal_bm, faces=cal_bm.faces)
    write_vertex_colors(cal_bm, cal_zl, set())
    mate_calabaza_obj = create_object_from_bmesh("MateCalabaza", cal_bm, smooth=True)

    # 3. MateYerba: dense subdivided mounded disc with natural 'montañita' slope + bombilla hollow
    y_bm = bmesh.new()
    y_zl = y_bm.faces.layers.float.new("zone")
    n_rad = 10
    n_ang = 48
    y_radius = 0.0306
    c_vert = y_bm.verts.new((0.0, 0.0, 0.0))
    rings_y: list[list[bmesh.types.BMVert]] = []
    for ir in range(1, n_rad + 1):
        frac = ir / n_rad
        rad = y_radius * frac
        ring = []
        for ia in range(n_ang):
            a = 2.0 * math.pi * ia / n_ang
            lx = rad * math.cos(a)
            ly = rad * math.sin(a)
            ring.append(y_bm.verts.new((lx, ly, 0.0)))
        rings_y.append(ring)

    for ia in range(n_ang):
        ia1 = (ia + 1) % n_ang
        f = y_bm.faces.new([c_vert, rings_y[0][ia], rings_y[0][ia1]])
        f[y_zl] = 0.0
    for ir in range(n_rad - 1):
        r0, r1 = rings_y[ir], rings_y[ir + 1]
        for ia in range(n_ang):
            ia1 = (ia + 1) % n_ang
            f = y_bm.faces.new([r0[ia], r0[ia1], r1[ia1], r1[ia]])
            f[y_zl] = 0.0

    # Displace into natural montañita (-X higher dry bank, +X wet hollow around bombilla)
    hollow_cx, hollow_cy = 0.0115, -0.0015
    for v in y_bm.verts:
        lx, ly = v.co.x, v.co.y
        r = math.hypot(lx, ly)
        edge_taper = max(0.0, 1.0 - (r / y_radius) ** 2.6)
        slope = -0.0038 * (lx / y_radius)
        d_hol = math.hypot(lx - hollow_cx, ly - hollow_cy)
        hollow = -0.0052 * math.exp(-(d_hol / 0.0115) ** 2)
        clump = (
            0.0014 * math.sin(lx * 240.0 + 0.5) * math.cos(ly * 210.0)
            + 0.0009 * math.sin((lx + ly) * 390.0 + 1.3)
            + 0.0006 * math.cos((lx - ly) * 580.0 - 0.7)
        )
        zv = 0.1008 + (slope + hollow + clump) * (0.35 + 0.65 * edge_taper)
        if r > y_radius * 0.96:
            zv = min(zv, 0.0992)
        v.co = xf @ Vector((lx, ly, zv))

    bmesh.ops.recalc_face_normals(y_bm, faces=y_bm.faces)
    write_vertex_colors(y_bm, y_zl, set())
    mate_yerba_obj = create_object_from_bmesh("MateYerba", y_bm, smooth=True)

    # 4. MateBombilla: polished silver straw emerging from hollow, leaning toward thermos (+X),
    #    with ornate embossed virola collar & raised oval medallions + flat ergonomic mouthpiece.
    b_bm = bmesh.new()
    b_zl = b_bm.faces.layers.float.new("zone")

    p_start = Vector((0.0115, -0.0015, 0.090))
    # Lean ~31 deg toward +X (toward thermos, matching photo) and slight +Z_godot (-Y_blender)
    b_dir = Vector((math.sin(math.radians(31.0)), -0.09, math.cos(math.radians(31.0)))).normalized()
    total_len = 0.106

    # Main shaft segments: lower submerged -> pre-virola -> post-virola -> flattened mouthpiece
    p_v0 = p_start + b_dir * 0.032
    p_v1 = p_start + b_dir * 0.050
    p_flat0 = p_start + b_dir * 0.080
    p_flat1 = p_start + b_dir * total_len

    add_cylinder_segment(b_bm, b_zl, p_start, p_v0, 0.0028, 0.0028, segs=20, zone=0.0)
    add_cylinder_segment(b_bm, b_zl, p_v1, p_flat0, 0.0028, 0.0028, segs=20, zone=0.0)
    # Graceful transition to flat ergonomic mouthpiece (wide X/Y, thin orthogonal)
    add_cylinder_segment(b_bm, b_zl, p_flat0, p_flat1, 0.0028, 0.0028, segs=20, zone=0.0, scale_xy=(1.35, 0.55))

    # Mouthpiece lip bead & cap
    p_lip = p_flat1 + b_dir * 0.003
    add_cylinder_segment(b_bm, b_zl, p_flat1, p_lip, 0.0030, 0.0025, segs=20, zone=0.0, scale_xy=(1.38, 0.58))
    ref = Vector((0.0, 1.0, 0.0))
    bu = b_dir.cross(ref).normalized()
    bv = b_dir.cross(bu).normalized()
    lip_ring = [
        b_bm.verts.new(p_lip + (bu * (math.cos(2.0 * math.pi * s / 20) * 1.38) + bv * (math.sin(2.0 * math.pi * s / 20) * 0.58)) * 0.0025)
        for s in range(20)
    ]
    c_mouth = b_bm.verts.new(p_lip)
    for s in range(20):
        f = b_bm.faces.new([c_mouth, lip_ring[s], lip_ring[(s + 1) % 20]])
        f[b_zl] = 1.0

    # Ornate virola collar: lower beaded ring, fluted barrel, upper beaded ring
    virola_slices = [
        (0.0315, 0.0030, 0.5),
        (0.0330, 0.0046, 0.0),
        (0.0350, 0.0040, 0.5),
        (0.0385, 0.0056, 0.0),
        (0.0440, 0.0056, 0.0),
        (0.0475, 0.0040, 0.5),
        (0.0495, 0.0046, 0.0),
        (0.0510, 0.0030, 0.5),
    ]
    v_rings: list[list[bmesh.types.BMVert]] = []
    for dist, rad, _ in virola_slices:
        center_p = p_start + b_dir * dist
        ring = []
        for s in range(24):
            a = 2.0 * math.pi * s / 24
            ring.append(b_bm.verts.new(center_p + (bu * math.cos(a) + bv * math.sin(a)) * rad))
        v_rings.append(ring)
    for i in range(len(virola_slices) - 1):
        zval = virola_slices[i][2]
        for s in range(24):
            s1 = (s + 1) % 24
            f = b_bm.faces.new([v_rings[i][s], v_rings[i][s1], v_rings[i + 1][s1], v_rings[i + 1][s]])
            f[b_zl] = zval

    # Two symmetric raised oval medallions on opposite sides of the virola barrel
    p_med_center = p_start + b_dir * 0.0412
    for side_sign in (-1.0, 1.0):
        med_dir = bv * side_sign
        med_base = p_med_center + med_dir * 0.0052
        med_tip = p_med_center + med_dir * 0.0068
        # Outer bezel & raised oval crest
        add_cylinder_segment(
            b_bm, b_zl, med_base, med_tip, 0.0048, 0.0038, segs=18, zone=0.5, scale_xy=(0.82, 1.18),
        )
        # Cap oval crest
        m_cap = b_bm.verts.new(med_tip + med_dir * 0.0004)
        mu = med_dir.cross(b_dir).normalized()
        mv = b_dir
        m_ring = [
            b_bm.verts.new(med_tip + (mu * math.cos(2.0 * math.pi * s / 18) * 0.82 + mv * math.sin(2.0 * math.pi * s / 18) * 1.18) * 0.0038)
            for s in range(18)
        ]
        for s in range(18):
            s1 = (s + 1) % 18
            f = b_bm.faces.new([m_cap, m_ring[s], m_ring[s1]] if side_sign > 0 else [m_cap, m_ring[s1], m_ring[s]])
            f[b_zl] = 0.0

    # Transform entire bombilla into mate world coordinates
    for v in b_bm.verts:
        v.co = xf @ v.co
    bmesh.ops.recalc_face_normals(b_bm, faces=b_bm.faces)
    write_vertex_colors(b_bm, b_zl, set())
    mate_bombilla_obj = create_object_from_bmesh("MateBombilla", b_bm, smooth=True)

    return [mate_metal_obj, mate_calabaza_obj, mate_yerba_obj, mate_bombilla_obj]


def smart_uv_and_remap(obj: bpy.types.Object, u0: float, u1: float, v0: float, v1: float) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.015)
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
    scene.world.light_settings.distance = 0.18

    ao_img = bpy.data.images.new("MateSetAO", width=AO_SIZE, height=AO_SIZE, alpha=False)
    ao_img.colorspace_settings.name = "Non-Color"

    mat = bpy.data.materials.new("BakeMat")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    tex_node = nodes.new("ShaderNodeTexImage")
    tex_node.image = ao_img
    tex_node.select = True
    nodes.active = tex_node

    scene.render.bake.margin = 4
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
    py = Path("/home/marcos/lab/comfyui/.venv/bin/python")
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
            f"{obj.name:14s}: {len(mesh.vertices):5d} verts, {tris:5d} tris, "
            f"Godot X=[{min(xs):.3f}, {max(xs):.3f}], "
            f"Y=[{min(zs):.3f}, {max(zs):.3f}], "
            f"Z=[{-max(ys):.3f}, {-min(ys):.3f}]"
        )


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    BLEND_PATH.parent.mkdir(parents=True, exist_ok=True)

    reset_scene()

    # Measure normalized 3D shape landmarks from TRELLIS.2-4B reconstructions
    termo_ai = extract_trellis_profile(TERMO_AI_GLB, "Termo")
    mate_ai = extract_trellis_profile(MATE_AI_GLB, "Mate")
    _ = termo_ai

    termo_objs = build_thermos_parts()
    mate_objs = build_mate_parts(mate_ai)

    # Smart-UV pack AO targets into non-overlapping atlas tiles (leave TermoScreen 0..1 UVs intact)
    ao_targets = termo_objs[:3] + mate_objs
    atlas_rects = [
        (0.005, 0.325, 0.505, 0.995),  # TermoBody
        (0.335, 0.495, 0.505, 0.745),  # TermoHandle
        (0.335, 0.495, 0.755, 0.995),  # TermoSteel
        (0.505, 0.825, 0.505, 0.995),  # MateMetal
        (0.835, 0.995, 0.505, 0.995),  # MateCalabaza
        (0.005, 0.495, 0.005, 0.495),  # MateYerba
        (0.505, 0.995, 0.005, 0.495),  # MateBombilla
    ]
    for obj, rect in zip(ao_targets, atlas_rects):
        smart_uv_and_remap(obj, *rect)

    termo_screen = termo_objs[3]
    termo_screen.hide_render = True
    bake_shared_ao(ao_targets)
    termo_screen.hide_render = False
    convert_ao_to_webp()

    all_objs = termo_objs + mate_objs
    verify_and_log(all_objs)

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
