@tool
class_name NeonBar
extends Node3D
## A neon tube that really lights the room (marcos, 2026-12-01: "que realmente sean luces"):
## a glowing bar plus a row of omni lights along it, both following `intensity`. The bar runs
## along its local x; the light comes out towards its local -y (turn the node to aim it), so a
## ceiling tube needs no turn and a wall bar is turned to face the room.
##
## `group` ties it to a slider of the LightRig ("ceiling", "walls", ...).

## Which slider of the rig drives it.
@export var group: StringName = &"ceiling"
## The tube's colour (the web's neon cyan by default).
@export var color := Color("#7ff8ff"):
	set(v):
		color = v
		_queue_build()
## How much of the cast light is the palette's pale lilac instead of the tube's colour (0 the
## tube's colour), so the violet walls stay violet under it.
@export_range(0.0, 1.0, 0.01) var whiten := 0.7:
	set(v):
		whiten = v
		_queue_build()
## The tube's size, metres: length (x), thickness (y), depth (z).
@export var size := Vector3(3.2, 0.06, 0.3):
	set(v):
		size = v
		_queue_build()
## Light energy of the whole bar at intensity 1, shared by its lights.
@export_range(0.0, 16.0, 0.05) var power := 3.0:
	set(v):
		power = v
		apply()
## How far its light reaches, metres.
@export_range(0.5, 12.0, 0.1) var reach := 5.0:
	set(v):
		reach = v
		apply()
## Lights along the tube (more is smoother and softer, and costs more).
@export_range(1, 8) var lights := 3:
	set(v):
		lights = v
		_queue_build()
## Where the lights sit below the tube, metres, so they also wash the surface it hangs on.
@export var light_drop := 0.1:
	set(v):
		light_drop = v
		_queue_build()
## Override the soft-shadow radius per omni light, metres (0 uses an automatic slice of the tube).
@export_range(0.0, 0.6, 0.01) var light_size := 0.0:
	set(v):
		light_size = v
		_queue_build()
## How bright the tube's own surface glows at intensity 1.
@export_range(0.0, 16.0, 0.1) var glow := 4.0:
	set(v):
		glow = v
		apply()
@export_group("Housing")
## A dark metal casing round the tube (marcos, 2026-12-01: the reference's ceiling lights sit in
## a rectangle with relief): a rim standing a little past the glowing face and a wider flange
## behind it.
@export var housing := false:
	set(v):
		housing = v
		_queue_build()
## The rim's width round the tube, metres.
@export var housing_rim := 0.045:
	set(v):
		housing_rim = v
		_queue_build()
## How far the rim stands past the tube's glowing face, metres (the tube sits recessed).
@export var housing_lip := 0.02:
	set(v):
		housing_lip = v
		_queue_build()
## The flange's extra width round the rim, metres.
@export var housing_flange := 0.05:
	set(v):
		housing_flange = v
		_queue_build()
@export_group("")

@export var shadows := true:
	set(v):
		shadows = v
		apply()

## Set by the rig: its group slider times its master slider.
var intensity := 1.0:
	set(v):
		intensity = maxf(v, 0.0)
		apply()

## The render layer of the tubes, which no tube light lights.
const TUBE_LAYER := 1 << 19
## The palette's warm pale violet-lilac so cyan tubes keep violet walls violet.
const LILAC := Color("#e4ccff")
const INKED_BOX := preload("res://look/inked_box.gdshader")

var _tube: MeshInstance3D
var _lamps: Array[OmniLight3D] = []
var _pending := false


func _ready() -> void:
	add_to_group(&"neon", true)
	build()


func _queue_build() -> void:
	if not is_inside_tree() or _pending:
		return
	_pending = true
	(func():
		_pending = false
		build()).call_deferred()


func build() -> void:
	for c in get_children():
		if c.has_meta(&"built"):
			remove_child(c)
			c.queue_free()
	_lamps.clear()
	_tube = MeshInstance3D.new()
	_tube.name = "Tube"
	var box := BoxMesh.new()
	box.size = size
	_tube.mesh = box
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	_tube.material_override = m
	_tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Its own lights skip it (they sit a hand away and would burn it white).
	_tube.layers = TUBE_LAYER
	_own(_tube)
	if housing:
		_build_housing()
	for i in lights:
		var l := OmniLight3D.new()
		l.name = "Light%d" % i
		var t := (i + 0.5) / lights - 0.5
		var below := -size.y / 2.0 - light_drop - (housing_lip if housing else 0.0)
		l.position = Vector3(t * size.x * 0.9, below, 0)
		l.light_color = color.lerp(LILAC, whiten)
		# Soft shadows from a lamp as wide as the tube's slice (or explicit `light_size`).
		l.light_size = light_size if light_size > 0.0 else minf(size.x / lights, 0.6)
		l.omni_attenuation = 1.2
		l.light_cull_mask = ~TUBE_LAYER & 0xFFFFF
		_own(l)
		_lamps.append(l)
	apply()


func apply() -> void:
	if _tube == null:
		return
	var m := _tube.material_override as StandardMaterial3D
	var off_col := Color("#201c30").lerp(color, 0.10)
	var lit := clampf(intensity, 0.0, 1.0)
	var base_col := off_col.lerp(color * 0.35, lit)
	var hdr := color * (glow * intensity)
	m.albedo_color = Color(base_col.r + hdr.r, base_col.g + hdr.g, base_col.b + hdr.b, 1.0)
	_tube.visible = true
	for l in _lamps:
		l.light_energy = power * intensity / _lamps.size()
		l.omni_range = reach
		l.shadow_enabled = shadows
		l.visible = intensity > 0.0


## The casing: four rim bars round the tube, from its back to a little past its face, and a
## thin, wider flange behind them; the step between the two is the relief.
func _build_housing() -> void:
	# Painted metal with its edges drawn in ink (look/inked_box.gdshader).
	var m := ShaderMaterial.new()
	m.shader = INKED_BOX
	m.set_shader_parameter(&"picture", load("res://textures/metal_paint.webp"))
	m.set_shader_parameter(&"color", Color("#3a3352"))
	m.set_shader_parameter(&"ink_width", 0.0055)
	m.set_shader_parameter(&"ink_wobble", 0.0)
	m.set_shader_parameter(&"seam_step", 1.1)
	var r := housing_rim
	var top := size.y / 2.0 + 0.01
	var flange_h := 0.016
	var rim_top := top - flange_h
	var bottom := -size.y / 2.0 - housing_lip
	var h := rim_top - bottom
	var cy := (rim_top + bottom) / 2.0
	var bars := [
		[Vector3(0, cy, size.z / 2.0 + r / 2.0), Vector3(size.x + r * 2.0, h, r)],
		[Vector3(0, cy, -size.z / 2.0 - r / 2.0), Vector3(size.x + r * 2.0, h, r)],
		[Vector3(size.x / 2.0 + r / 2.0, cy, 0), Vector3(r, h, size.z)],
		[Vector3(-size.x / 2.0 - r / 2.0, cy, 0), Vector3(r, h, size.z)],
		# The flange, behind the rim and wider, against the ceiling or wall.
		[Vector3(0, top - flange_h / 2.0, 0),
			Vector3(size.x + (r + housing_flange) * 2.0, flange_h, size.z + (r + housing_flange) * 2.0)],
	]
	for i in bars.size():
		var b := MeshInstance3D.new()
		b.name = "Housing%d" % i
		var box := BoxMesh.new()
		box.size = bars[i][1]
		b.mesh = box
		b.position = bars[i][0]
		b.material_override = m
		b.set_instance_shader_parameter(&"half_size", box.size / 2.0)
		_own(b)


## Each light's energy now (for tests and the panel).
func energies() -> Array[float]:
	var out: Array[float] = []
	for l in _lamps:
		out.append(l.light_energy if l.visible else 0.0)
	return out


func _own(n: Node) -> void:
	n.set_meta(&"built", true)
	add_child(n)
