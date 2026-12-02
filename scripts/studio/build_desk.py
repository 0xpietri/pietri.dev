"""Build the studio desk mesh in Blender 5.3, bake Cycles AO, and export desk.glb.

Run headless:
    /home/marcos/.local/bin/blender --background --python scripts/studio/build_desk.py

Outputs:
    studio/assets/desk/desk.glb
    studio/assets/desk/desk_ao.webp
    /mnt/ai-models/outputs/clean/desk.blend
"""

from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector


REPO_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "studio" / "assets" / "desk"
GLB_PATH = OUT_DIR / "desk.glb"
AO_PNG_TMP = Path("/tmp/desk_ao_bake.png")
AO_WEBP_PATH = OUT_DIR / "desk_ao.webp"
BLEND_PATH = Path("/mnt/ai-models/outputs/clean/desk.blend")

BEVEL_WIDTH = 0.005
SMALL_BEVEL_WIDTH = 0.0022
AO_SIZE = 1024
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
        (0, 1, 5, 4),  # -Y front
        (2, 3, 7, 6),  # +Y back
        (0, 4, 7, 3),  # -X left
        (1, 2, 6, 5),  # +X right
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

    # Local orthogonal axes lying on the face plane.
    e0 = (pts[1] - pts[0]).normalized()
    e1 = face.normal.cross(e0).normalized()

    half_u = max(abs((p - center).dot(e0)) for p in pts)
    half_v = max(abs((p - center).dot(e1)) for p in pts)
    in_u = max(half_u - margin_u, 0.01)
    in_v = max(half_v - margin_v, 0.01)

    inner_verts = []
    for p in pts:
        rel = p - center
        su = 1.0 if rel.dot(e0) >= 0.0 else -1.0
        sv = 1.0 if rel.dot(e1) >= 0.0 else -1.0
        co = center + e0 * (su * in_u) + e1 * (sv * in_v) - face_normal * depth
        inner_verts.append(bm.verts.new(co))

    # Build rim (outer->rim step at same plane) then side reveal to inner_verts.
    rim_verts = []
    for p in pts:
        rel = p - center
        su = 1.0 if rel.dot(e0) >= 0.0 else -1.0
        sv = 1.0 if rel.dot(e1) >= 0.0 else -1.0
        co = center + e0 * (su * in_u) + e1 * (sv * in_v)
        rim_verts.append(bm.verts.new(co))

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


def append_bmesh(dst: bmesh.types.BMesh, src: bmesh.types.BMesh) -> None:
    src_col = src.loops.layers.float_color["Col"]
    dst_col = dst.loops.layers.float_color.get("Col")
    if dst_col is None:
        dst_col = dst.loops.layers.float_color.new("Col")

    vert_map = {}
    for v in src.verts:
        vert_map[v] = dst.verts.new(v.co)
    for f in src.faces:
        nf = dst.faces.new([vert_map[l.vert] for l in f.loops])
        for dl, sl in zip(nf.loops, f.loops):
            dl[dst_col] = sl[src_col]


def build_desk_bmesh() -> bmesh.types.BMesh:
    parts: list[tuple[bmesh.types.BMesh, bmesh.types.BMLayerItem, float]] = []

    # 1. Desktop slab: 1.85 m x 0.78 m x 0.048 m, flush at back (+Y), 1.5 cm overhang front/sides.
    desktop, dz = make_box_bm(-0.925, 0.925, -0.390, 0.390, 0.712, 0.760, zone=0.0)
    parts.append((desktop, dz, BEVEL_WIDTH))

    # 2. Left drawer pedestal carcase (48 cm wide, clean left outer side with subtle recessed panel).
    pedestal, pz = make_box_bm(-0.910, -0.430, -0.375, 0.375, 0.028, 0.712, zone=0.0)
    recess_axis_face(pedestal, pz, Vector((0.0, -1.0, 0.0)), 0.030, 0.030, 0.045, recess_zone=1.0)
    recess_axis_face(pedestal, pz, Vector((-1.0, 0.0, 0.0)), 0.050, 0.050, 0.005, recess_zone=0.5)
    parts.append((pedestal, pz, BEVEL_WIDTH))

    # Pedestal toe-kick plinth.
    ped_plinth, ppz = make_box_bm(-0.892, -0.448, -0.355, 0.360, 0.000, 0.028, zone=1.0)
    parts.append((ped_plinth, ppz, 0.003))

    # 3. Three drawers stacked inside the left pedestal front bay.
    drawer_z_ranges = [
        (0.068, 0.260),
        (0.272, 0.464),
        (0.476, 0.668),
    ]
    for z0, z1 in drawer_z_ranges:
        drw, drwz = make_box_bm(-0.870, -0.470, -0.383, -0.334, z0, z1, zone=0.0)
        recess_axis_face(drw, drwz, Vector((0.0, -1.0, 0.0)), 0.024, 0.024, 0.006, recess_zone=0.5)
        parts.append((drw, drwz, 0.004))

        # Discreet dark horizontal pull handle in the upper third of the drawer face.
        z_mid = z1 - 0.052
        plate, plz = make_box_bm(-0.745, -0.595, -0.383, -0.375, z_mid - 0.014, z_mid + 0.014, zone=1.0)
        parts.append((plate, plz, SMALL_BEVEL_WIDTH))

        bar, barz = make_box_bm(-0.732, -0.608, -0.398, -0.382, z_mid - 0.006, z_mid + 0.006, zone=1.0)
        parts.append((bar, barz, SMALL_BEVEL_WIDTH))

    # 4. Right support leg panel (6 cm thick) with subtle outer recessed panel.
    rleg, rlz = make_box_bm(0.850, 0.910, -0.375, 0.375, 0.028, 0.712, zone=0.0)
    recess_axis_face(rleg, rlz, Vector((1.0, 0.0, 0.0)), 0.050, 0.050, 0.005, recess_zone=0.5)
    parts.append((rleg, rlz, BEVEL_WIDTH))

    rleg_plinth, rlpz = make_box_bm(0.858, 0.902, -0.355, 0.360, 0.000, 0.028, zone=1.0)
    parts.append((rleg_plinth, rlpz, 0.003))

    # 5. Back modesty panel and under-desk structural stiffener apron (1 mm clearance so no coplanar overlap).
    modesty, mz = make_box_bm(-0.429, 0.849, 0.340, 0.374, 0.140, 0.711, zone=0.5)
    parts.append((modesty, mz, BEVEL_WIDTH))

    apron, az = make_box_bm(-0.429, 0.849, -0.250, -0.220, 0.668, 0.711, zone=1.0)
    parts.append((apron, az, 0.003))

    merged = bmesh.new()
    merged.loops.layers.float_color.new("Col")
    for bm, zl, bw in parts:
        bevel_and_bake_vertex_colors(bm, zl, bw)
        append_bmesh(merged, bm)
        bm.free()

    return merged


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
    scene.world.light_settings.distance = 0.45

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    # Smart UV Project for clean non-overlapping AO atlas.
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.008)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Temporary material with AO image node for Cycles baking.
    ao_img = bpy.data.images.new("DeskAO", width=AO_SIZE, height=AO_SIZE, alpha=False)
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

    # Clean up temporary bake material so exported GLB uses Godot's shader override cleanly.
    obj.data.materials.clear()
    bpy.data.materials.remove(mat)


def convert_ao_to_webp() -> None:
    """Convert baked AO PNG to compact WebP using ComfyUI venv's Pillow (or Blender fallback)."""
    import subprocess

    py = Path("/home/marcos/lab/comfyui/.venv/bin/python")
    if py.is_file():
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
    else:
        raise RuntimeError(f"Pillow python not found at {py}")


def verify_and_log(mesh: bpy.types.Mesh) -> None:
    col_attr = mesh.color_attributes.get("Col")
    assert col_attr is not None, "Missing Col vertex color attribute"
    assert len(mesh.uv_layers) >= 1, "Missing UV layer"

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
        f"Desk mesh: {len(mesh.vertices)} verts, {tris} tris, "
        f"crease corners {crease_hits}/{total_corners} ({100.0 * crease_hits / total_corners:.1f}%)"
    )
    print(
        "Godot bounds: "
        f"X=[{min(xs):.3f}, {max(xs):.3f}], "
        f"Y=[{min(zs):.3f}, {max(zs):.3f}], "
        f"Z=[{-max(ys):.3f}, {-min(ys):.3f}]"
    )


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    BLEND_PATH.parent.mkdir(parents=True, exist_ok=True)

    reset_scene()
    bm = build_desk_bmesh()

    mesh = bpy.data.meshes.new("DeskMesh")
    bm.to_mesh(mesh)
    bm.free()

    # Ensure Col is the active color attribute for glTF export.
    col_attr = mesh.color_attributes["Col"]
    mesh.color_attributes.active_color = col_attr
    mesh.color_attributes.render_color_index = mesh.color_attributes.find("Col")

    obj = bpy.data.objects.new("DeskMesh", mesh)
    bpy.context.collection.objects.link(obj)

    unwrap_and_bake_ao(obj)
    convert_ao_to_webp()
    verify_and_log(mesh)

    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_PATH))
    bpy.ops.export_scene.gltf(
        filepath=str(GLB_PATH),
        export_format="GLB",
        use_selection=True,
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
