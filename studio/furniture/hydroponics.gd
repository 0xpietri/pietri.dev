@tool
class_name Hydroponics
extends Node3D
## Integrated floating aquaponics + corner technical L-module (marcos, 2026-12-03):
## - Relocated panoramic floating pecera (+X wall under diagonal console, y=0.18..1.05 m)
##   with Poly Haven aquatic flora, animated koi/tetra fish & rising air bubbles
## - Corner matte dark metal service drawer block (world_x=2.38..3.00, world_z=3.723..4.365)
##   whose drawers slide out beneath the relocated fold-up desayunador bar
## - 43.3-deg diagonal console (y=1.05..1.39 m) with 4 centered telemetry holograms
## - 4 connected L-shaped hydroponic shelves & grow lights meeting Kitchen flush at wz=3.508

const FURNITURE_SHADER := preload("res://look/inked_furniture.gdshader")
const METAL_SHADER := preload("res://look/brushed_metal.gdshader")
const POLYHAVEN_FOLIAGE_SHADER := preload("res://look/polyhaven_foliage.gdshader")
const CARD_SHADER := preload("res://look/foliage_card.gdshader")
const WATER_SHADER := preload("res://look/aquarium_water.gdshader")
const FISH_SHADER := preload("res://look/fish.gdshader")
const HOLO_SHADER := preload("res://look/hologram_screen.gdshader")

const PAINT_TEX := preload("res://assets/desk/desk_paint.webp")
const METAL_ALBEDO_TEX := preload("res://assets/monitors/console_metal_albedo.webp")
const METAL_ROUGH_TEX := preload("res://assets/monitors/console_metal_roughness.webp")
const METAL_NORMAL_TEX := preload("res://assets/monitors/console_metal_normal.webp")
const PIPE_ALBEDO_TEX := preload("res://assets/hydroponics/pipe_metal_albedo.webp")
const PIPE_ROUGH_TEX := preload("res://assets/hydroponics/pipe_metal_roughness.webp")
const PIPE_NORMAL_TEX := preload("res://assets/hydroponics/pipe_metal_normal.webp")
const AO_TEX := preload("res://assets/hydroponics/hydroponics_ao.webp")

const HOLO_TEXTURES := {
	"HoloPanel0": preload("res://assets/hydroponics/holo_water.webp"),
	"HoloPanel1": preload("res://assets/hydroponics/holo_nutrients.webp"),
	"HoloPanel2": preload("res://assets/hydroponics/holo_climate.webp"),
	"HoloPanel3": preload("res://assets/hydroponics/holo_system.webp"),
}

const TANK_PLANT_DEFS := [
	{
		"key": "fern",
		"node": "PlantFern",
		"diff": preload("res://assets/hydroponics/plants/fern_diff.webp"),
		"nor": preload("res://assets/hydroponics/plants/fern_nor.webp"),
		"tint": Color(0.82, 1.16, 0.86),
		"spots": [
			Vector3(-0.92, 0.382, 0.16), Vector3(-0.78, 0.382, 0.22),
			Vector3(-0.62, 0.382, 0.16), Vector3(-0.42, 0.382, 0.22), Vector3(-0.20, 0.384, 0.15),
			Vector3(0.02, 0.382, 0.21), Vector3(0.24, 0.384, 0.16), Vector3(0.46, 0.382, 0.20),
			Vector3(0.68, 0.384, 0.17), Vector3(0.86, 0.382, 0.22),
		],
		"sxz": Vector2(0.56, 0.80),
		"sy": Vector2(0.85, 1.20),
	},
	{
		"key": "airy_shrub",
		"node": "PlantAiryShrub",
		"diff": preload("res://assets/hydroponics/plants/airy_shrub_diff.webp"),
		"nor": preload("res://assets/hydroponics/plants/airy_shrub_nor.webp"),
		"tint": Color(0.86, 1.20, 0.84),
		"spots": [
			Vector3(-0.96, 0.384, 0.14), Vector3(-0.82, 0.386, 0.12),
			Vector3(-0.68, 0.384, 0.14), Vector3(-0.52, 0.386, 0.12), Vector3(-0.32, 0.384, 0.14),
			Vector3(-0.10, 0.386, 0.13), Vector3(0.12, 0.386, 0.14), Vector3(0.36, 0.384, 0.13),
			Vector3(0.56, 0.386, 0.15), Vector3(0.76, 0.386, 0.13), Vector3(0.90, 0.384, 0.15),
			Vector3(-0.28, 0.380, 0.25), Vector3(0.42, 0.380, 0.25),
		],
		"sxz": Vector2(0.84, 1.12),
		"sy": Vector2(0.88, 1.30),
	},
]

# Fish school inside the prolonged +X pecera (lx in [-0.96, +0.94], ly in [0.42, 0.94], lz in [0.09, 0.54]):
# [is_koi, scale, center, radii, freqs, phase, tint]
const FISH_SPECS := [
	[true, 1.34, Vector3(-0.48, 0.72, 0.32), Vector3(0.36, 0.08, 0.10), Vector3(0.39, 0.62, 0.54), 0.3, Vector3(1.06, 0.94, 0.88)],
	[true, 1.24, Vector3(0.18, 0.68, 0.34), Vector3(0.32, 0.08, 0.10), Vector3(0.33, 0.54, 0.61), 2.1, Vector3(1.02, 1.00, 0.90)],
	[true, 1.20, Vector3(0.52, 0.76, 0.30), Vector3(0.26, 0.07, 0.09), Vector3(-0.36, 0.49, 0.52), 4.0, Vector3(1.10, 0.86, 0.78)],
	[true, 1.15, Vector3(-0.18, 0.62, 0.36), Vector3(0.46, 0.07, 0.09), Vector3(0.28, -0.58, 0.47), 1.3, Vector3(1.00, 0.98, 0.92)],
	[true, 1.12, Vector3(0.42, 0.79, 0.33), Vector3(0.30, 0.07, 0.09), Vector3(-0.31, 0.52, -0.49), 5.2, Vector3(1.08, 0.90, 0.84)],
	[false, 1.02, Vector3(-0.72, 0.78, 0.33), Vector3(0.20, 0.07, 0.09), Vector3(0.56, 0.82, 0.71), 0.7, Vector3(1.04, 0.98, 0.90)],
	[false, 0.94, Vector3(-0.14, 0.66, 0.29), Vector3(0.24, 0.07, 0.09), Vector3(-0.52, 0.76, 0.67), 3.1, Vector3(1.08, 0.90, 0.82)],
	[false, 0.98, Vector3(0.16, 0.77, 0.35), Vector3(0.28, 0.08, 0.10), Vector3(0.48, -0.71, 0.68), 5.0, Vector3(1.02, 1.02, 0.86)],
	[false, 0.90, Vector3(0.48, 0.65, 0.31), Vector3(0.26, 0.07, 0.09), Vector3(-0.54, 0.84, 0.69), 1.8, Vector3(1.06, 0.93, 0.86)],
	[false, 0.95, Vector3(0.68, 0.73, 0.34), Vector3(0.16, 0.07, 0.09), Vector3(0.51, 0.68, -0.62), 2.7, Vector3(1.00, 1.00, 0.90)],
	[false, 0.91, Vector3(0.04, 0.58, 0.32), Vector3(0.34, 0.06, 0.09), Vector3(0.44, -0.64, 0.58), 3.9, Vector3(1.07, 0.95, 0.88)],
	[false, 0.88, Vector3(-0.52, 0.83, 0.35), Vector3(0.34, 0.06, 0.08), Vector3(-0.47, 0.73, -0.61), 0.9, Vector3(1.03, 0.99, 0.86)],
]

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

@export_group("Cabinet & Frame (Synced with Kitchen)")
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

@export_group("Hydroponic Troughs")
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

@export_group("Aluminum Conduit")
@export var pipe_color := Color("#7e87a4"):
	set(v):
		pipe_color = v
		_apply_materials()
@export var pipe_collar_color := Color("#34394e"):
	set(v):
		pipe_collar_color = v
		_apply_materials()
@export var pipe_dark_color := Color("#12131e"):
	set(v):
		pipe_dark_color = v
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

@export_group("Technical Matte Metal")
@export var tech_color := Color("#2b2e40"):
	set(v):
		tech_color = v
		_apply_materials()
@export var tech_anodized := Color("#161724"):
	set(v):
		tech_anodized = v
		_apply_materials()
@export var tech_dark := Color("#0c0c14"):
	set(v):
		tech_dark = v
		_apply_materials()
@export_range(0.05, 1.0, 0.01) var tech_roughness_min := 0.62:
	set(v):
		tech_roughness_min = v
		_apply_materials()
@export_range(0.05, 1.0, 0.01) var tech_roughness_max := 0.80:
	set(v):
		tech_roughness_max = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var tech_metallic := 0.42:
	set(v):
		tech_metallic = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var tech_anisotropy := 0.18:
	set(v):
		tech_anisotropy = v
		_apply_materials()
@export_range(0.0, 0.010, 0.0002) var tech_ink_width := 0.0024:
	set(v):
		tech_ink_width = v
		_apply_materials()

@export_group("Holograms & Lighting")
@export var show_holograms := true:
	set(v):
		show_holograms = v
		_apply_materials()
@export var holo_tint := Color("#7ff8ff"):
	set(v):
		holo_tint = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var holo_tint_mix := 0.18:
	set(v):
		holo_tint_mix = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var holo_opacity := 0.94:
	set(v):
		holo_opacity = v
		_apply_materials()
@export_range(0.1, 4.0, 0.01) var holo_brightness := 1.75:
	set(v):
		holo_brightness = v
		_apply_materials()
@export_range(0.0, 2.0, 0.02) var tank_light_energy := 0.28:
	set(v):
		tank_light_energy = v
		_ensure_lights()
@export_range(0.0, 1.5, 0.02) var shelf_light_energy := 0.14:
	set(v):
		shelf_light_energy = v
		_ensure_lights()
@export_range(0.0, 1.0, 0.01) var underglow_energy := 0.18:
	set(v):
		underglow_energy = v
		_ensure_lights()
@export_range(0.2, 4.0, 0.05) var tank_bar_glow := 0.55:
	set(v):
		tank_bar_glow = v
		_apply_materials()
@export_range(0.2, 4.0, 0.05) var grow_bar_glow := 1.05:
	set(v):
		grow_bar_glow = v
		_apply_materials()
@export_range(0.1, 6.0, 0.1) var cyan_glow := 1.35:
	set(v):
		cyan_glow = v
		_apply_materials()
@export var show_shelf_plants := false:
	set(v):
		show_shelf_plants = v
		_ensure_shelf_cards()
@export var animate_fish := true

var _body_mat: ShaderMaterial
var _trough_mat: ShaderMaterial
var _pipe_mat: ShaderMaterial
var _metal_mat: ShaderMaterial
var _tech_mat: ShaderMaterial
var _aquascape_mat: StandardMaterial3D
var _tank_glass_mat: StandardMaterial3D
var _water_mat: ShaderMaterial
var _fish_mat: ShaderMaterial
var _tank_light_mat: StandardMaterial3D
var _grow_mat: StandardMaterial3D
var _cyan_mat: StandardMaterial3D
var _bubble_mat: StandardMaterial3D
var _holo_mats: Dictionary = {}
var _card_mats: Dictionary = {}
var _tank_plant_mats: Dictionary = {}

var _fish_nodes: Array[MeshInstance3D] = []
var _bubble_nodes: Array[MeshInstance3D] = []
var _swim_time := 1.4


func _ready() -> void:
	_ensure_lights()
	_apply_materials()
	_ensure_tank_plants()
	_ensure_shelf_cards()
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

	# Clean up stale legacy lights if present.
	for c in get_children():
		if c is OmniLight3D and (c.name == "TankLight4" or c.name.begins_with("ShelfLight4_")):
			remove_child(c)
			c.queue_free()

	# Internal zero-specular aquarium fill lights across prolonged +X pecera.
	var tank_xs := [-0.84, -0.42, 0.00, 0.42, 0.84]
	for i in tank_xs.size():
		_upsert_omni(
			"TankLight_%d" % i,
			Vector3(tank_xs[i], 0.88, 0.30),
			Color("#c8f8ff"),
			tank_light_energy,
			1.20,
			0.0,
			0.0,
			1.25,
		)

	# 3 evenly spaced zero-specular OmniLight3Ds along +X wall + return lights for L-arms.
	var grow_ys := [1.74, 2.08, 2.43, 2.86]
	var grow_zs := [0.16, 0.16, 0.16, 0.24]
	var xs := [-0.60, 0.08, 0.78]
	var top_xs := [-0.65, 0.08, 0.78]
	for i in grow_ys.size():
		var row_xs := top_xs if i == 3 else xs
		for k in row_xs.size():
			_upsert_omni(
				"ShelfLight%d_%d" % [i, k],
				Vector3(row_xs[k], grow_ys[i], grow_zs[i]),
				Color("#ffdef4"),
				shelf_light_energy,
				1.05,
				0.0,
				0.0,
				1.35,
			)
	var ret_xs := [1.29, 1.17, 1.03]
	for i in ret_xs.size():
		_upsert_omni(
			"ShelfReturnLight_%d" % i,
			Vector3(ret_xs[i], grow_ys[i], 0.44),
			Color("#ffdef4"),
			shelf_light_energy,
			1.05,
			0.0,
			0.0,
			1.35,
		)

	# Continuous floating cyan underglow spanning prolonged pecera and corner drawer block.
	var under_xs := [-0.82, -0.15, 0.55, 1.36]
	for i in under_xs.size():
		_upsert_omni(
			"UnderGlow_%d" % i,
			Vector3(under_xs[i], 0.12, 0.36),
			Color("#7ff8ff"),
			underglow_energy * 0.90,
			1.70,
			0.25,
			0.20,
			1.40,
		)
	# Soft zero-specular wash revealing corner technical drawers under the fold-up desayunador.
	_upsert_omni(
		"CornerDrawerGlow",
		Vector3(1.36, 0.68, 0.80),
		Color("#8beeff"),
		underglow_energy * 0.55,
		1.25,
		0.0,
		0.0,
		1.25,
	)

	# Soft zero-specular holographic console accent wash (centered over the 4 panels).
	for i in 2:
		var hx := -0.52 if i == 0 else 0.52
		_upsert_omni(
			"HoloGlow_%d" % i,
			Vector3(hx, 1.24, 0.56),
			Color("#7ff8ff"),
			0.12,
			1.00,
			0.0,
			0.0,
			1.30,
		)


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


func _tech_material() -> ShaderMaterial:
	if _tech_mat == null:
		_tech_mat = ShaderMaterial.new()
		_tech_mat.shader = METAL_SHADER
		_tech_mat.set_shader_parameter(&"albedo_tex", METAL_ALBEDO_TEX)
		_tech_mat.set_shader_parameter(&"roughness_tex", METAL_ROUGH_TEX)
		_tech_mat.set_shader_parameter(&"normal_tex", METAL_NORMAL_TEX)
		_tech_mat.set_shader_parameter(&"ao_tex", AO_TEX)
		_tech_mat.set_shader_parameter(&"bevel_m", 0.0040)
	_tech_mat.set_shader_parameter(&"metal_color", tech_color)
	_tech_mat.set_shader_parameter(&"anodized_color", tech_anodized)
	_tech_mat.set_shader_parameter(&"dark_color", tech_dark)
	_tech_mat.set_shader_parameter(&"roughness_min", tech_roughness_min)
	_tech_mat.set_shader_parameter(&"roughness_max", tech_roughness_max)
	_tech_mat.set_shader_parameter(&"metallic", tech_metallic)
	_tech_mat.set_shader_parameter(&"anisotropy_amount", tech_anisotropy)
	_tech_mat.set_shader_parameter(&"ink_width", tech_ink_width)
	_tech_mat.set_shader_parameter(&"ao_strength", 0.65)
	return _tech_mat


func _pipe_material() -> ShaderMaterial:
	if _pipe_mat == null:
		_pipe_mat = ShaderMaterial.new()
		_pipe_mat.shader = METAL_SHADER
		_pipe_mat.set_shader_parameter(&"albedo_tex", PIPE_ALBEDO_TEX)
		_pipe_mat.set_shader_parameter(&"roughness_tex", PIPE_ROUGH_TEX)
		_pipe_mat.set_shader_parameter(&"normal_tex", PIPE_NORMAL_TEX)
		_pipe_mat.set_shader_parameter(&"ao_tex", AO_TEX)
		_pipe_mat.set_shader_parameter(&"albedo_mean", Color(0.74, 0.77, 0.83))
		_pipe_mat.set_shader_parameter(&"tile_m", 0.14)
		_pipe_mat.set_shader_parameter(&"bevel_m", 0.0020)
	_pipe_mat.set_shader_parameter(&"metal_color", pipe_color)
	_pipe_mat.set_shader_parameter(&"anodized_color", pipe_collar_color)
	_pipe_mat.set_shader_parameter(&"dark_color", pipe_dark_color)
	_pipe_mat.set_shader_parameter(&"metallic", 0.90)
	_pipe_mat.set_shader_parameter(&"roughness_min", 0.14)
	_pipe_mat.set_shader_parameter(&"roughness_max", 0.30)
	_pipe_mat.set_shader_parameter(&"anodized_metallic", 0.86)
	_pipe_mat.set_shader_parameter(&"anodized_roughness", 0.28)
	_pipe_mat.set_shader_parameter(&"anodized_specular", 0.72)
	_pipe_mat.set_shader_parameter(&"anisotropy_amount", 0.76)
	_pipe_mat.set_shader_parameter(&"normal_strength", 0.26)
	_pipe_mat.set_shader_parameter(&"ink_width", 0.0024)
	_pipe_mat.set_shader_parameter(&"ao_strength", 0.62)
	return _pipe_mat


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


func _holo_material(node_name: String, tex: Texture2D) -> ShaderMaterial:
	var m: ShaderMaterial = _holo_mats.get(node_name)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = HOLO_SHADER
		_holo_mats[node_name] = m
	m.set_shader_parameter(&"screen_tex", tex)
	m.set_shader_parameter(&"holo_tint", holo_tint)
	m.set_shader_parameter(&"tint_mix", holo_tint_mix)
	m.set_shader_parameter(&"base_opacity", 0.22)
	m.set_shader_parameter(&"content_opacity", holo_opacity)
	m.set_shader_parameter(&"brightness", holo_brightness)
	m.set_shader_parameter(&"border_width", 0.011)
	m.set_shader_parameter(&"scanline_density", 140.0)
	m.set_shader_parameter(&"scanline_strength", 0.08)
	m.set_shader_parameter(&"fresnel_boost", 0.25)
	m.set_shader_parameter(&"flicker", 0.018)
	m.set_shader_parameter(&"aspect", 1.331)
	return m


func _apply_materials() -> void:
	if not is_inside_tree():
		return
	_body_mat = _furniture_mat(_body_mat, body_color, recess_color, dark_color, 0.0045, 0.65, 0.78, 0.16)
	_trough_mat = _furniture_mat(_trough_mat, trough_color, trough_recess_color, trough_dark_color, 0.0038, 0.55, 0.64, 0.08)
	var mmat := _metal_material()
	var tmat := _tech_material()
	var pmat := _pipe_material()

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

	_tank_light_mat = _glow_material(_tank_light_mat, Color("#b8f6ff"), tank_bar_glow)
	_grow_mat = _glow_material(_grow_mat, Color("#ffe6f7"), grow_bar_glow)
	_cyan_mat = _glow_material(_cyan_mat, Color("#7ff8ff"), cyan_glow)

	var model_root := get_node_or_null("Model")
	if model_root == null:
		return
	for node in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if HOLO_TEXTURES.has(mi.name):
			mi.visible = show_holograms
			mi.material_override = _holo_material(mi.name, HOLO_TEXTURES[mi.name])
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			continue
		match mi.name:
			"CabinetBody":
				mi.material_override = _body_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"TechMetal":
				mi.material_override = tmat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"Troughs":
				mi.material_override = _trough_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"HydroPipe":
				mi.material_override = pmat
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
				mi.material_override = _tank_glass_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"TankWater":
				mi.material_override = _water_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"TankLight":
				mi.material_override = _tank_light_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"GrowLights":
				mi.material_override = _grow_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"GlowCyan":
				mi.material_override = _cyan_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


func _ensure_shelf_cards() -> void:
	if not is_inside_tree():
		return
	var shelf_existing := get_node_or_null("ShelfPlants") as Node3D
	if not show_shelf_plants:
		if shelf_existing != null:
			remove_child(shelf_existing)
			shelf_existing.queue_free()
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
	rng.seed = 42

	var buckets := {}
	for spec in CARD_SPECIES:
		buckets[spec["key"]] = []

	var add_band := func(
		y_deck: float,
		n_cols: int,
		x_span: Vector2,
		z_layers: Array,
		pick_fn: Callable,
		trail_front: bool,
	) -> void:
		for layer_idx in z_layers.size():
			var lz: float = z_layers[layer_idx]
			var count := n_cols if layer_idx != 1 else n_cols + 1
			for i in count:
				var frac := float(i) / float(maxi(count - 1, 1))
				var lx := lerpf(x_span.x, x_span.y, frac) + rng.randf_range(-0.012, 0.012)
				lx = clampf(lx, x_span.x - 0.01, x_span.y + 0.01)
				var skey: String = pick_fn.call(frac, layer_idx, i)
				var sxz := rng.randf_range(0.84, 1.00)
				var sy := rng.randf_range(0.90, 1.04) if layer_idx == 0 else rng.randf_range(0.84, 0.98)
				var yaw := rng.randf_range(-0.32, 0.32)
				var shade := 0.56 if layer_idx == 0 else (0.94 if layer_idx == 1 else 1.08)
				var use_trail := trail_front and layer_idx == z_layers.size() - 1
				buckets[skey].append([lx, y_deck, lz, sxz, sy, yaw, shade, use_trail])

	# Shelf 3 (Top L-bay — non-edible trailing ornamental): green trailing foliage + crimson coleus center
	add_band.call(
		2.685,
		9,
		Vector2(-0.85, 0.65),
		[0.145, 0.205, 0.265],
		func(frac: float, _l: int, _i: int) -> String:
			return "ornamental_crimson" if (frac >= 0.34 and frac <= 0.66) else "ornamental_green",
		true,
	)

	# Shelf 2 (Edible — Lettuces): green butterhead left & right, deep purple Lollo Rosso center
	add_band.call(
		2.238,
		9,
		Vector2(-0.74, 0.62),
		[0.065, 0.130, 0.195],
		func(frac: float, _l: int, _i: int) -> String:
			return "lettuce_purple" if (frac >= 0.32 and frac <= 0.68) else "lettuce_green",
		false,
	)

	# Shelf 1 (Edible — Cherry Tomatoes left half & Chili Peppers right half)
	add_band.call(
		1.893,
		9,
		Vector2(-0.74, 0.62),
		[0.065, 0.130, 0.195],
		func(frac: float, _l: int, _i: int) -> String:
			return "cherry_tomato" if frac < 0.50 else "chili",
		false,
	)

	# Shelf 0 (Edible — Strawberries left half & Arugula right half)
	add_band.call(
		1.548,
		9,
		Vector2(-0.74, 0.62),
		[0.065, 0.130, 0.195],
		func(frac: float, _l: int, _i: int) -> String:
			return "strawberry" if frac < 0.50 else "arugula",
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
	for i in 16:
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
		var bx := 0.76 + sin(_swim_time * 3.1 + float(i) * 1.7) * 0.024 + ((float(i % 4) - 1.5) * 0.015)
		var by := lerpf(0.41, 0.96, frac)
		var bz := 0.14 + cos(_swim_time * 2.6 + float(i) * 1.1) * 0.018
		b.position = Vector3(bx, by, bz)
		b.scale = Vector3.ONE * lerpf(0.65, 1.25, frac)
