@tool
class_name BarStool
extends Node3D
## Futuristic Option B cantilevered bar stool (marcos, 2026-12-03):
## continuous brushed-titanium sled frame + swept backrest cradle arms,
## and warm terracotta boucle cushions using the shared studio upholstery shader.

const FABRIC_SHADER := preload("res://look/inked_fabric.gdshader")
const METAL_SHADER := preload("res://look/brushed_metal.gdshader")
const FABRIC_TEX := preload("res://textures/fabric_terracotta.webp")
const METAL_ALBEDO_TEX := preload("res://assets/monitors/console_metal_albedo.webp")
const METAL_ROUGH_TEX := preload("res://assets/monitors/console_metal_roughness.webp")
const METAL_NORMAL_TEX := preload("res://assets/monitors/console_metal_normal.webp")
const AO_TEX := preload("res://assets/stool/stool_ao.webp")

@export_group("Upholstery")
@export var fabric_color := Color("#c2684c"):
	set(v):
		fabric_color = v
		_apply_materials()
@export var recess_color := Color("#a6513d"):
	set(v):
		recess_color = v
		_apply_materials()
@export var dark_color := Color("#381f24"):
	set(v):
		dark_color = v
		_apply_materials()
@export var sheen_color := Color("#eba185"):
	set(v):
		sheen_color = v
		_apply_materials()
@export_range(0.0, 0.6, 0.01) var sheen_strength := 0.14:
	set(v):
		sheen_strength = v
		_apply_materials()
@export_range(0.0, 0.010, 0.0002) var fabric_ink_width := 0.0012:
	set(v):
		fabric_ink_width = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var fabric_ao_strength := 0.60:
	set(v):
		fabric_ao_strength = v
		_apply_materials()
@export_range(0.5, 1.0, 0.01) var fabric_roughness := 0.92:
	set(v):
		fabric_roughness = v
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
@export_range(0.0, 1.0, 0.01) var metal_ao_strength := 0.52:
	set(v):
		metal_ao_strength = v
		_apply_materials()

var _fabric_mat: ShaderMaterial
var _metal_mat: ShaderMaterial


func _ready() -> void:
	_apply_materials()


func _fabric_material() -> ShaderMaterial:
	if _fabric_mat == null:
		_fabric_mat = ShaderMaterial.new()
		_fabric_mat.shader = FABRIC_SHADER
		_fabric_mat.set_shader_parameter(&"fabric_tex", FABRIC_TEX)
		_fabric_mat.set_shader_parameter(&"ao_tex", AO_TEX)
	_fabric_mat.set_shader_parameter(&"fabric_color", fabric_color)
	_fabric_mat.set_shader_parameter(&"recess_color", recess_color)
	_fabric_mat.set_shader_parameter(&"dark_color", dark_color)
	_fabric_mat.set_shader_parameter(&"sheen_color", sheen_color)
	_fabric_mat.set_shader_parameter(&"sheen_strength", sheen_strength)
	_fabric_mat.set_shader_parameter(&"ink_width", fabric_ink_width)
	_fabric_mat.set_shader_parameter(&"ao_strength", fabric_ao_strength)
	_fabric_mat.set_shader_parameter(&"roughness", fabric_roughness)
	return _fabric_mat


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


func _apply_materials() -> void:
	if not is_inside_tree():
		return
	var fmat := _fabric_material()
	var mmat := _metal_material()

	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		match mi.name:
			"Upholstery":
				mi.material_override = fmat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"BrushedMetal":
				mi.material_override = mmat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
