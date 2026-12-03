@tool
class_name Hydroponics
extends Node3D
## Floor-standing aquaponic / hydroponic wall module (marcos, 2026-12-03):
## grounded cabinet base at y=0.000, glass aquarium with river aquascape, animated swimming
## koi/goldfish school + rising air bubbles, clean side recirculation pipes (no side plants),
## 5 hydroponic shelves populated with 8 FLUX.1 Kontext illustrated botanical species on 3D
## curved multi-layer foliage cards (ornamental top row + edible lower rows),
## Poly Haven CC0 submerged aquatic ferns, and 1 dedicated LED grow-light bar per shelf.

const FURNITURE_SHADER := preload("res://look/inked_furniture.gdshader")
const METAL_SHADER := preload("res://look/brushed_metal.gdshader")
const POLYHAVEN_FOLIAGE_SHADER := preload("res://look/polyhaven_foliage.gdshader")
const CARD_SHADER := preload("res://look/foliage_card.gdshader")
const WATER_SHADER := preload("res://look/aquarium_water.gdshader")
const FISH_SHADER := preload("res://look/fish.gdshader")

const PAINT_TEX := preload("res://assets/desk/desk_paint.webp")
const METAL_ALBEDO_TEX := preload("res://assets/monitors/console_metal_albedo.webp")
const METAL_ROUGH_TEX := preload("res://assets/monitors/console_metal_roughness.webp")
const METAL_NORMAL_TEX := preload("res://assets/monitors/console_metal_normal.webp")
const AO_TEX := preload("res://assets/hydroponics/hydroponics_ao.webp")

const CARD_SPECIES := [
	{
		"key": "ornamental_green",
		"tex": preload("res://assets/hydroponics/cards/ornamental_green.webp"),
		"tint": Color(1.04, 1.08, 1.00),
		"trail_front": true,
	},
	{
		"key": "ornamental_crimson",
		"tex": preload("res://assets/hydroponics/cards/ornamental_crimson.webp"),
		"tint": Color(1.12, 0.98, 1.04),
		"trail_front": true,
	},
	{
		"key": "arugula",
		"tex": preload("res://assets/hydroponics/cards/arugula.webp"),
		"tint": Color(1.04, 1.08, 1.00),
		"trail_front": false,
	},
	{
		"key": "cherry_tomato",
		"tex": preload("res://assets/hydroponics/cards/cherry_tomato.webp"),
		"tint": Color(1.08, 1.04, 1.00),
		"trail_front": false,
	},
	{
		"key": "strawberry",
		"tex": preload("res://assets/hydroponics/cards/strawberry.webp"),
		"tint": Color(1.08, 1.04, 1.02),
		"trail_front": false,
	},
	{
		"key": "chili",
		"tex": preload("res://assets/hydroponics/cards/chili.webp"),
		"tint": Color(1.08, 1.04, 1.00),
		"trail_front": false,
	},
	{
		"key": "lettuce_green",
		"tex": preload("res://assets/hydroponics/cards/lettuce_green.webp"),
		"tint": Color(1.05, 1.08, 1.00),
		"trail_front": false,
	},
	{
		"key": "lettuce_purple",
		"tex": preload("res://assets/hydroponics/cards/lettuce_purple.webp"),
		"tint": Color(1.12, 1.00, 1.06),
		"trail_front": false,
	},
]

const TANK_PLANT_DEFS := [
	{
		"key": "fern",
		"node": "PlantFern",
		"diff": preload("res://assets/hydroponics/plants/fern_diff.webp"),
		"nor": preload("res://assets/hydroponics/plants/fern_nor.webp"),
		"tint": Color(0.82, 1.16, 0.86),
		"spots": [
			Vector3(-0.84, 0.452, 0.165), Vector3(-0.44, 0.452, 0.155), Vector3(-0.08, 0.452, 0.160),
			Vector3(0.28, 0.452, 0.155), Vector3(0.66, 0.452, 0.165), Vector3(0.88, 0.452, 0.160),
		],
		"sxz": Vector2(0.56, 0.82),
		"sy": Vector2(0.85, 1.30),
	},
	{
		"key": "airy_shrub",
		"node": "PlantAiryShrub",
		"diff": preload("res://assets/hydroponics/plants/airy_shrub_diff.webp"),
		"nor": preload("res://assets/hydroponics/plants/airy_shrub_nor.webp"),
		"tint": Color(0.86, 1.20, 0.84),
		"spots": [
			Vector3(-0.92, 0.458, 0.105), Vector3(-0.68, 0.460, 0.100), Vector3(-0.32, 0.460, 0.095),
			Vector3(-0.18, 0.458, 0.110), Vector3(0.06, 0.460, 0.095), Vector3(0.42, 0.460, 0.100),
			Vector3(0.54, 0.458, 0.110), Vector3(0.76, 0.460, 0.100), Vector3(0.92, 0.458, 0.105),
			Vector3(-0.52, 0.456, 0.125),
		],
		"sxz": Vector2(0.95, 1.35),
		"sy": Vector2(0.95, 1.55),
	},
]

@export_group("Cabinet & Frame")
@export var body_color := Color("#4c5076"):
	set(v):
		body_color = v
		_apply_materials()
@export var recess_color := Color("#3b3e5e"):
	set(v):
		recess_color = v
		_apply_materials()
@export var dark_color := Color("#1f1b30"):
	set(v):
		dark_color = v
		_apply_materials()

@export_group("Hydroponic Troughs & Back Panel")
@export var trough_color := Color("#9fa5c2"):
	set(v):
		trough_color = v
		_apply_materials()
@export var trough_recess_color := Color("#7f85a6"):
	set(v):
		trough_recess_color = v
		_apply_materials()
@export var trough_dark_color := Color("#201d2e"):
	set(v):
		trough_dark_color = v
		_apply_materials()
@export var back_color := Color("#262038"):
	set(v):
		back_color = v
		_apply_materials()
@export var back_recess_color := Color("#1b172b"):
	set(v):
		back_recess_color = v
		_apply_materials()

@export_group("Brushed Titanium")
@export var metal_color := Color("#a4aac0"):
	set(v):
		metal_color = v
		_apply_materials()
@export var anodized_color := Color("#181726"):
	set(v):
		anodized_color = v
		_apply_materials()
@export var metal_dark_color := Color("#12111a"):
	set(v):
		metal_dark_color = v
		_apply_materials()

@export_group("Lighting & Animation")
@export_range(0.0, 1.5, 0.02) var shelf_light_energy := 0.14:
	set(v):
		shelf_light_energy = v
		_ensure_lights()
@export_range(0.0, 2.0, 0.02) var tank_light_energy := 0.24:
	set(v):
		tank_light_energy = v
		_ensure_lights()
@export_range(0.2, 4.0, 0.05) var grow_bar_glow := 1.18:
	set(v):
		grow_bar_glow = v
		_apply_materials()
@export_range(0.2, 4.0, 0.05) var tank_bar_glow := 1.16:
	set(v):
		tank_bar_glow = v
		_apply_materials()
@export var animate_fish := true

# Fish school specs: [is_koi, scale, center, radii, freqs, phase, tint]
const FISH_SPECS := [
	[true, 1.38, Vector3(-0.34, 0.72, 0.26), Vector3(0.36, 0.055, 0.045), Vector3(0.42, 0.65, 0.58), 0.2, Vector3(1.06, 0.94, 0.88)],
	[true, 1.24, Vector3(0.32, 0.69, 0.25), Vector3(0.38, 0.050, 0.044), Vector3(0.37, 0.54, 0.63), 2.1, Vector3(1.02, 1.00, 0.90)],
	[true, 1.15, Vector3(0.02, 0.76, 0.27), Vector3(0.48, 0.045, 0.038), Vector3(-0.34, 0.49, 0.52), 4.0, Vector3(1.10, 0.86, 0.78)],
	[true, 1.18, Vector3(-0.08, 0.63, 0.24), Vector3(0.42, 0.042, 0.040), Vector3(0.31, -0.58, 0.47), 1.3, Vector3(1.00, 0.98, 0.92)],
	[false, 1.02, Vector3(-0.48, 0.78, 0.25), Vector3(0.28, 0.048, 0.042), Vector3(0.56, 0.82, 0.71), 0.7, Vector3(1.04, 0.98, 0.90)],
	[false, 0.92, Vector3(-0.22, 0.66, 0.27), Vector3(0.34, 0.045, 0.038), Vector3(-0.52, 0.76, 0.67), 3.1, Vector3(1.08, 0.90, 0.82)],
	[false, 0.96, Vector3(0.18, 0.75, 0.25), Vector3(0.32, 0.046, 0.040), Vector3(0.58, -0.71, 0.74), 5.0, Vector3(1.02, 1.02, 0.86)],
	[false, 0.88, Vector3(0.48, 0.65, 0.26), Vector3(0.28, 0.044, 0.040), Vector3(-0.54, 0.84, 0.69), 1.8, Vector3(1.06, 0.93, 0.86)],
	[false, 0.94, Vector3(0.00, 0.71, 0.25), Vector3(0.46, 0.052, 0.042), Vector3(0.49, 0.68, -0.62), 2.7, Vector3(1.00, 1.00, 0.90)],
]

var _body_mat: ShaderMaterial
var _trough_mat: ShaderMaterial
var _back_mat: ShaderMaterial
var _metal_mat: ShaderMaterial
var _aquascape_mat: StandardMaterial3D
var _glass_mat: StandardMaterial3D
var _water_mat: ShaderMaterial
var _fish_mat: ShaderMaterial
var _grow_mat: StandardMaterial3D
var _tank_light_mat: StandardMaterial3D
var _bubble_mat: StandardMaterial3D
var _card_mats: Dictionary = {}
var _tank_plant_mats: Dictionary = {}

var _fish_nodes: Array[MeshInstance3D] = []
var _bubble_nodes: Array[MeshInstance3D] = []
var _swim_time := 1.4


func _ready() -> void:
	_ensure_lights()
	_apply_materials()
	_ensure_shelf_cards()
	_ensure_tank_plants()
	_ensure_fish_school()
	_ensure_bubbles()
	step_fish(0.0)


func _process(delta: float) -> void:
	if not animate_fish or Engine.is_editor_hint() and not is_inside_tree():
		return
	step_fish(delta)


func _ensure_lights() -> void:
	if not is_inside_tree():
		return
	# 3 evenly spaced zero-specular OmniLight3Ds per shelf + 3 inside the aquarium.
	var grow_ys := [1.23, 1.57, 1.91, 2.25, 2.60]
	var grow_zs := [0.24, 0.21, 0.21, 0.21, 0.22]
	var xs := [-0.64, 0.0, 0.64]
	for i in grow_ys.size():
		for k in xs.size():
			var lname := "ShelfLight%d_%d" % [i, k]
			var l := get_node_or_null(lname) as OmniLight3D
			if l == null:
				l = OmniLight3D.new()
				l.name = lname
				add_child(l)
			l.position = Vector3(xs[k], grow_ys[i], grow_zs[i])
			l.light_color = Color("#ffdef4")
			l.light_energy = shelf_light_energy
			l.light_specular = 0.0
			l.light_size = 0.0
			l.omni_range = 1.05
			l.omni_attenuation = 1.35
			l.shadow_enabled = false

	for pair in [["TankLightLeft", -0.62], ["TankLightMid", 0.0], ["TankLightRight", 0.62]]:
		var lname: String = pair[0]
		var l := get_node_or_null(lname) as OmniLight3D
		if l == null:
			l = OmniLight3D.new()
			l.name = lname
			add_child(l)
		l.position = Vector3(pair[1], 0.85, 0.24)
		l.light_color = Color("#c8f8ff")
		l.light_energy = tank_light_energy
		l.light_specular = 0.0
		l.light_size = 0.0
		l.omni_range = 1.15
		l.omni_attenuation = 1.25
		l.shadow_enabled = false


func _furniture_mat(
	cur: ShaderMaterial,
	c_body: Color,
	c_recess: Color,
	c_dark: Color,
	ink_w: float,
	ao_str: float,
	rough: float,
	grime_val: float,
) -> ShaderMaterial:
	var m := cur if cur != null else ShaderMaterial.new()
	m.shader = FURNITURE_SHADER
	m.set_shader_parameter(&"paint_tex", PAINT_TEX)
	m.set_shader_parameter(&"ao_tex", AO_TEX)
	m.set_shader_parameter(&"body_color", c_body)
	m.set_shader_parameter(&"recess_color", c_recess)
	m.set_shader_parameter(&"dark_color", c_dark)
	m.set_shader_parameter(&"ink_width", ink_w)
	m.set_shader_parameter(&"ao_strength", ao_str)
	m.set_shader_parameter(&"grime", grime_val)
	m.set_shader_parameter(&"roughness", rough)
	m.set_shader_parameter(&"metallic", 0.08)
	return m


func _metal_material() -> ShaderMaterial:
	if _metal_mat == null:
		_metal_mat = ShaderMaterial.new()
		_metal_mat.shader = METAL_SHADER
		_metal_mat.set_shader_parameter(&"albedo_tex", METAL_ALBEDO_TEX)
		_metal_mat.set_shader_parameter(&"roughness_tex", METAL_ROUGH_TEX)
		_metal_mat.set_shader_parameter(&"normal_tex", METAL_NORMAL_TEX)
		_metal_mat.set_shader_parameter(&"ao_tex", AO_TEX)
		_metal_mat.set_shader_parameter(&"bevel_m", 0.0022)
	_metal_mat.set_shader_parameter(&"metal_color", metal_color)
	_metal_mat.set_shader_parameter(&"anodized_color", anodized_color)
	_metal_mat.set_shader_parameter(&"dark_color", metal_dark_color)
	_metal_mat.set_shader_parameter(&"ink_width", 0.0018)
	_metal_mat.set_shader_parameter(&"ao_strength", 0.55)
	return _metal_mat


func _polyhaven_foliage_mat(
	diff_tex: Texture2D,
	nor_tex: Texture2D,
	tint: Color,
	sway_amt: float,
	sway_spd: float,
	back_str: float,
) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = POLYHAVEN_FOLIAGE_SHADER
	m.set_shader_parameter(&"albedo_tex", diff_tex)
	m.set_shader_parameter(&"normal_tex", nor_tex)
	m.set_shader_parameter(&"paint_tex", PAINT_TEX)
	m.set_shader_parameter(&"tint_color", tint)
	m.set_shader_parameter(&"sway_amount", sway_amt)
	m.set_shader_parameter(&"sway_speed", sway_spd)
	m.set_shader_parameter(&"backlight_strength", back_str)
	return m


func _card_material(tex: Texture2D, tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CARD_SHADER
	m.set_shader_parameter(&"albedo_tex", tex)
	m.set_shader_parameter(&"tint_color", tint)
	m.set_shader_parameter(&"sway_amount", 0.0020)
	m.set_shader_parameter(&"sway_speed", 1.1)
	m.set_shader_parameter(&"backlight_strength", 0.38)
	return m


func _glow_material(cur: StandardMaterial3D, col: Color, energy: float) -> StandardMaterial3D:
	var m := cur if cur != null else StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.2
	return m


func _apply_materials() -> void:
	if not is_inside_tree():
		return
	_body_mat = _furniture_mat(_body_mat, body_color, recess_color, dark_color, 0.0045, 0.65, 0.78, 0.16)
	_trough_mat = _furniture_mat(_trough_mat, trough_color, trough_recess_color, trough_dark_color, 0.0038, 0.55, 0.64, 0.08)
	_back_mat = _furniture_mat(_back_mat, back_color, back_recess_color, dark_color, 0.0035, 0.55, 0.88, 0.14)
	var mmat := _metal_material()

	if _aquascape_mat == null:
		_aquascape_mat = StandardMaterial3D.new()
		_aquascape_mat.vertex_color_use_as_albedo = true
		_aquascape_mat.roughness = 0.88
		_aquascape_mat.metallic = 0.0
		_aquascape_mat.metallic_specular = 0.18

	if _glass_mat == null:
		_glass_mat = StandardMaterial3D.new()
		_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass_mat.albedo_color = Color(0.76, 0.96, 0.98, 0.06)
		_glass_mat.roughness = 0.24
		_glass_mat.metallic = 0.0
		_glass_mat.metallic_specular = 0.08
		_glass_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_glass_mat.render_priority = 1

	if _water_mat == null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = WATER_SHADER
		_water_mat.render_priority = 0

	if _fish_mat == null:
		_fish_mat = ShaderMaterial.new()
		_fish_mat.shader = FISH_SHADER
		_fish_mat.set_shader_parameter(&"paint_tex", PAINT_TEX)

	_grow_mat = _glow_material(_grow_mat, Color("#ffe6f7"), grow_bar_glow)
	_tank_light_mat = _glow_material(_tank_light_mat, Color("#b8f6ff"), tank_bar_glow)

	var model_root := get_node_or_null("Model")
	if model_root != null:
		for node in model_root.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			match mi.name:
				"CabinetBody":
					mi.material_override = _body_mat
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
					mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
				"Troughs":
					mi.material_override = _trough_mat
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
					mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
				"BackPanel":
					mi.material_override = _back_mat
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
					mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
				"BrushedMetal":
					mi.material_override = mmat
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
					mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
				"Aquascape":
					mi.material_override = _aquascape_mat
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
					mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
				"TankGlass":
					mi.material_override = _glass_mat
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				"TankWater":
					mi.material_override = _water_mat
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				"GrowLights":
					mi.material_override = _grow_mat
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				"TankLight":
					mi.material_override = _tank_light_mat
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


func _ensure_shelf_cards() -> void:
	if not is_inside_tree():
		return
	var cards_root := get_node_or_null("CardsModel")
	if cards_root == null:
		return

	var card_meshes := {}
	for node in cards_root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		card_meshes[mi.name] = mi.mesh

	var std_mesh: Mesh = card_meshes.get("PlantCardCluster")
	var trail_mesh: Mesh = card_meshes.get("PlantCardTrail")
	if std_mesh == null or trail_mesh == null:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 42

	# 3 depth layers per shelf: [x, y, z, scale_xz, scale_y, yaw, depth_shade, is_trail]
	var buckets := {}
	for spec in CARD_SPECIES:
		buckets[spec["key"]] = []

	var add_band := func(
		y_deck: float,
		n_cols: int,
		z_layers: Array,
		pick_fn: Callable,
		trail_front: bool,
	) -> void:
		for layer_idx in z_layers.size():
			var lz: float = z_layers[layer_idx]
			var count := n_cols if layer_idx != 1 else n_cols + 1
			for i in count:
				var frac := (float(i) + (0.0 if layer_idx != 1 else 0.0)) / float(maxi(count - 1, 1))
				var lx := lerpf(-0.81, 0.81, frac) + rng.randf_range(-0.015, 0.015)
				lx = clampf(lx, -0.82, 0.82)
				var skey: String = pick_fn.call(frac, layer_idx, i)
				var sxz := rng.randf_range(0.86, 1.04)
				var sy := rng.randf_range(0.92, 1.06) if layer_idx == 0 else rng.randf_range(0.86, 1.02)
				var yaw := rng.randf_range(-0.32, 0.32)
				var shade := 0.56 if layer_idx == 0 else (0.94 if layer_idx == 1 else 1.08)
				var use_trail := trail_front and layer_idx == z_layers.size() - 1
				buckets[skey].append([lx, y_deck, lz, sxz, sy, yaw, shade, use_trail])

	# Row 4 (Top — non-edible ornamental): green trailing foliage left/right + crimson coleus center
	add_band.call(
		2.408,
		10,
		[0.125, 0.175, 0.220],
		func(frac: float, _l: int, _i: int) -> String:
			return "ornamental_crimson" if (frac >= 0.34 and frac <= 0.66) else "ornamental_green",
		true,
	)

	# Row 3 (Edible — Lettuces): green butterhead left & right, deep purple Lollo Rosso center
	add_band.call(
		2.068,
		10,
		[0.125, 0.175, 0.220],
		func(frac: float, _l: int, _i: int) -> String:
			return "lettuce_purple" if (frac >= 0.32 and frac <= 0.68) else "lettuce_green",
		false,
	)

	# Row 2 (Edible — Cherry Tomatoes left half & Chili Peppers right half)
	add_band.call(
		1.728,
		10,
		[0.125, 0.175, 0.220],
		func(frac: float, _l: int, _i: int) -> String:
			return "cherry_tomato" if frac < 0.50 else "chili",
		false,
	)

	# Row 1 (Edible — Strawberries left half & Arugula right half)
	add_band.call(
		1.388,
		10,
		[0.125, 0.175, 0.220],
		func(frac: float, _l: int, _i: int) -> String:
			return "strawberry" if frac < 0.50 else "arugula",
		false,
	)

	# Row 0 (Bottom deeper tray on tank deck — Edible Mixed Garden across 4 depth rows)
	var r0_order: Array[String] = ["arugula", "lettuce_green", "lettuce_purple", "strawberry", "chili", "cherry_tomato"]
	add_band.call(
		1.062,
		11,
		[0.130, 0.185, 0.240, 0.288],
		func(frac: float, _l: int, _i: int) -> String:
			var idx := clampi(int(floor(frac * float(r0_order.size()))), 0, r0_order.size() - 1)
			return r0_order[idx],
		false,
	)

	var shelf_root := get_node_or_null("ShelfPlants") as Node3D
	if shelf_root == null:
		shelf_root = Node3D.new()
		shelf_root.name = "ShelfPlants"
		add_child(shelf_root)

	for spec in CARD_SPECIES:
		var key: String = spec["key"]
		if not _card_mats.has(key):
			_card_mats[key] = _card_material(spec["tex"], spec["tint"])
		var mat: ShaderMaterial = _card_mats[key]
		var entries: Array = buckets[key]

		var mm_node_name := "Shelf_%s" % key
		var mmi := shelf_root.get_node_or_null(mm_node_name) as MultiMeshInstance3D
		if mmi == null:
			mmi = MultiMeshInstance3D.new()
			mmi.name = mm_node_name
			shelf_root.add_child(mmi)

		var use_trail_mesh: bool = spec["trail_front"] and entries.any(func(e): return bool(e[7]))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = trail_mesh if use_trail_mesh else std_mesh
		mm.instance_count = entries.size()

		var xforms: Array[Transform3D] = []
		for idx in entries.size():
			var e: Array = entries[idx]
			var sxz: float = e[3]
			var sy: float = e[4]
			var yaw: float = e[5]
			var shade: float = e[6]
			var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(sxz, sy, sxz))
			var xf := Transform3D(basis, Vector3(e[0], e[1], e[2]))
			mm.set_instance_transform(idx, xf)
			xforms.append(xf)
			var jitter := rng.randf_range(0.94, 1.06)
			mm.set_instance_color(idx, Color(
				shade * jitter,
				shade * rng.randf_range(0.95, 1.05),
				shade * rng.randf_range(0.94, 1.04),
				1.0
			))

		mmi.multimesh = mm
		mmi.set_meta(&"instance_transforms", xforms)
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC


func _ensure_tank_plants() -> void:
	if not is_inside_tree():
		return
	var plants_root := get_node_or_null("PlantsModel")
	if plants_root == null:
		return

	var meshes := {}
	for node in plants_root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		meshes[mi.name] = mi.mesh

	var rng := RandomNumberGenerator.new()
	rng.seed = 77

	var tank_root := get_node_or_null("TankPlants") as Node3D
	if tank_root == null:
		tank_root = Node3D.new()
		tank_root.name = "TankPlants"
		add_child(tank_root)

	for tspec in TANK_PLANT_DEFS:
		var tkey: String = tspec["key"]
		var tmname: String = tspec["node"]
		var tmesh: Mesh = meshes.get(tmname)
		if tmesh == null:
			continue
		if not _tank_plant_mats.has(tkey):
			_tank_plant_mats[tkey] = _polyhaven_foliage_mat(
				tspec["diff"], tspec["nor"], tspec["tint"], 0.0080, 1.65, 0.24
			)
		var tmat: ShaderMaterial = _tank_plant_mats[tkey]
		var spots: Array = tspec["spots"]

		var tnode_name := "Tank_%s" % tmname
		var tmmi := tank_root.get_node_or_null(tnode_name) as MultiMeshInstance3D
		if tmmi == null:
			tmmi = MultiMeshInstance3D.new()
			tmmi.name = tnode_name
			tank_root.add_child(tmmi)

		var tmm := MultiMesh.new()
		tmm.transform_format = MultiMesh.TRANSFORM_3D
		tmm.use_colors = true
		tmm.mesh = tmesh
		tmm.instance_count = spots.size()

		var tsxz: Vector2 = tspec["sxz"]
		var tsy: Vector2 = tspec["sy"]
		var txforms: Array[Transform3D] = []
		for idx in spots.size():
			var pos: Vector3 = spots[idx]
			var sx := rng.randf_range(tsxz.x, tsxz.y)
			var sy := rng.randf_range(tsy.x, tsy.y)
			var sz := rng.randf_range(tsxz.x, tsxz.y)
			var yaw := rng.randf_range(0.0, TAU)
			var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(sx, sy, sz))
			var txf := Transform3D(basis, pos)
			tmm.set_instance_transform(idx, txf)
			txforms.append(txf)
			tmm.set_instance_color(idx, Color(
				rng.randf_range(0.88, 1.12),
				rng.randf_range(0.94, 1.16),
				rng.randf_range(0.86, 1.06),
				1.0
			))

		tmmi.multimesh = tmm
		tmmi.set_meta(&"instance_transforms", txforms)
		tmmi.material_override = tmat
		tmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		tmmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC


func _ensure_fish_school() -> void:
	if not is_inside_tree():
		return
	var koi_tmpl := get_node_or_null("Model/FishKoi") as MeshInstance3D
	var small_tmpl := get_node_or_null("Model/FishSmall") as MeshInstance3D
	if koi_tmpl == null or small_tmpl == null:
		return
	koi_tmpl.visible = false
	koi_tmpl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	small_tmpl.visible = false
	small_tmpl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var school := get_node_or_null("FishSchool") as Node3D
	if school == null:
		school = Node3D.new()
		school.name = "FishSchool"
		add_child(school)

	_fish_nodes.clear()
	for i in FISH_SPECS.size():
		var spec: Array = FISH_SPECS[i]
		var fname := "Fish%d" % i
		var mi := school.get_node_or_null(fname) as MeshInstance3D
		if mi == null:
			mi = MeshInstance3D.new()
			mi.name = fname
			school.add_child(mi)
		var is_koi: bool = spec[0]
		mi.mesh = koi_tmpl.mesh if is_koi else small_tmpl.mesh
		mi.material_override = _fish_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.set_instance_shader_parameter(&"body_length", 0.12 if is_koi else 0.075)
		mi.set_instance_shader_parameter(&"tint_shift", spec[6])
		_fish_nodes.append(mi)


func _ensure_bubbles() -> void:
	if not is_inside_tree():
		return
	var bubbles := get_node_or_null("AirBubbles") as Node3D
	if bubbles == null:
		bubbles = Node3D.new()
		bubbles.name = "AirBubbles"
		add_child(bubbles)

	if _bubble_mat == null:
		_bubble_mat = StandardMaterial3D.new()
		_bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bubble_mat.albedo_color = Color(0.84, 0.98, 1.0, 0.45)
		_bubble_mat.emission_enabled = true
		_bubble_mat.emission = Color("#b8f8ff")
		_bubble_mat.emission_energy_multiplier = 0.55
		_bubble_mat.roughness = 0.08

	_bubble_nodes.clear()
	var sphere := SphereMesh.new()
	sphere.radius = 0.0042
	sphere.height = 0.0084
	sphere.radial_segments = 6
	sphere.rings = 4
	for i in 14:
		var bname := "Bubble%d" % i
		var mi := bubbles.get_node_or_null(bname) as MeshInstance3D
		if mi == null:
			mi = MeshInstance3D.new()
			mi.name = bname
			bubbles.add_child(mi)
		mi.mesh = sphere
		mi.material_override = _bubble_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_bubble_nodes.append(mi)


func _fish_pos(spec: Array, t: float) -> Vector3:
	var c: Vector3 = spec[2]
	var r: Vector3 = spec[3]
	var w: Vector3 = spec[4]
	var ph: float = spec[5]
	return Vector3(
		c.x + sin(t * w.x + ph) * r.x,
		c.y + sin(t * w.y + ph * 1.3) * r.y,
		c.z + cos(t * w.z + ph * 0.7) * r.z,
	)


## Advance swimming fish and rising air bubbles by `dt` seconds (callable directly from tests).
func step_fish(dt: float) -> void:
	_swim_time += dt
	for i in _fish_nodes.size():
		var fish := _fish_nodes[i]
		var spec: Array = FISH_SPECS[i]
		var s: float = spec[1]
		var p0 := _fish_pos(spec, _swim_time - 0.04)
		var p := _fish_pos(spec, _swim_time)
		var p1 := _fish_pos(spec, _swim_time + 0.04)
		var vel := (p1 - p0) / 0.08
		if vel.length_squared() < 1e-6:
			vel = Vector3.RIGHT
		var fwd := vel.normalized()
		var acc := p1 - 2.0 * p + p0
		var side_approx := Vector3.UP.cross(fwd).normalized()
		var turn := clampf(acc.dot(side_approx) * 180.0, -0.25, 0.25)
		var up_tilted := (Vector3.UP + side_approx * turn).normalized()
		var right := up_tilted.cross(fwd).normalized()
		var up := fwd.cross(right).normalized()
		fish.position = p
		fish.basis = Basis(right, up, fwd).scaled(Vector3.ONE * s)
		fish.set_instance_shader_parameter(&"swim_phase", _swim_time * (5.8 if spec[0] else 8.2) + float(spec[5]))

	for i in _bubble_nodes.size():
		var b := _bubble_nodes[i]
		var frac := fposmod(_swim_time * 0.34 + float(i) / float(_bubble_nodes.size()), 1.0)
		var bx := -0.82 + sin(_swim_time * 3.1 + float(i) * 1.7) * 0.025 + ((float(i % 5) - 2.0) * 0.014)
		var by := lerpf(0.49, 0.90, frac)
		var bz := 0.12 + cos(_swim_time * 2.6 + float(i) * 1.1) * 0.015
		b.position = Vector3(bx, by, bz)
		b.scale = Vector3.ONE * lerpf(0.65, 1.25, frac)
