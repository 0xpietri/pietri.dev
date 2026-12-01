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
## How much whiter the light it casts is than the tube looks (0 the tube's colour), so the
## violet walls stay violet under it.
@export_range(0.0, 1.0, 0.01) var whiten := 0.45:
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
## How bright the tube's own surface glows at intensity 1.
@export_range(0.0, 16.0, 0.1) var glow := 4.0:
	set(v):
		glow = v
		apply()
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
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.roughness = 0.3
	_tube.material_override = m
	_tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Its own lights skip it (they sit a hand away and would burn it white).
	_tube.layers = TUBE_LAYER
	_own(_tube)
	for i in lights:
		var l := OmniLight3D.new()
		l.name = "Light%d" % i
		var t := (i + 0.5) / lights - 0.5
		l.position = Vector3(t * size.x * 0.9, -size.y / 2.0 - light_drop, 0)
		l.light_color = color.lerp(Color.WHITE, whiten)
		# Soft shadows from a lamp as wide as the tube's slice.
		l.light_size = minf(size.x / lights, 0.6)
		l.omni_attenuation = 1.2
		l.light_cull_mask = ~TUBE_LAYER & 0xFFFFF
		_own(l)
		_lamps.append(l)
	apply()


func apply() -> void:
	if _tube == null:
		return
	var m := _tube.material_override as StandardMaterial3D
	m.emission_energy_multiplier = glow * intensity
	_tube.visible = true
	for l in _lamps:
		l.light_energy = power * intensity / _lamps.size()
		l.omni_range = reach
		l.shadow_enabled = shadows
		l.visible = intensity > 0.0


## Each light's energy now (for tests and the panel).
func energies() -> Array[float]:
	var out: Array[float] = []
	for l in _lamps:
		out.append(l.light_energy if l.visible else 0.0)
	return out


func _own(n: Node) -> void:
	n.set_meta(&"built", true)
	add_child(n)
