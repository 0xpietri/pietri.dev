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
	_mate_set_sits_on_desayunador(room, studio)
	_greenery_on_shelf_and_by_fridge(room, studio)
	_lofi_screen_pass_starts_off(studio)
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
			_check(y >= 2.43 and y <= 2.51,
				"back bar sits cleanly underneath slimmed floating upper shelf (y=%.3f m)" % y)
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
		"GlassAppliances", "GlowCyan", "GlowRiser", "GlowFridge", "GlowPink", "UpperGrowLight",
	]
	for req in required:
		_check(by_name.has(req), "kitchen has mesh %s" % req)
	for forbidden in ["TechMetal", "TankGlass", "TankWater", "Aquascape", "TankLight", "UpperTrough"]:
		_check(not by_name.has(forbidden), "kitchen %s was removed/relocated" % forbidden)
	_check(kitchen.get_node_or_null("FishSchool") == null and kitchen.get_node_or_null("TankPlants") == null,
		"kitchen FishSchool and TankPlants were relocated to Hydroponics")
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

	var body_box := _mesh_world_aabb(by_name["CabinetBody"])
	var top_box := _mesh_world_aabb(by_name["Countertop"])
	var metal_box := _mesh_world_aabb(by_name["BrushedMetal"])
	var combined := body_box.merge(top_box).merge(metal_box)
	for req in ["GlassAppliances", "GlowCyan", "GlowRiser", "GlowFridge", "GlowPink", "UpperGrowLight"]:
		combined = combined.merge(_mesh_world_aabb(by_name[req]))

	_check(combined.position.y >= 0.16,
		"entire kitchen floats with >= 16 cm open air below (min_y=%.3f m)" % combined.position.y)

	# Check tall fridge (~2.00 m on -X), open +X/-X mid bays, and restored ceiling-integrated upper bay.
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
			if wp.y >= 2.02 and wp.y <= 2.50:
				if mname == "BrushedMetal" or wp.x < -2.35 or wp.x > 2.35:
					if wp.x < -2.35:
						right_mid_gap_clear = false
					if wp.x > 2.35:
						left_mid_gap_clear = false
			if wp.y >= 2.02 and wp.y <= 2.50 and mname == "BrushedMetal" and absf(wp.x) < 2.35:
				left_mid_gap_clear = false
			if wp.y >= 2.48:
				upper_shelf_min_y = minf(upper_shelf_min_y, wp.y)
				upper_bay_max_y = maxf(upper_bay_max_y, wp.y)
				upper_bay_min_z = minf(upper_bay_min_z, wp.z)
	_check(absf(fridge_max_y - 2.00) < 0.02,
		"tall fridge reaches ~2.00 m (%.3f m)" % fridge_max_y)
	_check(right_mid_gap_clear and left_mid_gap_clear,
		"upper side bays stay open and upper shelf floats with zero visible brackets")
	_check(upper_shelf_min_y >= 2.50 and upper_shelf_min_y <= 2.53,
		"slimmed upper floating shelf sits cleanly at ~2.51 m (min_y=%.3f m)" % upper_shelf_min_y)
	_check(upper_bay_max_y >= 3.19,
		"upper hydroponic bay integrates flush into ceiling (max_y=%.3f m)" % upper_bay_max_y)
	_check(upper_bay_min_z >= 3.505,
		"ceiling-integrated upper bay ends flush at z=3.508 for Hydroponics L-joint (min_z=%.3f m)" % upper_bay_min_z)
	_check(absf(body_box.position.x - (-2.98)) < 0.02 and absf(body_box.end.x - 3.00) < 0.02,
		"upper bay spans to +3.00 wall for L-junction [%.2f, %.2f]" % [body_box.position.x, body_box.end.x])
	var upper_grow_box := _mesh_world_aabb(by_name["UpperGrowLight"])
	_check(upper_grow_box.position.y >= 2.98 and absf(upper_grow_box.end.x - 2.788) < 0.015,
		"Kitchen UpperGrowLight sits inside ceiling soffit at y~2.99 and miters at x=2.788 (%.3f, %.3f)" % [
			upper_grow_box.position.y, upper_grow_box.end.x])

	var hw := room.size.x * 0.5
	var bb := room.bay(&"back")
	var back_wall_z: float = room.size.z * 0.5 + bb.out
	_check(combined.position.x > -hw + 0.01,
		"kitchen clears right (-X) wall (min_x=%.3f)" % combined.position.x)

	# Relocated fold-up back-wall desayunador occupies vacated pecera bay [0.40, 2.376] at stepped 1.05 m height,
	# open underneath for stools and equipped with 3 rear brushed-titanium flip-up hinges.
	var bar_max_y := 0.0
	var bar_min_y := INF
	var bar_min_z := INF
	var bar_max_x := -INF
	var top_xf := (by_name["Countertop"] as MeshInstance3D).global_transform
	var top_verts: PackedVector3Array = (by_name["Countertop"] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for p in top_verts:
		var wp := top_xf * p
		if wp.y < 1.50 and wp.x >= 0.400:
			bar_max_y = maxf(bar_max_y, wp.y)
			bar_min_y = minf(bar_min_y, wp.y)
			bar_min_z = minf(bar_min_z, wp.z)
			bar_max_x = maxf(bar_max_x, wp.x)
	_check(absf(bar_max_y - 1.05) < 0.015 and absf(bar_min_y - 0.99) < 0.015,
		"relocated desayunador keeps stepped height y=[%.3f, %.3f]" % [bar_min_y, bar_max_y])
	_check(bar_min_z >= 3.70 and absf(bar_max_x - 2.376) < 0.02,
		"relocated desayunador keeps counter depth along back wall (min_z=%.3f, max_x=%.3f)" % [bar_min_z, bar_max_x])

	var has_riser_step := false
	for p in top_verts:
		var wp := top_xf * p
		if wp.x >= 0.350 and wp.x <= 0.399 and wp.y >= 0.900 and wp.y <= 1.052:
			has_riser_step = true
			break
	_check(has_riser_step, "counter-attached end-riser sits cleanly on main counter x=[0.352, 0.397] clear of fold-up bar")

	var open_under_bar := true
	for mname in ["CabinetBody", "BrushedMetal"]:
		var mi := by_name[mname] as MeshInstance3D
		var xf := mi.global_transform
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for p in verts:
			var wp := xf * p
			if wp.x >= 0.45 and wp.x <= 2.37 and wp.y < 0.94:
				open_under_bar = false
				break
	_check(open_under_bar, "space beneath relocated back-wall desayunador is completely open for stools")

	var hinge_xs: Array[float] = []
	var m_xf := (by_name["BrushedMetal"] as MeshInstance3D).global_transform
	var m_verts: PackedVector3Array = (by_name["BrushedMetal"] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for p in m_verts:
		var wp := m_xf * p
		if wp.y >= 1.048 and wp.y <= 1.065 and wp.x >= 0.50 and wp.x <= 2.35 and wp.z >= 4.30:
			var seen := false
			for hx in hinge_xs:
				if absf(wp.x - hx) < 0.15:
					seen = true
					break
			if not seen:
				hinge_xs.append(wp.x)
	_check(hinge_xs.size() == 3, "fold-up desayunador has 3 visible small rear flip-up hinges (%d found)" % hinge_xs.size())

	var pink_box := _mesh_world_aabb(by_name["GlowPink"])
	var cyan_box := _mesh_world_aabb(by_name["GlowCyan"])
	var riser_glow_mi := by_name["GlowRiser"] as MeshInstance3D
	var riser_glow_box := _mesh_world_aabb(riser_glow_mi)
	var riser_glow_mat := riser_glow_mi.material_override as StandardMaterial3D
	var fridge_glow_mi := by_name["GlowFridge"] as MeshInstance3D
	var fridge_glow_box := _mesh_world_aabb(fridge_glow_mi)
	var fridge_glow_mat := fridge_glow_mi.material_override as StandardMaterial3D
	_check(pink_box.position.x > -2.35 + 0.30,
		"domino cooktop sits cleanly inward from tall fridge (min_x=%.3f)" % pink_box.position.x)
	_check(pink_box.size.z > pink_box.size.x * 1.4,
		"2-burner domino cooktop runs inline front-to-back (%.3f x %.3f m)" % [pink_box.size.x, pink_box.size.z])
	_check(cyan_box.end.y <= 1.02,
		"counter cyan LEDs stay within counter/bar zones (cyan max_y=%.3f)" % cyan_box.end.y)
	_check(riser_glow_box.position.x >= 0.352 and riser_glow_box.end.x <= 0.398 and riser_glow_box.position.y >= 0.96 and riser_glow_box.end.y <= 0.99,
		"GlowRiser LED sits inside counter-attached end-riser cove (x=[%.3f, %.3f], y=[%.3f, %.3f])" % [
			riser_glow_box.position.x, riser_glow_box.end.x, riser_glow_box.position.y, riser_glow_box.end.y])
	_check(riser_glow_mat != null and riser_glow_mat.emission_enabled and riser_glow_mat.emission_energy_multiplier <= 1.1 and is_zero_approx(riser_glow_mat.metallic_specular),
		"GlowRiser uses soft non-blooming cyan material (emission=%.2f)" % [riser_glow_mat.emission_energy_multiplier if riser_glow_mat != null else -1.0])
	_check(fridge_glow_mat != null and fridge_glow_mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
		and not fridge_glow_mat.emission_enabled and is_zero_approx(fridge_glow_mat.metallic_specular),
		"GlowFridge uses steady unshaded non-blooming material so it never flickers")
	var fridge_arr := fridge_glow_mi.mesh.surface_get_arrays(0)
	var fridge_tris: int = (fridge_arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	_check(fridge_tris == 24,
		"GlowFridge has strictly 2 solid fixed chill bars (24 triangles, got %d)" % fridge_tris)
	_check(fridge_glow_box.position.x >= -2.98 and fridge_glow_box.end.x <= -2.34 and fridge_glow_box.end.y <= 1.10,
		"GlowFridge 2 chill bars stay inside tall fridge gola zones (x=[%.2f, %.2f], max_y=%.2f)" % [
			fridge_glow_box.position.x, fridge_glow_box.end.x, fridge_glow_box.end.y])

	# UpperPlants hidden by default; lights clean & zero-specular.
	var upper_plants := kitchen.get_node_or_null("UpperPlants") as Node3D
	_check(not kitchen.show_upper_plants and upper_plants == null,
		"upper shelf plants are hidden (furniture-only) by default")
	var upper_lights := []
	var tank_lights := []
	var under_lights := []
	var fridge_light: OmniLight3D = kitchen.get_node_or_null("FridgeLight") as OmniLight3D
	var riser_light: OmniLight3D = kitchen.get_node_or_null("RiserGlow") as OmniLight3D
	for c in kitchen.get_children():
		if c is OmniLight3D:
			var ol := c as OmniLight3D
			if ol.name.begins_with("UpperShelfLight_"):
				upper_lights.append(ol)
			elif ol.name.begins_with("TankLight_"):
				tank_lights.append(ol)
			elif ol.name.begins_with("UnderGlow") or ol.name == "BarGlow":
				under_lights.append(ol)
	_check(fridge_light != null and fridge_light.light_energy > 0.0 and fridge_light.light_energy <= 0.12 and is_zero_approx(fridge_light.light_specular),
		"FridgeLight provides discreet zero-specular accent wash")
	_check(riser_light != null and riser_light.light_energy > 0.0 and riser_light.light_energy <= 0.15 and is_zero_approx(riser_light.light_specular),
		"RiserGlow provides gentle zero-specular cyan accent at the cascade riser")
	_check(upper_lights.size() >= 12 and upper_lights.all(func(l): return is_zero_approx(l.light_specular)),
		"upper bay uses >= 12 zero-specular wash lights for smooth illumination (%d)" % upper_lights.size())
	_check(tank_lights.is_empty() and under_lights.size() == 4,
		"kitchen tank lights removed (%d) and underglow/bar lights clean (%d)" % [tank_lights.size(), under_lights.size()])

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


## marcos (2026-12-03): two futuristic cantilever bar stools side-by-side facing +Z toward
## the relocated fold-up back-wall desayunador bar and panoramic space window.
func _bar_stools_face_across_desayunador(room: Room, studio: Node) -> void:
	var kitchen := studio.get_node_or_null("Furniture/Kitchen") as Kitchen
	var left_stool := studio.get_node_or_null("Furniture/BarStoolLeft") as BarStool
	var right_stool := studio.get_node_or_null("Furniture/BarStoolRight") as BarStool
	_check(left_stool != null and right_stool != null,
		"BarStoolLeft and BarStoolRight exist under Furniture")
	if left_stool == null or right_stool == null or kitchen == null:
		return

	var hw := room.size.x * 0.5
	var center_z := 3.38

	for pair in [["BarStoolLeft", left_stool], ["BarStoolRight", right_stool]]:
		var sname: String = pair[0]
		var stool: BarStool = pair[1]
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
		_check(combined.position.x >= 0.40 and combined.end.x <= 2.35,
			"%s sits squarely in front of relocated fold-up desayunador [0.40..2.376] (x=[%.2f, %.2f])" % [sname, combined.position.x, combined.end.x])
		_check(combined.end.z < 3.72,
			"%s clears front edge of fold-up desayunador at z=3.723 (max_z=%.3f)" % [sname, combined.end.z])

		# Local +Z faces +Z toward the back-wall fold-up desayunador & space window.
		var fwd := stool.global_basis.z
		_check(fwd.z > 0.95,
			"%s faces +Z toward back-wall desayunador (fwd.z=%.2f)" % [sname, fwd.z])

	_check(is_equal_approx(left_stool.position.z, right_stool.position.z) and absf(left_stool.position.z - center_z) < 0.02,
		"stools sit side-by-side along z ~ %.2f (L=%.3f, R=%.3f)" % [center_z, left_stool.position.z, right_stool.position.z])
	_check(right_stool.position.x - left_stool.position.x >= 0.65,
		"stools keep generous elbow room between centers (%.2f m)" % (right_stool.position.x - left_stool.position.x))


## marcos (2026-12-03): integrated aquaponics + matte-dark-metal diagonal holo & corner drawer
## L-module on +X wall with relocated pecera underneath, 4 shelves, and corner drawers opening
## below the fold-up desayunador.
func _hydroponics_stands_opposite_desayunador(room: Room, studio: Node) -> void:
	var hydro := studio.get_node_or_null("Furniture/Hydroponics") as Hydroponics
	var kitchen := studio.get_node_or_null("Furniture/Kitchen") as Kitchen
	var right_stool := studio.get_node_or_null("Furniture/BarStoolRight") as BarStool
	_check(hydro != null, "hydroponics exists under Furniture/Hydroponics")
	if hydro == null:
		return

	var by_name := {}
	for node in hydro.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		by_name[node.name] = node as MeshInstance3D

	var required := [
		"CabinetBody", "TechMetal", "Troughs", "HydroPipe", "BrushedMetal",
		"GrowLights", "GlowCyan",
		"HoloPanel0", "HoloPanel1", "HoloPanel2", "HoloPanel3",
		"Aquascape", "TankGlass", "TankWater", "TankLight",
	]
	for req in required:
		_check(by_name.has(req), "hydroponics has mesh %s" % req)
	for forbidden in ["BackPanel", "HoloBeams"]:
		_check(not by_name.has(forbidden), "hydroponics %s was removed" % forbidden)
	for req in required:
		if not by_name.has(req):
			return

	var tank_glass_mat := (by_name["TankGlass"] as MeshInstance3D).material_override as StandardMaterial3D
	_check(tank_glass_mat != null and tank_glass_mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED,
		"hydroponics TankGlass is unshaded so room lights do not glare off pecera")
	var water_mat := (by_name["TankWater"] as MeshInstance3D).material_override as ShaderMaterial
	_check(water_mat != null and water_mat.shader.resource_path.ends_with("aquarium_water.gdshader")
		and water_mat.shader.code.contains("unshaded"),
		"hydroponics TankWater uses unshaded aquarium_water shader")

	for name in ["CabinetBody", "Troughs"]:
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

	for mname in ["BrushedMetal", "TechMetal"]:
		var metal_mat := (by_name[mname] as MeshInstance3D).material_override as ShaderMaterial
		_check(metal_mat != null and metal_mat.shader.resource_path.ends_with("brushed_metal.gdshader"),
			"hydroponics %s uses brushed_metal shader" % mname)
		if metal_mat != null:
			var alb := metal_mat.get_shader_parameter(&"albedo_tex") as Texture2D
			var ao := metal_mat.get_shader_parameter(&"ao_tex") as Texture2D
			_check(alb != null and alb.resource_path.ends_with("console_metal_albedo.webp"),
				"hydroponics %s wears console_metal_albedo.webp" % mname)
			_check(ao != null and ao.resource_path.ends_with("hydroponics_ao.webp"),
				"hydroponics %s uses hydroponics_ao.webp" % mname)

	var pipe_mi := by_name["HydroPipe"] as MeshInstance3D
	var pipe_mat := pipe_mi.material_override as ShaderMaterial
	_check(pipe_mat != null and pipe_mat.shader.resource_path.ends_with("brushed_metal.gdshader"),
		"HydroPipe uses brushed_metal shader")
	if pipe_mat != null:
		var p_alb := pipe_mat.get_shader_parameter(&"albedo_tex") as Texture2D
		var p_rgh := pipe_mat.get_shader_parameter(&"roughness_tex") as Texture2D
		var p_nrm := pipe_mat.get_shader_parameter(&"normal_tex") as Texture2D
		var p_ao := pipe_mat.get_shader_parameter(&"ao_tex") as Texture2D
		_check(p_alb != null and p_alb.resource_path.ends_with("pipe_metal_albedo.webp"),
			"HydroPipe wears FLUX pipe_metal_albedo.webp")
		_check(p_rgh != null and p_rgh.resource_path.ends_with("pipe_metal_roughness.webp"),
			"HydroPipe uses pipe_metal_roughness.webp")
		_check(p_nrm != null and p_nrm.resource_path.ends_with("pipe_metal_normal.webp"),
			"HydroPipe uses pipe_metal_normal.webp")
		_check(p_ao != null and p_ao.resource_path.ends_with("hydroponics_ao.webp"),
			"HydroPipe uses hydroponics_ao.webp")
		_check(float(pipe_mat.get_shader_parameter(&"metallic")) >= 0.85
			and float(pipe_mat.get_shader_parameter(&"anodized_metallic")) >= 0.70,
			"HydroPipe has shiny metallic aluminum finish")

	for hname in ["HoloPanel0", "HoloPanel1", "HoloPanel2", "HoloPanel3"]:
		var hmat := (by_name[hname] as MeshInstance3D).material_override as ShaderMaterial
		_check(hmat != null and hmat.shader.resource_path.ends_with("hologram_screen.gdshader"),
			"%s uses hologram_screen shader" % hname)
		if hmat != null:
			var stex := hmat.get_shader_parameter(&"screen_tex") as Texture2D
			_check(stex != null and stex.resource_path.contains("/hydroponics/holo_") and stex.resource_path.ends_with(".webp"),
				"%s wears hydroponic telemetry WebP" % hname)

	# Verify zero cyan LED strips exist on the sloped holographic console.
	var cyan_mi := by_name["GlowCyan"] as MeshInstance3D
	var cyan_xf := cyan_mi.global_transform
	var cyan_verts: PackedVector3Array = cyan_mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var has_console_led := false
	for p in cyan_verts:
		var wp := cyan_xf * p
		if wp.y >= 1.05 and wp.y <= 1.39 and wp.z < 3.72:
			has_console_led = true
			break
	_check(not has_console_led, "holo console has zero bottom LED strips under holograms")

	# Verify shelf plants are hidden by default (furniture-only).
	var shelf_plants := hydro.get_node_or_null("ShelfPlants") as Node3D
	_check(not hydro.show_shelf_plants and shelf_plants == null,
		"hydroponic shelf plants are hidden by default (show_shelf_plants = false)")

	var combined := _mesh_world_aabb(by_name["CabinetBody"])
	for req in required:
		combined = combined.merge(_mesh_world_aabb(by_name[req]))

	var hw := room.size.x * 0.5
	var body_box := _mesh_world_aabb(by_name["CabinetBody"])
	var tech_box := _mesh_world_aabb(by_name["TechMetal"])
	var trough_box := _mesh_world_aabb(by_name["Troughs"])
	var pipe_box := _mesh_world_aabb(pipe_mi)
	var glass_box := _mesh_world_aabb(by_name["TankGlass"])

	_check(combined.position.y >= 0.16,
		"integrated hydroponics floats with >= 16 cm open air below (min_y=%.3f)" % combined.position.y)
	_check(body_box.end.y >= 3.19,
		"ceiling-integrated upper bay reaches ceiling flush at 3.20 m (max_y=%.3f m)" % body_box.end.y)
	_check(absf(combined.end.x - hw) < 0.015,
		"hydroponics sits flush against +X wall (max_x=%.3f vs %.3f)" % [combined.end.x, hw])
	_check(absf(combined.position.z - 1.616) < 0.02,
		"prolonged pecera, console & ceiling upper bay align at z=1.616 (min_z=%.3f)" % combined.position.z)
	var body_xf := (by_name["CabinetBody"] as MeshInstance3D).global_transform
	var body_verts: PackedVector3Array = (by_name["CabinetBody"] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var cradle_max_z := -INF
	var upper_back_max_z := -INF
	for p in body_verts:
		var wp := body_xf * p
		if wp.y < 1.10:
			cradle_max_z = maxf(cradle_max_z, wp.z)
		if wp.y >= 2.61 and wp.y <= 3.02 and wp.x >= 2.97:
			upper_back_max_z = maxf(upper_back_max_z, wp.z)
	_check(absf(cradle_max_z - 3.723) < 0.02,
		"pecera cradle meets corner technical block at z=3.723 (max_z=%.3f)" % cradle_max_z)
	_check(upper_back_max_z >= 3.78,
		"upper bay L-corner backing seals cleanly to Kitchen slanted back wall (max_z=%.3f)" % upper_back_max_z)
	_check(glass_box.position.z >= 1.62 and glass_box.end.z <= 3.71 and glass_box.position.y >= 0.34 and absf(glass_box.end.y - 1.05) < 0.02,
		"prolonged pecera fits cleanly under diagonal holo console (z=[%.3f, %.3f], y=[%.3f, %.3f])" % [
			glass_box.position.z, glass_box.end.z, glass_box.position.y, glass_box.end.y])
	_check(tech_box.end.z >= 4.30 and tech_box.position.x >= 2.35 and absf(tech_box.end.y - 1.39) < 0.02,
		"reduced matte dark metal module fills back-right corner up to Shelf 0 (z=[%.3f, %.3f], y_max=%.3f)" % [
			tech_box.position.z, tech_box.end.z, tech_box.end.y])
	_check(trough_box.end.z >= 4.15 and trough_box.position.x >= 2.34,
		"L-shaped shelves reach back wall (max_z=%.3f) and stop clean of window frame (min_x=%.3f)" % [
			trough_box.end.z, trough_box.position.x])

	# Verify twin depth-aligned HydroPipe conduits connect console top (y=1.39) to slimmed ceiling upper bay underside (y=2.51),
	# have ZERO wall brackets touching the +X ship wall (max_x < 2.97), and BOTH branch into all 3 lifted lengthened shelves.
	_check(pipe_box.position.y <= 1.395 and absf(pipe_box.end.y - 2.511) < 0.015,
		"twin HydroPipe spans from console top to slimmed upper bay underside (y=[%.3f, %.3f])" % [
			pipe_box.position.y, pipe_box.end.y])
	_check(pipe_box.end.x < 2.97,
		"twin HydroPipe has zero wall brackets touching +X ship wall (max_x=%.3f < 2.97)" % pipe_box.end.x)
	_check(pipe_box.position.z <= 1.67 and pipe_box.end.z >= 1.825,
		"twin HydroPipe sits in front corridor and meets lengthened middle shelves (z=[%.3f, %.3f])" % [
			pipe_box.position.z, pipe_box.end.z])

	var t_xf := (by_name["Troughs"] as MeshInstance3D).global_transform
	var t_verts: PackedVector3Array = (by_name["Troughs"] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var upper_trough_min_z := INF
	var mid_troughs_min_z := INF
	var mid_troughs_min_y := INF
	for p in t_verts:
		var wp := t_xf * p
		if wp.y >= 2.55:
			upper_trough_min_z = minf(upper_trough_min_z, wp.z)
		else:
			mid_troughs_min_z = minf(mid_troughs_min_z, wp.z)
			mid_troughs_min_y = minf(mid_troughs_min_y, wp.y)
	_check(upper_trough_min_z <= 1.70 and mid_troughs_min_z <= 1.84 and mid_troughs_min_z >= 1.82,
		"ceiling bay trough extends to z=%.3f while lengthened middle shelves reach z=%.3f" % [
			upper_trough_min_z, mid_troughs_min_z])
	_check(mid_troughs_min_y >= 1.47,
		"lifted Shelf 0 clears console top cleanly (min_y=%.3f >= 1.47 vs 1.39)" % mid_troughs_min_y)

	var pipe_xf := pipe_mi.global_transform
	var pipe_verts: PackedVector3Array = pipe_mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var has_pipe_a := false
	var has_pipe_b := false
	for p in pipe_verts:
		var wp := pipe_xf * p
		if wp.y >= 1.75 and wp.y <= 1.79 and absf(wp.z - 1.711) < 0.035:
			if absf(wp.x - 2.910) < 0.035:
				has_pipe_a = true
			if absf(wp.x - 2.790) < 0.035:
				has_pipe_b = true
	_check(has_pipe_a and has_pipe_b,
		"HydroPipe contains two distinct parallel depth-aligned conduits (A=%s, B=%s)" % [has_pipe_a, has_pipe_b])
	for sy in [1.521, 1.866, 2.211]:
		var max_z_a := -INF
		var max_z_b := -INF
		for p in pipe_verts:
			var wp := pipe_xf * p
			if absf(wp.y - sy) < 0.035:
				if absf(wp.x - 2.910) < 0.045:
					max_z_a = maxf(max_z_a, wp.z)
				if absf(wp.x - 2.790) < 0.045:
					max_z_b = maxf(max_z_b, wp.z)
		_check(max_z_a >= 1.825 and max_z_b >= 1.825,
			"both pipes connect individually to lifted shelf at y=%.3f (max_z_a=%.3f, max_z_b=%.3f)" % [
				sy, max_z_a, max_z_b])

	# Verify 4 stretched holographic panels start close to left edge (~1.681) and end right at counter cut (~3.711 <= 3.723),
	# vertically centered on the sloped console face, leaving corner zone [3.74, 3.92] with physical control buttons.
	var h0 := _mesh_world_aabb(by_name["HoloPanel0"])
	var h3 := _mesh_world_aabb(by_name["HoloPanel3"])
	_check(h0.position.z <= 1.70 and h3.end.z >= 3.70 and h3.end.z <= 3.723,
		"holograms shifted left and stretched cleanly to counter cut (z=[%.3f, %.3f])" % [h0.position.z, h3.end.z])
	var slope_mid_y := (1.050 + 1.390) * 0.5
	var holo_mid_y := (h0.position.y + h0.end.y) * 0.5
	_check(absf(holo_mid_y - slope_mid_y) < 0.02,
		"holograms centered vertically on sloped console (holo_mid=%.3f vs slope_mid=%.3f)" % [holo_mid_y, slope_mid_y])

	var m_xf := (by_name["BrushedMetal"] as MeshInstance3D).global_transform
	var m_verts: PackedVector3Array = (by_name["BrushedMetal"] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var button_verts := 0
	for p in m_verts:
		var wp := m_xf * p
		if wp.z >= 3.74 and wp.z <= 3.92 and wp.y >= 1.07 and wp.y <= 1.37 and wp.x <= 2.75:
			button_verts += 1
	_check(button_verts >= 60,
		"sloped corner beside breakfast bar has physical control knobs & buttons (%d verts)" % button_verts)

	# Verify submerged TankPlants inside moved +X pecera & animated FishSchool swimming cleanly across 12 s.
	var tank_plants := hydro.get_node_or_null("TankPlants") as Node3D
	_check(tank_plants != null, "hydroponics TankPlants exists")
	if tank_plants != null:
		var t_count := 0
		for c in tank_plants.get_children():
			if c is MultiMeshInstance3D and c.multimesh != null:
				t_count += c.multimesh.instance_count
		_check(t_count >= 16, "Poly Haven aquatic plants populate moved +X pecera (%d)" % t_count)

	var school := hydro.get_node_or_null("FishSchool") as Node3D
	_check(school != null, "hydroponics FishSchool exists")
	if school != null:
		var swimmers: Array[MeshInstance3D] = []
		for c in school.get_children():
			if c is MeshInstance3D and c.visible:
				swimmers.append(c as MeshInstance3D)
		_check(swimmers.size() >= 10, "at least 10 swimming fish in moved +X pecera (%d)" % swimmers.size())
		var start_pos: Array[Vector3] = []
		for f in swimmers:
			start_pos.append(f.global_position)
		var all_inside := true
		for _step in 10:
			hydro.step_fish(1.2)
			for f in swimmers:
				var gp := f.global_position
				if gp.x <= glass_box.position.x + 0.02 or gp.x >= 2.97 \
						or gp.y <= glass_box.position.y + 0.04 or gp.y >= glass_box.end.y - 0.04 \
						or gp.z <= glass_box.position.z + 0.02 or gp.z >= glass_box.end.z - 0.02:
					all_inside = false
					break
			if not all_inside:
				break
		_check(all_inside, "all hydroponics fish swim inside moved TankGlass across 12 s")
		var moved_all := true
		for idx in swimmers.size():
			if swimmers[idx].global_position.distance_to(start_pos[idx]) <= 0.05:
				moved_all = false
				break
		_check(moved_all, "every hydroponics fish swims to a new position")

	# Verify all hydroponics meshes clear the 20-deg slanted back wall.
	var bb := room.bay(&"back")
	var back_wall_z: float = room.size.z * 0.5 + bb.out
	var min_hydro_clear := INF
	for mname in ["CabinetBody", "TechMetal", "Troughs", "HydroPipe", "BrushedMetal", "GrowLights", "TankGlass"]:
		var mi := by_name[mname] as MeshInstance3D
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var xf := mi.global_transform
		for p in verts:
			var wp := xf * p
			var gz: float = back_wall_z - maxf(wp.y - bb.sill, 0.0) * tan(bb.tilt)
			min_hydro_clear = minf(min_hydro_clear, gz - wp.z)
	_check(min_hydro_clear >= 0.010,
		"all L-shaped shelves, corner drawers & pecera clear 20-deg slanted back wall (min clearance=%.3f m)" % min_hydro_clear)

	if kitchen != null:
		var k_top := _mesh_world_aabb(kitchen.get_node("Model/Countertop") as MeshInstance3D)
		_check(tech_box.end.z >= k_top.end.z - 0.05 and tech_box.position.x <= k_top.end.x + 0.05,
			"corner technical drawer block sits right beside relocated desayunador")
		var k_grow := _mesh_world_aabb(kitchen.get_node("Model/UpperGrowLight") as MeshInstance3D)
		var h_grow := _mesh_world_aabb(by_name["GrowLights"])
		_check(absf(k_grow.position.z - h_grow.position.z) < 2.0 and h_grow.end.y >= 2.99,
			"top grow light runs into Kitchen UpperGrowLight miter")

	if right_stool != null:
		var stool_box := _mesh_world_aabb(right_stool.get_node("Model/BrushedMetal") as MeshInstance3D)
		stool_box = stool_box.merge(_mesh_world_aabb(right_stool.get_node("Model/Upholstery") as MeshInstance3D))
		var walkway := combined.position.x - stool_box.end.x
		_check(walkway >= 0.45,
			"comfortable clearance between BarStoolRight and +X pecera (%.3f m >= 0.45 m)" % walkway)

	# Verify 4 distinct per-shelf grow-light bars (3 L-shaped lower + 1 top L-bay).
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
	_check(band_ys.size() == 4, "4 distinct per-shelf grow-light bars (%d found)" % band_ys.size())
	for i in range(1, band_ys.size()):
		_check(band_ys[i] - band_ys[i - 1] > 0.25,
			"grow bar %d separated from bar %d (%.3f m)" % [i, i - 1, band_ys[i] - band_ys[i - 1]])


## marcos (2026-12-03): clean unbranded Stanley-style thermos (with handle + opposite curved OLED)
## and brushed-aluminum calabaza mate with yerba, ornate silver bombilla & subtle steam on desayunador.
func _mate_set_sits_on_desayunador(room: Room, studio: Node) -> void:
	var mate_set := studio.get_node_or_null("Furniture/MateSet") as MateSet
	_check(mate_set != null, "MateSet exists under Furniture/MateSet")
	if mate_set == null:
		return

	var model_root := mate_set.get_node_or_null("Model")
	_check(model_root != null, "MateSet has Model child")
	if model_root == null:
		return

	var by_name := {}
	for node in model_root.find_children("*", "MeshInstance3D", true, false):
		by_name[node.name] = node as MeshInstance3D

	var required := [
		"TermoBody", "TermoHandle", "TermoSteel", "TermoScreen",
		"MateMetal", "MateCalabaza", "MateYerba", "MateBombilla",
	]
	for req in required:
		_check(by_name.has(req), "MateSet has mesh %s" % req)
	var steam := mate_set.get_node_or_null("MateSteam") as MeshInstance3D
	_check(steam != null, "MateSet has procedural MateSteam")
	for req in required:
		if not by_name.has(req):
			return

	# Check shaders & textures
	var tb_mat := (by_name["TermoBody"] as MeshInstance3D).material_override as ShaderMaterial
	var th_mat := (by_name["TermoHandle"] as MeshInstance3D).material_override as ShaderMaterial
	_check(tb_mat != null and tb_mat.shader.resource_path.ends_with("inked_furniture.gdshader"),
		"TermoBody uses inked_furniture shader")
	_check(th_mat != null and th_mat == tb_mat, "TermoHandle shares TermoBody matte shader")

	for mname in ["TermoSteel", "MateMetal", "MateBombilla"]:
		var sm := (by_name[mname] as MeshInstance3D).material_override as ShaderMaterial
		_check(sm != null and sm.shader.resource_path.ends_with("spun_metal.gdshader"),
			"%s uses spun_metal shader" % mname)
		if sm != null:
			var alb := sm.get_shader_parameter(&"albedo_tex") as Texture2D
			var ao := sm.get_shader_parameter(&"ao_tex") as Texture2D
			_check(alb != null and alb.resource_path.ends_with("pipe_metal_albedo.webp"),
				"%s uses pipe_metal_albedo.webp" % mname)
			_check(ao != null and ao.resource_path.ends_with("mate_set_ao.webp"),
				"%s uses mate_set_ao.webp" % mname)

	var cal_mat := (by_name["MateCalabaza"] as MeshInstance3D).material_override as ShaderMaterial
	_check(cal_mat != null and cal_mat.shader.resource_path.ends_with("mate_organic.gdshader"),
		"MateCalabaza uses mate_organic shader")
	if cal_mat != null:
		var ctex := cal_mat.get_shader_parameter(&"albedo_tex") as Texture2D
		_check(ctex != null and ctex.resource_path.ends_with("calabaza_albedo.webp"),
			"MateCalabaza uses calabaza_albedo.webp")

	var yerba_mat := (by_name["MateYerba"] as MeshInstance3D).material_override as ShaderMaterial
	_check(yerba_mat != null and yerba_mat.shader.resource_path.ends_with("mate_organic.gdshader"),
		"MateYerba uses mate_organic shader")
	if yerba_mat != null:
		var ytex := yerba_mat.get_shader_parameter(&"albedo_tex") as Texture2D
		var ynrm := yerba_mat.get_shader_parameter(&"normal_tex") as Texture2D
		_check(ytex != null and ytex.resource_path.ends_with("yerba_albedo.webp"),
			"MateYerba uses yerba_albedo.webp")
		_check(ynrm != null and ynrm.resource_path.ends_with("yerba_normal.webp"),
			"MateYerba uses yerba_normal.webp")

	var scr_mi := by_name["TermoScreen"] as MeshInstance3D
	var scr_mat := scr_mi.material_override as ShaderMaterial
	_check(scr_mat != null and scr_mat.shader.resource_path.ends_with("termo_led.gdshader"),
		"TermoScreen uses termo_led shader")
	if scr_mat != null:
		var ltex := scr_mat.get_shader_parameter(&"screen_tex") as Texture2D
		_check(ltex != null and ltex.resource_path.ends_with("termo_led.webp"),
			"TermoScreen displays termo_led.webp")

	if steam != null:
		var st_mat := steam.material_override as ShaderMaterial
		_check(st_mat != null and st_mat.shader.resource_path.ends_with("mate_steam.gdshader"),
			"MateSteam uses mate_steam shader")
		_check(steam.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"MateSteam casts no shadows")
		_check(mate_set.steam_opacity > 0.0 and mate_set.steam_opacity <= 0.30,
			"MateSteam opacity is subtle (%.2f)" % mate_set.steam_opacity)

	# Geometry bounds & grounding on desayunador (y = 1.050 m)
	var tb_box := _mesh_world_aabb(by_name["TermoBody"] as MeshInstance3D)
	var ts_box := _mesh_world_aabb(by_name["TermoSteel"] as MeshInstance3D)
	var th_box := _mesh_world_aabb(by_name["TermoHandle"] as MeshInstance3D)
	var scr_box := _mesh_world_aabb(scr_mi)
	var termo_box := tb_box.merge(ts_box).merge(th_box).merge(scr_box)

	var mm_box := _mesh_world_aabb(by_name["MateMetal"] as MeshInstance3D)
	var mc_box := _mesh_world_aabb(by_name["MateCalabaza"] as MeshInstance3D)
	var my_box := _mesh_world_aabb(by_name["MateYerba"] as MeshInstance3D)
	var mb_box := _mesh_world_aabb(by_name["MateBombilla"] as MeshInstance3D)
	var mate_box := mm_box.merge(mc_box).merge(my_box).merge(mb_box)

	_check(absf(ts_box.position.y - 1.050) < 0.004,
		"thermos rests flush on desayunador at y=1.050 (min_y=%.4f)" % ts_box.position.y)
	_check(absf(mm_box.position.y - 1.050) < 0.004,
		"mate rests flush on desayunador at y=1.050 (min_y=%.4f)" % mm_box.position.y)
	_check(termo_box.size.y >= 0.29 and termo_box.size.y <= 0.33,
		"thermos height %.3f m is Stanley-scale" % termo_box.size.y)
	_check(mm_box.size.y >= 0.095 and mm_box.size.y <= 0.120,
		"mate cup height %.3f m matches real scale" % mm_box.size.y)
	_check(mb_box.end.y - 1.050 >= 0.16 and mb_box.end.y - 1.050 <= 0.21,
		"bombilla protrudes naturally above rim (%.3f m above bar)" % (mb_box.end.y - 1.050))

	# Verify exact 180-degree opposition of TermoHandle & TermoScreen around TermoBody XZ center,
	# and natural sideways orientation (LED NOT facing straight toward room center -Z).
	var body_cx := (tb_box.position.x + tb_box.end.x) * 0.5
	var body_cz := (tb_box.position.z + tb_box.end.z) * 0.5
	var scr_dir := Vector2((scr_box.position.x + scr_box.end.x) * 0.5 - body_cx,
		(scr_box.position.z + scr_box.end.z) * 0.5 - body_cz).normalized()
	var hnd_dir := Vector2((th_box.position.x + th_box.end.x) * 0.5 - body_cx,
		(th_box.position.z + th_box.end.z) * 0.5 - body_cz).normalized()
	_check(scr_dir.dot(hnd_dir) < -0.95,
		"TermoHandle and TermoScreen sit 180 deg opposite (dot=%.3f)" % scr_dir.dot(hnd_dir))
	_check(absf(scr_dir.x) > 0.70,
		"TermoScreen has natural sideways tabletop yaw, not facing camera (dir=(%.2f, %.2f))" % [scr_dir.x, scr_dir.y])

	# Verify both fit inside desayunador bounds, stay separated from each other, and clear back window.
	var combined := termo_box.merge(mate_box)
	_check(combined.position.x >= 0.45 and combined.end.x <= 2.32
		and combined.position.z >= 3.76 and combined.end.z <= 4.30,
		"MateSet sits squarely on desayunador surface (x=[%.2f, %.2f], z=[%.2f, %.2f])" % [
			combined.position.x, combined.end.x, combined.position.z, combined.end.z])
	_check(mate_box.end.x < termo_box.position.x - 0.01,
		"mate and thermos do not intersect (mate max_x=%.3f < termo min_x=%.3f)" % [
			mate_box.end.x, termo_box.position.x])

	if steam != null:
		var st_pos := steam.global_position
		var my_cx := (my_box.position.x + my_box.end.x) * 0.5
		var my_cz := (my_box.position.z + my_box.end.z) * 0.5
		_check(Vector2(st_pos.x - my_cx, st_pos.z - my_cz).length() < 0.015
			and st_pos.y >= my_box.position.y and st_pos.y <= my_box.end.y + 0.02,
			"MateSteam rises directly from MateYerba")

	var bb := room.bay(&"back")
	var back_wall_z: float = room.size.z * 0.5 + bb.out
	var min_clear := INF
	for mname in required:
		var mi := by_name[mname] as MeshInstance3D
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var xf := mi.global_transform
		for p in verts:
			var wp := xf * p
			var gz: float = back_wall_z - maxf(wp.y - bb.sill, 0.0) * tan(bb.tilt)
			min_clear = minf(min_clear, gz - wp.z)
	_check(min_clear >= 0.08,
		"MateSet clears slanted 20-deg back window cleanly (min_clear=%.3f m)" % min_clear)


func _all_surfaces_world_aabb(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var xf := mi.global_transform
		for si in mi.mesh.get_surface_count():
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for p in verts:
				if first:
					box = AABB(xf * p, Vector3.ZERO)
					first = false
				else:
					box = box.expand(xf * p)
	return box


## marcos (2026-12-04): BlenderKit plants "intercalados" on the kitchen's top shelf, then "un muro
## verde de plantas tupidas hasta arriba y que caigan para abajo un poco", the L over the pecera
## filled too, "no que floten"; the tree "pegado a la pared ... cerca de la heladera en frente de
## la pecera", with earth in the pot, "mas cerca de la puerta asi alguien se puede parar comodo en
## frente de la heladera". The models are local only (git-ignored, BlenderKit Royalty Free
## licence), so without them only the empty node is checked.
func _greenery_on_shelf_and_by_fridge(room: Room, studio: Node) -> void:
	var g := studio.get_node_or_null("Furniture/Greenery") as Greenery
	_check(g != null, "Greenery exists under Furniture/Greenery")
	if g == null:
		return
	_check(g.global_transform.is_equal_approx(Transform3D.IDENTITY),
		"Greenery sits at the room origin (its positions are room metres)")
	if not Greenery.assets_present():
		_check(g.get_child_count() == 0, "Greenery stays empty without the local BlenderKit models")
		print("note: BlenderKit models not built here; plant placement checks skipped")
		return

	var shelf := g.get_node_or_null("ShelfPlants") as Node3D
	_check(shelf != null, "ShelfPlants exists")
	if shelf == null:
		return
	if g.style == "planter":
		_planter_trial(g, shelf)
	else:
		_wall_style_shelf(g, shelf, room)
	_olive_tree_checks(g)


## marcos (2026-12-04), after his reference picture: "como podriamos generar algo parecido a
## esto sin que se vea mal de abajo? ... hace un pedazo solamente". Broad-leaf pothos planted
## in a soil bed behind a planter board, burgundy accents, long vines only at the ends/corner.
func _planter_trial(g: Greenery, shelf: Node3D) -> void:
	var bed := g.get_node_or_null("PlanterBed") as Node3D
	_check(bed != null and bed.get_node_or_null("SoilKitchen") != null and bed.get_node_or_null("SoilPeceraL") != null
		and bed.get_node_or_null("BoardKitchen") != null and bed.get_node_or_null("BoardPeceraL") != null,
		"the trial piece has a soil bed and a planter board on both runs")
	if bed != null:
		for b in ["BoardKitchen", "BoardPeceraL"]:
			var box := (bed.get_node(b) as MeshInstance3D).get_aabb()
			box = (bed.get_node(b) as MeshInstance3D).global_transform * box
			_check(box.end.y >= 2.75 and box.position.y <= 2.70,
				"%s rises above the deck to hide the plants' bases (y %.3f..%.3f)" % [b, box.position.y, box.end.y])
	var keys := {}
	var accents := 0
	for plant in shelf.get_children():
		var name := String(plant.name)
		var key := name.rsplit("_", true, 1)[0]
		keys[key] = true
		var box := _all_surfaces_world_aabb(plant as Node3D)
		var run := String(plant.get_meta(&"run"))
		var r: Vector2 = g.planter_kitchen if run == "Kitchen" else g.planter_l
		var u := (plant as Node3D).global_position.x if run == "Kitchen" else (plant as Node3D).global_position.z
		_check(u >= r.x - 0.01 and u <= r.y + 0.01, "%s stays in the trial piece (%s u=%.2f)" % [name, run, u])
		_check(box.end.y <= 2.97, "%s stays clear of the canopy light (top=%.3f)" % [name, box.end.y])
		if key == "trailing_vine":
			_check(box.end.y >= 2.72 and box.position.y < 2.40,
				"%s grows from the planter and falls long (y %.3f..%.3f)" % [name, box.position.y, box.end.y])
		else:
			_check(absf((plant as Node3D).global_position.y - 2.71) <= 0.02,
				"%s is planted in the soil bed (y=%.3f)" % [name, (plant as Node3D).global_position.y])
			for node in (plant as Node3D).find_children("*", "MeshInstance3D", true, false):
				var m := (node as MeshInstance3D).get_surface_override_material(0) as BaseMaterial3D
				if m != null and m.albedo_color.r > m.albedo_color.g * 1.8:
					accents += 1
					break
	_check(keys.has("pothos_bush") and keys.has("golden_pothos") and keys.has("trailing_vine"),
		"the piece mixes pothos mounds, golden pothos and trailing vines (%s)" % str(keys.keys()))
	_check(accents >= 2, "a few burgundy accents among the green (%d)" % accents)


func _wall_style_shelf(g: Greenery, shelf: Node3D, room: Room) -> void:
	var by_run := {"Kitchen": [], "PeceraL": []}
	for plant in shelf.get_children():
		by_run[String(plant.get_meta(&"run"))].append(plant)

	var bb := room.bay(&"back")
	var back_wall_z: float = room.size.z * 0.5 + bb.out
	for run_name in by_run:
		var plants: Array = by_run[run_name]
		var walls := plants.filter(func(p): return String(p.name).begins_with("ivy_wall"))
		var front := plants.filter(func(p): return not String(p.name).begins_with("ivy_wall"))
		# Front row: the three species take turns, no two neighbours alike.
		var alternating := front.size() >= 6
		var per := {}
		for i in front.size():
			var key := String(front[i].name).rsplit("_", true, 1)[0]
			per[key] = int(per.get(key, 0)) + 1
			if i > 0 and String(front[i - 1].name).rsplit("_", true, 1)[0] == key:
				alternating = false
		_check(alternating and per.size() == 3,
			"%s: hydrangeas, hanging ivy and roses take turns along the shelf (%s)" % [run_name, str(per)])

		# Leaf wall: covers the run's whole length, from the deck to the soffit, in two layers.
		var lo := INF
		var hi := -INF
		var bottom := INF
		var top := -INF
		for w in walls:
			var box := _all_surfaces_world_aabb(w as Node3D)
			var along := Vector2(box.position.x, box.end.x) if run_name == "Kitchen" else Vector2(box.position.z, box.end.z)
			lo = minf(lo, along.x)
			hi = maxf(hi, along.y)
			bottom = minf(bottom, box.position.y)
			top = maxf(top, box.end.y)
		var span := Vector2(-2.84, 2.84) if run_name == "Kitchen" else Vector2(1.68, 3.36)
		_check(lo <= span.x + 0.05 and hi >= span.y - 0.05,
			"%s: the leaf wall runs the whole shelf (%.2f..%.2f)" % [run_name, lo, hi])
		# "que no lleguen hasta tocar la luz de arriba": a clear gap under the canopy light.
		_check(absf(bottom - 2.69) <= 0.03 and top >= 2.85 and top <= 2.97,
			"%s: the leaf wall grows from the deck but stops short of the light (y %.3f..%.3f)" % [run_name, bottom, top])
		_check(walls.size() >= int((span.y - span.x) / g.wall_step) * 2,
			"%s: the leaf wall is two staggered layers (%d pieces)" % [run_name, walls.size()])

		for plant in plants:
			var box := _all_surfaces_world_aabb(plant as Node3D)
			var name := String(plant.name)
			var hanging := name.begins_with("hanging") or name.begins_with("climbing")
			if run_name == "Kitchen":
				_check(box.position.x >= -3.0 and box.end.x <= 3.0, "%s stays within the shelf's length" % name)
				if not hanging:
					# Nothing goes through the back wall leaning in over the trough.
					var min_clear := INF
					for node in (plant as Node3D).find_children("*", "MeshInstance3D", true, false):
						var mi := node as MeshInstance3D
						var xf := mi.global_transform
						for si in mi.mesh.get_surface_count():
							for p in mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
								var wp: Vector3 = xf * p
								var gz: float = back_wall_z - maxf(wp.y - bb.sill, 0.0) * tan(bb.tilt)
								min_clear = minf(min_clear, gz - wp.z)
					_check(min_clear >= -0.01,
						"%s keeps in front of the leaning back wall (min clearance=%.3f m)" % [name, min_clear])
			else:
				_check(box.position.z >= 1.60 and box.end.x <= 3.0, "%s stays inside the pecera's L" % name)
			if hanging:
				# They grow out of the trough (top above the deck, behind the shelf's front face)
				# and spill a little over the edge, stopping above the pink bar / the shelves below.
				var grows_in: bool = box.end.y >= 2.70 and (
					(run_name == "Kitchen" and (plant as Node3D).global_position.z >= 3.508)
					or (run_name == "PeceraL" and (plant as Node3D).global_position.x >= 2.56))
				_check(grows_in, "%s grows out of the trough, not floating in front of it" % name)
				var lowest := 2.47 if run_name == "Kitchen" else 2.35  # pink bar / hydro shelves below
				_check(box.position.y >= lowest and box.position.y <= 2.62,
					"%s spills a little over the edge (bottom=%.3f)" % [name, box.position.y])
			elif name.begins_with("hydrangea"):
				_check(absf(box.position.y - 2.69) <= 0.02, "%s stands on the trough deck" % name)
			_check(box.end.y <= 2.97, "%s stays clear of the canopy light (top=%.3f)" % [name, box.end.y])

	for plant in shelf.get_children():
		for node in (plant as Node3D).find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			var ok := true
			for si in mi.mesh.get_surface_count():
				var m := mi.get_surface_override_material(si) as BaseMaterial3D
				ok = ok and m != null and m.cull_mode == BaseMaterial3D.CULL_DISABLED \
					and m.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA
			# marcos: "no quiero que tengan efecto lofi, ponelas así como están".
			_check(not g.lofi_look and ok,
				"%s keeps its own BlenderKit materials, double-sided, leaves cut out" % plant.name)



func _olive_tree_checks(g: Greenery) -> void:
	# Tree: on the floor against the -X wall, between the door and the fridge, across from the
	# pecera, facing it, with earth in the pot.
	var tree := g.get_node_or_null("OliveTree") as Node3D
	_check(tree != null, "OliveTree exists")
	if tree == null:
		return
	var tbox := _all_surfaces_world_aabb(tree)
	_check(absf(tbox.position.y) <= 0.02, "olive tree stands on the floor (bottom=%.3f)" % tbox.position.y)
	_check(tbox.position.x >= -3.0 and tree.global_position.x <= -2.3,
		"olive tree stands against the -X wall (pot x=%.2f, leaves from x=%.2f)" % [tree.global_position.x, tbox.position.x])
	_check(tree.global_position.z >= 1.616 and tree.global_position.z <= 3.723,
		"olive tree stands across from the pecera (z=%.2f)" % tree.global_position.z)
	_check(tree.global_basis.z.normalized().dot(Vector3.RIGHT) > 0.95,
		"olive tree's front faces the pecera (+X)")
	_check(tbox.end.y <= 2.50, "olive tree stays under the kitchen's top bay (top=%.2f)" % tbox.end.y)
	# The fridge's doors are at z = 4.383 - 0.638 = 3.745: room to stand in front of them.
	_check(3.745 - tbox.end.z >= 1.0,
		"there is room to stand in front of the fridge (%.2f m)" % (3.745 - tbox.end.z))
	_check(tbox.position.z >= 1.03 + 0.25,
		"olive tree keeps clear of the cabin door (tree from z=%.2f)" % tbox.position.z)
	var soil_ok := false
	for node in tree.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for si in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(si)
			if src != null and src.resource_name.to_lower().contains("soil"):
				var m := mi.get_surface_override_material(si) as BaseMaterial3D
				soil_ok = m != null and m.albedo_color.r < 0.5 and m.albedo_color.r > m.albedo_color.b
	_check(soil_ok, "the pot has dark earth in it")


## marcos (2026-12-04): "no quiero shader lofi", "le voy a cambiar el estilo a la nave": the
## screen-wide lo-fi pass starts at 0 (clean picture); the panel's slider can still raise it.
func _lofi_screen_pass_starts_off(studio: Node) -> void:
	var lofi := studio.get_node_or_null("Look/Lofi") as ColorRect
	var mat := lofi.material as ShaderMaterial if lofi != null else null
	_check(mat != null and is_zero_approx(float(mat.get_shader_parameter(&"amount"))),
		"the lo-fi screen pass starts off (amount = 0)")
