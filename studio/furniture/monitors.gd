@tool
class_name Monitors
extends Node3D
## The studio's unified holographic workstation (marcos, 2026-12-02): a compact CNC-machined
## brushed-titanium 'pietri' console with a backlit soft-white brand emblem and real LogoLight,
## projecting one uniform soft cyan halo beneath a ~35" curved 16:9 Pop!_OS center display
## with a thin holographic border, one 9:16 left wing, and three stacked right modules.

const HARDWARE_SHADER := preload("res://look/brushed_metal.gdshader")
const METAL_ALBEDO_TEX := preload("res://assets/monitors/console_metal_albedo.webp")
const METAL_ROUGH_TEX := preload("res://assets/monitors/console_metal_roughness.webp")
const METAL_NORMAL_TEX := preload("res://assets/monitors/console_metal_normal.webp")
const AO_TEX := preload("res://assets/monitors/monitors_ao.webp")

const SCREEN_SHADER := preload("res://look/monitor_screen.gdshader")
const HOLO_SHADER := preload("res://look/hologram_screen.gdshader")
const HOLO_VOL_SHADER := preload("res://look/hologram_volume.gdshader")
const BEAM_SHADER := preload("res://look/hologram_beam.gdshader")
const BRAND_LIGHT_SHADER := preload("res://look/brand_light.gdshader")

const DEFAULT_CENTER_TEX := preload("res://assets/monitors/screen_center.webp")
const DEFAULT_HOLO_LEFT_TEX := preload("res://assets/monitors/holo_left.webp")
const DEFAULT_HOLO_RIGHT_TOP_TEX := preload("res://assets/monitors/holo_right_top.webp")
const DEFAULT_HOLO_RIGHT_MID_TEX := preload("res://assets/monitors/holo_right_mid.webp")
const DEFAULT_HOLO_RIGHT_BOT_TEX := preload("res://assets/monitors/holo_right_bot.webp")
const PIETRI_LOGO_TEX := preload("res://assets/monitors/pietri_logo.webp")

@export_group("Displays")
@export var center_screen_texture: Texture2D = DEFAULT_CENTER_TEX:
	set(v):
		center_screen_texture = v if v != null else DEFAULT_CENTER_TEX
		_apply_materials()
@export var left_holo_texture: Texture2D = DEFAULT_HOLO_LEFT_TEX:
	set(v):
		left_holo_texture = v if v != null else DEFAULT_HOLO_LEFT_TEX
		_apply_materials()
@export var right_top_holo_texture: Texture2D = DEFAULT_HOLO_RIGHT_TOP_TEX:
	set(v):
		right_top_holo_texture = v if v != null else DEFAULT_HOLO_RIGHT_TOP_TEX
		_apply_materials()
@export var right_mid_holo_texture: Texture2D = DEFAULT_HOLO_RIGHT_MID_TEX:
	set(v):
		right_mid_holo_texture = v if v != null else DEFAULT_HOLO_RIGHT_MID_TEX
		_apply_materials()
@export var right_bot_holo_texture: Texture2D = DEFAULT_HOLO_RIGHT_BOT_TEX:
	set(v):
		right_bot_holo_texture = v if v != null else DEFAULT_HOLO_RIGHT_BOT_TEX
		_apply_materials()
@export_range(0.0, 2.0, 0.01) var center_brightness := 0.96:
	set(v):
		center_brightness = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var center_reflection := 0.14:
	set(v):
		center_reflection = v
		_apply_materials()
@export var clean_capture_mode := false:
	set(v):
		clean_capture_mode = v
		_apply_materials()

@export_group("Holograms")
@export var show_holograms := true:
	set(v):
		show_holograms = v
		_apply_materials()
@export var animate_volumes := true
@export var holo_tint := Color("#7ff8ff"):
	set(v):
		holo_tint = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var holo_tint_mix := 0.18:
	set(v):
		holo_tint_mix = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var holo_opacity := 0.96:
	set(v):
		holo_opacity = v
		_apply_materials()
@export_range(0.1, 4.0, 0.01) var holo_brightness := 1.85:
	set(v):
		holo_brightness = v
		_apply_materials()
@export_range(0.1, 4.0, 0.01) var volume_brightness := 1.65:
	set(v):
		volume_brightness = v
		_apply_materials()

@export_group("Brand & Hardware")
@export var logo_light_color := Color("#f6f8ff"):
	set(v):
		logo_light_color = v
		_apply_materials()
@export_range(0.0, 4.0, 0.05) var logo_glow := 0.88:
	set(v):
		logo_glow = v
		_apply_materials()
@export_range(0.0, 1.5, 0.005) var logo_light_energy := 0.010:
	set(v):
		logo_light_energy = v
		_apply_materials()
@export var metal_color := Color("#a4aac0"):
	set(v):
		metal_color = v
		_apply_materials()
@export var anodized_color := Color("#030306"):
	set(v):
		anodized_color = v
		_apply_materials()
@export var dark_color := Color("#12111a"):
	set(v):
		dark_color = v
		_apply_materials()
@export_range(0.0, 0.010, 0.0002) var ink_width := 0.0016:
	set(v):
		ink_width = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var ao_strength := 0.50:
	set(v):
		ao_strength = v
		_apply_materials()
@export_range(0.05, 1.0, 0.01) var roughness_min := 0.15:
	set(v):
		roughness_min = v
		_apply_materials()
@export_range(0.05, 1.0, 0.01) var roughness_max := 0.33:
	set(v):
		roughness_max = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var metallic := 0.93:
	set(v):
		metallic = v
		_apply_materials()
@export_range(0.0, 1.0, 0.01) var anisotropy_amount := 0.72:
	set(v):
		anisotropy_amount = v
		_apply_materials()

var _hw_mat: ShaderMaterial
var _center_mat: ShaderMaterial
var _center_frame_mat: ShaderMaterial
var _empty_tex: ImageTexture
var _holo_mats := {}
var _vol_mat: ShaderMaterial
var _beam_mat: ShaderMaterial
var _badge_mat: ShaderMaterial
var _emitter_mat: StandardMaterial3D
var _spin_nodes: Array[Node3D] = []
var _logo_light: OmniLight3D


func _ready() -> void:
	_ensure_logo_light()
	_apply_materials()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not animate_volumes or not show_holograms:
		return
	for node in _spin_nodes:
		if is_instance_valid(node):
			node.rotate_object_local(Vector3.UP, delta * 0.35)


func set_center_texture(tex: Texture2D) -> void:
	center_screen_texture = tex


func set_holo_texture(side: StringName, tex: Texture2D) -> void:
	match side:
		&"left":
			left_holo_texture = tex
		&"right", &"right_top":
			right_top_holo_texture = tex
		&"right_mid":
			right_mid_holo_texture = tex
		&"right_bot":
			right_bot_holo_texture = tex


func _ensure_logo_light() -> void:
	_logo_light = get_node_or_null("LogoLight") as OmniLight3D
	if _logo_light == null:
		_logo_light = OmniLight3D.new()
		_logo_light.name = "LogoLight"
		add_child(_logo_light)
	_logo_light.position = Vector3(0.0, 0.032, 0.090)
	_logo_light.light_color = logo_light_color
	_logo_light.light_energy = logo_light_energy
	_logo_light.light_specular = 0.12
	_logo_light.light_size = 0.12
	_logo_light.omni_range = 0.32
	_logo_light.omni_attenuation = 1.4
	_logo_light.shadow_enabled = false


func _hardware_material() -> ShaderMaterial:
	if _hw_mat == null:
		_hw_mat = ShaderMaterial.new()
		_hw_mat.shader = HARDWARE_SHADER
		_hw_mat.set_shader_parameter(&"albedo_tex", METAL_ALBEDO_TEX)
		_hw_mat.set_shader_parameter(&"roughness_tex", METAL_ROUGH_TEX)
		_hw_mat.set_shader_parameter(&"normal_tex", METAL_NORMAL_TEX)
		_hw_mat.set_shader_parameter(&"ao_tex", AO_TEX)
		_hw_mat.set_shader_parameter(&"bevel_m", 0.0018)
	_hw_mat.set_shader_parameter(&"metal_color", metal_color)
	_hw_mat.set_shader_parameter(&"anodized_color", anodized_color)
	_hw_mat.set_shader_parameter(&"dark_color", dark_color)
	_hw_mat.set_shader_parameter(&"ink_width", ink_width)
	_hw_mat.set_shader_parameter(&"ao_strength", ao_strength)
	_hw_mat.set_shader_parameter(&"roughness_min", roughness_min)
	_hw_mat.set_shader_parameter(&"roughness_max", roughness_max)
	_hw_mat.set_shader_parameter(&"metallic", metallic)
	_hw_mat.set_shader_parameter(&"anisotropy_amount", anisotropy_amount)
	return _hw_mat


func _center_material() -> ShaderMaterial:
	if _center_mat == null:
		_center_mat = ShaderMaterial.new()
		_center_mat.shader = SCREEN_SHADER
	_center_mat.set_shader_parameter(&"screen_tex", center_screen_texture)
	_center_mat.set_shader_parameter(&"brightness", center_brightness)
	_center_mat.set_shader_parameter(&"reflection", 0.0 if clean_capture_mode else center_reflection)
	return _center_mat


func _center_frame_material() -> ShaderMaterial:
	if _empty_tex == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		_empty_tex = ImageTexture.create_from_image(img)
	if _center_frame_mat == null:
		_center_frame_mat = ShaderMaterial.new()
		_center_frame_mat.shader = HOLO_SHADER
	_center_frame_mat.set_shader_parameter(&"screen_tex", _empty_tex)
	_center_frame_mat.set_shader_parameter(&"holo_tint", holo_tint)
	_center_frame_mat.set_shader_parameter(&"base_opacity", 0.0)
	_center_frame_mat.set_shader_parameter(&"content_opacity", 0.0)
	_center_frame_mat.set_shader_parameter(&"fresnel_boost", 0.0)
	_center_frame_mat.set_shader_parameter(&"scanline_strength", 0.0)
	_center_frame_mat.set_shader_parameter(&"brightness", 1.35)
	_center_frame_mat.set_shader_parameter(&"aspect", 0.782 / 0.43875)
	_center_frame_mat.set_shader_parameter(&"border_width", 0.0055)
	return _center_frame_mat


func _holo_material(key: String, tex: Texture2D, aspect: float, height_m: float) -> ShaderMaterial:
	var mat: ShaderMaterial = _holo_mats.get(key)
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = HOLO_SHADER
		_holo_mats[key] = mat
	var scale_h := 0.43875 / height_m
	mat.set_shader_parameter(&"screen_tex", tex)
	mat.set_shader_parameter(&"holo_tint", holo_tint)
	mat.set_shader_parameter(&"tint_mix", holo_tint_mix)
	mat.set_shader_parameter(&"content_opacity", holo_opacity)
	mat.set_shader_parameter(&"brightness", holo_brightness)
	mat.set_shader_parameter(&"aspect", aspect)
	mat.set_shader_parameter(&"border_width", 0.0075 * scale_h)
	mat.set_shader_parameter(&"scanline_density", 180.0 / scale_h)
	return mat


func _volume_material() -> ShaderMaterial:
	if _vol_mat == null:
		_vol_mat = ShaderMaterial.new()
		_vol_mat.shader = HOLO_VOL_SHADER
	_vol_mat.set_shader_parameter(&"brightness", volume_brightness)
	return _vol_mat


func _beam_material() -> ShaderMaterial:
	if _beam_mat == null:
		_beam_mat = ShaderMaterial.new()
		_beam_mat.shader = BEAM_SHADER
	_beam_mat.set_shader_parameter(&"beam_color", holo_tint)
	return _beam_mat


func _badge_material() -> ShaderMaterial:
	if _badge_mat == null:
		_badge_mat = ShaderMaterial.new()
		_badge_mat.shader = BRAND_LIGHT_SHADER
		_badge_mat.set_shader_parameter(&"logo_tex", PIETRI_LOGO_TEX)
	_badge_mat.set_shader_parameter(&"light_color", logo_light_color)
	_badge_mat.set_shader_parameter(&"glow_energy", logo_glow)
	return _badge_mat


func _emitter_material() -> StandardMaterial3D:
	if _emitter_mat == null:
		_emitter_mat = StandardMaterial3D.new()
		_emitter_mat.emission_enabled = true
		_emitter_mat.emission_energy_multiplier = 2.0
		_emitter_mat.roughness = 0.2
	_emitter_mat.albedo_color = holo_tint
	_emitter_mat.emission = holo_tint
	return _emitter_mat


func _apply_materials() -> void:
	if not is_inside_tree():
		return
	_ensure_logo_light()
	var hw := _hardware_material()
	var ctr := _center_material()
	var ctr_frame := _center_frame_material()
	var hl := _holo_material("left", left_holo_texture, 0.5625, 0.43875)
	var hrt := _holo_material("right_top", right_top_holo_texture, 1.4625, 0.16875)
	var hrm := _holo_material("right_mid", right_mid_holo_texture, 2.1094, 0.117)
	var hrb := _holo_material("right_bot", right_bot_holo_texture, 2.1094, 0.117)
	var vol := _volume_material()
	var beam := _beam_material()
	var badge := _badge_material()
	var emitter := _emitter_material()
	_spin_nodes.clear()

	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		match mi.name:
			"Hardware":
				mi.material_override = hw
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"ScreenCenter":
				mi.material_override = ctr
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"ScreenCenterFrame":
				mi.material_override = ctr_frame
				mi.visible = show_holograms and not clean_capture_mode
				mi.sorting_offset = -0.02
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"BrandBadge":
				mi.material_override = badge
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"EmitterGlow":
				mi.material_override = emitter
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"HoloLeft":
				mi.material_override = hl
				mi.visible = show_holograms
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"HoloRightTop":
				mi.material_override = hrt
				mi.visible = show_holograms
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"HoloRightMid":
				mi.material_override = hrm
				mi.visible = show_holograms
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"HoloRightBot":
				mi.material_override = hrb
				mi.visible = show_holograms
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"HoloVolLeft", "HoloVolRightTop":
				mi.material_override = vol
				mi.visible = show_holograms
				mi.sorting_offset = 0.05
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				_spin_nodes.append(mi)
			"HoloVolRightMid", "HoloVolRightBot":
				mi.material_override = vol
				mi.visible = show_holograms
				mi.sorting_offset = 0.05
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"HoloBeam":
				mi.material_override = beam
				mi.visible = show_holograms
				mi.sorting_offset = -0.1
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
