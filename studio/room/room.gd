@tool
class_name Room
extends Node3D
## The ship's cabin shell (marcos, 2026-12-01): walls, floor, ceiling, the two big tilted
## windows and the portal, wearing the web's own pictures. Built from the numbers below, so a
## change in the inspector rebuilds it in the editor. Room metres as in `data/ship.json`: the
## middle of the floor is the origin, x to the right of the first view, y up, z to the back;
## the front wall (the big window) is at -z.
##
## Each window is a bay (marcos, 2026-12-01, after the first try): the glass leans into the room
## at the top like the reference picture's, from the ceiling at the wall's line down and out to
## the sill (`tilt_deg`). The wall under it stands that far outside, so the floor runs out under
## the window and the room gains room there; two cheeks close the bay's sides.

## Inside size, metres: width x, height y, and length z where the two windows' glass meets the
## ceiling (the floor is longer, as the windows lean). A plain rectangle (marcos, 2026-12-01:
## "el recinto rectangular completamente", so furniture fits): the windows span the whole width.
@export var size := Vector3(4.9, 3.2, 5.2):
	set(v):
		size = v
		_queue_build()

@export_group("Front window")
## Height of the sill, metres.
@export var front_sill := 0.85:
	set(v):
		front_sill = v
		_queue_build()
## How far the glass leans in at the top, degrees (0 upright).
@export_range(0, 45, 0.5) var front_tilt_deg := 20.0:
	set(v):
		front_tilt_deg = v
		_queue_build()

@export_group("Back window")
@export var back_sill := 1.2:
	set(v):
		back_sill = v
		_queue_build()
@export_range(0, 45, 0.5) var back_tilt_deg := 20.0:
	set(v):
		back_tilt_deg = v
		_queue_build()

@export_group("Portal")
## The portal home on the left wall: along z from..to, and its height, metres.
@export var portal_along := Vector2(0.35, 1.65):
	set(v):
		portal_along = v
		_queue_build()
@export var portal_height := 2.25:
	set(v):
		portal_height = v
		_queue_build()
@export var portal_frame := 0.13:
	set(v):
		portal_frame = v
		_queue_build()

@export_group("Pictures")
## Tile size of each picture on its surface, metres (the web's `textures.*.tile_m`).
## Walls and ceiling both wear `cabin_paint.webp` at the same size and shared world-space
## panel counts so their joints and grain match seamlessly across corners. The floor's planks
## are laid by its shader (look/planks.gdshader); `floor_tile` only sets its UVs.
@export var wall_tile := 1.6:
	set(v):
		wall_tile = v
		_queue_build()
@export var floor_tile := 1.8:
	set(v):
		floor_tile = v
		_queue_build()
@export var ceiling_tile := 1.6:
	set(v):
		ceiling_tile = v
		_queue_build()
## Exact primary hull-panel subdivisions across room width (x) and ceiling length (y).
@export var panel_counts := Vector2i(4, 4):
	set(v):
		panel_counts = v
		_queue_build()
## Strength of architectural sub-panel variations inspired by the reference illustration.
@export_range(0.0, 1.0, 0.01) var panel_detail := 1.0:
	set(v):
		panel_detail = v
		_queue_build()
## Multiplies each picture (marcos: walls and ceiling alike, leaning dark violet; the floor darker
## than Gemini painted it). 1 leaves a picture as painted.
@export var wall_tint := Color("#675189"):
	set(v):
		wall_tint = v
		_queue_build()
@export var ceiling_tint := Color("#675189"):
	set(v):
		ceiling_tint = v
		_queue_build()
@export var floor_tint := Color(0.66, 0.64, 0.68):
	set(v):
		floor_tint = v
		_queue_build()
## Random grime over every surface, drawn in world space so it never repeats with the tiles.
## Light the ceiling gives back on its own, as a share of its colour. The tubes hang against it
## and light it only at a graze while they light the walls head on, so without it the ceiling
## looks a different colour from the walls at the corner (marcos, 2026-12-01).
@export_range(0.0, 3.0, 0.01) var ceiling_fill := 0.38:
	set(v):
		ceiling_fill = v
		_queue_build()
@export_range(0.0, 1.0, 0.01) var grime := 0.22:
	set(v):
		grime = v
		_queue_build()
## The ink stroke over the joints of the walls and ceiling, metres; straight (marcos, 2026-12-01).
@export_range(0.0, 0.03, 0.001) var ink_width := 0.01:
	set(v):
		ink_width = v
		_queue_build()
## The ink on every crease of the window frames, metres.
@export_range(0.0, 0.03, 0.001) var frame_ink := 0.014:
	set(v):
		frame_ink = v
		_queue_build()
## The stroke along the room's corners, metres across both faces.
@export_range(0.0, 0.05, 0.001) var corner_ink := 0.024:
	set(v):
		corner_ink = v
		_queue_build()

@export_group("Window frame")
## The frame is real geometry (marcos, 2026-12-01: the stretched picture showed jagged edges at
## 4K): a metal ring with rounded corners, a chamfered face and a step down to the glass.
## Its width on the wall, metres.
@export var frame_border := 0.17:
	set(v):
		frame_border = v
		_queue_build()
## How far it stands out of the slanted panel, metres.
@export var frame_depth := 0.1:
	set(v):
		frame_depth = v
		_queue_build()
## The glass's corner radius, metres (the frame's outside is rounder by its width).
@export var frame_radius := 0.22:
	set(v):
		frame_radius = v
		_queue_build()
## Points on each rounded corner.
@export_range(2, 32) var frame_corner_steps := 14:
	set(v):
		frame_corner_steps = v
		_queue_build()

const SURFACE := preload("res://look/surface.gdshader")
const PLANKS := preload("res://look/planks.gdshader")
const INKED_FRAME := preload("res://look/inked_frame.gdshader")
const INKED_BOX := preload("res://look/inked_box.gdshader")

## A small gap between the frame and the bay's edges, metres.
const FRAME_GAP := 0.04

var _pending := false


func _ready() -> void:
	build()


func _queue_build() -> void:
	if not is_inside_tree() or _pending:
		return
	_pending = true
	(func():
		_pending = false
		build()).call_deferred()


## A window bay's numbers, for tests and for the lights that sit under it.
func bay(side: StringName) -> Dictionary:
	var front := side == &"front"
	var half_w: float = size.x / 2.0
	var sill: float = front_sill if front else back_sill
	var tilt := deg_to_rad(front_tilt_deg if front else back_tilt_deg)
	var rise := size.y - sill
	var out := rise * tan(tilt)
	var slope := rise / cos(tilt)
	# The frame fills the slanted panel; the glass is its clear middle.
	var frame_h := slope - FRAME_GAP * 2.0
	var frame_w := half_w * 2.0 - FRAME_GAP * 2.0
	var glass_w := frame_w - frame_border * 2.0
	var glass_h := frame_h - frame_border * 2.0
	return {
		"half_width": half_w,
		"sill": sill,
		"tilt": tilt,
		"out": out,
		"slope": slope,
		"frame_size": Vector2(frame_w, frame_h),
		"glass_size": Vector2(glass_w, glass_h),
		# Along the slope, from the sill: where the glass starts.
		"glass_from": FRAME_GAP + frame_border,
	}


func build() -> void:
	for c in get_children():
		if c.has_meta(&"built"):
			remove_child(c)
			c.queue_free()
	var mats := _materials()
	var walls := SurfaceTool.new()
	var floor_st := SurfaceTool.new()
	var ceiling := SurfaceTool.new()
	var glass := SurfaceTool.new()
	var frames := SurfaceTool.new()
	for st in [walls, floor_st, ceiling, glass, frames]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var hw := size.x / 2.0
	var hl := size.z / 2.0
	var h := size.y
	var fb := bay(&"front")
	var bb := bay(&"back")

	# Floor and ceiling (the ceiling also runs out over both bays).
	_quad(floor_st, Vector3(-hw, 0, -hl), Vector3(hw, 0, -hl), Vector3(hw, 0, hl), Vector3(-hw, 0, hl),
		Vector3.UP, _uv_xz, floor_tile)
	_quad(ceiling, Vector3(-hw, h, -hl), Vector3(hw, h, -hl), Vector3(hw, h, hl), Vector3(-hw, h, hl),
		Vector3.DOWN, _uv_xz, ceiling_tile)

	# The front and back are all window: each bay spans the whole width, from the ceiling's edge.
	for side in [&"front", &"back"]:
		var b: Dictionary = fb if side == &"front" else bb
		var zs := -1.0 if side == &"front" else 1.0
		_bay(walls, floor_st, glass, frames, b, zs * hl, zs)

	# Left wall (x = -hw, facing +x) with the portal; right wall (x = +hw, facing -x).
	var portal := Rect2(portal_along.x, 0, portal_along.y - portal_along.x, portal_height)
	_wall(walls, Vector3(-hw, 0, 0), Vector3.BACK, Vector3.UP, Rect2(-hl, 0, size.z, h), [portal],
		Vector3.RIGHT)
	_wall(walls, Vector3(hw, 0, 0), Vector3.BACK, Vector3.UP, Rect2(-hl, 0, size.z, h), [],
		Vector3.LEFT)

	_add(&"Walls", walls, mats.wall, true)
	_add(&"Floor", floor_st, mats.floor, true)
	_add(&"Ceiling", ceiling, mats.ceiling, true)
	_add(&"Glass", glass, mats.glass, false)
	_add(&"WindowFrames", frames, mats.frame, true)
	var corners := SurfaceTool.new()
	corners.begin(Mesh.PRIMITIVE_TRIANGLES)
	_corners(corners, fb, bb)
	_add(&"Corners", corners, mats.ink, false)
	_portal(mats, hw)


## Every corner of the room drawn over with a hand-drawn ink stroke (marcos, 2026-12-01: "unir con
## un corte manual los angulos con un trazo tipo dibujo"): where walls meet the ceiling, the
## floor and each other. Each corner is one entry: its two ends and the two faces' normals.
func corner_lines() -> Array:
	var hw := size.x / 2.0
	var hl := size.z / 2.0
	var h := size.y
	var lines := []
	var reach := {}
	for side in [&"front", &"back"]:
		var b := bay(side)
		var zs := -1.0 if side == &"front" else 1.0
		var z := zs * hl
		var zo: float = z + zs * b.out
		reach[side] = zo
		var sill: float = b.sill
		var n := Vector3(0, -b.out, -zs * (h - sill)).normalized()
		var low := Vector3(0, 0, -zs)
		lines.append([Vector3(-hw, h, z), Vector3(hw, h, z), Vector3.DOWN, n])
		lines.append([Vector3(-hw, sill, zo), Vector3(hw, sill, zo), n, low])
		lines.append([Vector3(-hw, 0, zo), Vector3(hw, 0, zo), Vector3.UP, low])
		for s in [-1.0, 1.0]:
			var sn := Vector3(-s, 0, 0)
			lines.append([Vector3(s * hw, 0, zo), Vector3(s * hw, sill, zo), sn, low])
			lines.append([Vector3(s * hw, sill, zo), Vector3(s * hw, h, z), sn, n])
	for s in [-1.0, 1.0]:
		var sn := Vector3(-s, 0, 0)
		lines.append([Vector3(s * hw, h, -hl), Vector3(s * hw, h, hl), Vector3.DOWN, sn])
		lines.append([Vector3(s * hw, 0, reach[&"front"]), Vector3(s * hw, 0, reach[&"back"]),
			Vector3.UP, sn])
	return lines


func _corners(st: SurfaceTool, _fb: Dictionary, _bb: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for line in corner_lines():
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		var length := a.distance_to(b)
		var steps := maxi(2, ceili(length / 0.04))
		# The pen's pressure: a random width every 25 cm, eased in between.
		var knots := []
		for k in ceili(length / 0.25) + 2:
			knots.append(rng.randf_range(0.55, 1.35))
		for face in [[line[2], line[3]], [line[3], line[2]]]:
			var fn: Vector3 = face[0]
			var other: Vector3 = face[1]
			# Into this face, away from the corner.
			var into := (other - fn * fn.dot(other)).normalized()
			var lift := fn * 0.002
			for i in steps:
				var t0 := float(i) / steps
				var t1 := float(i + 1) / steps
				var w0 := corner_ink * 0.5 * _ease_knots(knots, t0 * length / 0.25)
				var w1 := corner_ink * 0.5 * _ease_knots(knots, t1 * length / 0.25)
				var p0 := a.lerp(b, t0) + lift - into * 0.001
				var p1 := a.lerp(b, t1) + lift - into * 0.001
				_quad_uv(st, p0, p1, p1 + into * w1, p0 + into * w0, fn,
					[Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _ease_knots(knots: Array, x: float) -> float:
	var i := clampi(floori(x), 0, knots.size() - 2)
	return lerpf(knots[i], knots[i + 1], smoothstep(0.0, 1.0, x - i))


## One window bay: the slanted panel round the glass, the low wall outside under it, the floor
## out to that wall, the two cheeks, the glass and the frame picture. `z` is the wall's plane,
## `zs` -1 for the front and +1 for the back.
func _bay(walls: SurfaceTool, floor_st: SurfaceTool, glass: SurfaceTool, frames: SurfaceTool,
		b: Dictionary, z: float, zs: float) -> void:
	var h := size.y
	var a: float = b.half_width
	var sill: float = b.sill
	var out: float = b.out
	var zo := z + zs * out  # the low wall's plane, outside the room's line
	# Up the slope, from the sill (outside) to the ceiling at the wall's line.
	var up := Vector3(0, h - sill, -zs * out).normalized()
	# Facing into the room, and a little down as the glass hangs over the floor.
	var n := Vector3(0, -out, -zs * (h - sill)).normalized()
	var origin := Vector3(0, sill, zo)
	var slope: float = b.slope
	var gs: Vector2 = b.glass_size
	var g0: float = b.glass_from
	var hole := Rect2(-gs.x / 2.0, g0, gs.x, gs.y)
	_wall(walls, origin, Vector3.RIGHT, up, Rect2(-a, 0, a * 2.0, slope), [hole], n)
	# The low wall under the sill, and the floor out to it.
	_wall(walls, Vector3(0, 0, zo), Vector3.RIGHT, Vector3.UP, Rect2(-a, 0, a * 2.0, sill), [],
		Vector3(0, 0, -zs))
	_quad(floor_st, Vector3(-a, 0, z), Vector3(a, 0, z), Vector3(a, 0, zo), Vector3(-a, 0, zo),
		Vector3.UP, _uv_xz, floor_tile)
	# The side walls' ends under the leaning glass (a box up to the sill, a triangle above it).
	for s in [-1.0, 1.0]:
		var x: float = s * a
		var cn := Vector3(-s, 0, 0)
		_quad(walls, Vector3(x, 0, z), Vector3(x, 0, zo), Vector3(x, sill, zo), Vector3(x, sill, z),
			cn, _uv_zy, wall_tile)
		_tri(walls, Vector3(x, sill, z), Vector3(x, sill, zo), Vector3(x, h, z), cn, _uv_zy, wall_tile)
	# The glass, a hair outside the panel, and the painted frame a hair inside.
	var gx := Vector3.RIGHT * (gs.x / 2.0)
	var gb := origin + up * g0 - n * 0.01
	var gt := origin + up * (g0 + gs.y) - n * 0.01
	_quad(glass, gb - gx, gb + gx, gt + gx, gt - gx, n, _uv_unit, 1.0)
	_frame(frames, origin + up * (g0 + gs.y / 2.0), up, n, gs / 2.0)


## A window's frame round the glass (half size `half`, centred at `centre` on the panel whose
## up the slope is `up` and whose face is `n`): the glass's rounded outline swept along a
## profile, from the panel out to the face and back in to the glass.
func _frame(st: SurfaceTool, centre: Vector3, up: Vector3, n: Vector3, half: Vector2) -> void:
	var r := minf(frame_radius, minf(half.x, half.y))
	var b := frame_border
	var d := frame_depth
	var c := minf(0.025, b * 0.2)  # chamfers
	var lip := b * 0.3
	# (distance out from the glass's outline, height out of the panel), from the outer foot round
	# to the reveal behind the glass.
	var profile := [
		Vector2(b, 0.0), Vector2(b, d - c), Vector2(b - c, d), Vector2(lip + c, d),
		Vector2(lip, d * 0.6), Vector2(0.0, d * 0.6), Vector2(0.0, -0.06),
	]
	# The glass's outline: points and their outward normals, round the four corners.
	var pts: Array[Vector2] = []
	var nrm: Array[Vector2] = []
	var centres := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for k in 4:
		var cc: Vector2 = centres[k] * (half - Vector2(r, r))
		for i in frame_corner_steps + 1:
			var a := (k + float(i) / frame_corner_steps) * PI / 2.0
			var m := Vector2(cos(a), sin(a))
			pts.append(cc + m * r)
			nrm.append(m)
	var count := pts.size()
	# Arc length round the outline, for the metal picture's u.
	var along := [0.0]
	for i in range(1, count + 1):
		along.append(along[i - 1] + pts[i % count].distance_to(pts[i - 1]))
	var to3 := func(p: Vector2) -> Vector3: return centre + Vector3.RIGHT * p.x + up * p.y
	var v := 0.0
	for j in profile.size() - 1:
		var p0: Vector2 = profile[j]
		var p1: Vector2 = profile[j + 1]
		var dv := p0.distance_to(p1)
		var step := p1 - p0
		for i in count:
			var i1 := (i + 1) % count
			var quad := []
			for corner in [[i, p0, 0.0], [i1, p0, 1.0], [i1, p1, 1.0], [i, p1, 0.0]]:
				var idx: int = corner[0]
				var prof: Vector2 = corner[1]
				var m2: Vector2 = nrm[idx]
				var m3: Vector3 = to3.call(m2) - centre
				var pos: Vector3 = to3.call(pts[idx] + m2 * prof.x) + n * prof.y
				# Across the profile: out along the outline's normal, up along the panel's face.
				var normal: Vector3 = (m3 * step.y - n * step.x).normalized()
				var u_m: float = along[i + int(corner[2])]
				# UV2: metres from this band's two creases, so the shader can ink every crease.
				var from_p0 := dv if prof == p1 else 0.0
				quad.append([pos, normal, Vector2(u_m, v + from_p0) / 1.2,
					Vector2(from_p0, dv - from_p0)])
			_smooth_quad(st, quad)
		v += dv


## A quad with its own normal per corner, wound to face them.
func _smooth_quad(st: SurfaceTool, q: Array) -> void:
	for tri in [[0, 1, 2], [0, 2, 3]]:
		var a: Vector3 = q[tri[0]][0]
		var b: Vector3 = q[tri[1]][0]
		var c: Vector3 = q[tri[2]][0]
		var facing: Vector3 = q[tri[0]][1] + q[tri[1]][1] + q[tri[2]][1]
		var order: Array = tri
		if (b - a).cross(c - a).dot(facing) > 0.0:
			order = [tri[0], tri[2], tri[1]]
		for k in order:
			st.set_normal(q[k][1])
			st.set_uv(q[k][2])
			if q[k].size() > 3:
				st.set_uv2(q[k][3])
			st.add_vertex(q[k][0])


## The portal: its swirl picture in the hole of the left wall and a frame of three bars.
func _portal(mats: Dictionary, hw: float) -> void:
	var w := portal_along.y - portal_along.x
	var mid_z := (portal_along.x + portal_along.y) / 2.0
	var swirl := MeshInstance3D.new()
	swirl.name = "PortalSwirl"
	var plane := QuadMesh.new()
	plane.size = Vector2(w, portal_height)
	swirl.mesh = plane
	swirl.material_override = mats.swirl
	swirl.position = Vector3(-hw - 0.04, portal_height / 2.0, mid_z)
	swirl.rotation.y = PI / 2.0
	_own(swirl)
	var f := portal_frame
	var bars := [
		[Vector3(-hw + f / 2.0, portal_height + f / 2.0, mid_z), Vector3(f, f, w + f * 2.0)],
		[Vector3(-hw + f / 2.0, portal_height / 2.0, portal_along.x - f / 2.0), Vector3(f, portal_height, f)],
		[Vector3(-hw + f / 2.0, portal_height / 2.0, portal_along.y + f / 2.0), Vector3(f, portal_height, f)],
	]
	for i in bars.size():
		var bar := MeshInstance3D.new()
		bar.name = "PortalFrame%d" % i
		var box := BoxMesh.new()
		box.size = bars[i][1]
		bar.mesh = box
		bar.material_override = mats.portal_frame
		bar.set_instance_shader_parameter(&"half_size", box.size / 2.0)
		bar.position = bars[i][0]
		_own(bar)


# --- Surfaces -------------------------------------------------------------------------------

## A flat wall from `origin` along `u` and `v` (unit vectors), over `area` (in u, v metres),
## leaving `holes` open. Cut into a grid by the holes' edges; every cell outside a hole is a quad.
func _wall(st: SurfaceTool, origin: Vector3, u: Vector3, v: Vector3, area: Rect2, holes: Array,
		n: Vector3) -> void:
	var us := [area.position.x, area.end.x]
	var vs := [area.position.y, area.end.y]
	for r in holes:
		us.append_array([r.position.x, r.end.x])
		vs.append_array([r.position.y, r.end.y])
	us = _cuts(us, area.position.x, area.end.x)
	vs = _cuts(vs, area.position.y, area.end.y)
	for j in vs.size() - 1:
		for i in us.size() - 1:
			var cell := Rect2(us[i], vs[j], us[i + 1] - us[i], vs[j + 1] - vs[j])
			var open := false
			for r in holes:
				if r.encloses(cell):
					open = true
			if open:
				continue
			var p := func(a: float, b: float) -> Vector3: return origin + u * a + v * b
			var uvs := []
			for c in [Vector2(cell.position.x, cell.position.y), Vector2(cell.end.x, cell.position.y),
					Vector2(cell.end.x, cell.end.y), Vector2(cell.position.x, cell.end.y)]:
				uvs.append(Vector2(c.x, -c.y) / wall_tile)
			_quad_uv(st, p.call(cell.position.x, cell.position.y), p.call(cell.end.x, cell.position.y),
				p.call(cell.end.x, cell.end.y), p.call(cell.position.x, cell.end.y), n, uvs)


func _cuts(values: Array, lo: float, hi: float) -> Array:
	var out := []
	for x in values:
		var c := clampf(x, lo, hi)
		var seen := false
		for y in out:
			if absf(y - c) < 1e-5:
				seen = true
		if not seen:
			out.append(c)
	out.sort()
	return out


func _uv_xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _uv_zy(p: Vector3) -> Vector2:
	return Vector2(p.z, -p.y)


func _uv_unit(_p: Vector3) -> Vector2:
	return Vector2.ZERO


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3,
		uv: Callable, tile: float) -> void:
	_quad_uv(st, a, b, c, d, n, [uv.call(a) / tile, uv.call(b) / tile, uv.call(c) / tile, uv.call(d) / tile])


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, uv: Callable,
		tile: float) -> void:
	_tri_uv(st, [a, b, c], n, [uv.call(a) / tile, uv.call(b) / tile, uv.call(c) / tile])


func _quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3,
		uvs: Array) -> void:
	_tri_uv(st, [a, b, c], n, [uvs[0], uvs[1], uvs[2]])
	_tri_uv(st, [a, c, d], n, [uvs[0], uvs[2], uvs[3]])


## One triangle facing `n`: Godot draws clockwise triangles as their front.
func _tri_uv(st: SurfaceTool, p: Array, n: Vector3, uvs: Array) -> void:
	var order := [0, 1, 2]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0:
		order = [0, 2, 1]
	for i in order:
		st.set_normal(n)
		st.set_uv(uvs[i])
		st.add_vertex(p[i])


func _add(node_name: StringName, st: SurfaceTool, mat: Material, shadows: bool) -> void:
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if shadows
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_own(mi)


func _own(n: Node) -> void:
	n.set_meta(&"built", true)
	add_child(n)


# --- Materials ------------------------------------------------------------------------------

## A painted surface: its picture, tinted, with random grime (look/surface.gdshader).
func _surface(file: String, tint: Color, rough: float, seed: float, tile: float,
		shader: Shader = SURFACE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	if shader == SURFACE:
		m.set_shader_parameter(&"tile_m", tile)
		m.set_shader_parameter(&"room_size", size)
		m.set_shader_parameter(&"panel_counts", Vector2(panel_counts))
		m.set_shader_parameter(&"row_height", 1.2)
		m.set_shader_parameter(&"panel_detail", panel_detail)
		m.set_shader_parameter(&"ink_width", ink_width)
		m.set_shader_parameter(&"ink_wobble", 0.0)
	else:
		m.set_shader_parameter(&"boards", 3)
		var reach_f: float = size.z / 2.0 + bay(&"front").out
		var reach_b: float = size.z / 2.0 + bay(&"back").out
		m.set_shader_parameter(&"floor_from", Vector2(-size.x / 2.0, -reach_f))
		m.set_shader_parameter(&"floor_size", Vector2(size.x, reach_f + reach_b))
		m.set_shader_parameter(&"columns", 25.0)
		m.set_shader_parameter(&"plank_length", 1.2)
		m.set_shader_parameter(&"min_piece", 0.3)
	m.set_shader_parameter(&"picture", load("res://textures/%s.webp" % file))
	m.set_shader_parameter(&"tint", tint)
	m.set_shader_parameter(&"roughness", rough)
	m.set_shader_parameter(&"grime", grime)
	m.set_shader_parameter(&"seed", seed)
	return m


func _picture(file: String, tile: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/%s.webp" % file)
	m.roughness = 0.85
	m.texture_filter = (BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if tile
		else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	return m


func _materials() -> Dictionary:
	var wall := _surface("cabin_paint", wall_tint, 0.85, 1.0, wall_tile)
	# marcos's three boards, laid plank by plank in world space by the shader.
	var floor_m := _surface("planks", floor_tint, 0.7, 2.0, floor_tile, PLANKS)
	var ceiling_m := _surface("cabin_paint", ceiling_tint, 0.85, 1.0, ceiling_tile)
	ceiling_m.set_shader_parameter(&"fill", ceiling_fill)
	# Painted metal, the reference's lilac grey.
	# Painted metal, the reference's lilac grey, every crease of its profile drawn in ink
	# (marcos, 2026-12-01: the frame's outlines lacked the drawn look of the rest).
	var frame := ShaderMaterial.new()
	frame.shader = INKED_FRAME
	frame.set_shader_parameter(&"picture", load("res://textures/metal.webp"))
	frame.set_shader_parameter(&"color", Color("#8b88aa"))
	frame.set_shader_parameter(&"ink_width", frame_ink)
	# Clean glass (the web's windows are clean): an unlit pane that only sorts the view through
	# it. Any tint on it catches the room's light as a teal haze over space.
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.72, 0.98, 1.0, 0.0)
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var swirl := StandardMaterial3D.new()
	swirl.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	swirl.albedo_texture = load("res://textures/swirl.webp")
	swirl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	# The portal's frame: painted metal, every edge drawn in ink (marcos, 2026-12-01).
	var portal_frame_m := ShaderMaterial.new()
	portal_frame_m.shader = INKED_BOX
	portal_frame_m.set_shader_parameter(&"picture", load("res://textures/metal.webp"))
	# Plain paint: the metal picture's grey streaks read as wood grain on the bars (marcos).
	portal_frame_m.set_shader_parameter(&"picture_amount", 0.0)
	portal_frame_m.set_shader_parameter(&"color", Color("#7a68a8"))
	portal_frame_m.set_shader_parameter(&"roughness", 0.6)
	portal_frame_m.set_shader_parameter(&"metallic", 0.0)
	portal_frame_m.set_shader_parameter(&"ink_width", frame_ink * 1.25)
	portal_frame_m.set_shader_parameter(&"ink_wobble", 0.0)
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color(0.04, 0.03, 0.07)
	return {
		"ink": ink,
		"wall": wall, "floor": floor_m, "ceiling": ceiling_m, "frame": frame, "glass": glass,
		"swirl": swirl, "portal_frame": portal_frame_m,
	}
