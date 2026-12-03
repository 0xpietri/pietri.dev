"""Fetch 7 Poly Haven CC0 botanical glTF assets, convert diffuse/normal maps to WebP,
clean/normalize/decimate each species in Blender 5.3, and export hydroponics_plants.glb.

Run headless:
    /home/marcos/.local/bin/blender --background --python scripts/studio/build_hydroponics_plants.py

Outputs:
    studio/assets/hydroponics/hydroponics_plants.glb
    studio/assets/hydroponics/plants/<key>_{diff,nor}.webp
    /mnt/ai-models/outputs/clean/hydroponics_plants.blend
"""

from __future__ import annotations

import json
import math
import subprocess
import urllib.request
from pathlib import Path

import bpy
from mathutils import Euler, Vector


REPO_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "studio" / "assets" / "hydroponics"
PLANTS_TEX_DIR = OUT_DIR / "plants"
GLB_PATH = OUT_DIR / "hydroponics_plants.glb"
BLEND_PATH = Path("/mnt/ai-models/outputs/clean/hydroponics_plants.blend")
RAW_CACHE_DIR = Path("/mnt/ai-models/outputs/raw/polyhaven")
PILLOW_PY = Path("/home/marcos/lab/comfyui/.venv/bin/python")
UA = {"User-Agent": "pietri-dev-studio/1.0 (https://pietri.dev)"}

# (polyhaven_id, export_mesh_name, tex_key, diff_rel, nor_rel, target_tris, cluster_count)
SPECIES_SPECS = [
    (
        "fern_02",
        "PlantFern",
        "fern",
        "textures/fern_02_diff_1k.jpg",
        "textures/fern_02_nor_gl_1k.jpg",
        4200,
        2,
    ),
    (
        "shrub_sorrel_01",
        "PlantSorrel",
        "sorrel",
        "textures/shrub_sorrel_01_diff_1k.jpg",
        "textures/shrub_sorrel_01_nor_gl_1k.jpg",
        4200,
        3,
    ),
    (
        "calathea_orbifolia_01",
        "PlantCalathea",
        "calathea",
        "textures/calathea_orbifolia_01_diff_1k.jpg",
        "textures/calathea_orbifolia_01_nor_gl_1k.jpg",
        4200,
        2,
    ),
    (
        "shrub_02",
        "PlantRedShrub",
        "red_shrub",
        "textures/shrub_02_diff_1k.jpg",
        "textures/shrub_02_nor_gl_1k.jpg",
        4500,
        2,
    ),
    (
        "shrub_03",
        "PlantAiryShrub",
        "airy_shrub",
        "textures/shrub_03_diff_1k.jpg",
        "textures/shrub_03_nor_gl_1k.jpg",
        4200,
        2,
    ),
    (
        "nettle_plant",
        "PlantNettle",
        "nettle",
        "textures/nettle_plant_diff_1k.jpg",
        "textures/nettle_plant_nor_gl_1k.jpg",
        4500,
        2,
    ),
    (
        "potted_plant_02",
        "PlantAlocasia",
        "alocasia",
        "textures/potted_plant_02_leaves_diff_1k.jpg",
        "textures/potted_plant_02_leaves_nor_gl_1k.jpg",
        4500,
        1,
    ),
]


def fetch_bytes(url: str) -> bytes:
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=60) as resp:
        return resp.read()


def ensure_polyhaven_bundle(asset_id: str) -> Path:
    """Download and cache a Poly Haven 1k glTF bundle if not already cached."""
    asset_dir = RAW_CACHE_DIR / asset_id
    files_meta = json.loads(fetch_bytes(f"https://api.polyhaven.com/files/{asset_id}").decode("utf-8"))
    gltf_entry = files_meta["gltf"]["1k"]["gltf"]
    gltf_url = gltf_entry["url"]
    gltf_name = Path(gltf_url).name
    gltf_path = asset_dir / gltf_name
    asset_dir.mkdir(parents=True, exist_ok=True)

    if not gltf_path.is_file():
        print(f"Downloading {gltf_url} -> {gltf_path}")
        gltf_path.write_bytes(fetch_bytes(gltf_url))

    for rel_path, info in gltf_entry.get("include", {}).items():
        dst = asset_dir / rel_path
        if not dst.is_file():
            dst.parent.mkdir(parents=True, exist_ok=True)
            print(f"Downloading {info['url']} -> {dst}")
            dst.write_bytes(fetch_bytes(info["url"]))

    return gltf_path


def convert_textures_to_webp(asset_dir: Path, tex_key: str, diff_rel: str, nor_rel: str) -> None:
    """Resize/convert Poly Haven diffuse and OpenGL normal maps to 512x512 WebP."""
    PLANTS_TEX_DIR.mkdir(parents=True, exist_ok=True)
    diff_src = asset_dir / diff_rel
    nor_src = asset_dir / nor_rel
    diff_dst = PLANTS_TEX_DIR / f"{tex_key}_diff.webp"
    nor_dst = PLANTS_TEX_DIR / f"{tex_key}_nor.webp"
    assert diff_src.is_file(), f"Missing {diff_src}"
    assert nor_src.is_file(), f"Missing {nor_src}"

    script = (
        "from PIL import Image; "
        f"d = Image.open('{diff_src}').convert('RGB').resize((512, 512), Image.Resampling.LANCZOS); "
        f"d.save('{diff_dst}', 'WEBP', quality=88, method=6); "
        f"n = Image.open('{nor_src}').convert('RGB').resize((512, 512), Image.Resampling.LANCZOS); "
        f"n.save('{nor_dst}', 'WEBP', quality=88, method=6)"
    )
    subprocess.run([str(PILLOW_PY), "-c", script], check=True)


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def world_aabb(obj: bpy.types.Object) -> tuple[Vector, Vector]:
    mat = obj.matrix_world
    pts = [mat @ v.co for v in obj.data.vertices]
    mins = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    maxs = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return mins, maxs


def is_pot_or_soil_material(mat: bpy.types.Material | None) -> bool:
    if mat is None:
        return False
    mname = mat.name.lower()
    if "leaves" in mname or "leaf" in mname:
        return False
    if any(tok in mname for tok in ("_pot", "_soil", "_dirt", "clay", "terracotta", "ceramic")):
        return True
    if mat.use_nodes and mat.node_tree:
        for node in mat.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image is not None:
                iname = node.image.name.lower() + " " + node.image.filepath.lower()
                if "leaves" in iname or "leaf" in iname:
                    return False
                if any(tok in iname for tok in ("_pot", "_soil", "_dirt", "clay")):
                    return True
    return False


def strip_pot_and_soil(objs: list[bpy.types.Object]) -> list[bpy.types.Object]:
    """Remove pot and soil meshes or material slots from potted_plant_02."""
    kept: list[bpy.types.Object] = []
    for obj in objs:
        oname = obj.name.lower()
        if ("leaves" not in oname and "leaf" not in oname) and any(
            tok in oname for tok in ("_pot", "_soil", "_dirt", "clay")
        ):
            bpy.data.objects.remove(obj, do_unlink=True)
            continue

        # Check material slots inside the mesh in case pot & leaves share an object.
        bad_slots = {
            idx for idx, slot in enumerate(obj.material_slots)
            if is_pot_or_soil_material(slot.material)
        }
        if bad_slots:
            if len(bad_slots) == len(obj.material_slots):
                bpy.data.objects.remove(obj, do_unlink=True)
                continue
            bpy.ops.object.select_all(action="DESELECT")
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="DESELECT")
            for slot_idx in bad_slots:
                obj.active_material_index = slot_idx
                bpy.ops.object.material_slot_select()
            bpy.ops.mesh.delete(type="FACE")
            bpy.ops.object.mode_set(mode="OBJECT")

        if len(obj.data.polygons) > 0:
            kept.append(obj)
        else:
            bpy.data.objects.remove(obj, do_unlink=True)
    return kept


def process_species(
    asset_id: str,
    export_name: str,
    tex_key: str,
    diff_rel: str,
    nor_rel: str,
    target_tris: int,
    cluster_count: int,
) -> Path:
    """Import a Poly Haven glTF in an isolated scene, clean, cluster, decimate, normalize, and save temp .blend."""
    gltf_path = ensure_polyhaven_bundle(asset_id)
    convert_textures_to_webp(gltf_path.parent, tex_key, diff_rel, nor_rel)

    reset_scene()
    bpy.ops.import_scene.gltf(filepath=str(gltf_path))

    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    assert mesh_objs, f"No mesh objects imported for {asset_id}"

    # Clear parenting while keeping world transforms, then drop empties
    for o in mesh_objs:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)

    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    if asset_id == "potted_plant_02":
        mesh_objs = strip_pot_and_soil(mesh_objs)
        print(f"  {asset_id}: kept objects after pot/soil removal: {[o.name for o in mesh_objs]}")
        assert mesh_objs, "All objects stripped from potted_plant_02!"
    else:
        # Sort multi-variant objects by polygon count descending and pick up to cluster_count fullest variants
        mesh_objs.sort(key=lambda o: len(o.data.polygons), reverse=True)
        chosen = mesh_objs[:cluster_count]
        for o in mesh_objs:
            if o not in chosen:
                bpy.data.objects.remove(o, do_unlink=True)
        mesh_objs = chosen
        print(f"  {asset_id}: selected {len(mesh_objs)} variants: {[o.name for o in mesh_objs]}")

    # Center each variant individually at (0, 0, min_z=0) and tuck together with slight yaw offsets
    for idx, o in enumerate(mesh_objs):
        mins, maxs = world_aabb(o)
        cx = 0.5 * (mins.x + maxs.x)
        cy = 0.5 * (mins.y + maxs.y)
        dx = 0.0 if idx == 0 else math.cos(idx * 2.1) * 0.025
        dy = 0.0 if idx == 0 else math.sin(idx * 2.1) * 0.025
        yaw = idx * (2.0 * math.pi / max(len(mesh_objs), 1)) + 0.35 * idx
        rot = Euler((0.0, 0.0, yaw), "XYZ").to_matrix()
        for v in o.data.vertices:
            p = Vector((v.co.x - cx, v.co.y - cy, v.co.z - mins.z))
            p = rot @ p
            v.co = Vector((p.x + dx, p.y + dy, p.z))

    # Join selected variants into one mesh
    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    if len(mesh_objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = export_name
    obj.data.name = export_name

    # Gentle decimation if needed
    cur_tris = sum(max(0, len(p.vertices) - 2) for p in obj.data.polygons)
    if cur_tris > target_tris:
        ratio = max(0.05, min(1.0, float(target_tris) / float(cur_tris)))
        mod = obj.modifiers.new(name="Decimate", type="DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = ratio
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)

    # Normalize canonical template envelope: centered at X/Y=0, min_Z=0, height ~0.20 m, max XY radius <= 0.145 m
    mins, maxs = world_aabb(obj)
    cx = 0.5 * (mins.x + maxs.x)
    cy = 0.5 * (mins.y + maxs.y)
    h = max(maxs.z - mins.z, 1e-4)
    half_x = max(0.5 * (maxs.x - mins.x), 1e-4)
    half_y = max(0.5 * (maxs.y - mins.y), 1e-4)
    scale = 0.20 / h
    max_half = max(half_x, half_y)
    if max_half * scale > 0.145:
        scale = 0.145 / max_half
    for v in obj.data.vertices:
        v.co = Vector(((v.co.x - cx) * scale, (v.co.y - cy) * scale, (v.co.z - mins.z) * scale))

    obj.data.materials.clear()
    assert len(obj.data.uv_layers) >= 1, f"{export_name} lost UV layer!"

    tmp_blend = Path(f"/tmp/ph_{export_name}.blend")
    bpy.ops.wm.save_as_mainfile(filepath=str(tmp_blend))
    return tmp_blend


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    BLEND_PATH.parent.mkdir(parents=True, exist_ok=True)

    species_blends: list[tuple[str, Path]] = []
    for spec in SPECIES_SPECS:
        species_blends.append((spec[1], process_species(*spec)))

    # Assemble all 7 normalized species into one clean scene & export GLB
    reset_scene()
    objs: list[bpy.types.Object] = []
    for export_name, bpath in species_blends:
        with bpy.data.libraries.load(str(bpath), link=False) as (data_from, data_to):
            data_to.objects = [export_name]
        for o in data_to.objects:
            bpy.context.collection.objects.link(o)
            objs.append(o)
        bpath.unlink(missing_ok=True)

    for obj in objs:
        mesh = obj.data
        assert len(mesh.uv_layers) >= 1, f"Missing UVs on {obj.name}"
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
