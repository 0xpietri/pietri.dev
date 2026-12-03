"""Build volumetric 3D curved intersecting foliage card meshes (PlantCardCluster and
PlantCardTrail) with smooth dome vertex normals in Blender 5.3 and export
studio/assets/hydroponics/hydroponics_cards.glb.

Run headless:
    /home/marcos/.local/bin/blender --background --python scripts/studio/build_hydroponics_cards.py
"""

from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Vector


REPO_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "studio" / "assets" / "hydroponics"
GLB_PATH = OUT_DIR / "hydroponics_cards.glb"
BLEND_PATH = Path("/mnt/ai-models/outputs/clean/hydroponics_cards.blend")


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def g2b(lx: float, ly: float, lz: float) -> Vector:
    """Convert Godot local coords (x, y, z) -> Blender (x, -z, y) for export_yup=True."""
    return Vector((lx, -lz, ly))


def add_curved_card(
    bm: bmesh.types.BMesh,
    uv_layer: bmesh.types.BMLayerItem,
    width: float,
    y_bot: float,
    y_top: float,
    yaw_deg: float,
    z_offset: float,
    arch_z: float,
    forward_flare_bot: float = 0.0,
    cols: int = 4,
    rows: int = 3,
) -> None:
    """Create a curved subdivided card with [0,1] UVs (v=0 bottom, v=1 top in Blender)."""
    yaw = math.radians(yaw_deg)
    cy, sy = math.cos(yaw), math.sin(yaw)

    grid: list[list[tuple[bmesh.types.BMVert, float, float]]] = []
    for r in range(rows + 1):
        tv = r / rows  # 0 at bottom, 1 at top
        ly = y_bot + (y_top - y_bot) * tv
        row = []
        for c in range(cols + 1):
            tu = c / cols  # 0 left, 1 right
            lx_local = (tu - 0.5) * width
            # Gentle convex belly + optional bottom drape forward over trough lip.
            belly = arch_z * math.sin(math.pi * tu) * (0.35 + 0.65 * math.sin(math.pi * tv))
            flare = forward_flare_bot * ((1.0 - tv) ** 1.6)
            lz_local = belly + flare
            # Rotate around local Y, then translate by z_offset.
            wx = lx_local * cy + lz_local * sy
            wz = -lx_local * sy + lz_local * cy + z_offset
            v = bm.verts.new(g2b(wx, ly, wz))
            row.append((v, tu, tv))
        grid.append(row)

    for r in range(rows):
        for c in range(cols):
            v00, u00, w00 = grid[r][c]
            v10, u10, w10 = grid[r][c + 1]
            v11, u11, w11 = grid[r + 1][c + 1]
            v01, u01, w01 = grid[r + 1][c]
            f = bm.faces.new([v00, v10, v11, v01])
            for loop, (u, v) in zip(f.loops, ((u00, w00), (u10, w10), (u11, w11), (u01, w01))):
                loop[uv_layer].uv = (u, v)


def build_card_cluster(name: str, trail: bool = False) -> bpy.types.Object:
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 1. Front primary card (slightly arched forward toward viewer)
    if trail:
        add_curved_card(
            bm, uv_layer,
            width=0.24, y_bot=-0.032, y_top=0.195,
            yaw_deg=0.0, z_offset=0.014, arch_z=0.026,
            forward_flare_bot=0.026,
        )
    else:
        add_curved_card(
            bm, uv_layer,
            width=0.24, y_bot=0.0, y_top=0.200,
            yaw_deg=0.0, z_offset=0.010, arch_z=0.026,
        )

    # 2. Left & right intersecting cross-cards (+/-50 deg) for true 3D side-angle volume
    add_curved_card(
        bm, uv_layer,
        width=0.21, y_bot=0.0, y_top=0.192,
        yaw_deg=50.0, z_offset=-0.014, arch_z=0.020,
    )
    add_curved_card(
        bm, uv_layer,
        width=0.21, y_bot=0.0, y_top=0.192,
        yaw_deg=-50.0, z_offset=-0.014, arch_z=0.020,
    )

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    # Smooth Ghibli/BotW dome normals pointing radially outward & upward from (0, -0.02, 0.05) in Godot.
    dome_center = g2b(0.0, 0.04, -0.02)
    smooth_norms = []
    for v in mesh.vertices:
        n = (v.co - dome_center)
        n.z += 0.08  # bias upward in Blender Z (Godot +Y) so grow lights catch the crown cleanly
        if n.length < 1e-5:
            n = Vector((0.0, 0.0, 1.0))
        smooth_norms.append(n.normalized())
    mesh.normals_split_custom_set_from_vertices(smooth_norms)

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    BLEND_PATH.parent.mkdir(parents=True, exist_ok=True)

    reset_scene()
    c_std = build_card_cluster("PlantCardCluster", trail=False)
    c_trail = build_card_cluster("PlantCardTrail", trail=True)

    for obj in (c_std, c_trail):
        mesh = obj.data
        assert len(mesh.uv_layers) >= 1, f"Missing UVs on {obj.name}"
        xs = [v.co.x for v in mesh.vertices]
        ys = [v.co.y for v in mesh.vertices]
        zs = [v.co.z for v in mesh.vertices]
        tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
        print(
            f"{obj.name:18s}: {len(mesh.vertices):3d} verts, {tris:3d} tris, "
            f"Godot X=[{min(xs):.3f}, {max(xs):.3f}], "
            f"Y=[{min(zs):.3f}, {max(zs):.3f}], "
            f"Z=[{-max(ys):.3f}, {-min(ys):.3f}]"
        )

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
    )
    print(f"Saved {BLEND_PATH} and {GLB_PATH}")


if __name__ == "__main__":
    main()
