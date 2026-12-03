@tool
class_name Room
extends Node3D
## The ship's cabin shell (marcos, 2026-12-01): walls, floor, ceiling, the two big tilted
## windows and the cabin door, wearing the studio's painted textures. Built from the numbers
## below, so a change in the inspector rebuilds it in the editor. Room metres as in
## `data/ship.json`: the middle of the floor is the origin, x to the right of the first view,
## y up, z to the back; the front wall (the big window) is at -z.
##
## Each window is a bay (marcos, 2026-12-01, after the first try): the glass leans into the room
## at the top like the reference picture's, from the ceiling at the wall's line down and out to
## the sill (`tilt_deg`). The wall under it stands that far outside, so the floor runs out under
## the window and the room gains room there; two cheeks close the bay's sides.

## Inside size, metres: width x, height y, and length z where the two windows' glass meets the
## ceiling (the floor is longer, as the windows lean). A plain rectangle (marcos, 2026-12-01:
## "el recinto rectangular completamente", so furniture fits): the windows span the whole width.
@export var size := Vector3(6.0, 3.2, 7.2):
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
## Solid wall margin on each side of the window opening, metres.
@export var front_side_margin := 0.0:
	set(v):
		front_side_margin = v
		_queue_build()
## Vertical height where the window bay opening stops, metres.
@export var front_top := 3.2:
	set(v):
		front_top = v
		_queue_build()

@export_group("Back window")
@export var back_sill := 1.05:
	set(v):
		back_sill = v
		_queue_build()
@export_range(0, 45, 0.5) var back_tilt_deg := 20.0:
	set(v):
		back_tilt_deg = v
		_queue_build()
@export var back_side_margin := 0.65:
	set(v):
		back_side_margin = v
		_queue_build()
@export var back_top := 2.38:
	set(v):
		back_top = v
		_queue_build()

@export_group("Door")
## Standard metallic cabin door on the left wall, centred in hull-panel bay cz = 3.
@export var door_z := 0.60:
	set(v):
		door_z = v
		_queue_build()
@export var door_width := 0.86:
	set(v):
		door_width = v
		_queue_build()
@export var door_height := 2.06:
	set(v):
		door_height = v
		_queue_build()
@export var door_frame_border := 0.11:
	set(v):
		door_frame_border = v
		_queue_build()
@export var door_frame_depth := 0.075:
	set(v):
		door_frame_depth = v
		_queue_build()
@export var door_corner_radius := 0.16:
	set(v):
		door_corner_radius = v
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
@export var panel_counts := Vector2i(5, 6):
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
## The ink on every crease of the window and door frames, metres.
@export_range(0.0, 0.03, 0.001) var frame_ink := 0.0075:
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
	var top_y := clampf(front_top if front else back_top, sill + 0.5, size.y)
	var side_margin := maxf(0.0, front_side_margin if front else back_side_margin)
	var rise := size.y - sill
	var out := rise * tan(tilt)
	var slope := rise / cos(tilt)
	var win_slope := (top_y - sill) / cos(tilt)
	# The frame fills the window cutout; the glass is its clear middle.
	var frame_h := win_slope - FRAME_GAP * 2.0
	var frame_w := (half_w - side_margin) * 2.0 - FRAME_GAP * 2.0
	var glass_w := frame_w - frame_border * 2.0
	var glass_h := frame_h - frame_border * 2.0
	return {
		"half_width": half_w,
		"sill": sill,
		"top": top_y,
		"side_margin": side_margin,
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

	# Left wall (x = -hw, facing +x) and right wall (x = +hw, facing -x).
	_wall(walls, Vector3(-hw, 0, 0), Vector3.BACK, Vector3.UP, Rect2(-hl, 0, size.z, h), [],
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
	_door(mats, hw)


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
	# The glass's outline: points and their outward normals, starting at top-center (0, half.y)
	# and running CCW round the four corners so transverse panel cuts stay symmetric.
	var pts: Array[Vector2] = [Vector2(0.0, half.y)]
	var nrm: Array[Vector2] = [Vector2(0.0, 1.0)]
	var centres := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for k: int in [1, 2, 3, 0]:
		var cc: Vector2 = centres[k] * (half - Vector2(r, r))
		for i in frame_corner_steps + 1:
			var a: float = (float(k) + float(i) / frame_corner_steps) * PI / 2.0
			var m := Vector2(cos(a), sin(a))
			pts.append(cc + m * r)
			nrm.append(m)
	var count := pts.size()
	# Arc length round the outline, normalized to an even number of 1.2 m panel cuts.
	var along := [0.0]
	for i in range(1, count + 1):
		along.append(along[i - 1] + pts[i % count].distance_to(pts[i - 1]))
	var total_len: float = along[count]
	var segs := maxi(4, int(round(total_len / 1.25 / 2.0)) * 2)
	var u_scale := float(segs) * 1.2 / total_len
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
				var u_m: float = along[i + int(corner[2])] * u_scale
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


## Standard-sized metallic cabin door on the left wall: matching chamfered frame, recessed shadow
## perimeter, beveled metallic leaf with recessed lower & upper panels, dark handle and threshold.
func _door(mats: Dictionary, hw: float) -> void:
	var half_w := door_width * 0.5
	var b := door_frame_border
	var d := door_frame_depth
	var c := minf(0.02, b * 0.2)
	var lip := b * 0.3
	var r := minf(door_corner_radius, minf(half_w - 0.02, door_height * 0.4))
	var n := Vector3.RIGHT
	var to3 := func(u: float, v: float, depth: float) -> Vector3:
		return Vector3(-hw + depth, v, door_z + u)

	# 1. DoorFrame: open-bottom rounded-top arch swept along the same chamfered profile.
	var profile := [
		Vector2(b, 0.0), Vector2(b, d - c), Vector2(b - c, d), Vector2(lip + c, d),
		Vector2(lip, d * 0.6), Vector2(0.0, d * 0.6), Vector2(0.0, 0.008),
	]
	var pts: Array[Vector2] = [Vector2(-half_w, 0.0)]
	var nrm: Array[Vector2] = [Vector2(-1.0, 0.0)]
	var tl := Vector2(-half_w + r, door_height - r)
	for i in frame_corner_steps + 1:
		var a := PI - float(i) / frame_corner_steps * (PI * 0.5)
		var m := Vector2(cos(a), sin(a))
		pts.append(tl + m * r)
		nrm.append(m)
	var tr := Vector2(half_w - r, door_height - r)
	for i in frame_corner_steps + 1:
		var a := PI * 0.5 - float(i) / frame_corner_steps * (PI * 0.5)
		var m := Vector2(cos(a), sin(a))
		pts.append(tr + m * r)
		nrm.append(m)
	pts.append(Vector2(half_w, 0.0))
	nrm.append(Vector2(1.0, 0.0))

	var count := pts.size()
	var along: Array[float] = [0.0]
	for i in range(1, count):
		along.append(along[i - 1] + pts[i].distance_to(pts[i - 1]))
	var u_scale: float = 4.0 * 1.2 / along[count - 1]

	var frame_st := SurfaceTool.new()
	frame_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v_prof := 0.0
	for j in profile.size() - 1:
		var p0: Vector2 = profile[j]
		var p1: Vector2 = profile[j + 1]
		var dv := p0.distance_to(p1)
		var step := p1 - p0
		for i in count - 1:
			var quad := []
			for corner in [[i, p0], [i + 1, p0], [i + 1, p1], [i, p1]]:
				var idx: int = corner[0]
				var prof: Vector2 = corner[1]
				var m2: Vector2 = nrm[idx]
				var m3 := Vector3(0.0, m2.y, m2.x)
				var uv_p: Vector2 = pts[idx] + m2 * prof.x
				var pos: Vector3 = to3.call(uv_p.x, uv_p.y, prof.y)
				var normal: Vector3 = (m3 * step.y - n * step.x).normalized()
				var u_m: float = along[idx] * u_scale
				var from_p0 := dv if prof == p1 else 0.0
				quad.append([pos, normal, Vector2(u_m, v_prof + from_p0) / 1.2,
					Vector2(from_p0, dv - from_p0)])
			_smooth_quad(frame_st, quad)
		v_prof += dv
	_add(&"DoorFrame", frame_st, mats.frame, true)

	# 2. DoorGap: dark backing plane at x = -hw + 0.008 inside the opening.
	var gap_st := SurfaceTool.new()
	gap_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gap_center := Vector2(0.0, door_height * 0.5)
	for i in count - 1:
		_door_tri(gap_st, to3.call(gap_center.x, gap_center.y, 0.008),
			to3.call(pts[i].x, pts[i].y, 0.008), to3.call(pts[i + 1].x, pts[i + 1].y, 0.008),
			n, [gap_center / 1.2, pts[i] / 1.2, pts[i + 1] / 1.2],
			[Vector2(1.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 1.0)])
	_add(&"DoorGap", gap_st, mats.door_gap, false)

	# 3. DoorLeaf: beveled metallic door leaf with recessed lower & upper panels.
	var leaf_st := SurfaceTool.new()
	leaf_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gap := 0.008
	var lw_half := half_w - gap
	var y_bot := 0.014
	var y_top := door_height - gap
	var r_out := maxf(0.04, r - gap)
	var face_x := 0.036
	var back_x := 0.008
	var bev := 0.008
	var inset := 0.092
	var y_mid := 0.96
	var ch := 0.015
	var rec_x := face_x - 0.012
	var p_half := lw_half - inset
	var r_in := maxf(0.018, r_out - inset)

	# Outer closed outline for the perimeter bevel.
	var leaf_pts: Array[Vector2] = [Vector2(-lw_half, y_bot)]
	var leaf_nrm: Array[Vector2] = [Vector2(-1.0, 0.0)]
	var l_tl := Vector2(-lw_half + r_out, y_top - r_out)
	for i in frame_corner_steps + 1:
		var a := PI - float(i) / frame_corner_steps * (PI * 0.5)
		var m := Vector2(cos(a), sin(a))
		leaf_pts.append(l_tl + m * r_out)
		leaf_nrm.append(m)
	var l_tr := Vector2(lw_half - r_out, y_top - r_out)
	for i in frame_corner_steps + 1:
		var a := PI * 0.5 - float(i) / frame_corner_steps * (PI * 0.5)
		var m := Vector2(cos(a), sin(a))
		leaf_pts.append(l_tr + m * r_out)
		leaf_nrm.append(m)
	leaf_pts.append(Vector2(lw_half, y_bot))
	leaf_nrm.append(Vector2(1.0, 0.0))

	var leaf_prof := [
		Vector2(0.0, back_x), Vector2(0.0, face_x - bev), Vector2(-bev, face_x),
	]
	var lcount := leaf_pts.size()
	for j in leaf_prof.size() - 1:
		var p0: Vector2 = leaf_prof[j]
		var p1: Vector2 = leaf_prof[j + 1]
		var dv := p0.distance_to(p1)
		var step := p1 - p0
		for i in lcount:
			var i1 := (i + 1) % lcount
			var quad := []
			var n_edge: Vector2 = (leaf_nrm[i] + leaf_nrm[i1]).normalized()
			if i == lcount - 1:
				n_edge = Vector2(0.0, -1.0)
			for corner in [[i, p0], [i1, p0], [i1, p1], [i, p1]]:
				var idx: int = corner[0]
				var prof: Vector2 = corner[1]
				var m2: Vector2 = n_edge if i == lcount - 1 else leaf_nrm[idx]
				var m3 := Vector3(0.0, m2.y, m2.x)
				var uv_p: Vector2 = leaf_pts[idx] + m2 * prof.x
				var pos: Vector3 = to3.call(uv_p.x, uv_p.y, prof.y)
				var normal: Vector3 = (m3 * step.y - n * step.x).normalized()
				var from_p0 := dv if prof == p1 else 0.0
				quad.append([pos, normal, uv_p / 1.2, Vector2(from_p0, dv - from_p0)])
			_smooth_quad(leaf_st, quad)

	# Lower half front surround + recessed panel (y_bot + bev .. y_mid).
	var lb := y_bot + bev
	var lw_in := lw_half - bev
	var ly0 := 0.14
	var ly1 := 0.86
	# Bottom rail, waist rail, left stile, right stile.
	_door_flat_quad(leaf_st, to3, face_x, n,
		Vector2(-lw_in, lb), Vector2(lw_in, lb), Vector2(p_half, ly0), Vector2(-p_half, ly0))
	_door_flat_quad(leaf_st, to3, face_x, n,
		Vector2(-p_half, ly1), Vector2(p_half, ly1), Vector2(lw_in, y_mid), Vector2(-lw_in, y_mid))
	_door_flat_quad(leaf_st, to3, face_x, n,
		Vector2(-lw_in, lb), Vector2(-p_half, ly0), Vector2(-p_half, ly1), Vector2(-lw_in, y_mid))
	_door_flat_quad(leaf_st, to3, face_x, n,
		Vector2(p_half, ly0), Vector2(lw_in, lb), Vector2(lw_in, y_mid), Vector2(p_half, ly1))

	# Lower recessed panel chamfer + flat bottom.
	var low_outer := [Vector2(-p_half, ly0), Vector2(p_half, ly0), Vector2(p_half, ly1), Vector2(-p_half, ly1)]
	var low_inner := [
		Vector2(-p_half + ch, ly0 + ch), Vector2(p_half - ch, ly0 + ch),
		Vector2(p_half - ch, ly1 - ch), Vector2(-p_half + ch, ly1 - ch),
	]
	var ch_len := sqrt(ch * ch + (face_x - rec_x) * (face_x - rec_x))
	for i in 4:
		var i1 := (i + 1) % 4
		var e: Vector2 = (low_outer[i1] - low_outer[i]).normalized()
		var inward := Vector2(-e.y, e.x)
		var ch_n := (Vector3(0.0, inward.y, inward.x) * (face_x - rec_x) + n * ch).normalized()
		_smooth_quad(leaf_st, [
			[to3.call(low_outer[i].x, low_outer[i].y, face_x), ch_n, low_outer[i] / 1.2, Vector2(0.0, ch_len)],
			[to3.call(low_outer[i1].x, low_outer[i1].y, face_x), ch_n, low_outer[i1] / 1.2, Vector2(0.0, ch_len)],
			[to3.call(low_inner[i1].x, low_inner[i1].y, rec_x), ch_n, low_inner[i1] / 1.2, Vector2(ch_len, 0.0)],
			[to3.call(low_inner[i].x, low_inner[i].y, rec_x), ch_n, low_inner[i] / 1.2, Vector2(ch_len, 0.0)],
		])
	_door_flat_quad(leaf_st, to3, rec_x, n,
		low_inner[0], low_inner[1], low_inner[2], low_inner[3], ch)

	# Upper half concentric rings (y_mid .. y_top - bev) -> surround, chamfer, flat top panel.
	var uy0 := 1.05
	var up_outer: Array[Vector2] = [Vector2(-lw_in, y_mid)]
	var up_lip: Array[Vector2] = [Vector2(-p_half, uy0)]
	var up_cham: Array[Vector2] = [Vector2(-p_half + ch, uy0 + ch)]
	var up_nrm: Array[Vector2] = [Vector2(-1.0, 0.0)]
	for i in frame_corner_steps + 1:
		var a := PI - float(i) / frame_corner_steps * (PI * 0.5)
		var m := Vector2(cos(a), sin(a))
		up_outer.append(l_tl + m * (r_out - bev))
		up_lip.append(l_tl + m * r_in)
		up_cham.append(l_tl + m * (r_in - ch))
		up_nrm.append(m)
	for i in frame_corner_steps + 1:
		var a := PI * 0.5 - float(i) / frame_corner_steps * (PI * 0.5)
		var m := Vector2(cos(a), sin(a))
		up_outer.append(l_tr + m * (r_out - bev))
		up_lip.append(l_tr + m * r_in)
		up_cham.append(l_tr + m * (r_in - ch))
		up_nrm.append(m)
	up_outer.append(Vector2(lw_in, y_mid))
	up_lip.append(Vector2(p_half, uy0))
	up_cham.append(Vector2(p_half - ch, uy0 + ch))
	up_nrm.append(Vector2(1.0, 0.0))

	var ucount := up_outer.size()
	for i in ucount:
		var i1 := (i + 1) % ucount
		var w_ring: float = up_outer[i].distance_to(up_lip[i])
		_smooth_quad(leaf_st, [
			[to3.call(up_outer[i].x, up_outer[i].y, face_x), n, up_outer[i] / 1.2, Vector2(0.0, w_ring)],
			[to3.call(up_outer[i1].x, up_outer[i1].y, face_x), n, up_outer[i1] / 1.2, Vector2(0.0, w_ring)],
			[to3.call(up_lip[i1].x, up_lip[i1].y, face_x), n, up_lip[i1] / 1.2, Vector2(w_ring, 0.0)],
			[to3.call(up_lip[i].x, up_lip[i].y, face_x), n, up_lip[i] / 1.2, Vector2(w_ring, 0.0)],
		])
		var inward: Vector2 = (Vector2(0.0, -1.0) if i == ucount - 1
			else -((up_nrm[i] + up_nrm[i1]) * 0.5).normalized())
		if i == ucount - 1:
			inward = Vector2(0.0, 1.0)
		var ch_n := (Vector3(0.0, inward.y, inward.x) * (face_x - rec_x) + n * ch).normalized()
		_smooth_quad(leaf_st, [
			[to3.call(up_lip[i].x, up_lip[i].y, face_x), ch_n, up_lip[i] / 1.2, Vector2(0.0, ch_len)],
			[to3.call(up_lip[i1].x, up_lip[i1].y, face_x), ch_n, up_lip[i1] / 1.2, Vector2(0.0, ch_len)],
			[to3.call(up_cham[i1].x, up_cham[i1].y, rec_x), ch_n, up_cham[i1] / 1.2, Vector2(ch_len, 0.0)],
			[to3.call(up_cham[i].x, up_cham[i].y, rec_x), ch_n, up_cham[i] / 1.2, Vector2(ch_len, 0.0)],
		])

	var up_center := Vector2(0.0, (uy0 + ch + y_top - inset - ch) * 0.5)
	for i in ucount:
		var i1 := (i + 1) % ucount
		var dc0: float = up_cham[i].distance_to(up_center)
		var dc1: float = up_cham[i1].distance_to(up_center)
		_door_tri(leaf_st, to3.call(up_center.x, up_center.y, rec_x),
			to3.call(up_cham[i].x, up_cham[i].y, rec_x),
			to3.call(up_cham[i1].x, up_cham[i1].y, rec_x), n,
			[up_center / 1.2, up_cham[i] / 1.2, up_cham[i1] / 1.2],
			[Vector2(dc0, 1.0), Vector2(0.0, dc0), Vector2(0.0, dc1)])

	_add(&"DoorLeaf", leaf_st, mats.door_leaf, true)

	# 4. DoorHandle: slim vertical escutcheon plate, standoffs, and grip bar on the latch stile.
	var handle := Node3D.new()
	handle.name = "DoorHandle"
	var latch_z := door_z + lw_half - inset * 0.5
	var fx := -hw + face_x
	var parts := [
		["Plate", Vector3(fx + 0.004, 1.00, latch_z), Vector3(0.008, 0.22, 0.044)],
		["StandoffTop", Vector3(fx + 0.016, 1.06, latch_z), Vector3(0.016, 0.018, 0.018)],
		["StandoffBottom", Vector3(fx + 0.016, 0.94, latch_z), Vector3(0.016, 0.018, 0.018)],
		["Grip", Vector3(fx + 0.032, 1.00, latch_z), Vector3(0.016, 0.16, 0.018)],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		mi.name = p[0]
		var box := BoxMesh.new()
		box.size = p[2]
		mi.mesh = box
		mi.position = p[1]
		mi.material_override = mats.door_hardware
		mi.set_instance_shader_parameter(&"half_size", box.size * 0.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		handle.add_child(mi)
	_own(handle)

	# 5. DoorThreshold: dark metallic threshold strip grounding the frame on the wood planks.
	var thresh := MeshInstance3D.new()
	thresh.name = "DoorThreshold"
	var tbox := BoxMesh.new()
	tbox.size = Vector3(d + 0.01, 0.014, door_width + b * 2.0)
	thresh.mesh = tbox
	thresh.position = Vector3(-hw + tbox.size.x * 0.5, 0.007, door_z)
	thresh.material_override = mats.door_hardware
	thresh.set_instance_shader_parameter(&"half_size", tbox.size * 0.5)
	thresh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	thresh.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_own(thresh)


func _door_flat_quad(st: SurfaceTool, to3: Callable, depth: float, n: Vector3,
		a: Vector2, b: Vector2, c: Vector2, d: Vector2, inset_dist: float = 0.0) -> void:
	var w_span := maxf(a.distance_to(d), b.distance_to(c))
	var da := Vector2(0.0, w_span) if inset_dist == 0.0 else Vector2(inset_dist, 1.0)
	var db := Vector2(0.0, w_span) if inset_dist == 0.0 else Vector2(inset_dist, 1.0)
	var dc := Vector2(w_span, 0.0) if inset_dist == 0.0 else Vector2(inset_dist, 1.0)
	var dd := Vector2(w_span, 0.0) if inset_dist == 0.0 else Vector2(inset_dist, 1.0)
	_smooth_quad(st, [
		[to3.call(a.x, a.y, depth), n, a / 1.2, da],
		[to3.call(b.x, b.y, depth), n, b / 1.2, db],
		[to3.call(c.x, c.y, depth), n, c / 1.2, dc],
		[to3.call(d.x, d.y, depth), n, d / 1.2, dd],
	])


func _door_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3,
		uvs: Array, uv2s: Array) -> void:
	var pts := [a, b, c]
	var order := [0, 1, 2]
	if (b - a).cross(c - a).dot(n) > 0.0:
		order = [0, 2, 1]
	for k in order:
		st.set_normal(n)
		st.set_uv(uvs[k])
		st.set_uv2(uv2s[k])
		st.add_vertex(pts[k])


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
		m.set_shader_parameter(&"boards", 2)
		var reach_f: float = size.z / 2.0 + bay(&"front").out
		var reach_b: float = size.z / 2.0 + bay(&"back").out
		m.set_shader_parameter(&"floor_from", Vector2(-size.x / 2.0, -reach_f))
		m.set_shader_parameter(&"floor_size", Vector2(size.x, reach_f + reach_b))
		m.set_shader_parameter(&"columns", maxf(1.0, round(size.x / 0.20)))
		m.set_shader_parameter(&"plank_length", 1.2)
		m.set_shader_parameter(&"min_piece", 0.3)
		m.set_shader_parameter(&"gap_width", 0.0085)
		m.set_shader_parameter(&"gap_wobble", 0.0)
		m.set_shader_parameter(&"gap_fade", 0.28)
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
	# Two vein-free local FLUX.1 Kontext wood boards, laid plank by plank in world space by the shader.
	var floor_m := _surface("planks", floor_tint, 0.72, 2.0, floor_tile, PLANKS)
	var ceiling_m := _surface("cabin_paint", ceiling_tint, 0.85, 1.0, ceiling_tile)
	ceiling_m.set_shader_parameter(&"fill", ceiling_fill)
	# Painted metal, the reference's lilac grey, every crease of its profile drawn in ink
	# (marcos, 2026-12-01: the frame's outlines lacked the drawn look of the rest).
	var metal_tex: Texture2D = load("res://textures/metal_paint.webp")
	var frame := ShaderMaterial.new()
	frame.shader = INKED_FRAME
	frame.set_shader_parameter(&"picture", metal_tex)
	frame.set_shader_parameter(&"color", Color("#8b88aa"))
	frame.set_shader_parameter(&"ink_width", frame_ink)
	frame.set_shader_parameter(&"seam_step", 1.2)
	# Clean glass (the web's windows are clean): an unlit pane that only sorts the view through
	# it. Any tint on it catches the room's light as a teal haze over space.
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.72, 0.98, 1.0, 0.0)
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Cabin door leaf (cohesive slightly deeper metallic lilac-grey) + dark hardware + shadow gap.
	var door_leaf := ShaderMaterial.new()
	door_leaf.shader = INKED_FRAME
	door_leaf.set_shader_parameter(&"picture", metal_tex)
	door_leaf.set_shader_parameter(&"color", Color("#726f94"))
	door_leaf.set_shader_parameter(&"metallic", 0.45)
	door_leaf.set_shader_parameter(&"roughness", 0.44)
	door_leaf.set_shader_parameter(&"ink_width", frame_ink * 0.85)
	door_leaf.set_shader_parameter(&"seam_step", 0.0)
	var door_hardware := ShaderMaterial.new()
	door_hardware.shader = INKED_BOX
	door_hardware.set_shader_parameter(&"picture", metal_tex)
	door_hardware.set_shader_parameter(&"color", Color("#3a3352"))
	door_hardware.set_shader_parameter(&"metallic", 0.45)
	door_hardware.set_shader_parameter(&"roughness", 0.45)
	door_hardware.set_shader_parameter(&"ink_width", 0.004)
	door_hardware.set_shader_parameter(&"ink_wobble", 0.0)
	door_hardware.set_shader_parameter(&"seam_step", 0.0)
	var door_gap := StandardMaterial3D.new()
	door_gap.albedo_color = Color(0.05, 0.04, 0.08)
	door_gap.roughness = 0.95
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color(0.04, 0.03, 0.07)
	return {
		"ink": ink,
		"wall": wall, "floor": floor_m, "ceiling": ceiling_m, "frame": frame, "glass": glass,
		"door_leaf": door_leaf, "door_hardware": door_hardware, "door_gap": door_gap,
	}
