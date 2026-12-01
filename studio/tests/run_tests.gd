extends SceneTree
## The studio's checks, headless:
##   godot --headless --path studio --script res://tests/run_tests.gd
## Exits 1 when any check fails.

var _failed := 0
var _passed := 0


func _initialize() -> void:
	var studio: Node = load("res://main.tscn").instantiate()
	root.add_child(studio)
	await process_frame
	await process_frame
	var room := studio.get_node("Room") as Room
	var rig := studio.get_node("Lights") as LightRig
	_room_keeps_the_web_size(room)
	_windows_are_wide_and_tilted(room)
	_window_shell_is_closed(room)
	_only_ceiling_and_wall_bars_and_room_lights(rig)
	_sliders_scale_the_lights(rig)
	_wall_bars_sit_under_the_windows(room, rig)
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", what)


func _ship() -> Dictionary:
	var path := ProjectSettings.globalize_path("res://").path_join("../data/ship.json")
	var text := FileAccess.get_file_as_string(path)
	return JSON.parse_string(text)


## marcos: "quiero dejarlo con las dimensiones que tiene".
func _room_keeps_the_web_size(room: Room) -> void:
	var s: Array = _ship().room.size_m
	_check(room.size.is_equal_approx(Vector3(s[0], s[1], s[2])),
		"room size %s should be the web's %s" % [room.size, s])
	var portal: Dictionary
	for h in _ship().room.holes:
		if h.id == "portal":
			portal = h
	_check(is_equal_approx(room.portal_along.x, portal.along[0])
		and is_equal_approx(room.portal_along.y, portal.along[1])
		and is_equal_approx(room.portal_height, portal.y[1]), "portal where the web has it")


## marcos: "las dos ventanas ... con una inclinacion como la de la foto y ... bien amplia".
func _windows_are_wide_and_tilted(room: Room) -> void:
	var web := {}
	for h in _ship().room.holes:
		web[h.id] = h
	for side in [&"front", &"back"]:
		var b := room.bay(side)
		var hole: Dictionary = web["window-%s" % side]
		var web_w: float = hole.along[1] - hole.along[0]
		var web_h: float = hole.y[1] - hole.y[0]
		var g: Vector2 = b.glass_size
		_check(b.half_width * 2.0 > web_w, "%s bay wider than the web's window" % side)
		_check(g.x * g.y > web_w * web_h, "%s glass bigger than the web's window" % side)
		_check(b.tilt > deg_to_rad(10.0), "%s window leans in at the top" % side)
		_check(b.half_width < room.size.x / 2.0, "%s bay fits inside its wall" % side)
		_check(b.out > 0.3, "%s bay reaches out at the floor" % side)


## No hole in the shell but the glass and the portal: every wall edge meets another face.
func _window_shell_is_closed(room: Room) -> void:
	var walls := room.get_node("Walls") as MeshInstance3D
	var glass := room.get_node("Glass") as MeshInstance3D
	var area := 0.0
	var arrays := walls.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in range(0, v.size(), 3):
		area += (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).length() / 2.0
	var ga := 0.0
	var gv: PackedVector3Array = glass.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in range(0, gv.size(), 3):
		ga += (gv[i + 1] - gv[i]).cross(gv[i + 2] - gv[i]).length() / 2.0
	# Four upright walls, minus the bays' full-height openings, plus the slanted panels, the low
	# walls and the cheeks, minus the glass and the portal.
	var s := room.size
	var expected := 2.0 * s.x * s.y + 2.0 * s.z * s.y
	for side in [&"front", &"back"]:
		var b := room.bay(side)
		var rise: float = s.y - b.sill
		expected -= b.half_width * 2.0 * s.y
		expected += b.half_width * 2.0 * b.slope
		expected += b.half_width * 2.0 * b.sill
		expected += 2.0 * b.sill * b.out + rise * b.out  # two cheeks
	expected -= (room.portal_along.y - room.portal_along.x) * room.portal_height
	expected -= ga
	_check(absf(area - expected) < 0.01, "walls' area %.3f should be %.3f" % [area, expected])
	# The frame is real geometry round both windows, not a picture.
	var frame := room.get_node("WindowFrames") as MeshInstance3D
	_check(frame.mesh.surface_get_array_len(0) > 1000, "the frames are modelled")
	_check((frame.material_override as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED,
		"the frames are solid, with no cut-out edges")
	_check(ga > 10.0, "the two windows' glass is big (%.2f m²)" % ga)
	# The bays give the floor more room under the windows.
	var fv: PackedVector3Array = (room.get_node("Floor") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var fa := 0.0
	for i in range(0, fv.size(), 3):
		fa += (fv[i + 1] - fv[i]).cross(fv[i + 2] - fv[i]).length() / 2.0
	_check(fa > s.x * s.z + 3.0, "the floor runs out under the windows (%.2f m²)" % fa)


## marcos: "saca el velador y la cocina ... deja solo las de arriba y las barras de las paredes".
func _only_ceiling_and_wall_bars_and_room_lights(rig: LightRig) -> void:
	var bars := {}
	var others := []
	for n in rig.members():
		if n is NeonBar:
			bars[n.group] = bars.get(n.group, 0) + 1
		else:
			others.append(n.get_meta(&"group"))
	_check(bars.get(&"ceiling", 0) == 2, "two ceiling tubes")
	_check(bars.get(&"walls", 0) == 2, "two wall bars")
	_check(bars.size() == 2, "no other tubes (no bedside lamp, no kitchen)")
	others.sort()
	_check(others == [&"portal", &"space", &"space"], "besides the tubes only the portal and space")
	# marcos: "que entre muy poca luz por ambas ventanas por igual", and no sun for now.
	var front := rig.get_node("SpaceFront") as OmniLight3D
	var back := rig.get_node("SpaceBack") as OmniLight3D
	_check(is_equal_approx(front.light_energy, back.light_energy), "the same light through both windows")
	_check(front.light_energy <= 0.4, "only a little light from space")
	_check(rig.find_children("*", "DirectionalLight3D", true, false).is_empty(), "no sun")


func _sliders_scale_the_lights(rig: LightRig) -> void:
	var bar := rig.get_node("CeilingFront") as NeonBar
	var before: float = bar.energies().reduce(func(a, b): return a + b, 0.0)
	_check(is_equal_approx(before, bar.power), "a bar's lights share its power")
	rig.ceiling = 0.5
	var half: float = bar.energies().reduce(func(a, b): return a + b, 0.0)
	_check(is_equal_approx(half, bar.power * 0.5), "the ceiling slider halves the tube")
	rig.master = 2.0
	var double: float = bar.energies().reduce(func(a, b): return a + b, 0.0)
	_check(is_equal_approx(double, bar.power), "master times group")
	var portal := rig.get_node("PortalLight") as OmniLight3D
	_check(is_equal_approx(portal.light_energy, 2.0), "master drives plain lights too")
	rig.master = 0.0
	_check(bar.energies().all(func(e): return e == 0.0), "master 0 turns everything off")
	_check(is_zero_approx(portal.light_energy), "master 0 turns the portal off")
	rig.master = 1.0
	rig.ceiling = 1.0
	_check(is_equal_approx(portal.light_energy, 1.0), "back to the saved power")


func _wall_bars_sit_under_the_windows(room: Room, rig: LightRig) -> void:
	for pair in [[&"front", "WallBarFront"], [&"back", "WallBarBack"]]:
		var b := room.bay(pair[0])
		var bar := rig.get_node(pair[1]) as NeonBar
		var y := bar.global_position.y
		_check(y < b.sill and y > b.sill - 0.25, "%s bar just under its sill" % pair[0])
		_check(bar.size.x <= b.half_width * 2.0, "%s bar no wider than its window" % pair[0])
		# On the low wall outside the room's line, where the bay gives the floor more room.
		var wall_z: float = room.size.z / 2.0 + b.out
		_check(absf(absf(bar.global_position.z) - wall_z) < 0.05, "%s bar on the bay's low wall" % pair[0])
		# Pink, like the web's (marcos: "las luces de las barras eran de un color rosita").
		_check(bar.color.r > 0.9 and bar.color.g < 0.6, "%s bar is pink" % pair[0])
		# Its light comes out into the room.
		var out := -bar.global_basis.y
		var inward := Vector3(0, 0, 1) if pair[0] == &"front" else Vector3(0, 0, -1)
		_check(out.dot(inward) > 0.9, "%s bar lights the room" % pair[0])
