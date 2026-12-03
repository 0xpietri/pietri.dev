@tool
class_name Kitchen
extends Node3D
## The floating futuristic kitchen + cantilevered desayunador (marcos, 2026-12-02):
## zero legs below 18 cm, flush push-to-open drawers with brushed-titanium gola channels,
## double-drawer dishwasher, workstation sink + gooseneck faucet, 4-drawer under-counter
## fridge/freezer, built-in oven + downdraft induction cooktop, flush planter trough at 1.05 m,
## and cantilevered desayunador wing with wireless inductive charging pads.

const FURNITURE_SHADER := preload("res://look/inked_furniture.gdshader")
const METAL_SHADER := preload("res://look/brushed_metal.gdshader")
const PAINT_TEX := preload("res://assets/desk/desk_paint.webp")
const METAL_ALBEDO_TEX := preload("res://assets/monitors/console_metal_albedo.webp")
const METAL_ROUGH_TEX := preload("res://assets/monitors/console_metal_roughness.webp")
const METAL_NORMAL_TEX := preload("res://assets/monitors/console_metal_normal.webp")
const AO_TEX := preload("res://assets/kitchen/kitchen_ao.webp")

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

@export_group("Lighting")
@export_range(0.0, 1.0, 0.01) var underglow_energy := 0.18:
	set(v):
		underglow_energy = v
		_ensure_underglow_lights()
@export_range(0.1, 6.0, 0.1) var cyan_glow := 1.35:
	set(v):
		cyan_glow = v
		_apply_materials()
@export_range(0.0, 3.0, 0.05) var riser_glow := 0.55:
	set(v):
		riser_glow = v
		_apply_materials()
@export_range(0.1, 6.0, 0.1) var pink_glow := 1.9:
	set(v):
		pink_glow = v
		_apply_materials()

var _body_mat: ShaderMaterial
var _top_mat: ShaderMaterial
var _metal_mat: ShaderMaterial
var _glass_mat: StandardMaterial3D
var _cyan_mat: StandardMaterial3D
var _riser_mat: StandardMaterial3D
var _pink_mat: StandardMaterial3D


func _ready() -> void:
	_ensure_underglow_lights()
	_apply_materials()


func _ensure_underglow_lights() -> void:
	if not is_inside_tree():
		return
	var specs := [
		["UnderGlowLeft", Vector3(-2.15, 0.12, -0.35), 1.8, underglow_energy],
		["UnderGlowMid", Vector3(-0.55, 0.12, -0.35), 1.8, underglow_energy],
		["UnderGlowBar", Vector3(1.02, 0.12, -0.45), 1.5, underglow_energy],
		["BarWingGlow", Vector3(1.02, 0.90, -1.25), 1.5, underglow_energy * 0.67],
	]
	for spec in specs:
		var light_name: String = spec[0]
		var l := get_node_or_null(light_name) as OmniLight3D
		if l == null:
			l = OmniLight3D.new()
			l.name = light_name
			add_child(l)
		l.position = spec[1]
		l.light_color = Color("#7ff8ff")
		l.light_energy = spec[3]
		l.light_specular = 0.25
		l.light_size = 0.20
		l.omni_range = spec[2]
		l.omni_attenuation = 1.4
		l.shadow_enabled = false


func _body_material() -> ShaderMaterial:
	if _body_mat == null:
		_body_mat = ShaderMaterial.new()
		_body_mat.shader = FURNITURE_SHADER
		_body_mat.set_shader_parameter(&"paint_tex", PAINT_TEX)
		_body_mat.set_shader_parameter(&"ao_tex", AO_TEX)
	_body_mat.set_shader_parameter(&"body_color", body_color)
	_body_mat.set_shader_parameter(&"recess_color", recess_color)
	_body_mat.set_shader_parameter(&"dark_color", dark_color)
	_body_mat.set_shader_parameter(&"ink_width", body_ink_width)
	_body_mat.set_shader_parameter(&"ao_strength", body_ao_strength)
	_body_mat.set_shader_parameter(&"grime", 0.16)
	_body_mat.set_shader_parameter(&"roughness", body_roughness)
	_body_mat.set_shader_parameter(&"metallic", body_metallic)
	return _body_mat


func _top_material() -> ShaderMaterial:
	if _top_mat == null:
		_top_mat = ShaderMaterial.new()
		_top_mat.shader = FURNITURE_SHADER
		_top_mat.set_shader_parameter(&"paint_tex", PAINT_TEX)
		_top_mat.set_shader_parameter(&"ao_tex", AO_TEX)
	_top_mat.set_shader_parameter(&"body_color", top_color)
	_top_mat.set_shader_parameter(&"recess_color", top_recess_color)
	_top_mat.set_shader_parameter(&"dark_color", top_dark_color)
	_top_mat.set_shader_parameter(&"ink_width", top_ink_width)
	_top_mat.set_shader_parameter(&"ao_strength", top_ao_strength)
	_top_mat.set_shader_parameter(&"grime", 0.12)
	_top_mat.set_shader_parameter(&"roughness", top_roughness)
	_top_mat.set_shader_parameter(&"metallic", top_metallic)
	return _top_mat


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
	var bmat := _body_material()
	var tmat := _top_material()
	var mmat := _metal_material()
	var gmat := _glass_material()
	_cyan_mat = _glow_material(_cyan_mat, Color("#7ff8ff"), cyan_glow)
	_riser_mat = _glow_material(_riser_mat, Color("#7ff8ff"), riser_glow)
	_pink_mat = _glow_material(_pink_mat, Color("#ff6fb0"), pink_glow)

	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		match mi.name:
			"CabinetBody":
				mi.material_override = bmat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"Countertop":
				mi.material_override = tmat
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
			"GlowCyan":
				mi.material_override = _cyan_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"GlowRiser":
				mi.material_override = _riser_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"GlowPink":
				mi.material_override = _pink_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
