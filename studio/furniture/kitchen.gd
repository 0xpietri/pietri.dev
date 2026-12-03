@tool
class_name Kitchen
extends Node3D
## Redesigned floating futuristic kitchen (marcos, 2026-12-03):
## - Tall floating fridge on -X copying the 20-deg back wall slant (up to 2.00 m)
## - Slimmed floating counter with dishwasher, 24 cm deep sink, drawers, oven & domino hob
## - Panoramic 2.05 m floating pecera running behind & past the desayunador with a flush glass
##   top lid at 1.05 m, Poly Haven aquatic plants, animated swimming fish & rising bubbles
## - Stretched cantilevered desayunador aligned with the hydroponics midpoint
## - Symmetric upper floating hydroponic shelf at 2.45 m with trailing ornamental foliage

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
const AO_TEX := preload("res://assets/kitchen/kitchen_ao.webp")

const ORNAMENTAL_GREEN_TEX := preload("res://assets/hydroponics/cards/ornamental_green.webp")
const ORNAMENTAL_CRIMSON_TEX := preload("res://assets/hydroponics/cards/ornamental_crimson.webp")

const TANK_PLANT_DEFS := [
	{
		"key": "fern",
		"node": "PlantFern",
		"diff": preload("res://assets/hydroponics/plants/fern_diff.webp"),
		"nor": preload("res://assets/hydroponics/plants/fern_nor.webp"),
		"tint": Color(0.82, 1.16, 0.86),
		"spots": [
			Vector3(0.60, 0.385, -0.20), Vector3(0.80, 0.385, -0.24), Vector3(1.02, 0.385, -0.19),
			Vector3(1.24, 0.385, -0.21), Vector3(1.48, 0.385, -0.19), Vector3(1.74, 0.385, -0.22),
			Vector3(1.98, 0.385, -0.20), Vector3(2.18, 0.385, -0.23), Vector3(2.30, 0.385, -0.19),
		],
		"sxz": Vector2(0.56, 0.82),
		"sy": Vector2(0.85, 1.25),
	},
	{
		"key": "airy_shrub",
		"node": "PlantAiryShrub",
		"diff": preload("res://assets/hydroponics/plants/airy_shrub_diff.webp"),
		"nor": preload("res://assets/hydroponics/plants/airy_shrub_nor.webp"),
		"tint": Color(0.86, 1.20, 0.84),
		"spots": [
			Vector3(0.58, 0.388, -0.15), Vector3(0.72, 0.390, -0.14), Vector3(0.90, 0.388, -0.16),
			Vector3(1.08, 0.390, -0.14), Vector3(1.28, 0.390, -0.15), Vector3(1.44, 0.388, -0.17),
			Vector3(1.62, 0.390, -0.14), Vector3(1.82, 0.390, -0.15), Vector3(1.96, 0.388, -0.17),
			Vector3(2.12, 0.390, -0.14), Vector3(2.26, 0.390, -0.15), Vector3(1.16, 0.385, -0.26),
			Vector3(1.70, 0.385, -0.26),
		],
		"sxz": Vector2(0.85, 1.18),
		"sy": Vector2(0.90, 1.38),
	},
]

# Fish school inside the panoramic pecera (lx in [0.46, 2.40], ly in [0.40, 0.96], lz in [-0.62, -0.07]):
# [is_koi, scale, center, radii, freqs, phase, tint]
const FISH_SPECS := [
	[true, 1.40, Vector3(0.88, 0.72, -0.34), Vector3(0.32, 0.08, 0.11), Vector3(0.38, 0.62, 0.54), 0.3, Vector3(1.06, 0.94, 0.88)],
	[true, 1.28, Vector3(1.48, 0.68, -0.36), Vector3(0.42, 0.08, 0.12), Vector3(0.33, 0.54, 0.61), 2.1, Vector3(1.02, 1.00, 0.90)],
	[true, 1.22, Vector3(1.94, 0.76, -0.32), Vector3(0.32, 0.07, 0.10), Vector3(-0.36, 0.49, 0.52), 4.0, Vector3(1.10, 0.86, 0.78)],
	[true, 1.18, Vector3(1.20, 0.62, -0.38), Vector3(0.52, 0.07, 0.11), Vector3(0.28, -0.58, 0.47), 1.3, Vector3(1.00, 0.98, 0.92)],
	[true, 1.14, Vector3(1.72, 0.79, -0.35), Vector3(0.45, 0.07, 0.10), Vector3(-0.31, 0.52, -0.49), 5.2, Vector3(1.08, 0.90, 0.84)],
	[false, 1.04, Vector3(0.72, 0.78, -0.35), Vector3(0.18, 0.07, 0.10), Vector3(0.56, 0.82, 0.71), 0.7, Vector3(1.04, 0.98, 0.90)],
	[false, 0.95, Vector3(1.05, 0.66, -0.31), Vector3(0.26, 0.07, 0.09), Vector3(-0.52, 0.76, 0.67), 3.1, Vector3(1.08, 0.90, 0.82)],
	[false, 0.98, Vector3(1.40, 0.77, -0.37), Vector3(0.34, 0.08, 0.11), Vector3(0.48, -0.71, 0.68), 5.0, Vector3(1.02, 1.02, 0.86)],
	[false, 0.90, Vector3(1.82, 0.65, -0.33), Vector3(0.30, 0.07, 0.10), Vector3(-0.54, 0.84, 0.69), 1.8, Vector3(1.06, 0.93, 0.86)],
	[false, 0.96, Vector3(2.14, 0.73, -0.36), Vector3(0.18, 0.07, 0.10), Vector3(0.51, 0.68, -0.62), 2.7, Vector3(1.00, 1.00, 0.90)],
	[false, 0.92, Vector3(1.56, 0.58, -0.34), Vector3(0.46, 0.06, 0.11), Vector3(0.44, -0.64, 0.58), 3.9, Vector3(1.07, 0.95, 0.88)],
	[false, 0.88, Vector3(1.08, 0.83, -0.37), Vector3(0.36, 0.06, 0.09), Vector3(-0.47, 0.73, -0.61), 0.9, Vector3(1.03, 0.99, 0.86)],
]

@export_group("Cabinet Body")
@export var body_color := Color("#585c82"):
	set(v):
		body_color = v
		_apply_materials()
@export var recess_color := Color("#46496b"):
	set(v):
		recess_color = v
		_apply_materials()
@export var dark_color := Color("#241e36"):
	set(v):
		dark_color = v
		_apply_materials()
@export_range(0.0, 0.012, 0.0005) var body_ink_width := 0.0045:
	set(v):
		body_ink_width = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var body_ao_strength := 0.65:
	set(v):
		body_ao_strength = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var body_roughness := 0.78:
	set(v):
		body_roughness = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var body_metallic := 0.08:
	set(v):
		body_metallic = v
		_apply_materials()

@export_group("Countertop")
@export var top_color := Color("#73779e"):
	set(v):
		top_color = v
		_apply_materials()
@export var top_recess_color := Color("#5a5e84"):
	set(v):
		top_recess_color = v
		_apply_materials()
@export var top_dark_color := Color("#2b2740"):
	set(v):
		top_dark_color = v
		_apply_materials()
@export_range(0.0, 0.012, 0.0005) var top_ink_width := 0.0040:
	set(v):
		top_ink_width = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var top_ao_strength := 0.58:
	set(v):
		top_ao_strength = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var top_roughness := 0.72:
	set(v):
		top_roughness = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var top_metallic := 0.08:
	set(v):
		top_metallic = v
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
@export_range(0.0, 0.010, 0.0002) var metal_ink_width := 0.0018:
	set(v):
		metal_ink_width = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var metal_ao_strength := 0.55:
	set(v):
		metal_ao_strength = v
		_apply_materials()

@export_group("Lighting & Animation")
@export_range(0.0, 1.0, 0.01) var underglow_energy := 0.18:
	set(v):
		underglow_energy = v
		_ensure_lights()
@export_range(0.0, 2.0, 0.02) var tank_light_energy := 0.28:
	set(v):
		tank_light_energy = v
		_ensure_lights()
@export_range(0.0, 1.5, 0.02) var upper_light_energy := 0.16:
	set(v):
		upper_light_energy = v
		_ensure_lights()
@export_range(0.1, 6.0, 0.1) var cyan_glow := 1.35:
	set(v):
		cyan_glow = v
		_apply_materials()
@export_range(0.1, 6.0, 0.1) var pink_glow := 1.9:
	set(v):
		pink_glow = v
		_apply_materials()
@export_range(0.2, 4.0, 0.05) var tank_bar_glow := 0.55:
	set(v):
		tank_bar_glow = v
		_apply_materials()
@export_range(0.2, 4.0, 0.05) var upper_bar_glow := 0.90:
	set(v):
		upper_bar_glow = v
		_apply_materials()
@export var show_upper_plants := false:
	set(v):
		show_upper_plants = v
		_ensure_upper_plants()
@export var animate_fish := true

var _body_mat: ShaderMaterial
var _top_mat: ShaderMaterial
var _metal_mat: ShaderMaterial
var _glass_mat: StandardMaterial3D
var _tank_glass_mat: StandardMaterial3D
var _aquascape_mat: StandardMaterial3D
var _water_mat: ShaderMaterial
var _fish_mat: ShaderMaterial
var _cyan_mat: StandardMaterial3D
var _pink_mat: StandardMaterial3D
var _tank_light_mat: StandardMaterial3D
var _upper_light_mat: StandardMaterial3D
var _bubble_mat: StandardMaterial3D
var _card_mats: Dictionary = {}
var _tank_plant_mats: Dictionary = {}

var _fish_nodes: Array[MeshInstance3D] = []
var _bubble_nodes: Array[MeshInstance3D] = []
var _swim_time := 1.4


func _ready() -> void:
	_ensure_lights()
	_apply_materials()
	_ensure_tank_plants()
	_ensure_upper_plants()
	_ensure_fish_school()
	_ensure_bubbles()
	step_fish(0.0)


func _process(delta: float) -> void:
	if not animate_fish or (Engine.is_editor_hint() and not is_inside_tree()):
		return
	step_fish(delta)


func _upsert_omni(
	light_name: String,
	pos: Vector3,
	col: Color,
	energy: float,
	omni_range: float,
	specular: float = 0.0,
	size: float = 0.0,
	atten: float = 1.35,
) -> void:
	var l := get_node_or_null(light_name) as OmniLight3D
	if l == null:
		l = OmniLight3D.new()
		l.name = light_name
		add_child(l)
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.light_specular = specular
	l.light_size = size
	l.omni_range = omni_range
	l.omni_attenuation = atten
	l.shadow_enabled = false


func _ensure_lights() -> void:
	if not is_inside_tree():
		return
	var under_specs := [
		["UnderGlowLeft", Vector3(-2.55, 0.12, -0.35), 1.8, underglow_energy],
		["UnderGlowMid", Vector3(-1.15, 0.12, -0.35), 1.8, underglow_energy],
		["UnderGlowRight", Vector3(0.25, 0.12, -0.35), 1.8, underglow_energy],
		["UnderGlowTank", Vector3(1.55, 0.12, -0.35), 1.8, underglow_energy],
		["BarWingGlow", Vector3(0.825, 0.90, -1.60), 1.7, underglow_energy * 0.72],
	]
	for spec in under_specs:
		_upsert_omni(spec[0], spec[1], Color("#7ff8ff"), spec[3], spec[2], 0.25, 0.20, 1.4)

	var tank_xs := [0.72, 1.18, 1.66, 2.14]
	for i in tank_xs.size():
		_upsert_omni(
			"TankLight_%d" % i,
			Vector3(tank_xs[i], 0.88, -0.30),
			Color("#c8f8ff"),
			tank_light_energy,
			1.25,
			0.0,
			0.0,
			1.25,
		)

	var upper_count := 15
	for c in get_children():
		if c is OmniLight3D and c.name.begins_with("UpperShelfLight_"):
			var idx_str: String = c.name.trim_prefix("UpperShelfLight_")
			if not idx_str.is_valid_int() or int(idx_str) >= upper_count:
				remove_child(c)
				c.queue_free()
	for i in upper_count:
		var lx := lerpf(-2.625, 2.625, float(i) / float(upper_count - 1))
		_upsert_omni(
			"UpperShelfLight_%d" % i,
			Vector3(lx, 2.82, -0.86),
			Color("#ffdef4"),
			upper_light_energy * 0.26,
			1.65,
			0.0,
			0.0,
			0.55,
		)


func _furniture_material(
	cur: ShaderMaterial,
	col: Color,
	rec: Color,
	drk: Color,
	ink_w: float,
	ao_str: float,
	grime_v: float,
	rough: float,
	metal: float,
) -> ShaderMaterial:
	var m := cur if cur != null else ShaderMaterial.new()
	m.shader = FURNITURE_SHADER
	m.set_shader_parameter(&"paint_tex", PAINT_TEX)
	m.set_shader_parameter(&"ao_tex", AO_TEX)
	m.set_shader_parameter(&"body_color", col)
	m.set_shader_parameter(&"recess_color", rec)
	m.set_shader_parameter(&"dark_color", drk)
	m.set_shader_parameter(&"ink_width", ink_w)
	m.set_shader_parameter(&"ao_strength", ao_str)
	m.set_shader_parameter(&"grime", grime_v)
	m.set_shader_parameter(&"roughness", rough)
	m.set_shader_parameter(&"metallic", metal)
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
	_metal_mat.set_shader_parameter(&"ink_width", metal_ink_width)
	_metal_mat.set_shader_parameter(&"ao_strength", metal_ao_strength)
	return _metal_mat


func _glass_material() -> StandardMaterial3D:
	if _glass_mat == null:
		_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color("#07060d")
	_glass_mat.roughness = 0.92
	_glass_mat.metallic = 0.0
	_glass_mat.metallic_specular = 0.02
	_glass_mat.clearcoat_enabled = false
	return _glass_mat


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
	_body_mat = _furniture_material(
		_body_mat, body_color, recess_color, dark_color,
		body_ink_width, body_ao_strength, 0.16, body_roughness, body_metallic,
	)
	_top_mat = _furniture_material(
		_top_mat, top_color, top_recess_color, top_dark_color,
		top_ink_width, top_ao_strength, 0.12, top_roughness, top_metallic,
	)
	var mmat := _metal_material()
	var gmat := _glass_material()

	if _aquascape_mat == null:
		_aquascape_mat = StandardMaterial3D.new()
		_aquascape_mat.vertex_color_use_as_albedo = true
		_aquascape_mat.roughness = 0.88
		_aquascape_mat.metallic = 0.0
		_aquascape_mat.metallic_specular = 0.18

	if _tank_glass_mat == null:
		_tank_glass_mat = StandardMaterial3D.new()
		_tank_glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tank_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_tank_glass_mat.albedo_color = Color(0.76, 0.96, 0.98, 0.045)
		_tank_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_tank_glass_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_tank_glass_mat.render_priority = 1

	if _water_mat == null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = WATER_SHADER
		_water_mat.render_priority = 0

	if _fish_mat == null:
		_fish_mat = ShaderMaterial.new()
		_fish_mat.shader = FISH_SHADER
		_fish_mat.set_shader_parameter(&"paint_tex", PAINT_TEX)

	_cyan_mat = _glow_material(_cyan_mat, Color("#7ff8ff"), cyan_glow)
	_pink_mat = _glow_material(_pink_mat, Color("#ff6fb0"), pink_glow)
	_tank_light_mat = _glow_material(_tank_light_mat, Color("#b8f6ff"), tank_bar_glow)
	_upper_light_mat = _glow_material(_upper_light_mat, Color("#ffe6f7"), upper_bar_glow)

	var model_root := get_node_or_null("Model")
	if model_root == null:
		return
	for node in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		match mi.name:
			"CabinetBody":
				mi.material_override = _body_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"Countertop":
				mi.material_override = _top_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"BrushedMetal":
				mi.material_override = mmat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"GlassAppliances":
				mi.material_override = gmat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"Aquascape":
				mi.material_override = _aquascape_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"TankGlass":
				mi.material_override = _tank_glass_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"TankWater":
				mi.material_override = _water_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"GlowCyan":
				mi.material_override = _cyan_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"GlowPink":
				mi.material_override = _pink_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"TankLight":
				mi.material_override = _tank_light_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"UpperGrowLight":
				mi.material_override = _upper_light_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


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
	rng.seed = 91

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
			var m := ShaderMaterial.new()
			m.shader = POLYHAVEN_FOLIAGE_SHADER
			m.set_shader_parameter(&"albedo_tex", tspec["diff"])
			m.set_shader_parameter(&"normal_tex", tspec["nor"])
			m.set_shader_parameter(&"paint_tex", PAINT_TEX)
			m.set_shader_parameter(&"tint_color", tspec["tint"])
			m.set_shader_parameter(&"sway_amount", 0.0080)
			m.set_shader_parameter(&"sway_speed", 1.65)
			m.set_shader_parameter(&"backlight_strength", 0.26)
			_tank_plant_mats[tkey] = m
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


func _ensure_upper_plants() -> void:
	if not is_inside_tree():
		return
	var upper_existing := get_node_or_null("UpperPlants") as Node3D
	if not show_upper_plants:
		if upper_existing != null:
			remove_child(upper_existing)
			upper_existing.queue_free()
		var cards_hide := get_node_or_null("CardsModel")
		if cards_hide != null:
			for node in cards_hide.find_children("*", "MeshInstance3D", true, false):
				(node as MeshInstance3D).visible = false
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
	rng.seed = 63

	var specs := {
		"ornamental_green": {"tex": ORNAMENTAL_GREEN_TEX, "tint": Color(1.04, 1.08, 1.00)},
		"ornamental_crimson": {"tex": ORNAMENTAL_CRIMSON_TEX, "tint": Color(1.12, 0.98, 1.04)},
	}
	var buckets := {"ornamental_green": [], "ornamental_crimson": []}

	# Upper trough runs lx in [-2.65, +2.65], lz in [-0.735, -0.515], grow deck at y = 2.542.
	# Dense lush canopy + cascading hanging vines draping below the front lip.
	var n_cols := 34
	var layers := [
		{"lz": -0.56, "y": 2.538, "pitch": 0.00, "shade": 0.65, "sxz": 1.05, "sy": 1.08, "drape": false},
		{"lz": -0.64, "y": 2.536, "pitch": -0.14, "shade": 0.94, "sxz": 1.08, "sy": 1.12, "drape": false},
		{"lz": -0.71, "y": 2.520, "pitch": -0.42, "shade": 1.08, "sxz": 1.05, "sy": 1.15, "drape": false},
		{"lz": -0.735, "y": 2.515, "pitch": -2.05, "shade": 1.02, "sxz": 1.04, "sy": 1.25, "drape": true},
	]
	for layer in layers:
		var lz: float = layer["lz"]
		var ly: float = layer["y"]
		var pitch: float = layer["pitch"]
		var shade: float = layer["shade"]
		var bsxz: float = layer["sxz"]
		var bsy: float = layer["sy"]
		var is_drape: bool = layer["drape"]
		for i in n_cols:
			var frac := float(i) / float(n_cols - 1)
			var lx := lerpf(-2.54, 2.54, frac) + rng.randf_range(-0.022, 0.022)
			lx = clampf(lx, -2.56, 2.56)
			# Symmetric crimson accents in the crown flanked by lush cascading green pothos vines.
			var skey := "ornamental_crimson" if (not is_drape and absf(lx) < 0.72 and i % 3 == 0) else "ornamental_green"
			var sxz := bsxz * rng.randf_range(0.92, 1.12)
			var sy := bsy * rng.randf_range(0.94, 1.14)
			var yaw := PI + rng.randf_range(-0.30, 0.30)
			buckets[skey].append([lx, ly, lz, sxz, sy, yaw, pitch, shade])

	var upper_root := get_node_or_null("UpperPlants") as Node3D
	if upper_root == null:
		upper_root = Node3D.new()
		upper_root.name = "UpperPlants"
		add_child(upper_root)

	for skey in specs:
		var spec: Dictionary = specs[skey]
		if not _card_mats.has(skey):
			var cm := ShaderMaterial.new()
			cm.shader = CARD_SHADER
			cm.set_shader_parameter(&"albedo_tex", spec["tex"])
			cm.set_shader_parameter(&"tint_color", spec["tint"])
			cm.set_shader_parameter(&"sway_amount", 0.0022)
			cm.set_shader_parameter(&"sway_speed", 1.05)
			cm.set_shader_parameter(&"backlight_strength", 0.38)
			_card_mats[skey] = cm
		var entries: Array = buckets[skey]

		var mmi_name := "Upper_%s" % skey
		var mmi := upper_root.get_node_or_null(mmi_name) as MultiMeshInstance3D
		if mmi == null:
			mmi = MultiMeshInstance3D.new()
			mmi.name = mmi_name
			upper_root.add_child(mmi)

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = trail_mesh
		mm.instance_count = entries.size()

		var xforms: Array[Transform3D] = []
		for idx in entries.size():
			var e: Array = entries[idx]
			var basis := (
				Basis(Vector3.RIGHT, float(e[6]))
				* Basis(Vector3.UP, float(e[5]))
			).scaled(Vector3(float(e[3]), float(e[4]), float(e[3])))
			var xf := Transform3D(basis, Vector3(float(e[0]), float(e[1]), float(e[2])))
			mm.set_instance_transform(idx, xf)
			xforms.append(xf)
			var shade: float = e[7]
			mm.set_instance_color(idx, Color(
				shade * rng.randf_range(0.94, 1.06),
				shade * rng.randf_range(0.95, 1.05),
				shade * rng.randf_range(0.94, 1.04),
				1.0
			))

		mmi.multimesh = mm
		mmi.set_meta(&"instance_transforms", xforms)
		mmi.material_override = _card_mats[skey]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC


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
	for i in 18:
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
		var bx := 2.24 + sin(_swim_time * 3.1 + float(i) * 1.7) * 0.025 + ((float(i % 5) - 2.0) * 0.016)
		var by := lerpf(0.41, 0.96, frac)
		var bz := -0.14 + cos(_swim_time * 2.6 + float(i) * 1.1) * 0.018
		b.position = Vector3(bx, by, bz)
		b.scale = Vector3.ONE * lerpf(0.65, 1.25, frac)
