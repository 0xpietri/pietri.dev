@tool
class_name Desk
extends Node3D
## The studio's main desk (marcos, 2026-12-02): 3-drawer left pedestal, clean left side,
## discreet dark handles, open knee space on the right, sitting under the front window bay.

const SHADER := preload("res://look/inked_furniture.gdshader")
const PAINT_TEX := preload("res://assets/desk/desk_paint.webp")
const AO_TEX := preload("res://assets/desk/desk_ao.webp")

@export var body_color := Color("#585c82"):
	set(v):
		body_color = v
		_apply_material()
@export var recess_color := Color("#46496b"):
	set(v):
		recess_color = v
		_apply_material()
@export var dark_color := Color("#241e36"):
	set(v):
		dark_color = v
		_apply_material()
@export_range(0.0, 0.012, 0.0005) var ink_width := 0.0045:
	set(v):
		ink_width = v
		_apply_material()
@export_range(0.0, 1.0, 0.01) var ao_strength := 0.65:
	set(v):
		ao_strength = v
		_apply_material()
@export_range(0.0, 1.0, 0.01) var grime := 0.16:
	set(v):
		grime = v
		_apply_material()
@export_range(0.0, 1.0, 0.01) var roughness := 0.78:
	set(v):
		roughness = v
		_apply_material()
@export_range(0.0, 1.0, 0.01) var metallic := 0.08:
	set(v):
		metallic = v
		_apply_material()

var _mat: ShaderMaterial


func _ready() -> void:
	_apply_material()


func _material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.set_shader_parameter(&"paint_tex", PAINT_TEX)
		_mat.set_shader_parameter(&"ao_tex", AO_TEX)
	_mat.set_shader_parameter(&"body_color", body_color)
	_mat.set_shader_parameter(&"recess_color", recess_color)
	_mat.set_shader_parameter(&"dark_color", dark_color)
	_mat.set_shader_parameter(&"ink_width", ink_width)
	_mat.set_shader_parameter(&"ao_strength", ao_strength)
	_mat.set_shader_parameter(&"grime", grime)
	_mat.set_shader_parameter(&"roughness", roughness)
	_mat.set_shader_parameter(&"metallic", metallic)
	return _mat


func _apply_material() -> void:
	if not is_inside_tree():
		return
	var mat := _material()
	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
