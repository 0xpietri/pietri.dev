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
	_only_ceiling_and_wall_bars_and_room_lights(room, rig)
	_sliders_scale_the_lights(rig)
	_wall_bars_sit_under_the_windows(room, rig)
	_surfaces_are_dark_and_alike(room)
	_joints_are_drawn_in_ink(room, rig)
	_desk_stands_under_front_window(room, studio)
	_monitors_sit_centered_over_desk_knee_space(room, studio)
	_kitchen_floats_under_back_window(room, studio)
	_bar_stools_face_across_desayunador(room, studio)
	_hydroponics_stands_opposite_desayunador(room, studio)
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


## marcos: "quiero dejarlo con las dimensiones que tiene", then (2026-12-01) "el recinto
## rectangular completamente": the web's height and length, then (2026-12-02, Option C)
## widened to 6.0 m so the rotated bed + 2 nightstands fit symmetrically beside desk and ficus.
func _room_keeps_the_web_size(room: Room) -> void:
	var s: Array = _ship().room.size_m
	_check(is_equal_approx(room.size.y, s[1]),
		"room height %.2f m should match the web's %.2f m" % [room.size.y, s[1]])
	_check(is_equal_approx(room.size.x, 6.0),
		"room widened to 6.0 m for Option C (%.2f m)" % room.size.x)
	_check(is_equal_approx(room.size.z, 7.2),
		"room lengthened to 7.2 m (%.2f m)" % room.size.z)
	_check(room.door_width >= 0.80 and room.door_width <= 0.95,
		"door width %.2f m is standard single-door size" % room.door_width)
	_check(room.door_height >= 2.00 and room.door_height <= 2.15,
		"door height %.2f m is standard single-door size" % room.door_height)
	var half_outer := room.door_width * 0.5 + room.door_frame_border
	_check(room.door_z - half_outer > 0.032 and room.door_z + half_outer < 1.20,
		"door outer frame fits cleanly inside left-wall bay cz=3")
	_check(room.door_height + room.door_frame_border < 2.40,
		"door outer frame sits cleanly below wall horizontal seam")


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
		_check(b.tilt > deg_to_rad(10.0), "%s window leans in at the top" % side)
		if side == &"front":
			_check(g.x * g.y > web_w * web_h, "front glass bigger than the web's window")
			_check(is_equal_approx(b.half_width, room.size.x / 2.0), "front window spans the whole width")
		else:
			_check(is_equal_approx(b.sill, 1.05),
				"back window sill lowered to 1.05 m into former neon band (%.2f m)" % b.sill)
			_check(is_equal_approx(b.side_margin, 0.65),
				"back window trims 0.65 m symmetrically on both sides (%.2f m)" % b.side_margin)
			_check(is_equal_approx(b.top, 2.38),
				"back window top lowered to 2.38 m below floating upper shelf (%.2f m)" % b.top)
			_check(g.x > web_w and g.y >= 0.95,
				"back glass is wider than web (%.2f > %.2f) and panoramic (%.2f m high)" % [g.x, web_w, g.y])
		_check(b.out > 0.3, "%s bay reaches out at the floor" % side)


## No hole in the shell but the glass: every wall edge meets another face.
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
	# The two side walls (now completely closed), plus for each window its slanted panel,
	# its low wall and the side walls' ends under it, minus the glass.
	var s := room.size
	var expected := 2.0 * s.z * s.y
	for side in [&"front", &"back"]:
		var b := room.bay(side)
		var rise: float = s.y - b.sill
		expected += b.half_width * 2.0 * b.slope
		expected += b.half_width * 2.0 * b.sill
		expected += 2.0 * b.sill * b.out + rise * b.out  # two cheeks
	expected -= ga
	_check(absf(area - expected) < 0.01, "walls' area %.3f should be %.3f" % [area, expected])
	# The frame is real geometry round both windows, not a picture.
	var frame := room.get_node("WindowFrames") as MeshInstance3D
	_check(frame.mesh.surface_get_array_len(0) > 1000, "the frames are modelled")
	var fm := frame.material_override as ShaderMaterial
	_check(fm != null and fm.shader.resource_path.ends_with("inked_frame.gdshader")
		and not fm.shader.code.contains("ALPHA"), "the frames are solid, with no cut-out edges")
	var ftex := fm.get_shader_parameter(&"picture") as Texture2D
	_check(ftex != null and ftex.resource_path.ends_with("metal_paint.webp"),
		"the frames wear metal_paint.webp")
	# marcos: the frame's outlines drawn like the rest. Every crease of the profile is inked.
	_check(float(fm.get_shader_parameter(&"ink_width")) > 0.0, "the frames' creases are inked")
	_check(float(fm.get_shader_parameter(&"seam_step")) > 0.0, "the frames have clean panel cuts")
	var uv2: PackedVector2Array = frame.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	_check(uv2.size() == frame.mesh.surface_get_array_len(0), "the frames know where their creases are")
	# Portal is removed and replaced by the standard metallic cabin door.
	_check(room.get_node_or_null("PortalSwirl") == null
		and room.get_node_or_null("PortalFrame0") == null, "portal nodes are removed")
	for node_name in ["DoorFrame", "DoorLeaf", "DoorGap", "DoorHandle", "DoorThreshold"]:
		_check(room.get_node_or_null(node_name) != null, "%s exists" % node_name)
	var dframe := room.get_node("DoorFrame") as MeshInstance3D
	var dfm := dframe.material_override as ShaderMaterial
	_check(dfm != null and dfm.shader.resource_path.ends_with("inked_frame.gdshader")
		and (dfm.get_shader_parameter(&"picture") as Texture2D).resource_path.ends_with("metal_paint.webp"),
		"DoorFrame matches WindowFrames style and metal_paint.webp")
	var duv2: PackedVector2Array = dframe.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	_check(duv2.size() == dframe.mesh.surface_get_array_len(0), "DoorFrame carries UV2 creases")
	var dleaf := room.get_node("DoorLeaf") as MeshInstance3D
	var dlm := dleaf.material_override as ShaderMaterial
	_check(dlm != null and dlm.shader.resource_path.ends_with("inked_frame.gdshader")
		and (dlm.get_shader_parameter(&"picture") as Texture2D).resource_path.ends_with("metal_paint.webp"),
		"DoorLeaf uses inked_frame and metal_paint.webp")
	var df_verts: PackedVector3Array = dframe.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var dbox := AABB(df_verts[0], Vector3.ZERO)
	for p in df_verts:
		dbox = dbox.expand(p)
	var hw := room.size.x * 0.5
	_check(absf(dbox.position.x - (-hw)) < 0.01, "DoorFrame sits flush on left wall")
	_check(absf(dbox.position.y) < 0.01, "DoorFrame reaches the floor")
	_check(dbox.size.x <= 0.10, "DoorFrame depth (%.3f m) is sleek" % dbox.size.x)
	_check(ga > 10.0, "the two windows' glass is big (%.2f m²)" % ga)
	# The bays give the floor more room under the windows.
	var fv: PackedVector3Array = (room.get_node("Floor") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var fa := 0.0
	for i in range(0, fv.size(), 3):
		fa += (fv[i + 1] - fv[i]).cross(fv[i + 2] - fv[i]).length() / 2.0
	var fl: float = s.z + room.bay(&"front").out + room.bay(&"back").out
	_check(fa > s.x * s.z + 3.0, "the floor runs out under the windows (%.2f m²)" % fa)
	# A plain rectangle: its area is its width times its length, and nothing sticks out.
	_check(absf(fa - s.x * fl) < 0.01, "the floor is one rectangle %.2f x %.2f m" % [s.x, fl])
	var box := AABB(fv[0], Vector3.ZERO)
	for p in fv:
		box = box.expand(p)
	_check(is_equal_approx(box.size.x, s.x) and is_equal_approx(box.size.z, fl), "floor bounds")


## marcos: "saca el velador y la cocina ... deja solo las de arriba y las barras de las paredes".
func _only_ceiling_and_wall_bars_and_room_lights(room: Room, rig: LightRig) -> void:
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
	# The ceiling tubes sit in a casing with relief, flush against the ceiling.
	for name in ["CeilingFront", "CeilingBack"]:
		var tube := rig.get_node(name) as NeonBar
		_check(tube.housing and tube.find_children("Housing*", "", false, false).size() == 5,
			"%s has its casing" % name)
		var flange := tube.find_children("Housing4", "", false, false)[0] as MeshInstance3D
		var top := flange.global_position.y + (flange.mesh as BoxMesh).size.y / 2.0
		_check(absf(top - 3.2) < 0.005, "%s's casing touches the ceiling (%.3f)" % [name, top])
	var c_front := rig.get_node("CeilingFront") as NeonBar
	var c_back := rig.get_node("CeilingBack") as NeonBar
	_check(is_zero_approx(c_front.position.x) and is_zero_approx(c_back.position.x),
		"ceiling tubes are centered along room width")
	_check(is_equal_approx(c_front.position.z, -c_back.position.z),
		"ceiling tubes are symmetric front/back (%.2f vs %.2f)" % [c_front.position.z, c_back.position.z])
	_check(is_equal_approx(c_front.size.x, c_back.size.x) and c_front.size.x >= 3.8,
		"ceiling tubes are equal length and lengthened for 6.0 m room (%.2f m)" % c_front.size.x)
	_check(is_equal_approx(c_front.power, c_back.power),
		"ceiling tubes have equal power (%.2f vs %.2f)" % [c_front.power, c_back.power])
	others.sort()
	_check(others == [&"space", &"space"], "besides the tubes only space light")
	# marcos: "que entre muy poca luz por ambas ventanas por igual", and no sun for now.
	var front := rig.get_node("SpaceFront") as OmniLight3D
	var back := rig.get_node("SpaceBack") as OmniLight3D
	_check(is_equal_approx(front.light_energy, back.light_energy), "the same light through both windows")
	_check(front.light_energy <= 0.15, "only a very little light from space")
	# Inside the room and without shadows, so none of it slips in under the floor or the walls.
	for l in [front, back]:
		_check(absf(l.global_position.z) < room.size.z / 2.0 + 0.3 and not l.shadow_enabled,
			"%s shines from inside the glass" % l.name)
		_check(is_zero_approx(l.light_specular),
			"%s has zero specular so space light never causes softbox glare" % l.name)
	for n in rig.members():
		if n is NeonBar:
			var t_mi := n.get_node_or_null("Tube") as MeshInstance3D
			var tm := (t_mi.material_override as StandardMaterial3D) if t_mi != null else null
			_check(tm != null and tm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED,
				"%s Tube is unshaded so turned-off tubes never reflect room lights" % n.name)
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
	var space_front := rig.get_node("SpaceFront") as OmniLight3D
	_check(is_equal_approx(space_front.light_energy, 0.2), "master drives plain lights too")
	rig.master = 0.0
	_check(bar.energies().all(func(e): return e == 0.0), "master 0 turns everything off")
	_check(is_zero_approx(space_front.light_energy), "master 0 turns space light off")
	var tube_off := ((bar.get_node("Tube") as MeshInstance3D).material_override as StandardMaterial3D).albedo_color
	_check(maxf(tube_off.r, maxf(tube_off.g, tube_off.b)) < 0.35,
		"master 0 dims Tube surface uniformly to dark off-state (max=%.2f)" % maxf(tube_off.r, maxf(tube_off.g, tube_off.b)))
	rig.master = 1.0
	rig.ceiling = 1.0
	_check(is_equal_approx(space_front.light_energy, 0.1), "back to the saved power")
	var tube_on := ((bar.get_node("Tube") as MeshInstance3D).material_override as StandardMaterial3D).albedo_color
	_check(maxf(tube_on.r, maxf(tube_on.g, tube_on.b)) > 1.0,
		"restored intensity drives Tube back to HDR glow (max=%.2f)" % maxf(tube_on.r, maxf(tube_on.g, tube_on.b)))


func _wall_bars_sit_under_the_windows(room: Room, rig: LightRig) -> void:
	for pair in [[&"front", "WallBarFront"], [&"back", "WallBarBack"]]:
		var b := room.bay(pair[0])
		var bar := rig.get_node(pair[1]) as NeonBar
		var y := bar.global_position.y
		_check(bar.size.x <= b.frame_size.x + 0.01, "%s bar no wider than its window frame" % pair[0])
		_check(is_zero_approx(bar.global_position.x), "%s bar is centered" % pair[0])
		_check(bar.size.x >= b.frame_size.x - 0.8,
			"%s bar spans cleanly with its window (%.2f m)" % [pair[0], bar.size.x])
		# Pink, like the web's (marcos: "las luces de las barras eran de un color rosita").
		_check(bar.color.r > 0.9 and bar.color.g < 0.6, "%s bar is pink" % pair[0])
		var out := -bar.global_basis.y
		if pair[0] == &"front":
			_check(y < b.sill and y > b.sill - 0.25, "front bar just under its sill")
			var wall_z: float = room.size.z / 2.0 + b.out
			_check(absf(absf(bar.global_position.z) - wall_z) < 0.05, "front bar on the bay's low wall")
			_check(out.dot(Vector3(0, 0, 1)) > 0.9, "front bar lights the room")
		else:
			_check(y >= 2.35 and y <= 2.43,
				"back bar sits cleanly underneath floating upper shelf (y=%.3f m)" % y)
			_check(out.dot(Vector3.DOWN) > 0.95, "back bar shines downward under upper shelf")


## marcos: walls and ceiling close in tone, leaning dark violet; the floor darker than Gemini painted it;
## random grime by code.
func _surfaces_are_dark_and_alike(room: Room) -> void:
	var tone := {}
	var eff := {}
	for part in ["Walls", "Ceiling", "Floor"]:
		var m := (room.get_node(part) as MeshInstance3D).material_override as ShaderMaterial
		_check(m != null and float(m.get_shader_parameter(&"grime")) > 0.0, "%s has random grime" % part)
		var img := (m.get_shader_parameter(&"picture") as Texture2D).get_image().duplicate() as Image
		img.decompress()
		img.resize(8, 8)
		var sum := Color(0, 0, 0)
		for y in 8:
			for x in 8:
				sum += img.get_pixel(x, y)
		var mean := Color(sum.r / 64.0, sum.g / 64.0, sum.b / 64.0)
		var t: Color = m.get_shader_parameter(&"tint")
		eff[part] = Color(mean.r * t.r, mean.g * t.g, mean.b * t.b)
		tone[part] = (eff[part].r + eff[part].g + eff[part].b) / 3.0
	var w: float = tone["Walls"]
	var c: float = tone["Ceiling"]
	_check(is_equal_approx(w, c), "walls (%.3f) and ceiling (%.3f) painted alike" % [w, c])
	for part in ["Walls", "Ceiling"]:
		var ec: Color = eff[part]
		_check(ec.r > ec.g and ec.b > ec.r, "%s base colour leans violet (%.3f, %.3f, %.3f)" % [part, ec.r, ec.g, ec.b])
	# Lit, they should look alike too: the ceiling only gets the tubes' light at a graze, so it
	# gives back some light of its own.
	var cm := (room.get_node("Ceiling") as MeshInstance3D).material_override as ShaderMaterial
	_check(float(cm.get_shader_parameter(&"fill")) > 0.0, "the ceiling makes up for its grazing light")
	_check(w < 0.25 and c < 0.25, "walls and ceiling lean dark")
	_check(tone["Floor"] < 0.25, "the floor is dark too (%.3f)" % tone["Floor"])


## marcos: the joints drawn like the reference's ink, "pero que queden bien derechas"; the floor
## laid from the three boards he painted, intercalated.
func _joints_are_drawn_in_ink(room: Room, rig: LightRig) -> void:
	for part in ["Walls", "Ceiling"]:
		var m := (room.get_node(part) as MeshInstance3D).material_override as ShaderMaterial
		_check(float(m.get_shader_parameter(&"ink_width")) > 0.0, "%s joints are inked" % part)
		_check(is_zero_approx(float(m.get_shader_parameter(&"ink_wobble"))), "%s strokes are straight" % part)
	var floor_m := (room.get_node("Floor") as MeshInstance3D).material_override as ShaderMaterial
	var boards := floor_m.get_shader_parameter(&"picture") as Texture2D
	_check(boards.resource_path.ends_with("planks.webp"), "the floor is laid from marcos's boards")
	_check(int(floor_m.get_shader_parameter(&"boards")) == 2, "two boards, intercalated")
	_check(floor_m.shader.code.contains("ink_line_aa"),
		"floor plank shader uses continuous derivatives to prevent wrap artifacts")
	_check(float(floor_m.get_shader_parameter(&"gap_width")) > 0.0, "floor plank seams are inked")
	_check(is_zero_approx(float(floor_m.get_shader_parameter(&"gap_wobble"))),
		"floor plank strokes are straight like the rest of the room")
	_check(float(floor_m.get_shader_parameter(&"gap_fade")) > 0.0,
		"floor plank strokes fade naturally like pen ink")
	# Laid like a fitter would: whole columns between the side walls, from the floor's corner,
	# and no sliver against a wall.
	var s := room.size
	var from: Vector2 = floor_m.get_shader_parameter(&"floor_from")
	var fsize: Vector2 = floor_m.get_shader_parameter(&"floor_size")
	_check(is_equal_approx(from.x, -s.x / 2.0) and is_equal_approx(fsize.x, s.x), "planks start at a side wall")
	_check(is_equal_approx(from.y, -s.z / 2.0 - room.bay(&"front").out)
		and is_equal_approx(fsize.y, s.z + room.bay(&"front").out + room.bay(&"back").out), "and run wall to wall")
	var plank_w: float = fsize.x / float(floor_m.get_shader_parameter(&"columns"))
	_check(plank_w > 0.17 and plank_w < 0.23, "planks about 20 cm wide (%.3f)" % plank_w)
	_check(float(floor_m.get_shader_parameter(&"min_piece")) >= 0.3, "no piece under 30 cm at a wall")
	# Walls and ceiling wear the same cabin_paint picture, at the same size, seed, tint, and exact panel grid.
	var wm := (room.get_node("Walls") as MeshInstance3D).material_override as ShaderMaterial
	var cm := (room.get_node("Ceiling") as MeshInstance3D).material_override as ShaderMaterial
	var wp := wm.get_shader_parameter(&"picture") as Texture2D
	_check(wp != null and wp.resource_path.ends_with("cabin_paint.webp"), "walls and ceiling wear cabin_paint.webp")
	_check(wp == cm.get_shader_parameter(&"picture")
		and is_equal_approx(float(wm.get_shader_parameter(&"tile_m")), float(cm.get_shader_parameter(&"tile_m")))
		and is_equal_approx(float(wm.get_shader_parameter(&"seed")), float(cm.get_shader_parameter(&"seed")))
		and (wm.get_shader_parameter(&"tint") as Color).is_equal_approx(cm.get_shader_parameter(&"tint") as Color)
		and (wm.get_shader_parameter(&"room_size") as Vector3).is_equal_approx(cm.get_shader_parameter(&"room_size") as Vector3)
		and (wm.get_shader_parameter(&"panel_counts") as Vector2).is_equal_approx(cm.get_shader_parameter(&"panel_counts") as Vector2),
		"walls and ceiling share identical paint, tint, seed, and world-space panel grid")
	_check(room.panel_counts.x >= 2 and room.panel_counts.y >= 2
		and room.size.x / float(room.panel_counts.x) >= 0.8
		and room.size.z / float(room.panel_counts.y) >= 0.8,
		"panel counts fit the room evenly with no corner slivers")
	# Every corner of the room drawn in ink.
	var corners := room.get_node("Corners") as MeshInstance3D
	_check(room.corner_lines().size() == 18, "18 corners drawn (%d)" % room.corner_lines().size())
	_check(corners.mesh.surface_get_array_len(0) > 18 * 2 * 6 * 10, "the corner strokes are drawn along their length")
	_check(is_equal_approx(boards.get_width() / 2.0 / boards.get_height(), 256.0 / 1536.0),
		"the boards picture holds two whole boards side by side")
	var b_img := boards.get_image().duplicate() as Image
	b_img.decompress()
	var bw := b_img.get_width() / 2
	var bh := b_img.get_height()
	var board_means: Array[Vector3] = []
	var board_lums: Array[float] = []
	for bi in 2:
		var samples: Array[Vector3] = []
		var sum := Vector3.ZERO
		for y in range(0, bh, 8):
			for x in range(bi * bw, (bi + 1) * bw, 8):
				var px := b_img.get_pixel(x, y)
				var v := Vector3(px.r, px.g, px.b)
				samples.append(v)
				sum += v
		var mean := sum / float(samples.size())
		var var_sum := 0.0
		for v in samples:
			var d := v - mean
			var_sum += d.x * d.x + d.y * d.y + d.z * d.z
		var board_std := sqrt(var_sum / float(samples.size() * 3))
		_check(board_std > 0.012 and board_std < 0.032,
			"floor board %d has calm vein-free painted brushwork (std=%.3f)" % [bi, board_std])
		board_means.append(mean)
		board_lums.append(0.299 * mean.x + 0.587 * mean.y + 0.114 * mean.z)
	for i in 2:
		for j in range(i + 1, 2):
			var rgb_dist := board_means[i].distance_to(board_means[j])
			var lum_diff := absf(board_lums[i] - board_lums[j])
			_check(rgb_dist > 0.025, "floor boards %d and %d are distinct (dist=%.3f)" % [i, j, rgb_dist])
			_check(lum_diff < 0.08, "floor boards %d and %d stay similar in tone (d_lum=%.3f)" % [i, j, lum_diff])
	for name in ["CeilingFront", "CeilingBack"]:
		for b in rig.get_node(name).find_children("Housing*", "", false, false):
			var mi := b as MeshInstance3D
			var half: Vector3 = mi.get_instance_shader_parameter(&"half_size")
			_check(half.is_equal_approx((mi.mesh as BoxMesh).size / 2.0), "%s/%s knows its edges" % [name, b.name])
			var ink := (mi.material_override as ShaderMaterial)
			_check(ink and is_zero_approx(float(ink.get_shader_parameter(&"ink_wobble"))), "%s/%s inked straight" % [name, b.name])
			_check(ink and float(ink.get_shader_parameter(&"ink_width")) > 0.0, "%s/%s has ink width" % [name, b.name])
			_check(ink and float(ink.get_shader_parameter(&"seam_step")) > 0.0, "%s/%s has clean panel cuts" % [name, b.name])
			var htex := ink.get_shader_parameter(&"picture") as Texture2D
			_check(htex != null and htex.resource_path.ends_with("metal_paint.webp"), "%s/%s wears metal_paint.webp" % [name, b.name])


## marcos (2026-12-02): first furniture asset — the desk under the front window bay,
## 3 drawers on the left, discreet dark handles, hand-painted texture + inked creases.
func _desk_stands_under_front_window(room: Room, studio: Node) -> void:
	var desk := studio.get_node_or_null("Furniture/Desk") as Node3D
	_check(desk != null, "desk exists under Furniture/Desk")
	if desk == null:
		return
	var meshes := desk.find_children("*", "MeshInstance3D", true, false)
	_check(meshes.size() >= 1, "desk has modelled mesh geometry")
	if meshes.is_empty():
		return
	var mi := meshes[0] as MeshInstance3D
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	_check(verts.size() > 500, "desk is detailed modelled geometry (%d verts)" % verts.size())
	_check(colors.size() == verts.size(), "desk carries vertex colours for creases and zones")
	_check(uvs.size() == verts.size(), "desk carries UVs for AO")

	var mat := mi.material_override as ShaderMaterial
	_check(mat != null and mat.shader.resource_path.ends_with("inked_furniture.gdshader"),
		"desk uses inked_furniture shader")
	if mat != null:
		_check(float(mat.get_shader_parameter(&"ink_width")) > 0.0, "desk creases are inked")
		var paint := mat.get_shader_parameter(&"paint_tex") as Texture2D
		var ao := mat.get_shader_parameter(&"ao_tex") as Texture2D
		_check(paint != null and paint.resource_path.ends_with("desk_paint.webp"), "desk wears painted texture")
		_check(ao != null and ao.resource_path.ends_with("desk_ao.webp"), "desk uses baked AO")

	var xform := mi.global_transform
	var to_desk := desk.global_transform.affine_inverse() * xform
	var box := AABB(xform * verts[0], Vector3.ZERO)
	var left_verts := 0
	var right_verts := 0
	for p in verts:
		box = box.expand(xform * p)
		var lp := to_desk * p
		if lp.y < 0.70:
			if lp.x < -0.1:
				left_verts += 1
			elif lp.x > 0.1:
				right_verts += 1

	_check(absf(box.position.y) < 0.01, "desk rests flush on the floor (y=%.3f)" % box.position.y)
	_check(box.end.y >= 0.72 and box.end.y <= 0.80 and box.end.y < room.front_sill,
		"desk height %.3f m fits under front sill %.2f m" % [box.end.y, room.front_sill])
	_check(box.size.x >= 1.75 and box.size.x <= 1.95, "desk width %.3f m" % box.size.x)
	_check(box.size.z >= 0.70 and box.size.z <= 0.85, "desk depth %.3f m" % box.size.z)
	var hw := room.size.x / 2.0
	var front_wall_z: float = -room.size.z / 2.0 - room.bay(&"front").out
	_check(box.position.x > -hw and box.end.x < hw, "desk fits within room width")
	_check(box.position.z > front_wall_z + 0.02, "desk clears the front low wall and neon bar")
	_check(left_verts > right_verts * 2, "drawer pedestal is on the left (%d vs %d)" % [left_verts, right_verts])
	_check(desk.position.is_equal_approx(Vector3(0.85, 0, -3.93)),
		"desk shifted right to leave ficus corner and bed space")
	_check(hw - box.end.x >= 1.15 and hw - box.end.x <= 1.30,
		"right corner leaves ~1.22 m for the big ficus (%.3f m)" % (hw - box.end.x))
	_check(box.position.x - (-hw) >= 2.85,
		"left side leaves >= 2.85 m for rotated bed and walkway (%.3f m)" % (box.position.x - (-hw)))


func _mesh_world_aabb(mi: MeshInstance3D) -> AABB:
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var xf := mi.global_transform
	var box := AABB(xf * verts[0], Vector3.ZERO)
	for p in verts:
		box = box.expand(xf * p)
	return box


## marcos (2026-12-02): unified holographic workstation — compact metallic MSP console centered
## over the desk knee space, larger ~35" frameless curved 16:9 Pop!_OS display, 1 left 9:16
## planetary hologram, and 3 stacked right modular holograms with 3D volumetric objects.
func _monitors_sit_centered_over_desk_knee_space(room: Room, studio: Node) -> void:
	var desk := studio.get_node_or_null("Furniture/Desk") as Node3D
	var monitors := studio.get_node_or_null("Furniture/Monitors") as Monitors
	_check(desk != null and monitors != null, "desk and monitors rig exist under Furniture")
	if desk == null or monitors == null:
		return
	var knee_x := desk.position.x + 0.21
	var desk_min_x := desk.position.x - 0.925
	var desk_max_x := desk.position.x + 0.925

	var by_name := {}
	for node in monitors.find_children("*", "MeshInstance3D", true, false):
		by_name[node.name] = node as MeshInstance3D

	var required := [
		"Hardware", "ScreenCenter", "ScreenCenterFrame", "BrandBadge", "EmitterGlow",
		"HoloLeft", "HoloRightTop", "HoloRightMid", "HoloRightBot",
		"HoloBeam",
		"HoloVolLeft", "HoloVolRightTop", "HoloVolRightMid", "HoloVolRightBot",
	]
	for req in required:
		_check(by_name.has(req), "monitors has mesh %s" % req)
	for must_have in ["Hardware", "ScreenCenter", "ScreenCenterFrame", "BrandBadge",
			"HoloLeft", "HoloRightTop", "HoloRightMid", "HoloRightBot"]:
		if not by_name.has(must_have):
			return

	var hw := by_name["Hardware"] as MeshInstance3D
	var hw_arrays := hw.mesh.surface_get_arrays(0)
	var hw_verts: PackedVector3Array = hw_arrays[Mesh.ARRAY_VERTEX]
	var hw_colors: PackedColorArray = hw_arrays[Mesh.ARRAY_COLOR]
	var hw_uvs: PackedVector2Array = hw_arrays[Mesh.ARRAY_TEX_UV]
	_check(hw_verts.size() >= 200, "compact console hardware is beveled geometry (%d verts)" % hw_verts.size())
	_check(hw_colors.size() == hw_verts.size(), "console hardware carries vertex colours")
	_check(hw_uvs.size() == hw_verts.size(), "console hardware carries UVs for AO")
	var hw_mat := hw.material_override as ShaderMaterial
	_check(hw_mat != null and hw_mat.shader.resource_path.ends_with("brushed_metal.gdshader"),
		"console hardware uses brushed_metal shader")
	if hw_mat != null:
		var alb := hw_mat.get_shader_parameter(&"albedo_tex") as Texture2D
		var rgh := hw_mat.get_shader_parameter(&"roughness_tex") as Texture2D
		var nrm := hw_mat.get_shader_parameter(&"normal_tex") as Texture2D
		var ao := hw_mat.get_shader_parameter(&"ao_tex") as Texture2D
		_check(alb != null and alb.resource_path.ends_with("console_metal_albedo.webp"),
			"console hardware wears console_metal_albedo.webp")
		_check(rgh != null and rgh.resource_path.ends_with("console_metal_roughness.webp"),
			"console hardware uses console_metal_roughness.webp")
		_check(nrm != null and nrm.resource_path.ends_with("console_metal_normal.webp"),
			"console hardware uses console_metal_normal.webp")
		_check(ao != null and ao.resource_path.ends_with("monitors_ao.webp"),
			"console hardware uses monitors_ao.webp")
		_check(float(hw_mat.get_shader_parameter(&"metallic")) >= 0.85,
			"console hardware has brushed metallic finish")

	var hw_box := _mesh_world_aabb(hw)
	_check(absf(hw_box.position.y - 0.76) < 0.01,
		"console rests flush on desk (y=%.3f)" % hw_box.position.y)
	_check(hw_box.size.x >= 0.22 and hw_box.size.x <= 0.32,
		"console projector bar is compact (width=%.3f m)" % hw_box.size.x)
	_check(hw_box.position.z < desk.position.z - 0.15,
		"console sits further back on desk (z_min=%.3f)" % hw_box.position.z)
	_check(absf((hw_box.position.x + hw_box.end.x) * 0.5 - knee_x) < 0.02,
		"console is centered over desk knee space")

	var badge := by_name["BrandBadge"] as MeshInstance3D
	var badge_mat := badge.material_override as ShaderMaterial
	_check(badge_mat != null and badge_mat.shader.resource_path.ends_with("brand_light.gdshader"),
		"BrandBadge uses brand_light shader")
	if badge_mat != null:
		var ltex := badge_mat.get_shader_parameter(&"logo_tex") as Texture2D
		_check(ltex != null and ltex.resource_path.ends_with("pietri_logo.webp"),
			"BrandBadge wears pietri_logo.webp")
		var ge := float(badge_mat.get_shader_parameter(&"glow_energy"))
		_check(ge >= 0.7 and ge <= 1.15,
			"BrandBadge emits crisp soft-white light without bloom washout")

	var logo_light := monitors.get_node_or_null("LogoLight") as OmniLight3D
	_check(logo_light != null, "Monitors/LogoLight exists")
	if logo_light != null:
		_check(logo_light.light_energy > 0.0, "LogoLight casts real light onto console front and desk")
		_check(logo_light.global_position.z > hw_box.end.z,
			"LogoLight sits cleanly in front of console front face")
		_check(absf(logo_light.light_color.r - logo_light.light_color.g) < 0.08
			and absf(logo_light.light_color.b - logo_light.light_color.r) < 0.08,
			"LogoLight color is soft neutral white")

	var scr_frame := by_name["ScreenCenterFrame"] as MeshInstance3D
	var scr_frame_mat := scr_frame.material_override as ShaderMaterial
	_check(scr_frame_mat != null and scr_frame_mat.shader.resource_path.ends_with("hologram_screen.gdshader")
		and is_zero_approx(float(scr_frame_mat.get_shader_parameter(&"base_opacity"))),
		"ScreenCenterFrame draws thin holographic perimeter with transparent center")
	var scr_frame_box := _mesh_world_aabb(scr_frame)

	# ScreenCenter: larger ~35" frameless 16:9 curved display, swappable texture.
	var scr := by_name["ScreenCenter"] as MeshInstance3D
	var scr_mat := scr.material_override as ShaderMaterial
	_check(scr_mat != null and scr_mat.shader.resource_path.ends_with("monitor_screen.gdshader"),
		"ScreenCenter uses monitor_screen shader")
	if scr_mat != null:
		var stex := scr_mat.get_shader_parameter(&"screen_tex") as Texture2D
		_check(stex != null and stex.resource_path.ends_with("screen_center.webp"),
			"ScreenCenter displays screen_center.webp by default")
		var swap_tex := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGB8))
		monitors.set_center_texture(swap_tex)
		_check(scr_mat.get_shader_parameter(&"screen_tex") == swap_tex,
			"set_center_texture swaps ScreenCenter shader texture")
		monitors.set_center_texture(null)

	var scr_verts: PackedVector3Array = scr.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var scr_xf := scr.global_transform
	var scr_box := _mesh_world_aabb(scr)
	var scr_min_z := INF
	var scr_max_z := -INF
	for p in scr_verts:
		var wp := scr_xf * p
		scr_min_z = minf(scr_min_z, wp.z)
		scr_max_z = maxf(scr_max_z, wp.z)
	var scr_aspect := scr_box.size.x / scr_box.size.y
	var curve_depth := scr_max_z - scr_min_z
	_check(scr_box.size.x >= 0.74, "ScreenCenter is larger ~35-inch display (width=%.3f m)" % scr_box.size.x)
	_check(scr_aspect >= 1.70 and scr_aspect <= 1.85,
		"ScreenCenter is ~16:9 (aspect=%.3f)" % scr_aspect)
	_check(curve_depth >= 0.020 and curve_depth <= 0.050,
		"ScreenCenter has subtle curvature (depth=%.3f m)" % curve_depth)
	_check(absf((scr_box.position.x + scr_box.end.x) * 0.5 - knee_x) < 0.01,
		"ScreenCenter X aligns with knee space center")

	# Left 9:16 hologram + 3 stacked right modular holograms with air gaps.
	var hl := by_name["HoloLeft"] as MeshInstance3D
	var hrt := by_name["HoloRightTop"] as MeshInstance3D
	var hrm := by_name["HoloRightMid"] as MeshInstance3D
	var hrb := by_name["HoloRightBot"] as MeshInstance3D
	var hl_box := _mesh_world_aabb(hl)
	var hrt_box := _mesh_world_aabb(hrt)
	var hrm_box := _mesh_world_aabb(hrm)
	var hrb_box := _mesh_world_aabb(hrb)

	for pair in [["HoloLeft", hl, hl_box], ["HoloRightTop", hrt, hrt_box],
			["HoloRightMid", hrm, hrm_box], ["HoloRightBot", hrb, hrb_box]]:
		var hname: String = pair[0]
		var hmi: MeshInstance3D = pair[1]
		var hbox: AABB = pair[2]
		var hmat := hmi.material_override as ShaderMaterial
		_check(hmat != null and hmat.shader.resource_path.ends_with("hologram_screen.gdshader"),
			"%s uses hologram_screen shader" % hname)
		if hmat != null:
			_check(not hmat.shader.code.contains("max(tex.a, lum)"),
				"%s shader drives content mask strictly from tex.a" % hname)
		_check(hbox.position.y >= 0.90,
			"%s sits cleanly above WallBarFront sightline (y_min=%.3f)" % [hname, hbox.position.y])

	var hl_diag_w := Vector2(hl_box.size.x, hl_box.size.z).length()
	var hl_aspect := hl_diag_w / hl_box.size.y
	_check(hl_aspect >= 0.54 and hl_aspect <= 0.59,
		"HoloLeft has 9:16 vertical aspect (%.3f)" % hl_aspect)

	var gap_top_mid := hrt_box.position.y - hrm_box.end.y
	var gap_mid_bot := hrm_box.position.y - hrb_box.end.y
	_check(gap_top_mid > 0.01 and gap_mid_bot > 0.01,
		"right modules stack with crisp air gaps (%.3f m, %.3f m)" % [gap_top_mid, gap_mid_bot])

	_check(absf(hl_box.position.y - scr_frame_box.position.y) < 0.005
		and absf(hl_box.end.y - scr_frame_box.end.y) < 0.005
		and absf(hl_box.position.y - hrb_box.position.y) < 0.005
		and absf(hl_box.end.y - hrt_box.end.y) < 0.005,
		"all 3 wings align at exact same bottom and top height")

	var hl_cx := (hl_box.position.x + hl_box.end.x) * 0.5
	var hr_cx := (hrt_box.position.x + hrt_box.end.x) * 0.5
	_check(absf((hl_cx + hr_cx) * 0.5 - knee_x) < 0.01,
		"left and right wings are symmetric around knee space center (%.3f, %.3f)" % [hl_cx, hr_cx])

	# Verify swappable hologram texture API.
	var holo_swap := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	monitors.set_holo_texture(&"left", holo_swap)
	_check((hl.material_override as ShaderMaterial).get_shader_parameter(&"screen_tex") == holo_swap,
		"set_holo_texture swaps HoloLeft shader texture")
	monitors.set_holo_texture(&"left", null)

	# Verify all 4 volumetric 3D hologram meshes carry vertex colors, real depth, and volume shader.
	for vname in ["HoloVolLeft", "HoloVolRightTop", "HoloVolRightMid", "HoloVolRightBot"]:
		var vmi := by_name[vname] as MeshInstance3D
		var varr := vmi.mesh.surface_get_arrays(0)
		var vverts: PackedVector3Array = varr[Mesh.ARRAY_VERTEX]
		var vcols: PackedColorArray = varr[Mesh.ARRAY_COLOR]
		_check(vcols.size() == vverts.size() and vverts.size() > 20,
			"%s carries 3D geometry and vertex colours" % vname)
		var vmat := vmi.material_override as ShaderMaterial
		_check(vmat != null and vmat.shader.resource_path.ends_with("hologram_volume.gdshader"),
			"%s uses hologram_volume shader" % vname)
		var vbox := _mesh_world_aabb(vmi)
		_check(vbox.size.z >= 0.008, "%s has real 3D depth (%.3f m)" % [vname, vbox.size.z])

	# Rig fits within desk width and clears slanted front window.
	_check(hl_box.position.x > desk_min_x and hrt_box.end.x < desk_max_x,
		"entire monitor rig fits inside desk X bounds [%.3f, %.3f]" % [hl_box.position.x, hrt_box.end.x])

	var fb := room.bay(&"front")
	var sill_z: float = -room.size.z * 0.5 - fb.out
	var min_clearance := INF
	for mname in required:
		var mi := by_name[mname] as MeshInstance3D
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var xf := mi.global_transform
		for p in verts:
			var wp := xf * p
			var glass_z: float = sill_z + maxf(wp.y - fb.sill, 0.0) * tan(fb.tilt)
			min_clearance = minf(min_clearance, wp.z - glass_z)
	_check(min_clearance >= 0.05,
		"all monitor meshes clear the slanted front window (min clearance=%.3f m)" % min_clearance)


## marcos (2026-12-03): redesigned floating futuristic kitchen — tall slanted-back fridge (-X),
## slimmed counter, 2.05 m panoramic floating pecera with flush glass lid at 1.05 m, stretched
## desayunador aligned to hydroponics midpoint, and symmetric upper floating hanging-plant shelf.
func _kitchen_floats_under_back_window(room: Room, studio: Node) -> void:
	var kitchen := studio.get_node_or_null("Furniture/Kitchen") as Kitchen
	_check(kitchen != null, "kitchen exists under Furniture/Kitchen")
	if kitchen == null:
		return

	var by_name := {}
	for node in kitchen.find_children("*", "MeshInstance3D", true, false):
		by_name[node.name] = node as MeshInstance3D

	var required := [
		"CabinetBody", "Countertop", "BrushedMetal",
		"GlassAppliances", "GlowCyan", "GlowPink",
		"Aquascape", "TankGlass", "TankWater", "TankLight", "UpperGrowLight",
	]
	for req in required:
		_check(by_name.has(req), "kitchen has mesh %s" % req)
	for req in required:
		if not by_name.has(req):
			return

	for name in ["CabinetBody", "Countertop"]:
		var mat := (by_name[name] as MeshInstance3D).material_override as ShaderMaterial
		_check(mat != null and mat.shader.resource_path.ends_with("inked_furniture.gdshader"),
			"%s uses inked_furniture shader" % name)
		if mat != null:
			var paint := mat.get_shader_parameter(&"paint_tex") as Texture2D
			var ao := mat.get_shader_parameter(&"ao_tex") as Texture2D
			_check(paint != null and paint.resource_path.ends_with("desk_paint.webp"),
				"%s wears desk_paint.webp" % name)
			_check(ao != null and ao.resource_path.ends_with("kitchen_ao.webp"),
				"%s uses kitchen_ao.webp" % name)

	var metal_mat := (by_name["BrushedMetal"] as MeshInstance3D).material_override as ShaderMaterial
	_check(metal_mat != null and metal_mat.shader.resource_path.ends_with("brushed_metal.gdshader"),
		"BrushedMetal uses brushed_metal shader")
	if metal_mat != null:
		var alb := metal_mat.get_shader_parameter(&"albedo_tex") as Texture2D
		var rgh := metal_mat.get_shader_parameter(&"roughness_tex") as Texture2D
		var nrm := metal_mat.get_shader_parameter(&"normal_tex") as Texture2D
		var ao := metal_mat.get_shader_parameter(&"ao_tex") as Texture2D
		_check(alb != null and alb.resource_path.ends_with("console_metal_albedo.webp"),
			"BrushedMetal wears console_metal_albedo.webp")
		_check(rgh != null and rgh.resource_path.ends_with("console_metal_roughness.webp"),
			"BrushedMetal uses console_metal_roughness.webp")
		_check(nrm != null and nrm.resource_path.ends_with("console_metal_normal.webp"),
			"BrushedMetal uses console_metal_normal.webp")
		_check(ao != null and ao.resource_path.ends_with("kitchen_ao.webp"),
			"BrushedMetal uses kitchen_ao.webp")

	var glass_mat := (by_name["GlassAppliances"] as MeshInstance3D).material_override as StandardMaterial3D
	_check(glass_mat != null and glass_mat.roughness >= 0.85 and not glass_mat.clearcoat_enabled,
		"GlassAppliances uses low-glare matte finish so cooktop rings read clearly")
	var tank_glass_mat := (by_name["TankGlass"] as MeshInstance3D).material_override as StandardMaterial3D
	_check(tank_glass_mat != null and tank_glass_mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED,
		"TankGlass is unshaded so room lights do not bounce white glare off pecera")
	var water_mat := (by_name["TankWater"] as MeshInstance3D).material_override as ShaderMaterial
	_check(water_mat != null and water_mat.shader.resource_path.ends_with("aquarium_water.gdshader")
		and water_mat.shader.code.contains("unshaded"),
		"kitchen TankWater uses unshaded aquarium_water shader")

	var body_box := _mesh_world_aabb(by_name["CabinetBody"])
	var top_box := _mesh_world_aabb(by_name["Countertop"])
	var metal_box := _mesh_world_aabb(by_name["BrushedMetal"])
	var combined := body_box.merge(top_box).merge(metal_box)
	for req in ["GlassAppliances", "GlowCyan", "GlowPink", "Aquascape", "TankGlass", "TankWater", "TankLight"]:
		combined = combined.merge(_mesh_world_aabb(by_name[req]))

	_check(combined.position.y >= 0.16,
		"entire kitchen floats with >= 16 cm open air below (min_y=%.3f m)" % combined.position.y)

	# Check tall fridge (~2.00 m on -X), open 45 cm bays (zero brackets under floating shelf), ceiling-integrated upper bay.
	var fridge_max_y := 0.0
	var left_mid_gap_clear := true
	var right_mid_gap_clear := true
	var upper_shelf_min_y := INF
	var upper_bay_max_y := 0.0
	var upper_bay_min_z := INF
	for mname in ["CabinetBody", "Countertop", "BrushedMetal"]:
		var mi := by_name[mname] as MeshInstance3D
		var xf := mi.global_transform
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for p in verts:
			var wp := xf * p
			if wp.x <= -2.35 and wp.y < 2.20:
				fridge_max_y = maxf(fridge_max_y, wp.y)
			if wp.y >= 2.02 and wp.y <= 2.42:
				if mname == "BrushedMetal" or wp.x < -2.35 or wp.x > 2.35:
					if wp.x < -2.35:
						right_mid_gap_clear = false
					if wp.x > 2.35:
						left_mid_gap_clear = false
			if wp.y >= 2.02 and wp.y <= 2.42 and mname == "BrushedMetal" and absf(wp.x) < 2.35:
				# Zero visible cantilever brackets under the floating upper shelf.
				left_mid_gap_clear = false
			if wp.y >= 2.40:
				upper_shelf_min_y = minf(upper_shelf_min_y, wp.y)
				upper_bay_max_y = maxf(upper_bay_max_y, wp.y)
				upper_bay_min_z = minf(upper_bay_min_z, wp.z)
	_check(absf(fridge_max_y - 2.00) < 0.02,
		"tall fridge reaches ~2.00 m (%.3f m)" % fridge_max_y)
	_check(right_mid_gap_clear and left_mid_gap_clear,
		"both 45 cm upper side bays stay open and upper shelf floats with zero visible brackets")
	_check(upper_shelf_min_y >= 2.42 and upper_shelf_min_y <= 2.45,
		"upper floating shelf sits cleanly at ~2.43 m (min_y=%.3f m)" % upper_shelf_min_y)
	_check(upper_bay_max_y >= 3.19,
		"upper hydroponic bay integrates flush into ceiling (max_y=%.3f m)" % upper_bay_max_y)
	_check(upper_bay_min_z > 3.502,
		"ceiling-integrated upper bay clears Hydroponics at z=3.500 (min_z=%.3f m)" % upper_bay_min_z)
	_check(absf(body_box.position.x - (-2.98)) < 0.02 and absf(body_box.end.x - 2.98) < 0.02,
		"upper bay spans symmetrically wall-to-wall [%.2f, %.2f]" % [body_box.position.x, body_box.end.x])

	var hw := room.size.x * 0.5
	var bb := room.bay(&"back")
	var back_wall_z: float = room.size.z * 0.5 + bb.out
	_check(combined.position.x > -hw + 0.01,
		"kitchen clears right (-X) wall (min_x=%.3f)" % combined.position.x)

	# Stretched desayunador aligns with midpoint z ~ 1.884 m and top ~1.05 m.
	var wing_max_y := 0.0
	var top_xf := (by_name["Countertop"] as MeshInstance3D).global_transform
	var top_verts: PackedVector3Array = (by_name["Countertop"] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for p in top_verts:
		var wp := top_xf * p
		if wp.y < 1.50:
			wing_max_y = maxf(wing_max_y, wp.y)
	_check(absf(wing_max_y - 1.05) < 0.015,
		"desayunador top is ~1.05 m (%.3f m)" % wing_max_y)
	_check(absf(top_box.position.z - 1.884) < 0.03,
		"stretched desayunador reaches midpoint z ~ 1.884 m (min_z=%.3f m)" % top_box.position.z)

	var pink_box := _mesh_world_aabb(by_name["GlowPink"])
	var cyan_box := _mesh_world_aabb(by_name["GlowCyan"])
	_check(pink_box.position.x > -2.35 + 0.30,
		"domino cooktop sits cleanly inward from tall fridge (min_x=%.3f)" % pink_box.position.x)
	_check(pink_box.size.z > pink_box.size.x * 1.4,
		"2-burner domino cooktop runs inline front-to-back (%.3f x %.3f m)" % [pink_box.size.x, pink_box.size.z])
	_check(cyan_box.end.y <= 1.16,
		"cyan LEDs stay below lower/fridge top zones (cyan max_y=%.3f)" % cyan_box.end.y)

	# Panoramic floating pecera + clear glass counter divider + flush glass lid at 1.05 m.
	var glass_box := _mesh_world_aabb(by_name["TankGlass"])
	_check(glass_box.position.x >= 0.39 and glass_box.position.x <= 0.41 and glass_box.end.x <= 2.44 and glass_box.size.x >= 1.95,
		"panoramic pecera & glass divider span x=[%.3f, %.3f] (width=%.3f m)" % [glass_box.position.x, glass_box.end.x, glass_box.size.x])
	_check(absf(glass_box.end.y - 1.05) < 0.015,
		"pecera flush glass lid meets desayunador height ~1.05 m (%.3f m)" % glass_box.end.y)
	_check(glass_box.position.y >= 0.34,
		"pecera rests on floating sump cradle above floor (min_y=%.3f m)" % glass_box.position.y)

	# Submerged TankPlants inside TankGlass & zero UpperPlants when show_upper_plants is false.
	var tank_plants := kitchen.get_node_or_null("TankPlants") as Node3D
	var upper_plants := kitchen.get_node_or_null("UpperPlants") as Node3D
	_check(tank_plants != null, "kitchen TankPlants exists")
	_check(not kitchen.show_upper_plants and upper_plants == null,
		"upper shelf plants are hidden (furniture-only) by default")
	var upper_lights := []
	var tank_lights := []
	var under_lights := []
	for c in kitchen.get_children():
		if c is OmniLight3D:
			var ol := c as OmniLight3D
			if ol.name.begins_with("UpperShelfLight_"):
				upper_lights.append(ol)
			elif ol.name.begins_with("TankLight_"):
				tank_lights.append(ol)
			elif ol.name.begins_with("UnderGlow") or ol.name == "BarWingGlow":
				under_lights.append(ol)
	_check(upper_lights.size() >= 12 and upper_lights.all(func(l): return is_zero_approx(l.light_specular)),
		"upper bay uses >= 12 zero-specular wash lights for smooth illumination (%d)" % upper_lights.size())
	_check(tank_lights.size() == 4 and under_lights.size() == 5,
		"pecera tank lights (%d) and kitchen underglow lights (%d) preserved" % [tank_lights.size(), under_lights.size()])
	if tank_plants != null:
		var t_count := 0
		var t_box := AABB()
		var t_init := false
		for c in tank_plants.get_children():
			if c is MultiMeshInstance3D:
				var mmi := c as MultiMeshInstance3D
				if mmi.multimesh != null:
					t_count += mmi.multimesh.instance_count
					var la := mmi.multimesh.mesh.get_aabb()
					var mxf := mmi.global_transform
					for inst_xf in mmi.get_meta(&"instance_transforms", []):
						var xf := mxf * (inst_xf as Transform3D)
						var pts: Array[Vector3] = [la.position, la.end]
						for pt in pts:
							var wp := xf * pt
							if not t_init:
								t_box = AABB(wp, Vector3.ZERO)
								t_init = true
							else:
								t_box = t_box.expand(wp)
		_check(t_count >= 16, "Poly Haven aquatic plants populate panoramic pecera (%d)" % t_count)
		_check(t_init and t_box.position.y >= glass_box.position.y and t_box.end.y <= glass_box.end.y
			and t_box.position.x >= glass_box.position.x - 0.02 and t_box.end.x <= glass_box.end.x + 0.02
			and t_box.position.z >= glass_box.position.z - 0.02 and t_box.end.z <= glass_box.end.z + 0.02,
			"kitchen TankPlants stay inside TankGlass bounds (t=%s vs g=%s)" % [t_box, glass_box])

	if upper_plants != null:
		var u_count := 0
		var u_box := AABB()
		var u_init := false
		for c in upper_plants.get_children():
			if c is MultiMeshInstance3D:
				var mmi := c as MultiMeshInstance3D
				if mmi.multimesh != null:
					u_count += mmi.multimesh.instance_count
					var la := mmi.multimesh.mesh.get_aabb()
					var mxf := mmi.global_transform
					for inst_xf in mmi.get_meta(&"instance_transforms", []):
						var xf := mxf * (inst_xf as Transform3D)
						var pts: Array[Vector3] = [la.position, la.end]
						for pt in pts:
							var wp := xf * pt
							if not u_init:
								u_box = AABB(wp, Vector3.ZERO)
								u_init = true
							else:
								u_box = u_box.expand(wp)
		_check(u_count >= 40, "upper floating shelf has lush trailing foliage (%d clusters)" % u_count)
		_check(u_init and u_box.position.y >= 2.24 and u_box.end.y <= 2.90,
			"upper trailing plants drape just below upper shelf without blocking window (y=[%.2f, %.2f])" % [u_box.position.y, u_box.end.y])

	# Animated swimming fish inside panoramic pecera.
	var school := kitchen.get_node_or_null("FishSchool") as Node3D
	_check(school != null, "kitchen FishSchool exists")
	if school != null:
		var swimmers: Array[MeshInstance3D] = []
		for c in school.get_children():
			if c is MeshInstance3D and c.visible:
				swimmers.append(c as MeshInstance3D)
		_check(swimmers.size() >= 10, "at least 10 swimming fish in panoramic pecera (%d)" % swimmers.size())
		var start_pos: Array[Vector3] = []
		for f in swimmers:
			start_pos.append(f.global_position)
		var all_inside := true
		for _step in 10:
			kitchen.step_fish(1.2)
			for f in swimmers:
				var gp := f.global_position
				if gp.x <= glass_box.position.x + 0.02 or gp.x >= glass_box.end.x - 0.02 \
						or gp.y <= glass_box.position.y + 0.04 or gp.y >= glass_box.end.y - 0.04 \
						or gp.z <= glass_box.position.z + 0.02 or gp.z >= back_wall_z - 0.05:
					all_inside = false
					break
			if not all_inside:
				break
		_check(all_inside, "all kitchen fish swim inside TankGlass across 12 s")
		var moved_all := true
		for idx in swimmers.size():
			if swimmers[idx].global_position.distance_to(start_pos[idx]) <= 0.05:
				moved_all = false
				break
		_check(moved_all, "every kitchen fish swims to a new position")

	var min_clearance := INF
	for mname in required:
		var mi := by_name[mname] as MeshInstance3D
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var xf := mi.global_transform
		for p in verts:
			var wp := xf * p
			var glass_z: float = back_wall_z - maxf(wp.y - bb.sill, 0.0) * tan(bb.tilt)
			min_clearance = minf(min_clearance, glass_z - wp.z)
	_check(min_clearance >= 0.008,
		"all kitchen meshes clear the back low wall and slanted wall (min clearance=%.3f m)" % min_clearance)


## marcos (2026-12-03): two futuristic cantilever bar stools in brushed titanium & terracotta
## boucle upholstery facing each other across the stretched cantilevered desayunador wing.
func _bar_stools_face_across_desayunador(room: Room, studio: Node) -> void:
	var kitchen := studio.get_node_or_null("Furniture/Kitchen") as Kitchen
	var left_stool := studio.get_node_or_null("Furniture/BarStoolLeft") as BarStool
	var right_stool := studio.get_node_or_null("Furniture/BarStoolRight") as BarStool
	_check(left_stool != null and right_stool != null,
		"BarStoolLeft and BarStoolRight exist under Furniture")
	if left_stool == null or right_stool == null or kitchen == null:
		return

	var body_box := _mesh_world_aabb(kitchen.get_node("Model/CabinetBody") as MeshInstance3D)
	var hw := room.size.x * 0.5
	var center_x := 0.825

	for pair in [["BarStoolLeft", left_stool, 1.0], ["BarStoolRight", right_stool, -1.0]]:
		var sname: String = pair[0]
		var stool: BarStool = pair[1]
		var expected_dir_x: float = pair[2]
		var by_name := {}
		for node in stool.find_children("*", "MeshInstance3D", true, false):
			by_name[node.name] = node as MeshInstance3D
		_check(by_name.has("BrushedMetal") and by_name.has("Upholstery"),
			"%s has BrushedMetal and Upholstery meshes" % sname)
		if not by_name.has("BrushedMetal") or not by_name.has("Upholstery"):
			continue

		var mmat := (by_name["BrushedMetal"] as MeshInstance3D).material_override as ShaderMaterial
		_check(mmat != null and mmat.shader.resource_path.ends_with("brushed_metal.gdshader"),
			"%s BrushedMetal uses brushed_metal shader" % sname)
		if mmat != null:
			var alb := mmat.get_shader_parameter(&"albedo_tex") as Texture2D
			var ao := mmat.get_shader_parameter(&"ao_tex") as Texture2D
			_check(alb != null and alb.resource_path.ends_with("console_metal_albedo.webp"),
				"%s BrushedMetal wears console_metal_albedo.webp" % sname)
			_check(ao != null and ao.resource_path.ends_with("stool_ao.webp"),
				"%s BrushedMetal uses stool_ao.webp" % sname)

		var fmat := (by_name["Upholstery"] as MeshInstance3D).material_override as ShaderMaterial
		_check(fmat != null and fmat.shader.resource_path.ends_with("inked_fabric.gdshader"),
			"%s Upholstery uses inked_fabric shader" % sname)
		if fmat != null:
			var ftex := fmat.get_shader_parameter(&"fabric_tex") as Texture2D
			var fao := fmat.get_shader_parameter(&"ao_tex") as Texture2D
			_check(ftex != null and ftex.resource_path.ends_with("fabric_terracotta.webp"),
				"%s Upholstery wears fabric_terracotta.webp" % sname)
			_check(fao != null and fao.resource_path.ends_with("stool_ao.webp"),
				"%s Upholstery uses stool_ao.webp" % sname)

		var m_box := _mesh_world_aabb(by_name["BrushedMetal"] as MeshInstance3D)
		var u_box := _mesh_world_aabb(by_name["Upholstery"] as MeshInstance3D)
		var combined := m_box.merge(u_box)

		_check(absf(combined.position.y) < 0.01,
			"%s rests flush on floor (min_y=%.3f)" % [sname, combined.position.y])
		_check(combined.end.y >= 0.96 and combined.end.y <= 1.06 and combined.end.y <= room.back_sill + 0.01,
			"%s height %.3f m fits comfortably with 1.05 m bar & %.2f m sill" % [sname, combined.end.y, room.back_sill])
		_check(combined.position.x > -hw + 0.05 and combined.end.x < hw - 0.05,
			"%s clears room side walls" % sname)
		_check(combined.end.z < body_box.position.z - 0.05,
			"%s clears kitchen CabinetBody (max_z=%.3f < %.3f)" % [sname, combined.end.z, body_box.position.z])

		# Local +Z faces toward the desayunador centerline.
		var fwd := stool.global_basis.z
		_check(fwd.x * expected_dir_x > 0.95,
			"%s faces across desayunador toward center (fwd.x=%.2f)" % [sname, fwd.x])

		# Backrest & armrest tips above y = 0.90 stay cleanly outside the desayunador slab x in [0.40, 1.25].
		var up_mi := by_name["Upholstery"] as MeshInstance3D
		var u_verts: PackedVector3Array = up_mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var xf := up_mi.global_transform
		for p in u_verts:
			var wp := xf * p
			if wp.y > 0.90:
				_check(wp.x < 0.39 or wp.x > 1.26,
					"%s backrest/armrest above 0.90 m clears desayunador slab (wp.x=%.3f)" % [sname, wp.x])
				if wp.x >= 0.39 and wp.x <= 1.26:
					break

	_check(is_equal_approx(left_stool.position.z, right_stool.position.z),
		"facing stools align along Z (%.3f vs %.3f)" % [left_stool.position.z, right_stool.position.z])
	_check(absf((left_stool.position.x + right_stool.position.x) * 0.5 - center_x) < 0.01,
		"facing stools sit symmetrically around desayunador center x=%.3f" % center_x)


## marcos (2026-12-03): floor-standing hydroponic/aquaponic module on the +X wall opposite
## the desayunador, 1 grow-light bar per shelf, no side plants, and animated swimming fish.
func _hydroponics_stands_opposite_desayunador(room: Room, studio: Node) -> void:
	var hydro := studio.get_node_or_null("Furniture/Hydroponics") as Hydroponics
	var right_stool := studio.get_node_or_null("Furniture/BarStoolRight") as BarStool
	_check(hydro != null, "hydroponics exists under Furniture/Hydroponics")
	if hydro == null:
		return

	var by_name := {}
	for node in hydro.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		by_name[node.name] = node as MeshInstance3D

	var required := [
		"CabinetBody", "BackPanel", "Troughs", "BrushedMetal",
		"GrowLights", "TankLight", "TankGlass", "TankWater",
		"Aquascape",
	]
	for req in required:
		_check(by_name.has(req), "hydroponics has mesh %s" % req)
	for req in required:
		if not by_name.has(req):
			return

	for name in ["CabinetBody", "BackPanel", "Troughs"]:
		var mat := (by_name[name] as MeshInstance3D).material_override as ShaderMaterial
		_check(mat != null and mat.shader.resource_path.ends_with("inked_furniture.gdshader"),
			"%s uses inked_furniture shader" % name)
		if mat != null:
			var paint := mat.get_shader_parameter(&"paint_tex") as Texture2D
			var ao := mat.get_shader_parameter(&"ao_tex") as Texture2D
			_check(paint != null and paint.resource_path.ends_with("desk_paint.webp"),
				"%s wears desk_paint.webp" % name)
			_check(ao != null and ao.resource_path.ends_with("hydroponics_ao.webp"),
				"%s uses hydroponics_ao.webp" % name)

	var metal_mat := (by_name["BrushedMetal"] as MeshInstance3D).material_override as ShaderMaterial
	_check(metal_mat != null and metal_mat.shader.resource_path.ends_with("brushed_metal.gdshader"),
		"hydroponics BrushedMetal uses brushed_metal shader")
	if metal_mat != null:
		var alb := metal_mat.get_shader_parameter(&"albedo_tex") as Texture2D
		var ao := metal_mat.get_shader_parameter(&"ao_tex") as Texture2D
		_check(alb != null and alb.resource_path.ends_with("console_metal_albedo.webp"),
			"hydroponics BrushedMetal wears console_metal_albedo.webp")
		_check(ao != null and ao.resource_path.ends_with("hydroponics_ao.webp"),
			"hydroponics BrushedMetal uses hydroponics_ao.webp")

	var water_mat := (by_name["TankWater"] as MeshInstance3D).material_override as ShaderMaterial
	_check(water_mat != null and water_mat.shader.resource_path.ends_with("aquarium_water.gdshader"),
		"TankWater uses aquarium_water shader")

	# Verify 8 FLUX.1 Kontext illustrated foliage card species on shelves + Poly Haven plants inside tank.
	var shelf_plants := hydro.get_node_or_null("ShelfPlants") as Node3D
	var tank_plants := hydro.get_node_or_null("TankPlants") as Node3D
	_check(shelf_plants != null and tank_plants != null, "ShelfPlants and TankPlants exist")
	if shelf_plants == null or tank_plants == null:
		return

	var shelf_mmis: Array[MultiMeshInstance3D] = []
	var shelf_total_instances := 0
	var shelf_box := AABB()
	var shelf_box_init := false
	for c in shelf_plants.get_children():
		if c is MultiMeshInstance3D:
			var mmi := c as MultiMeshInstance3D
			shelf_mmis.append(mmi)
			var fmat := mmi.material_override as ShaderMaterial
			_check(fmat != null and fmat.shader.resource_path.ends_with("foliage_card.gdshader"),
				"%s uses foliage_card shader" % mmi.name)
			if fmat != null:
				var dtex := fmat.get_shader_parameter(&"albedo_tex") as Texture2D
				_check(dtex != null and dtex.resource_path.contains("/cards/") and dtex.resource_path.ends_with(".webp"),
					"%s wears illustrated botanical card WebP" % mmi.name)
			if mmi.multimesh != null and mmi.multimesh.mesh != null:
				shelf_total_instances += mmi.multimesh.instance_count
				var local_aabb := mmi.multimesh.mesh.get_aabb()
				var corners: Array[Vector3] = [
					local_aabb.position,
					local_aabb.position + Vector3(local_aabb.size.x, 0, 0),
					local_aabb.position + Vector3(0, local_aabb.size.y, 0),
					local_aabb.position + Vector3(0, 0, local_aabb.size.z),
					local_aabb.position + Vector3(local_aabb.size.x, local_aabb.size.y, 0),
					local_aabb.position + Vector3(local_aabb.size.x, 0, local_aabb.size.z),
					local_aabb.position + Vector3(0, local_aabb.size.y, local_aabb.size.z),
					local_aabb.end,
				]
				var mxf := mmi.global_transform
				var xforms: Array = mmi.get_meta(&"instance_transforms", [])
				_check(xforms.size() == mmi.multimesh.instance_count,
					"%s exposes transforms for all %d instances" % [mmi.name, mmi.multimesh.instance_count])
				for inst_xf in xforms:
					var xf := mxf * (inst_xf as Transform3D)
					for pt in corners:
						var wp: Vector3 = xf * pt
						if not shelf_box_init:
							shelf_box = AABB(wp, Vector3.ZERO)
							shelf_box_init = true
						else:
							shelf_box = shelf_box.expand(wp)

	_check(shelf_mmis.size() == 8, "8 illustrated botanical card species on shelves (%d)" % shelf_mmis.size())
	_check(shelf_total_instances >= 120, "lush MultiMesh card count on shelves (%d >= 120)" % shelf_total_instances)

	var tank_mmis: Array[MultiMeshInstance3D] = []
	var tank_total_instances := 0
	var tank_plant_box := AABB()
	var tank_box_init := false
	for c in tank_plants.get_children():
		if c is MultiMeshInstance3D:
			var mmi := c as MultiMeshInstance3D
			tank_mmis.append(mmi)
			var fmat := mmi.material_override as ShaderMaterial
			_check(fmat != null and fmat.shader.resource_path.ends_with("polyhaven_foliage.gdshader"),
				"%s uses polyhaven_foliage shader" % mmi.name)
			if mmi.multimesh != null and mmi.multimesh.mesh != null:
				tank_total_instances += mmi.multimesh.instance_count
				var local_aabb := mmi.multimesh.mesh.get_aabb()
				var mxf := mmi.global_transform
				var tank_pts: Array[Vector3] = [local_aabb.position, local_aabb.end]
				var txforms: Array = mmi.get_meta(&"instance_transforms", [])
				_check(txforms.size() == mmi.multimesh.instance_count,
					"%s exposes transforms for all %d instances" % [mmi.name, mmi.multimesh.instance_count])
				for inst_xf in txforms:
					var xf := mxf * (inst_xf as Transform3D)
					for pt in tank_pts:
						var wp: Vector3 = xf * pt
						if not tank_box_init:
							tank_plant_box = AABB(wp, Vector3.ZERO)
							tank_box_init = true
						else:
							tank_plant_box = tank_plant_box.expand(wp)
	_check(tank_mmis.size() >= 2 and tank_total_instances >= 10,
		"Poly Haven aquatic plants populate the aquarium (%d species, %d instances)" % [tank_mmis.size(), tank_total_instances])

	var combined := _mesh_world_aabb(by_name["CabinetBody"])
	for req in required:
		combined = combined.merge(_mesh_world_aabb(by_name[req]))

	var hw := room.size.x * 0.5
	_check(absf(combined.position.y) < 0.01,
		"hydroponics reaches and rests flush on the floor (min_y=%.3f)" % combined.position.y)
	_check(combined.end.y >= 2.70 and combined.end.y <= 2.95 and combined.end.y < room.size.y,
		"hydroponics height %.3f m fits under ceiling %.2f m" % [combined.end.y, room.size.y])
	_check(absf(combined.end.x - hw) < 0.015,
		"hydroponics sits flush against +X wall (max_x=%.3f vs %.3f)" % [combined.end.x, hw])
	_check(combined.size.x >= 0.38 and combined.size.x <= 0.50,
		"hydroponics depth %.3f m is sleek" % combined.size.x)
	_check(combined.position.z >= 1.20 and combined.end.z <= 3.58,
		"hydroponics Z [%.3f, %.3f] clears door and back window cheek" % [combined.position.z, combined.end.z])

	if right_stool != null:
		var stool_box := _mesh_world_aabb(right_stool.get_node("Model/BrushedMetal") as MeshInstance3D)
		stool_box = stool_box.merge(_mesh_world_aabb(right_stool.get_node("Model/Upholstery") as MeshInstance3D))
		var walkway := combined.position.x - stool_box.end.x
		_check(walkway >= 0.45,
			"comfortable walkway behind BarStoolRight (%.3f m >= 0.45 m)" % walkway)

	# Verify 5 distinct per-shelf grow-light bars + 1 tank light bar.
	var grow_mi := by_name["GrowLights"] as MeshInstance3D
	var grow_verts: PackedVector3Array = grow_mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var grow_xf := grow_mi.global_transform
	var band_ys: Array[float] = []
	for p in grow_verts:
		var wy := (grow_xf * p).y
		var seen := false
		for by in band_ys:
			if absf(wy - by) < 0.10:
				seen = true
				break
		if not seen:
			band_ys.append(wy)
	band_ys.sort()
	_check(band_ys.size() == 5, "5 distinct per-shelf grow-light bars (%d found)" % band_ys.size())
	for i in range(1, band_ys.size()):
		_check(band_ys[i] - band_ys[i - 1] > 0.25,
			"grow bar %d separated from bar %d (%.3f m)" % [i, i - 1, band_ys[i] - band_ys[i - 1]])
	var tank_light_box := _mesh_world_aabb(by_name["TankLight"])
	_check(tank_light_box.end.y < 1.00 and tank_light_box.position.y > 0.88,
		"TankLight sits under tank deck above water (y=[%.3f, %.3f])" % [tank_light_box.position.y, tank_light_box.end.y])

	# Verify NO side plants and NO floor potted plant, and TankPlants inside TankGlass.
	var trough_box := _mesh_world_aabb(by_name["Troughs"])
	var glass_box := _mesh_world_aabb(by_name["TankGlass"])
	_check(shelf_box_init and shelf_box.position.y >= 0.98 and shelf_box.end.y < 2.68,
		"no floor potted plant; ShelfPlants stay on shelves (y=[%.3f, %.3f])" % [shelf_box.position.y, shelf_box.end.y])
	_check(shelf_box.position.z >= trough_box.position.z - 0.02
		and shelf_box.end.z <= trough_box.end.z + 0.02,
		"no side plants; ShelfPlants Z [%.3f, %.3f] stay strictly inside Troughs [%.3f, %.3f]" % [
			shelf_box.position.z, shelf_box.end.z, trough_box.position.z, trough_box.end.z])
	_check(tank_box_init and tank_plant_box.position.y >= glass_box.position.y
		and tank_plant_box.end.y <= glass_box.end.y
		and tank_plant_box.position.z >= glass_box.position.z
		and tank_plant_box.end.z <= glass_box.end.z,
		"TankPlants stay cleanly inside TankGlass bounds")

	# Verify animated swimming fish inside TankGlass.
	var school := hydro.get_node_or_null("FishSchool") as Node3D
	_check(school != null, "FishSchool node exists")
	if school != null:
		var swimmers: Array[MeshInstance3D] = []
		for c in school.get_children():
			if c is MeshInstance3D and c.visible:
				swimmers.append(c as MeshInstance3D)
		_check(swimmers.size() >= 8, "at least 8 visible swimming fish (%d)" % swimmers.size())
		var start_pos: Array[Vector3] = []
		for f in swimmers:
			var fmat := f.material_override as ShaderMaterial
			_check(fmat != null and fmat.shader.resource_path.ends_with("fish.gdshader"),
				"%s uses animated fish shader" % f.name)
			start_pos.append(f.global_position)

		var all_inside := true
		for _step in 10:
			hydro.step_fish(1.2)
			for f in swimmers:
				var gp := f.global_position
				if gp.x <= glass_box.position.x + 0.02 or gp.x >= glass_box.end.x - 0.02 \
						or gp.y <= glass_box.position.y + 0.04 or gp.y >= glass_box.end.y - 0.04 \
						or gp.z <= glass_box.position.z + 0.04 or gp.z >= glass_box.end.z - 0.04:
					all_inside = false
					break
			if not all_inside:
				break
		_check(all_inside, "all fish remain inside TankGlass bounds across 12 s of swimming")

		var moved_all := true
		for idx in swimmers.size():
			if swimmers[idx].global_position.distance_to(start_pos[idx]) <= 0.05:
				moved_all = false
				break
		_check(moved_all, "every fish swims to a new position after stepping time")
