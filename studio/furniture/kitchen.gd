@tool
class_name Kitchen
extends Node3D
## Floating futuristic kitchen with fold-up back-wall desayunador bar:
## - Tall floating fridge on -X copying the 20-deg back wall slant (up to 2.00 m)
## - Slimmed floating counter with dishwasher, 24 cm deep sink, drawers, oven & domino hob
## - Fold-up back-wall desayunador bar (stepped height, counter depth, rear pivot hinges)
## - Symmetric upper floating hydroponic shelf at 2.45 m joining the Hydroponics L-bay

const FURNITURE_SHADER := preload("res://look/inked_furniture.gdshader")
const METAL_SHADER := preload("res://look/brushed_metal.gdshader")
const CARD_SHADER := preload("res://look/foliage_card.gdshader")

const PAINT_TEX := preload("res://assets/desk/desk_paint.webp")
const METAL_ALBEDO_TEX := preload("res://assets/monitors/console_metal_albedo.webp")
const METAL_ROUGH_TEX := preload("res://assets/monitors/console_metal_roughness.webp")
const METAL_NORMAL_TEX := preload("res://assets/monitors/console_metal_normal.webp")
const AO_TEX := preload("res://assets/kitchen/kitchen_ao.webp")

const ORNAMENTAL_GREEN_TEX := preload("res://assets/hydroponics/cards/ornamental_green.webp")
const ORNAMENTAL_CRIMSON_TEX := preload("res://assets/hydroponics/cards/ornamental_crimson.webp")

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
@export_range(0.0, 1.5, 0.02) var upper_light_energy := 0.16:
	set(v):
		upper_light_energy = v
		_ensure_lights()
@export_range(0.1, 6.0, 0.1) var cyan_glow := 1.35:
	set(v):
		cyan_glow = v
		_apply_materials()
@export_range(0.0, 2.0, 0.05) var riser_glow := 0.85:
	set(v):
		riser_glow = v
		_apply_materials()
@export_range(0.1, 1.15, 0.02) var fridge_glow := 0.92:
	set(v):
		fridge_glow = v
		_apply_materials()
@export_range(0.1, 6.0, 0.1) var pink_glow := 1.9:
	set(v):
		pink_glow = v
		_apply_materials()
@export_range(0.2, 4.0, 0.05) var upper_bar_glow := 1.05:
	set(v):
		upper_bar_glow = v
		_apply_materials()
@export var show_upper_plants := false:
	set(v):
		show_upper_plants = v
		_ensure_upper_plants()

var _body_mat: ShaderMaterial
var _top_mat: ShaderMaterial
var _metal_mat: ShaderMaterial
var _glass_mat: StandardMaterial3D
var _cyan_mat: StandardMaterial3D
var _riser_mat: StandardMaterial3D
var _fridge_glow_mat: StandardMaterial3D
var _pink_mat: StandardMaterial3D
var _upper_light_mat: StandardMaterial3D
var _card_mats: Dictionary = {}


func _ready() -> void:
	_ensure_lights()
	_apply_materials()
	_ensure_upper_plants()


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
	for stale in ["UnderGlowTank", "UnderGlowCorner", "BarWingGlow", "FishSchool", "AirBubbles", "TankPlants"]:
		var node := get_node_or_null(stale)
		if node != null:
			remove_child(node)
			node.queue_free()
	for c in get_children():
		if c is OmniLight3D and c.name.begins_with("TankLight_"):
			remove_child(c)
			c.queue_free()

	var under_specs := [
		["UnderGlowLeft", Vector3(-2.55, 0.12, -0.35), 1.8, underglow_energy],
		["UnderGlowMid", Vector3(-1.15, 0.12, -0.35), 1.8, underglow_energy],
		["UnderGlowRight", Vector3(0.25, 0.12, -0.35), 1.8, underglow_energy],
		["BarGlow", Vector3(1.38, 0.88, -0.35), 1.7, underglow_energy * 0.65],
	]
	for spec in under_specs:
		_upsert_omni(spec[0], spec[1], Color("#7ff8ff"), spec[3], spec[2], 0.25, 0.20, 1.4)

	# Discreet cool-ice zero-specular wash on the tall fridge front & gola bars.
	_upsert_omni("FridgeLight", Vector3(-2.46, 1.48, -0.76), Color("#b8f4ff"), 0.06, 1.15, 0.0, 0.0, 1.35)
	# Soft cyan fill from the counter-attached end-riser cove.
	_upsert_omni("RiserGlow", Vector3(0.30, 0.973, -0.35), Color("#7ff8ff"), 0.08, 0.65, 0.0, 0.0, 1.4)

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

	_cyan_mat = _glow_material(_cyan_mat, Color("#7ff8ff"), cyan_glow)
	_riser_mat = _glow_material(_riser_mat, Color("#7ff8ff"), riser_glow)
	_riser_mat.metallic_specular = 0.0
	if _fridge_glow_mat == null:
		_fridge_glow_mat = StandardMaterial3D.new()
	_fridge_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fridge_glow_mat.emission_enabled = false
	_fridge_glow_mat.metallic_specular = 0.0
	_fridge_glow_mat.albedo_color = Color("#98f6ff") * minf(fridge_glow, 1.15)
	_pink_mat = _glow_material(_pink_mat, Color("#ff6fb0"), pink_glow)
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
			"GlowCyan":
				mi.material_override = _cyan_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"GlowRiser":
				mi.material_override = _riser_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"GlowFridge":
				mi.material_override = _fridge_glow_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"GlowPink":
				mi.material_override = _pink_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			"UpperGrowLight":
				mi.material_override = _upper_light_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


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
