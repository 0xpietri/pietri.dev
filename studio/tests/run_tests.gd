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
	_surfaces_are_dark_and_alike(room)
	_joints_are_drawn_in_ink(room, rig)
	_desk_stands_under_front_window(room, studio)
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
## rectangular completamente": the web's height and length, the width of the big window.
func _room_keeps_the_web_size(room: Room) -> void:
	var s: Array = _ship().room.size_m
	_check(is_equal_approx(room.size.y, s[1]) and is_equal_approx(room.size.z, s[2]),
		"room height and length %s should be the web's %s" % [room.size, s])
	_check(room.size.x < float(s[0]) and room.size.x > float(s[0]) - 0.5,
		"a little narrower than the web's room (%.2f m)" % room.size.x)
	_check(room.door_width >= 0.80 and room.door_width <= 0.95,
		"door width %.2f m is standard single-door size" % room.door_width)
	_check(room.door_height >= 2.00 and room.door_height <= 2.15,
		"door height %.2f m is standard single-door size" % room.door_height)
	var half_outer := room.door_width * 0.5 + room.door_frame_border
	_check(room.door_z - half_outer > 0.032 and room.door_z + half_outer < 1.30,
		"door outer frame fits cleanly inside left-wall bay cz=2")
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
		_check(g.x * g.y > web_w * web_h, "%s glass bigger than the web's window" % side)
		_check(b.tilt > deg_to_rad(10.0), "%s window leans in at the top" % side)
		_check(is_equal_approx(b.half_width, room.size.x / 2.0), "%s window spans the whole width" % side)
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
	# The ceiling tubes sit in a casing with relief, flush against the ceiling.
	for name in ["CeilingFront", "CeilingBack"]:
		var tube := rig.get_node(name) as NeonBar
		_check(tube.housing and tube.find_children("Housing*", "", false, false).size() == 5,
			"%s has its casing" % name)
		var flange := tube.find_children("Housing4", "", false, false)[0] as MeshInstance3D
		var top := flange.global_position.y + (flange.mesh as BoxMesh).size.y / 2.0
		_check(absf(top - 3.2) < 0.005, "%s's casing touches the ceiling (%.3f)" % [name, top])
	others.sort()
	_check(others == [&"space", &"space"], "besides the tubes only space light")
	# marcos: "que entre muy poca luz por ambas ventanas por igual", and no sun for now.
	var front := rig.get_node("SpaceFront") as OmniLight3D
	var back := rig.get_node("SpaceBack") as OmniLight3D
	_check(is_equal_approx(front.light_energy, back.light_energy), "the same light through both windows")
	_check(front.light_energy <= 0.15, "only a very little light from space")
	# Inside the room and without shadows, so none of it slips in under the floor or the walls.
	for l in [front, back]:
		_check(absf(l.global_position.z) < 2.6 + 0.3 and not l.shadow_enabled,
			"%s shines from inside the glass" % l.name)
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
	rig.master = 1.0
	rig.ceiling = 1.0
	_check(is_equal_approx(space_front.light_energy, 0.1), "back to the saved power")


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
