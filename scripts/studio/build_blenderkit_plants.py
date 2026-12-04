"""Fetch marcos's four BlenderKit plants (free, Royalty Free licence), crop, thin and scale them
for the studio, and export one light .glb per plant into studio/assets/blenderkit/.

Run headless:
    /home/marcos/.local/bin/blender --background --factory-startup --disable-autoexec \
        --python scripts/studio/build_blenderkit_plants.py [plant ...]

Outputs (NOT committed: studio/assets/blenderkit/ is git-ignored, see the README there):
    studio/assets/blenderkit/{hydrangea,hanging_ivy,climbing_roses,olive_tree}.glb
    /mnt/ai-models/outputs/raw/blenderkit/<asset>_<kind>.{glb,blend}   (original downloads, cache)

Why not committed: BlenderKit's Royalty Free licence allows using the models inside our work
but not handing them out in a directly extractable form, and this repository is public.
So the files stay on marcos's disk; this script rebuilds them from the BlenderKit API.

Axes: everything is built in Blender's Z-up metres and exported with export_yup=True, so the
plants' front (Blender -Y, the side that faced away from the wall in BlenderKit) becomes Godot +Z.
Origins:
    hanging plants (ivy, roses): top-back-centre, so they hang from a shelf's front edge;
    ivy_wall: bottom-back-centre, so it stands against the shelf's backing;
    hydrangea, olive tree: bottom-centre, so they stand on whatever they're placed on.
"""

from __future__ import annotations

import json
import random
import urllib.request
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector


REPO_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "studio" / "assets" / "blenderkit"
RAW_CACHE_DIR = Path("/mnt/ai-models/outputs/raw/blenderkit")
UA = {"User-Agent": "pietri-dev-studio/1.0 (https://pietri.dev)"}
API = "https://www.blenderkit.com/api/v1/search/?query=asset_base_id:{id}+asset_type:model"
# A scene uuid is required by the download endpoint; any fixed value works for free assets.
SCENE_UUID = "00000000-0000-0000-0000-000000000000"

# id: BlenderKit asset_base_id; source: which BlenderKit file to use (the "gltf_godot" bakes of
# the hydrangea and the olive are broken, near-black, so those two come from their .blend);
# objects/mesh: which meshes to keep; crop: (xmin,xmax,ymin,ymax,zmin,zmax) in the source's
# metres; height: final height; keep_islands: share of loose parts (leaf cards) kept;
# collapse: decimate ratio; tex: max texture size; origin: see the module docstring.
PLANTS = {
    # Small yellow hydrangea bush standing in the shelf trough.
    "hydrangea": dict(
        id="0a565b11-2f7a-4925-939d-1a9048824fae",
        source="blend",
        objects=["hydrangea yellow"],
        mesh=None,
        crop=None,
        height=0.24,
        keep_islands=0.12,
        thin_materials=("flower",),
        collapse=0.2,
        colors={"flower light yellow 2": "#efe6a6", "flower light yellow": "#e6dc8e",
                "stem": "#3f6a2a"},
        tex=1024,
        origin="bottom",
    ),
    # Only the hanging cascade (2nd mesh) of the wall panel: a 0.9 m wide slice of its top 0.8 m,
    # short enough to drape over the shelf lip and stop above the pink wall bar (y = 2.485).
    "hanging_ivy": dict(
        id="54987938-400a-4229-bc85-77cc2acfbccf",
        source="gltf",
        mesh=1,
        crop=(-0.45, 0.45, -9.0, 9.0, 2.50, 9.0),
        height=0.26,
        keep_islands=0.45,
        collapse=0.45,
        tex=1024,
        origin="top_back",
    ),
    # Dense leaf wall: a 1.4 m wide slice of the panel's lower, upright bush (1st mesh), scaled
    # to fill the top shelf from the trough deck up to the canopy soffit.
    "ivy_wall": dict(
        id="54987938-400a-4229-bc85-77cc2acfbccf",
        source="gltf",
        mesh=0,
        crop=(-0.7, 0.7, -9.0, 9.0, 0.05, 1.2),
        height=0.36,
        keep_islands=0.7,
        collapse=0.3,
        tex=1024,
        origin="bottom_back",
    ),
    # A 0.9 m wide slice of the yellow climbing roses, top 0.75 m of the drape.
    "climbing_roses": dict(
        id="3b52534c-47ac-4e41-aeb7-41897c94bc6f",
        source="gltf_godot",
        mesh=None,
        crop=(-0.55, 0.35, -9.0, 9.0, 1.72, 9.0),
        height=0.27,
        keep_islands=0.5,
        collapse=0.15,
        tex=1024,
        origin="top_back",
    ),
    # --- Planter look (2026-12-04, after marcos's reference: broad-leaf plants in a planter) ---
    # Pothos mound without its terracotta pot, to sit in the shelf's planter.
    "pothos_bush": dict(
        id="05eab442-5217-4cb3-af52-8cb8f82ad4c2",
        source="gltf_godot",
        mesh=None,
        keep_meshes=("Houseplant",),
        crop=None,
        height=0.24,
        keep_islands=1.0,
        collapse=0.6,
        tex=1024,
        origin="bottom",
    ),
    # Golden pothos (broad trailing leaves), without its bowl, stand and compost.
    "golden_pothos": dict(
        id="0e2784bc-8213-4cf9-882b-bbb75bd7ae14",
        source="gltf_godot",
        mesh=None,
        drop_materials=("Wood Rough", "orange bowl", "compost"),
        crop=None,
        height=0.26,
        keep_islands=1.0,
        collapse=1.0,
        tex=1024,
        origin="bottom",
    ),
    # Long trailing ivy from the hanging basket, without basket and wire: the vines below its rim.
    "trailing_vine": dict(
        id="d487f617-ac53-4689-b65d-b78bc02daca3",
        # The bakes are broken (black): use the .blend, whose leaves scatter by geometry nodes.
        source="blend",
        objects=["plant.000"],
        mesh=None,
        drop_materials=("pot", "dirt", "metal"),
        crop=(-9.0, 9.0, -9.0, 9.0, -9.0, -0.50),
        height=0.62,
        keep_islands=1.0,
        collapse=1.0,
        tex=1024,
        origin="top_center",
    ),
    # Potted olive tree (already light: ~90k faces) for the floor by the fridge.
    "olive_tree": dict(
        id="c6fe876b-4d09-4c10-9f03-4f004d0e1e7d",
        source="blend",
        objects=["olive_plant_002", "pot_cylinder_106", "soil_001_mesh.002"],
        # The pot's terrazzo is procedural (lost in glTF): keep its stone grey as a flat colour.
        colors={"stone_031": "#8e8a87", "stone_033": "#3a3836"},
        mesh=None,
        crop=None,
        height=2.05,
        keep_islands=1.0,
        collapse=1.0,
        tex=1024,
        origin="bottom",
    ),
}


def fetch(asset_id: str, kind: str) -> Path:
    RAW_CACHE_DIR.mkdir(parents=True, exist_ok=True)
    dst = RAW_CACHE_DIR / f"{asset_id}_{kind}.{'blend' if kind == 'blend' else 'glb'}"
    if dst.exists() and dst.stat().st_size > 0:
        return dst
    req = urllib.request.Request(API.format(id=asset_id), headers=UA)
    res = json.load(urllib.request.urlopen(req))["results"][0]
    if not res.get("isFree"):
        raise SystemExit(f"{asset_id} is not a free asset; it needs marcos's BlenderKit plan")
    files = {f["fileType"]: f for f in res["files"]}
    req = urllib.request.Request(files[kind]["downloadUrl"] + f"?scene_uuid={SCENE_UUID}", headers=UA)
    file_path = json.load(urllib.request.urlopen(req))["filePath"]
    req = urllib.request.Request(file_path, headers=UA)
    with urllib.request.urlopen(req) as r, open(dst, "wb") as out:
        while chunk := r.read(1 << 20):
            out.write(chunk)
    (RAW_CACHE_DIR / f"{asset_id}.json").write_text(json.dumps({
        "name": res["name"], "author": (res.get("author") or {}).get("fullName"),
        "license": res.get("license"), "kind": kind,
    }, indent=2))
    print(f"downloaded {res['name']} ({kind}) -> {dst}")
    return dst


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_single_mesh(path: Path, mesh_index: int | None, names: list[str] | None = None,
                       keep_meshes: tuple[str, ...] = ()) -> bpy.types.Object:
    if path.suffix == ".blend":
        # Append only the named objects (no scripts run: Blender is started with autoexec off).
        with bpy.data.libraries.load(str(path), link=False) as (src, dst):
            dst.objects = [n for n in src.objects if n in names]
        for o in dst.objects:
            bpy.context.scene.collection.objects.link(o)
        # Bake modifiers (the pot's geometry nodes, the soil's subdivision) into the meshes.
        bpy.ops.object.select_all(action="DESELECT")
        for o in dst.objects:
            o.select_set(True)
        bpy.context.view_layer.objects.active = dst.objects[0]
        bpy.ops.object.convert(target="MESH")
    else:
        bpy.ops.import_scene.gltf(filepath=str(path))
    scene_objs = set(bpy.context.scene.objects)
    for o in list(bpy.data.objects):
        if o not in scene_objs:
            bpy.data.objects.remove(o, do_unlink=True)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if keep_meshes:
        for o in meshes:
            if not any(k in o.name for k in keep_meshes):
                bpy.data.objects.remove(o, do_unlink=True)
        meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if mesh_index is not None:
        keep = meshes[mesh_index]
        for o in meshes:
            if o is not keep:
                bpy.data.objects.remove(o, do_unlink=True)
        meshes = [keep]
    # Joined meshes share UV layers by name: give each mesh only the layer its textures read,
    # all called "UVMap", or particle-built plants (golden pothos) lose their leaf UVs.
    for o in meshes:
        _single_uv_layer(o)
    # Unparent with world transform kept, apply transforms, join.
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(meshes) > 1:
        bpy.ops.object.join()
    return bpy.context.view_layer.objects.active


def _single_uv_layer(o: bpy.types.Object) -> None:
    me = o.data
    if not me.uv_layers:
        return
    used = None
    for m in me.materials:
        if m is None or m.node_tree is None:
            continue
        for node in m.node_tree.nodes:
            if node.type == "UVMAP" and node.uv_map in me.uv_layers:
                used = used or node.uv_map
                node.uv_map = "UVMap"
    keep = used or next((u.name for u in me.uv_layers if u.active_render), me.uv_layers[0].name)
    for uv in list(me.uv_layers):
        if uv.name != keep:
            me.uv_layers.remove(uv)
    me.uv_layers[0].name = "UVMap"


def _upstream_image(sock: bpy.types.NodeSocket, depth: int = 0) -> bpy.types.Image | None:
    """First image texture feeding a socket, through mixes and colour nodes."""
    if not sock.is_linked or depth > 6:
        return None
    node = sock.links[0].from_node
    if node.type == "TEX_IMAGE":
        return node.image
    for inp in node.inputs:
        if inp.type in ("RGBA", "VALUE"):
            img = _upstream_image(inp, depth + 1)
            if img is not None:
                return img
    return None


def _upstream_color(sock: bpy.types.NodeSocket, depth: int = 0) -> tuple[float, float, float] | None:
    """A flat colour feeding a socket (unlinked default, or a colour node's colour input)."""
    if not sock.is_linked:
        v = sock.default_value
        return (v[0], v[1], v[2]) if hasattr(v, "__len__") else None
    if depth > 6:
        return None
    node = sock.links[0].from_node
    for name in ("Color", "Color1", "A", "Base Color"):
        if name in node.inputs and node.inputs[name].type == "RGBA":
            c = _upstream_color(node.inputs[name], depth + 1)
            if c is not None:
                return c
    return None


def flatten_materials(obj: bpy.types.Object, colors: dict[str, str] | None = None) -> None:
    """Rebuild every material as one Principled BSDF that glTF understands: a colour texture
    (with the opacity map packed into its alpha) or a flat colour, read through a single UV
    layer. Materials whose alpha is 0 (BlenderKit's hidden 'alpha bud' helpers) are dropped."""
    me = obj.data
    used_uv = None
    drop = set()
    for mi, m in enumerate(me.materials):
        if m is None or m.node_tree is None:
            continue
        nt = m.node_tree
        for node in nt.nodes:
            if node.type == "UVMAP" and node.uv_map:
                used_uv = used_uv or node.uv_map
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            continue
        color_img = _upstream_image(bsdf.inputs["Base Color"])
        flat = _upstream_color(bsdf.inputs["Base Color"]) or (0.3, 0.4, 0.2)
        override = next((hx for k, hx in (colors or {}).items() if k in m.name), None)
        if override is not None:
            flat = tuple(_srgb_to_lin(int(override[i:i + 2], 16) / 255.0) for i in (1, 3, 5))
            color_img = None
        alpha_img = _upstream_image(bsdf.inputs["Alpha"])
        alpha_val = bsdf.inputs["Alpha"].default_value
        if alpha_img is None and not bsdf.inputs["Alpha"].is_linked and alpha_val < 0.05:
            drop.add(mi)
            continue
        if color_img is not None and alpha_img is not None and alpha_img != color_img:
            color_img = _pack_alpha(color_img, alpha_img)
        elif color_img is None and alpha_img is not None:
            color_img = _pack_alpha(None, alpha_img, flat)
        for node in list(nt.nodes):
            nt.nodes.remove(node)
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        p = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(p.outputs["BSDF"], out.inputs["Surface"])
        p.inputs["Roughness"].default_value = 0.7
        if color_img is not None:
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = color_img
            nt.links.new(t.outputs["Color"], p.inputs["Base Color"])
            if color_img.channels == 4 and (alpha_img is not None or _has_cutout(color_img)):
                nt.links.new(t.outputs["Alpha"], p.inputs["Alpha"])
        else:
            p.inputs["Base Color"].default_value = (*flat, 1.0)
    if drop:
        n = len(me.polygons)
        mi_arr = np.empty(n, dtype=np.int32)
        me.polygons.foreach_get("material_index", mi_arr)
        _delete_faces(me, np.isin(mi_arr, list(drop)))
    if used_uv and used_uv in me.uv_layers:
        keep = used_uv
    else:
        keep = me.uv_layers[0].name if me.uv_layers else None
    if keep:
        for uv in list(me.uv_layers):
            if uv.name != keep:
                me.uv_layers.remove(uv)
        me.uv_layers[0].name = "UVMap"


def drop_materials(obj: bpy.types.Object, names: tuple[str, ...]) -> None:
    """Delete the faces wearing any material whose name contains one of `names` (pots, stands)."""
    if not names:
        return
    me = obj.data
    idx = [i for i, m in enumerate(me.materials) if m and any(n in m.name for n in names)]
    if not idx:
        return
    mi = np.empty(len(me.polygons), dtype=np.int32)
    me.polygons.foreach_get("material_index", mi)
    _delete_faces(me, np.isin(mi, idx))


def _has_cutout(img: bpy.types.Image) -> bool:
    """True when a colour texture carries a real cut-out in its alpha (leaf cards)."""
    w, h = img.size
    if w * h == 0:
        return False
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    a = px[3::4]
    return float((a < 0.5).mean()) > 0.02


def _srgb_to_lin(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _pack_alpha(color: bpy.types.Image | None, alpha: bpy.types.Image,
                flat: tuple[float, float, float] = (0.3, 0.4, 0.2)) -> bpy.types.Image:
    w, h = alpha.size
    a = np.empty(w * h * 4, dtype=np.float32)
    alpha.pixels.foreach_get(a)
    a = a.reshape(-1, 4)[:, 0]
    if color is not None:
        if tuple(color.size) != (w, h):
            color = color.copy()
            color.scale(w, h)
        c = np.empty(w * h * 4, dtype=np.float32)
        color.pixels.foreach_get(c)
        c = c.reshape(-1, 4)
    else:
        c = np.ones((w * h, 4), dtype=np.float32)
        c[:, :3] = [x ** (1 / 2.2) for x in flat]
    c[:, 3] = a
    img = bpy.data.images.new(f"{(color or alpha).name}_rgba", w, h, alpha=True)
    img.pixels.foreach_set(c.ravel())
    img.pack()
    return img


def _delete_faces(me: bpy.types.Mesh, mask: np.ndarray) -> None:
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(mask)[0]], context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(me)
    bm.free()
    me.update()


def crop(obj: bpy.types.Object, box: tuple[float, ...]) -> None:
    me = obj.data
    n = len(me.vertices)
    co = np.empty(n * 3, dtype=np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    x0, x1, y0, y1, z0, z1 = box
    inside = (co[:, 0] >= x0) & (co[:, 0] <= x1) & (co[:, 1] >= y0) & (co[:, 1] <= y1) & (co[:, 2] >= z0) & (co[:, 2] <= z1)
    # Drop every face that has a vertex outside the box.
    nl = len(me.loops)
    lv = np.empty(nl, dtype=np.int32)
    me.loops.foreach_get("vertex_index", lv)
    ls = np.empty(len(me.polygons), dtype=np.int32)
    me.polygons.foreach_get("loop_start", ls)
    face_out = np.logical_or.reduceat(~inside[lv], ls)
    _delete_faces(me, face_out)


def island_labels(me: bpy.types.Mesh) -> np.ndarray:
    """Loose-part id of every face (min-label propagation over shared vertices, numpy only)."""
    nf, nv = len(me.polygons), len(me.vertices)
    lv = np.empty(len(me.loops), dtype=np.int64)
    me.loops.foreach_get("vertex_index", lv)
    tot = np.empty(nf, dtype=np.int64)
    me.polygons.foreach_get("loop_total", tot)
    lf = np.repeat(np.arange(nf, dtype=np.int64), tot)
    vlab = np.arange(nv, dtype=np.int64)
    while True:
        flab = np.full(nf, nv, dtype=np.int64)
        np.minimum.at(flab, lf, vlab[lv])
        new = vlab.copy()
        np.minimum.at(new, lv, flab[lf])
        new = new[new]  # pointer jumping speeds up long chains
        if np.array_equal(new, vlab):
            return flab
        vlab = new


def thin_islands(obj: bpy.types.Object, keep: float, seed: int,
                 materials: tuple[str, ...] = (), big: int = 400) -> None:
    """Keep about `keep` of the small loose parts (leaf cards, florets) of the given materials
    (all when empty); parts with more than `big` faces (stems, trunks) always stay."""
    if keep >= 1.0:
        return
    me = obj.data
    nf = len(me.polygons)
    lab = island_labels(me)
    mi = np.empty(nf, dtype=np.int32)
    me.polygons.foreach_get("material_index", mi)
    names = [m.name if m else "" for m in me.materials]
    eligible = np.array([not materials or any(t in n for t in materials) for n in names] or [True])[mi]
    uniq, inv, counts = np.unique(lab, return_inverse=True, return_counts=True)
    rng = np.random.default_rng(seed)
    drop_island = (rng.random(len(uniq)) > keep) & (counts <= big)
    drop = drop_island[inv] & eligible
    _delete_faces(me, drop)


def collapse(obj: bpy.types.Object, ratio: float) -> None:
    if ratio >= 1.0:
        return
    mod = obj.modifiers.new("Decimate", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = ratio
    mod.use_collapse_triangulate = True
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


def normalize(obj: bpy.types.Object, height: float, origin: str) -> None:
    me = obj.data
    n = len(me.vertices)
    co = np.empty(n * 3, dtype=np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    lo, hi = np.percentile(co, 0.2, axis=0), np.percentile(co, 99.8, axis=0)
    s = height / float(hi[2] - lo[2])
    if origin == "bottom":
        pivot = np.array([(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, co[:, 2].min()])
    elif origin == "top_center":
        pivot = np.array([(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, co[:, 2].max()])
    elif origin == "bottom_back":  # centre x, back (wall side, +Y), bottom
        pivot = np.array([(lo[0] + hi[0]) / 2, co[:, 1].max(), co[:, 2].min()])
    else:  # top_back: centre x, back (wall side, +Y) and top
        pivot = np.array([(lo[0] + hi[0]) / 2, co[:, 1].max(), co[:, 2].max()])
    co = (co - pivot) * s
    me.vertices.foreach_set("co", co.ravel())
    me.update()


def shrink_textures(obj: bpy.types.Object, px: int) -> None:
    seen = set()
    for m in obj.data.materials:
        if m is None or m.node_tree is None:
            continue
        for node in m.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image and node.image.name not in seen:
                img = node.image
                seen.add(img.name)
                w, h = img.size
                f = min(1.0, px / max(w, h))
                if f < 1.0:
                    img.scale(max(1, int(w * f)), max(1, int(h * f)))
                    img.pack()


def build(key: str, spec: dict) -> None:
    reset_scene()
    src = fetch(spec["id"], spec["source"])
    obj = import_single_mesh(src, spec["mesh"], spec.get("objects"), spec.get("keep_meshes", ()))
    obj.name = key
    flatten_materials(obj, spec.get("colors"))
    drop_materials(obj, spec.get("drop_materials", ()))
    before = len(obj.data.polygons)
    if spec["crop"]:
        crop(obj, spec["crop"])
    thin_islands(obj, spec["keep_islands"], seed=7, materials=spec.get("thin_materials", ()))
    collapse(obj, spec["collapse"])
    normalize(obj, spec["height"], spec["origin"])
    shrink_textures(obj, spec["tex"])
    obj.data.name = key
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out = OUT_DIR / f"{key}.glb"
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=str(out),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_vertex_color="NONE",
    )
    dims = obj.dimensions
    print(f"BUILT {key}: {before} -> {len(obj.data.polygons)} faces, "
          f"{dims.x:.2f} x {dims.y:.2f} x {dims.z:.2f} m, {out.stat().st_size / 1e6:.1f} MB")


def main() -> None:
    import sys
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    keys = argv or list(PLANTS)
    random.seed(7)
    for key in keys:
        build(key, PLANTS[key])


if __name__ == "__main__":
    main()
