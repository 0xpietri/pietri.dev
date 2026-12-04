@tool
class_name MateSet
extends Node3D
## Clean unbranded Stanley-style thermos (with rear handle and opposite curved OLED
## telemetry display) + brushed-aluminum calabaza mate with yerba, ornate silver
## bombilla, and subtle rising steam on the studio desayunador.

const FURNITURE_SHADER := preload("res://look/inked_furniture.gdshader")
const SPUN_METAL_SHADER := preload("res://look/spun_metal.gdshader")
const ORGANIC_SHADER := preload("res://look/mate_organic.gdshader")
const LED_SHADER := preload("res://look/termo_led.gdshader")
const STEAM_SHADER := preload("res://look/mate_steam.gdshader")

const PAINT_TEX := preload("res://assets/desk/desk_paint.webp")
const METAL_ALBEDO_TEX := preload("res://assets/hydroponics/pipe_metal_albedo.webp")
const METAL_ROUGH_TEX := preload("res://assets/hydroponics/pipe_metal_roughness.webp")
const METAL_NORMAL_TEX := preload("res://assets/hydroponics/pipe_metal_normal.webp")

const AO_TEX := preload("res://assets/mate_set/mate_set_ao.webp")
const YERBA_ALBEDO_TEX := preload("res://assets/mate_set/yerba_albedo.webp")
const YERBA_NORMAL_TEX := preload("res://assets/mate_set/yerba_normal.webp")
const CALABAZA_ALBEDO_TEX := preload("res://assets/mate_set/calabaza_albedo.webp")
const TERMO_LED_TEX := preload("res://assets/mate_set/termo_led.webp")

@export_group("Termo")
@export var termo_body_color := Color("#1b2236"):
	set(v):
		termo_body_color = v
		_apply_materials()
@export var termo_recess_color := Color("#131828"):
	set(v):
		termo_recess_color = v
		_apply_materials()
@export var termo_dark_color := Color("#14141d"):
	set(v):
		termo_dark_color = v
		_apply_materials()
@export var termo_steel_color := Color("#b8c0d4"):
	set(v):
		termo_steel_color = v
		_apply_materials()
@export_range(0.2, 2.0, 0.05) var led_brightness := 1.05:
	set(v):
		led_brightness = v
		_apply_materials()

@export_group("Mate")
@export var mate_aluminum_color := Color("#cfd6e6"):
	set(v):
		mate_aluminum_color = v
		_apply_materials()
@export var bombilla_silver_color := Color("#dce2f0"):
	set(v):
		bombilla_silver_color = v
		_apply_materials()
@export_range(0.0, 0.4, 0.01) var steam_opacity := 0.10:
	set(v):
		steam_opacity = v
		_apply_materials()

var _termo_body_mat: ShaderMaterial
var _termo_steel_mat: ShaderMaterial
var _termo_led_mat: ShaderMaterial
var _mate_metal_mat: ShaderMaterial
var _mate_bombilla_mat: ShaderMaterial
var _calabaza_mat: ShaderMaterial
var _yerba_mat: ShaderMaterial
var _steam_mat: ShaderMaterial


func _ready() -> void:
	_ensure_steam()
	_ensure_led_light()
	_apply_materials()


func _ensure_steam() -> void:
	if not is_inside_tree():
		return
	var steam := get_node_or_null("MateSteam") as MeshInstance3D
	if steam == null:
		steam = MeshInstance3D.new()
		steam.name = "MateSteam"
		add_child(steam)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var height := 0.145
	var w_bot := 0.024
	var w_top := 0.036
	var v_segs := 6
	var angles := [0.0, deg_to_rad(60.0), deg_to_rad(120.0)]

	for ang in angles:
		var dir_x := cos(ang)
		var dir_z := sin(ang)
		var normal := Vector3(-dir_z, 0.0, dir_x)
		for i in v_segs:
			var t0 := float(i) / float(v_segs)
			var t1 := float(i + 1) / float(v_segs)
			var y0 := t0 * height
			var y1 := t1 * height
			var hw0 := lerpf(w_bot, w_top, t0)
			var hw1 := lerpf(w_bot, w_top, t1)

			var bl := Vector3(-dir_x * hw0, y0, -dir_z * hw0)
			var br := Vector3(dir_x * hw0, y0, dir_z * hw0)
			var tr := Vector3(dir_x * hw1, y1, dir_z * hw1)
			var tl := Vector3(-dir_x * hw1, y1, -dir_z * hw1)

			var uv_y0 := 1.0 - t0
			var uv_y1 := 1.0 - t1

			st.set_normal(normal)
			st.set_uv(Vector2(0.0, uv_y0))
			st.add_vertex(bl)
			st.set_normal(normal)
			st.set_uv(Vector2(1.0, uv_y0))
			st.add_vertex(br)
			st.set_normal(normal)
			st.set_uv(Vector2(1.0, uv_y1))
			st.add_vertex(tr)

			st.set_normal(normal)
			st.set_uv(Vector2(0.0, uv_y0))
			st.add_vertex(bl)
			st.set_normal(normal)
			st.set_uv(Vector2(1.0, uv_y1))
			st.add_vertex(tr)
			st.set_normal(normal)
			st.set_uv(Vector2(0.0, uv_y1))
			st.add_vertex(tl)

	steam.mesh = st.commit()
	steam.position = Vector3(-0.075, 0.104, -0.040)
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steam.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


func _ensure_led_light() -> void:
	if not is_inside_tree():
		return
	var glow := get_node_or_null("TermoLedGlow") as OmniLight3D
	if glow == null:
		glow = OmniLight3D.new()
		glow.name = "TermoLedGlow"
		add_child(glow)
	# Positioned ~4 cm in front of the curved OLED face along (-0.927, 0, -0.375)
	glow.position = Vector3(0.006, 0.155, 0.008)
	glow.light_color = Color("#7ff8ff")
	glow.light_energy = 0.025
	glow.light_specular = 0.0
	glow.omni_range = 0.22
	glow.omni_attenuation = 1.6
	glow.shadow_enabled = false


func _make_spun_mat(
	cur: ShaderMaterial,
	col: Color,
	anod: Color,
	dark: Color,
	r_min: float,
	r_max: float,
	met: float,
	ink_w: float,
) -> ShaderMaterial:
	var m := cur if cur != null else ShaderMaterial.new()
	m.shader = SPUN_METAL_SHADER
	m.set_shader_parameter(&"albedo_tex", METAL_ALBEDO_TEX)
	m.set_shader_parameter(&"roughness_tex", METAL_ROUGH_TEX)
	m.set_shader_parameter(&"normal_tex", METAL_NORMAL_TEX)
	m.set_shader_parameter(&"ao_tex", AO_TEX)
	m.set_shader_parameter(&"metal_color", col)
	m.set_shader_parameter(&"anodized_color", anod)
	m.set_shader_parameter(&"dark_color", dark)
	m.set_shader_parameter(&"roughness_min", r_min)
	m.set_shader_parameter(&"roughness_max", r_max)
	m.set_shader_parameter(&"metallic", met)
	m.set_shader_parameter(&"ink_width", ink_w)
	m.set_shader_parameter(&"ao_strength", 0.55)
	return m


func _apply_materials() -> void:
	if not is_inside_tree():
		return

	if _termo_body_mat == null:
		_termo_body_mat = ShaderMaterial.new()
		_termo_body_mat.shader = FURNITURE_SHADER
		_termo_body_mat.set_shader_parameter(&"paint_tex", PAINT_TEX)
		_termo_body_mat.set_shader_parameter(&"ao_tex", AO_TEX)
		_termo_body_mat.set_shader_parameter(&"paint_scale", 0.28)
		_termo_body_mat.set_shader_parameter(&"paint_strength", 0.45)
		_termo_body_mat.set_shader_parameter(&"bevel_m", 0.0022)
	_termo_body_mat.set_shader_parameter(&"body_color", termo_body_color)
	_termo_body_mat.set_shader_parameter(&"recess_color", termo_recess_color)
	_termo_body_mat.set_shader_parameter(&"dark_color", termo_dark_color)
	_termo_body_mat.set_shader_parameter(&"ink_width", 0.0018)
	_termo_body_mat.set_shader_parameter(&"ao_strength", 0.55)
	_termo_body_mat.set_shader_parameter(&"grime", 0.04)
	_termo_body_mat.set_shader_parameter(&"roughness", 0.62)
	_termo_body_mat.set_shader_parameter(&"metallic", 0.14)

	_termo_steel_mat = _make_spun_mat(
		_termo_steel_mat, termo_steel_color, Color("#3a4052"), Color("#12131c"),
		0.18, 0.34, 0.90, 0.0012,
	)
	_mate_metal_mat = _make_spun_mat(
		_mate_metal_mat, mate_aluminum_color, Color("#8c94aa"), Color("#2a2c38"),
		0.16, 0.32, 0.92, 0.0010,
	)
	_mate_bombilla_mat = _make_spun_mat(
		_mate_bombilla_mat, bombilla_silver_color, Color("#9aa2b8"), Color("#2c2f3b"),
		0.10, 0.22, 0.95, 0.0008,
	)

	if _calabaza_mat == null:
		_calabaza_mat = ShaderMaterial.new()
		_calabaza_mat.shader = ORGANIC_SHADER
		_calabaza_mat.set_shader_parameter(&"albedo_tex", CALABAZA_ALBEDO_TEX)
		_calabaza_mat.set_shader_parameter(&"ao_tex", AO_TEX)
		_calabaza_mat.set_shader_parameter(&"use_normal_map", false)
		_calabaza_mat.set_shader_parameter(&"tile_m", 0.055)
		_calabaza_mat.set_shader_parameter(&"roughness", 0.88)
		_calabaza_mat.set_shader_parameter(&"ao_strength", 0.62)

	if _yerba_mat == null:
		_yerba_mat = ShaderMaterial.new()
		_yerba_mat.shader = ORGANIC_SHADER
		_yerba_mat.set_shader_parameter(&"albedo_tex", YERBA_ALBEDO_TEX)
		_yerba_mat.set_shader_parameter(&"normal_tex", YERBA_NORMAL_TEX)
		_yerba_mat.set_shader_parameter(&"ao_tex", AO_TEX)
		_yerba_mat.set_shader_parameter(&"use_normal_map", true)
		_yerba_mat.set_shader_parameter(&"normal_strength", 1.15)
		_yerba_mat.set_shader_parameter(&"tile_m", 0.030)
		_yerba_mat.set_shader_parameter(&"roughness", 0.91)
		_yerba_mat.set_shader_parameter(&"ao_strength", 0.68)

	if _termo_led_mat == null:
		_termo_led_mat = ShaderMaterial.new()
		_termo_led_mat.shader = LED_SHADER
		_termo_led_mat.set_shader_parameter(&"screen_tex", TERMO_LED_TEX)
	_termo_led_mat.set_shader_parameter(&"brightness", led_brightness)

	if _steam_mat == null:
		_steam_mat = ShaderMaterial.new()
		_steam_mat.shader = STEAM_SHADER
	_steam_mat.set_shader_parameter(&"opacity", steam_opacity)

	var steam := get_node_or_null("MateSteam") as MeshInstance3D
	if steam != null:
		steam.material_override = _steam_mat

	var model_root := get_node_or_null("Model")
	if model_root == null:
		return
	for node in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		match mi.name:
			"TermoBody", "TermoHandle":
				mi.material_override = _termo_body_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"TermoSteel":
				mi.material_override = _termo_steel_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"TermoScreen":
				mi.material_override = _termo_led_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"MateMetal":
				mi.material_override = _mate_metal_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"MateCalabaza":
				mi.material_override = _calabaza_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"MateYerba":
				mi.material_override = _yerba_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			"MateBombilla":
				mi.material_override = _mate_bombilla_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
