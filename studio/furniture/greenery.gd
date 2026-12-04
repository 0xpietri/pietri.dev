@tool
class_name Greenery
extends Node3D
## marcos's BlenderKit plants (2026-12-04): a row of three species interleaved on the kitchen's
## top shelf (yellow hydrangea, hanging ivy, yellow climbing roses), and a potted olive tree on
## the floor against the -X wall by the fridge, facing the pecera on the +X wall.
##
## The models are built by scripts/studio/build_blenderkit_plants.py into assets/blenderkit/,
## which is git-ignored (BlenderKit's Royalty Free licence: not to be handed out as files from
## this public repository). When they are missing (CI, a fresh clone) this node stays empty.
## The node sits at the room's origin, so every position here is in room metres.

const SHADER := preload("res://look/blenderkit_foliage.gdshader")
const PAINT_TEX := preload("res://assets/desk/desk_paint.webp")
const ASSET_DIR := "res://assets/blenderkit/"
const SHELF_SPECIES: Array[String] = ["hydrangea", "hanging_ivy", "climbing_roses"]

## Upper kitchen shelf (kitchen at z = 4.383): trough deck top y = 2.69, trough z in
## [3.561, 3.775], shelf front face z = 3.508, canopy soffit y = 3.015. The back wall leans in
## over the trough, so the bushes stand on its front half and lean out over the lip.
const DECK_Y := 2.69
const TROUGH_Z := 3.51
const SHELF_FRONT_Z := 3.50

@export_group("Shelf")
@export var show_shelf_plants := true:
	set(v):
		show_shelf_plants = v
		_rebuild()
@export_range(3, 15) var shelf_count := 9:
	set(v):
		shelf_count = v
		_rebuild()
@export var shelf_x_range := Vector2(-2.55, 2.68):
	set(v):
		shelf_x_range = v
		_rebuild()
@export_range(0.5, 1.3, 0.01) var hydrangea_scale := 0.9:
	set(v):
		hydrangea_scale = v
		_rebuild()
## How far the hanging plants' crowns rise above the deck before they drape over the lip.
## Their tips must stay above the pink wall bar right under the shelf (y = 2.485).
@export_range(0.0, 0.2, 0.005) var hanging_crown := 0.10:
	set(v):
		hanging_crown = v
		_rebuild()

@export_group("Olive tree")
@export var show_tree := true:
	set(v):
		show_tree = v
		_rebuild()
## On the floor against the -X wall, in front of the fridge's side and level with the pecera
## (Hydroponics at z = 2.696 on the +X wall).
@export var tree_position := Vector3(-2.45, 0.0, 2.70):
	set(v):
		tree_position = v
		_rebuild()
## Turn about Y; +90 degrees points the model's front (+Z) at +X, the pecera.
@export_range(-180.0, 180.0, 1.0) var tree_yaw_deg := 90.0:
	set(v):
		tree_yaw_deg = v
		_rebuild()
## Pot colour with the lo-fi look (without it the pot keeps its own colour).
@export var pot_color := Color("#3b3550"):
	set(v):
		pot_color = v
		_rebuild()

@export_group("Look")
## marcos (2026-12-04): "no quiero que tengan efecto lofi, ponelas así como están". Off: the
## plants wear their own BlenderKit materials (only made double-sided with a crisp leaf cut-out).
## On: the studio's painted foliage shader with the settings below.
@export var lofi_look := false:
	set(v):
		lofi_look = v
		_rebuild()
## Cabin tint over the plants' own colours, how saturated they stay, and their brightness.
@export var leaf_tint := Color(0.92, 0.94, 1.0):
	set(v):
		leaf_tint = v
		_rebuild()
@export_range(0.0, 1.5, 0.01) var leaf_saturation := 0.8:
	set(v):
		leaf_saturation = v
		_rebuild()
@export_range(0.0, 0.03, 0.0005) var sway := 0.004:
	set(v):
		sway = v
		_rebuild()


func _ready() -> void:
	_rebuild()


static func asset_path(key: String) -> String:
	return ASSET_DIR + key + ".glb"


static func assets_present() -> bool:
	for key in SHELF_SPECIES + ["olive_tree"]:
		if not ResourceLoader.exists(asset_path(key)):
			return false
	return true


## Where each shelf plant goes: [species, position, yaw, scale].
func shelf_layout() -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026_12_04
	for i in shelf_count:
		var key := SHELF_SPECIES[i % SHELF_SPECIES.size()]
		var t := float(i) / float(maxi(shelf_count - 1, 1))
		var x := lerpf(shelf_x_range.x, shelf_x_range.y, t) + rng.randf_range(-0.03, 0.03)
		var pos: Vector3
		# Models face +Z; the shelf faces the room (-Z), so everything turns half a turn.
		var yaw := PI + rng.randf_range(-0.18, 0.18)
		var s := rng.randf_range(0.92, 1.06)
		if key == "hydrangea":
			# The bush is longer (Z) than deep: lay its long side along the shelf.
			pos = Vector3(x, DECK_Y, TROUGH_Z)
			yaw = PI * 0.5 + rng.randf_range(-0.15, 0.15)
			s *= hydrangea_scale
		else:
			# Origin is the top-back of the drape: hang it from the shelf's front edge,
			# a touch smaller so the tips stay above the pink bar.
			pos = Vector3(x, DECK_Y + hanging_crown, SHELF_FRONT_Z)
			s *= 0.9
		out.append([key, pos, yaw, s])
	return out


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if not assets_present():
		return

	if show_shelf_plants:
		var shelf := Node3D.new()
		shelf.name = "ShelfPlants"
		add_child(shelf)
		var counts := {}
		for e in shelf_layout():
			var key: String = e[0]
			counts[key] = int(counts.get(key, 0)) + 1
			var inst := _instance(key)
			inst.name = "%s_%d" % [key, counts[key]]
			inst.transform = Transform3D(Basis(Vector3.UP, float(e[2])).scaled(Vector3.ONE * float(e[3])), e[1])
			shelf.add_child(inst)

	if show_tree:
		var tree := _instance("olive_tree")
		tree.name = "OliveTree"
		tree.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(tree_yaw_deg)), tree_position)
		add_child(tree)


func _instance(key: String) -> Node3D:
	var scene := load(asset_path(key)) as PackedScene
	var root := scene.instantiate() as Node3D
	var hanging := key == "hanging_ivy" or key == "climbing_roses"
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var mat: Material = _material_for(src, key, hanging) if lofi_look else _original_material(src, key)
			mi.set_surface_override_material(s, mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return root


var _mats: Dictionary = {}


## The model's own material, as BlenderKit made it: leaf cards cut out (alpha scissor, no
## sorting), both sides drawn. The hydrangea's leaves get back the x2 brightness their source
## scene gave them, which glTF cannot carry.
func _original_material(src: Material, key: String) -> Material:
	var std := src as BaseMaterial3D
	if std == null:
		return src
	var cache_key := "orig/%s/%s" % [key, src.resource_name]
	if _mats.has(cache_key):
		return _mats[cache_key]
	var m := std.duplicate() as BaseMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.45
	if key == "hydrangea" and src.resource_name.to_lower().contains("leaf"):
		m.albedo_color = Color(1.6, 1.6, 1.6)
	_mats[cache_key] = m
	return m


func _material_for(src: Material, key: String, hanging: bool) -> ShaderMaterial:
	var cache_key := "%s/%s" % [key, src.resource_name if src != null else ""]
	if _mats.has(cache_key):
		var cached := _mats[cache_key] as ShaderMaterial
		_set_look(cached, key, hanging, src)
		return cached
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.resource_name = cache_key
	_set_look(m, key, hanging, src)
	_mats[cache_key] = m
	return m


func _set_look(m: ShaderMaterial, key: String, hanging: bool, src: Material) -> void:
	var std := src as BaseMaterial3D
	var tex: Texture2D = std.albedo_texture if std != null else null
	var col := std.albedo_color if std != null else Color.WHITE
	var name := src.resource_name.to_lower() if src != null else ""
	var is_pot := name.contains("stone") or name.contains("pot")
	var is_soil := name.contains("soil")
	if is_pot:
		col = pot_color
		tex = null
	m.set_shader_parameter(&"albedo_tex", tex if tex != null else _white())
	m.set_shader_parameter(&"albedo_color", col)
	m.set_shader_parameter(&"paint_tex", PAINT_TEX)
	m.set_shader_parameter(&"tint_color", Color.WHITE if (is_pot or is_soil) else leaf_tint)
	m.set_shader_parameter(&"saturation", 1.0 if (is_pot or is_soil) else leaf_saturation)
	# Hydrangea leaves were drawn with a x2 value boost in the source scene.
	m.set_shader_parameter(&"brightness", 1.6 if (key == "hydrangea" and name.contains("leaf")) else 1.0)
	m.set_shader_parameter(&"paint_strength", 0.55 if is_pot else 0.35)
	m.set_shader_parameter(&"contour_ink", 0.4 if is_pot else 0.26)
	m.set_shader_parameter(&"backlight_strength", 0.0 if (is_pot or is_soil) else 0.3)
	m.set_shader_parameter(&"sway_amount", 0.0 if (is_pot or is_soil) else sway)
	if hanging:
		# Origin at the top: the tips (furthest down) move most.
		m.set_shader_parameter(&"sway_base", 0.0)
		m.set_shader_parameter(&"sway_height", -0.45)
	elif key == "olive_tree":
		m.set_shader_parameter(&"sway_base", 0.5)
		m.set_shader_parameter(&"sway_height", 1.6)
	else:
		m.set_shader_parameter(&"sway_base", 0.0)
		m.set_shader_parameter(&"sway_height", 0.3)


static var _white_tex: ImageTexture


static func _white() -> Texture2D:
	if _white_tex == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex
