@tool
class_name LightRig
extends Node3D
## All the cabin's lights and their sliders (marcos, 2026-12-01: "poder regular la
## intensidad"). Each NeonBar or light under this node belongs to a group; its brightness is its
## own power times its group's slider times `master`. Change them in the inspector, or while
## the studio runs with the panel (Tab).

signal changed

## Everything at once.
@export_range(0.0, 3.0, 0.01) var master := 1.0:
	set(v):
		master = v
		apply()
## The two tubes on the ceiling.
@export_range(0.0, 3.0, 0.01) var ceiling := 1.0:
	set(v):
		ceiling = v
		apply()
## The bars on the walls, under the windows.
@export_range(0.0, 3.0, 0.01) var walls := 1.0:
	set(v):
		walls = v
		apply()
## The portal's violet glow.
@export_range(0.0, 3.0, 0.01) var portal := 1.0:
	set(v):
		portal = v
		apply()
## The faint light of space coming through the big window.
@export_range(0.0, 3.0, 0.01) var space := 1.0:
	set(v):
		space = v
		apply()

## The groups, in the order the panel shows them, with their Spanish labels.
const GROUPS := {
	&"master": "General",
	&"ceiling": "Techo",
	&"walls": "Barras de pared",
	&"portal": "Portal",
	&"space": "Luz del espacio",
}


func _ready() -> void:
	apply()


## The slider of a group (master included).
func level(group: StringName) -> float:
	return get(group)


func set_level(group: StringName, value: float) -> void:
	set(group, value)


## Every light this rig drives: neon bars and plain lights carrying a `group` meta.
func members() -> Array[Node]:
	var out: Array[Node] = []
	for c in find_children("*", "", true, false):
		if c is NeonBar or (c is Light3D and c.has_meta(&"group")):
			out.append(c)
	return out


func apply() -> void:
	if not is_inside_tree():
		return
	for n in members():
		if n is NeonBar:
			n.intensity = master * float(get(n.group))
		else:
			var l := n as Light3D
			if not l.has_meta(&"power"):
				l.set_meta(&"power", l.light_energy)
			l.light_energy = float(l.get_meta(&"power")) * master * float(get(l.get_meta(&"group")))
	changed.emit()
