@tool
class_name Greenery
extends Node3D
## marcos's BlenderKit plants (2026-12-04). The whole top shelf, the kitchen's run and its L
## over the pecera, is a thick green wall of ivy from the trough deck up to the canopy soffit,
## with yellow hydrangeas, hanging ivy and yellow climbing roses interleaved in front of it; the
## hanging ones grow out of the trough and spill a little over the shelf's front edge. A potted
## olive tree stands on the floor against the -X wall, between the cabin door and the fridge,
## facing the pecera on the +X wall.
##
## The models are built by scripts/studio/build_blenderkit_plants.py into assets/blenderkit/,
## which is git-ignored (BlenderKit's Royalty Free licence: not to be handed out as files from
## this public repository). When they are missing (CI, a fresh clone) this node stays empty.
## The node sits at the room's origin, so every position here is in room metres.

const SHADER := preload("res://look/blenderkit_foliage.gdshader")
const PAINT_TEX := preload("res://assets/desk/desk_paint.webp")
const ASSET_DIR := "res://assets/blenderkit/"
const SHELF_SPECIES: Array[String] = ["hydrangea", "hanging_ivy", "climbing_roses"]
const WALL_KEY := "ivy_wall"
const ALL_KEYS: Array[String] = ["hydrangea", "hanging_ivy", "climbing_roses", "ivy_wall", "olive_tree",
	"pothos_bush", "golden_pothos", "trailing_vine"]

const DECK_Y := 2.69  # top of both troughs
const SOFFIT_Y := 3.015  # underside of the canopy
const BACK_TILT := deg_to_rad(20.0)  # the back wall leans in over the kitchen's trough

## The two runs of the top shelf, in room metres. `front` is the shelf's front face at u, `into`
## points from the room into the shelf, `wall_d` is how deep the backing is at deck height
## (from the front face), `lean` tilts the backing toward the room as it rises, `trough_d` is
## where the hydrangeas stand, `hang_d` where the hanging plants grow out of the trough and
## `hang_scale` how big they are (how far they spill).
static func runs() -> Array:
	return [
		# Kitchen: front face z = 3.508, trough z in [3.561, 3.775], backing z ~ 3.758 at deck.
		{"name": "Kitchen", "u0": -2.84, "u1": 2.84, "axis": Vector3(1, 0, 0),
			"front": func(u: float) -> Vector3: return Vector3(u, DECK_Y, 3.508),
			"into": Vector3(0, 0, 1), "wall_d": 0.245, "lean": BACK_TILT,
			"trough_d": 0.02, "hang_d": 0.04, "hang_scale": 0.85},
		# Pecera L (Hydroponics, +X wall): front face x = 2.56, trough x in [2.69, 2.905],
		# wall x = 3.0; z from 1.616 to the kitchen's front face.
		{"name": "PeceraL", "u0": 1.68, "u1": 3.36, "axis": Vector3(0, 0, 1),
			"front": func(u: float) -> Vector3: return Vector3(2.56, DECK_Y, u),
			"into": Vector3(1, 0, 0), "wall_d": 0.425, "lean": 0.0,
			"trough_d": 0.21, "hang_d": 0.02, "hang_scale": 1.15},
	]

@export_group("Shelf")
## "planter" (marcos's reference, 2026-12-04): broad-leaf pothos mounds planted in a soil bed
## behind a planter board, a few burgundy accents, and long ivy vines only at the ends and the
## corner. "wall": the earlier ivy wall with hydrangeas, hanging ivy and roses.
@export_enum("planter", "wall") var style := "planter":
	set(v):
		style = v
		_rebuild()
## Trial piece of the planter look (marcos: "hace un pedazo solamente"): the kitchen run from
## x = planter_kitchen.x to .y and the pecera's L from z = planter_l.x to .y (the corner).
@export var planter_kitchen := Vector2(1.0, 2.84):
	set(v):
		planter_kitchen = v
		_rebuild()
@export var planter_l := Vector2(2.45, 3.36):
	set(v):
		planter_l = v
		_rebuild()
@export var planter_board_color := Color("#585c82"):
	set(v):
		planter_board_color = v
		_rebuild()
@export var show_shelf_plants := true:
	set(v):
		show_shelf_plants = v
		_rebuild()
## Distance between the leaf-wall pieces and between the plants in front of them (metres).
@export_range(0.15, 0.6, 0.01) var wall_step := 0.3:
	set(v):
		wall_step = v
		_rebuild()
## Leaf-wall height as a share of the model's 0.37 m (min, max): it stops short of the light.
@export var wall_height := Vector2(0.5, 0.64):
	set(v):
		wall_height = v
		_rebuild()
@export_range(0.15, 0.8, 0.01) var plant_step := 0.31:
	set(v):
		plant_step = v
		_rebuild()
@export_range(0.5, 1.3, 0.01) var hydrangea_scale := 0.85:
	set(v):
		hydrangea_scale = v
		_rebuild()
## How far the hanging plants' crowns rise above the deck before they spill over the lip.
## Their tips must stay above the pink wall bar right under the kitchen's shelf (y = 2.485).
@export_range(0.0, 0.2, 0.005) var hanging_crown := 0.05:
	set(v):
		hanging_crown = v
		_rebuild()

@export_group("Olive tree")
@export var show_tree := true:
	set(v):
		show_tree = v
		_rebuild()
## On the floor against the -X wall, between the cabin door (z <= 1.03) and the fridge
## (doors at z = 3.745, leaving ~1.2 m to stand in front of it), across from the pecera.
@export var tree_position := Vector3(-2.45, 0.0, 1.95):
	set(v):
		tree_position = v
		_rebuild()
## Turn about Y; +90 degrees points the model's front (+Z) at +X, the pecera.
@export_range(-180.0, 180.0, 1.0) var tree_yaw_deg := 90.0:
	set(v):
		tree_yaw_deg = v
		_rebuild()
## Pot colour with the lo-fi look (without it the pot keeps its own colour).
@export var pot_color := Color("#3b3550"):
	set(v):
		pot_color = v
		_rebuild()

@export_group("Look")
## marcos (2026-12-04): "no quiero que tengan efecto lofi, ponelas así como están". Off: the
## plants wear their own BlenderKit materials (only made double-sided with a crisp leaf cut-out).
## On: the studio's painted foliage shader with the settings below.
@export var lofi_look := false:
	set(v):
		lofi_look = v
		_rebuild()
## Cabin tint over the plants' own colours, how saturated they stay, and their brightness.
@export var leaf_tint := Color(0.92, 0.94, 1.0):
	set(v):
		leaf_tint = v
		_rebuild()
@export_range(0.0, 1.5, 0.01) var leaf_saturation := 0.8:
	set(v):
		leaf_saturation = v
		_rebuild()
@export_range(0.0, 0.03, 0.0005) var sway := 0.004:
	set(v):
		sway = v
		_rebuild()


func _ready() -> void:
	_rebuild()


static func asset_path(key: String) -> String:
	return ASSET_DIR + key + ".glb"


static func assets_present() -> bool:
	for key in ALL_KEYS:
		if not ResourceLoader.exists(asset_path(key)):
			return false
	return true


## Every shelf piece: [key, transform, run name]. Leaf-wall pieces stand against the backing
## (leaning with it), then hydrangea / hanging ivy / climbing roses repeat in front of them.
func shelf_layout() -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026_12_04
	for run in runs():
		var axis: Vector3 = run["axis"]
		var into: Vector3 = run["into"]
		var front: Callable = run["front"]
		# Models face +Z; turn them so they face the room (-into).
		var face_yaw := atan2(-into.x, -into.z)
		var lean_axis := axis
		var u0: float = run["u0"]
		var u1: float = run["u1"]
		var length := u1 - u0

		# Two staggered layers of leaf wall: one against the backing, one a bit forward and
		# offset by half a step, so no backing shows between the pieces.
		var n_wall := maxi(2, int(ceil(length / wall_step)) + 1)
		for k in n_wall * 2 - 1:
			var layer := k % 2
			var i := k / 2
			var t := (float(i) + 0.5 * float(layer)) / float(n_wall - 1)
			# Pieces are ~0.45 m wide: keep their ends inside the run.
			var u := lerpf(u0 + 0.2, u1 - 0.2, t) + rng.randf_range(-0.02, 0.02)
			var pos: Vector3 = front.call(u) + into * (float(run["wall_d"]) - 0.015 - 0.07 * float(layer))
			# Leaning about its back edge drops the piece's front: lift it back onto the deck.
			pos.y += 0.1 * sin(float(run["lean"]))
			# Lean the leaves' top toward the room, with the backing.
			var b := Basis(lean_axis, -float(run["lean"]) * signf(into.z if absf(into.z) > 0.5 else 1.0))
			b = b * Basis(Vector3.UP, face_yaw + rng.randf_range(-0.12, 0.12))
			var sc := rng.randf_range(0.95, 1.05)
			# Uneven heights, all well under the canopy's grow light (marcos: touching it "seria
			# medio anti natural").
			b = b * Basis.from_scale(Vector3(sc, sc * rng.randf_range(wall_height.x, wall_height.y), 0.6))
			out.append([WALL_KEY, Transform3D(b, pos), run["name"]])

		var n_front := maxi(3, int(round(length / plant_step)) + 1)
		var prev := ""
		var last_seen := {}
		for i in n_front:
			# A loose, natural mix: never the same plant twice in a row, preferring the one
			# that has waited longest, with a random pick when two have.
			var key := _next_species(prev, last_seen, i, rng)
			last_seen[key] = i
			prev = key
			var u := lerpf(u0 + 0.24, u1 - 0.24, float(i) / float(n_front - 1)) + rng.randf_range(-0.03, 0.03)
			var s := rng.randf_range(0.92, 1.05)
			var pos: Vector3
			var yaw := face_yaw + rng.randf_range(-0.18, 0.18)
			if key == "hydrangea":
				# The bush is longer (its Z) than deep: lay its long side along the run.
				pos = front.call(u) + into * float(run["trough_d"])
				yaw = face_yaw + PI * 0.5 + rng.randf_range(-0.15, 0.15)
				s *= hydrangea_scale
			else:
				# Origin is the top-back of the drape: it grows out of the trough just behind
				# the lip and spills over the front edge.
				pos = front.call(u) + into * float(run["hang_d"]) + Vector3.UP * hanging_crown
				# Kitchen: tips stop above the pink bar; the L has room to spill further.
				# Some spill further than others.
				s *= float(run["hang_scale"]) * rng.randf_range(0.62, 1.0)
			out.append([key, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos), run["name"]])
	return out


static func _next_species(prev: String, last_seen: Dictionary, i: int, rng: RandomNumberGenerator) -> String:
	var options := SHELF_SPECIES.filter(func(k): return k != prev)
	options.sort_custom(func(a, b): return int(last_seen.get(a, -99)) < int(last_seen.get(b, -99)))
	# Usually the one waiting longest; now and then the other, so the rhythm isn't mechanical.
	if options.size() > 1 and rng.randf() < 0.3:
		return options[1]
	return options[0]


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if not assets_present():
		return

	if show_shelf_plants and style == "planter":
		_build_planter()
	elif show_shelf_plants:
		var shelf := Node3D.new()
		shelf.name = "ShelfPlants"
		add_child(shelf)
		var counts := {}
		for e in shelf_layout():
			var key: String = e[0]
			counts[key] = int(counts.get(key, 0)) + 1
			var inst := _instance(key)
			inst.name = "%s_%d" % [key, counts[key]]
			inst.transform = e[1]
			inst.set_meta(&"run", e[2])
			shelf.add_child(inst)

	if show_tree:
		var tree := _instance("olive_tree")
		tree.name = "OliveTree"
		tree.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(tree_yaw_deg)), tree_position)
		add_child(tree)


## Every planter piece: [key, transform, run name, tint]. Pothos mounds (two kinds) every
## ~0.22 m, one in four tinted burgundy as the reference's coleus accents; long ivy vines at the
## piece's ends and right at the corner, short enough in the kitchen to clear the counter view.
func planter_layout() -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026_12_05
	for run in runs():
		var rng_range: Vector2 = planter_kitchen if run["name"] == "Kitchen" else planter_l
		var into: Vector3 = run["into"]
		var front: Callable = run["front"]
		var face_yaw := atan2(-into.x, -into.z)
		var u0 := rng_range.x
		var u1 := rng_range.y
		# Two rows of mounds for fullness: a fuller back row, a lower front row offset by half
		# a step whose leaves spill over the board. Every top stays under the canopy light.
		var step := 0.18
		var n := maxi(2, int(round((u1 - u0 - 0.3) / step)) + 1)
		var k := 0
		var prev := ""
		for row in 2:
			var d: float = (0.15 if row == 0 else 0.05) if run["name"] == "Kitchen" else (0.27 if row == 0 else 0.13)
			var row_scale: float = 1.0 if row == 0 else 0.82
			for i in (n if row == 0 else n - 1):
				var t := (float(i) + (0.0 if row == 0 else 0.5)) / float(n - 1)
				var u := lerpf(u0 + 0.15, u1 - 0.15, t) + rng.randf_range(-0.03, 0.03)
				var key := "golden_pothos" if prev == "pothos_bush" and rng.randf() < 0.7 else "pothos_bush"
				prev = key
				k += 1
				var tint := Color.WHITE
				if key == "pothos_bush" and k % 4 == 2:
					tint = Color(0.95, 0.32, 0.42)  # burgundy accent, like the reference's coleus
				var pos: Vector3 = front.call(u) + into * (d + rng.randf_range(-0.02, 0.02)) + Vector3.UP * 0.02
				var yaw := face_yaw + rng.randf_range(-PI, PI)
				var sc := row_scale * rng.randf_range(0.88, 1.0)
				if key == "golden_pothos":
					sc *= 0.8  # it is a little taller than the mound pothos
				# Pothos spreads wide and low: widen the mounds rather than raise them.
				var b := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(sc * 1.25, sc, sc * 1.25))
				out.append([key, Transform3D(b, pos), run["name"], tint])
		# Long vines: both ends of the piece, plus the corner itself on the L.
		var vine_us := [u0 + 0.12, u1 - 0.1] if run["name"] == "Kitchen" else [u1 - 0.12, (u0 + u1) * 0.5]
		for u in vine_us:
			var pos: Vector3 = front.call(u) + into * 0.03 + Vector3.UP * 0.05
			var sc := rng.randf_range(0.8, 1.15)
			out.append(["trailing_vine", Transform3D(Basis(Vector3.UP, rng.randf_range(-PI, PI)).scaled(Vector3.ONE * sc), pos), run["name"], Color.WHITE])
	return out


func _build_planter() -> void:
	var shelf := Node3D.new()
	shelf.name = "ShelfPlants"
	add_child(shelf)
	var bed := Node3D.new()
	bed.name = "PlanterBed"
	add_child(bed)
	var soil_mat := StandardMaterial3D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.12, 0.08, 0.06))
	ramp.set_color(1, Color(0.22, 0.26, 0.12))  # moss patches
	tex.color_ramp = ramp
	soil_mat.albedo_texture = tex
	soil_mat.uv1_triplanar = true
	soil_mat.uv1_scale = Vector3(4, 4, 4)
	soil_mat.roughness = 1.0
	var board_mat := StandardMaterial3D.new()
	board_mat.albedo_color = planter_board_color
	board_mat.roughness = 0.8
	for run in runs():
		var r: Vector2 = planter_kitchen if run["name"] == "Kitchen" else planter_l
		var axis: Vector3 = run["axis"]
		var into: Vector3 = run["into"]
		var front: Callable = run["front"]
		var mid: Vector3 = front.call((r.x + r.y) * 0.5)
		var length := r.y - r.x
		var depth: float = float(run["wall_d"]) - 0.03
		# Soil bed on the deck, from just behind the board to the backing.
		var soil := MeshInstance3D.new()
		soil.name = "Soil%s" % run["name"]
		var sm := BoxMesh.new()
		sm.size = axis * length + into * depth + Vector3.UP * 0.035
		sm.size = sm.size.abs()
		soil.mesh = sm
		soil.material_override = soil_mat
		soil.position = mid + into * (0.02 + depth * 0.5) + Vector3.UP * 0.0175
		bed.add_child(soil)
		# Planter board along the front edge, hiding the plants' bases from below.
		var board := MeshInstance3D.new()
		board.name = "Board%s" % run["name"]
		var bm := BoxMesh.new()
		bm.size = (axis * length + into * 0.02 + Vector3.UP * 0.085).abs()
		board.mesh = bm
		board.material_override = board_mat
		board.position = mid + into * 0.01 + Vector3.UP * 0.0325
		bed.add_child(board)

	var counts := {}
	for e in planter_layout():
		var key: String = e[0]
		counts[key] = int(counts.get(key, 0)) + 1
		var inst := _instance(key)
		inst.name = "%s_%d" % [key, counts[key]]
		inst.transform = e[1]
		inst.set_meta(&"run", e[2])
		var tint: Color = e[3]
		if tint != Color.WHITE:
			_tint(inst, tint)
		shelf.add_child(inst)


func _tint(root: Node3D, tint: Color) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(s) as BaseMaterial3D
			if m != null:
				m = m.duplicate() as BaseMaterial3D
				m.albedo_color = m.albedo_color * tint
				mi.set_surface_override_material(s, m)


func _instance(key: String) -> Node3D:
	var scene := load(asset_path(key)) as PackedScene
	var root := scene.instantiate() as Node3D
	var hanging := key == "hanging_ivy" or key == "climbing_roses"
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var mat: Material = _material_for(src, key, hanging) if lofi_look else _original_material(src, key)
			mi.set_surface_override_material(s, mat)
		# The leaf wall sits in the shade of the canopy: its shadows add nothing but cost a lot.
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if key == WALL_KEY \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return root


var _mats: Dictionary = {}


## The model's own material, as BlenderKit made it: leaf cards cut out (alpha scissor, no
## sorting), both sides drawn; the olive's soil darkened to look like earth. The hydrangea's leaves get back the x2 brightness their source
## scene gave them, which glTF cannot carry.
func _original_material(src: Material, key: String) -> Material:
	var std := src as BaseMaterial3D
	if std == null:
		return src
	var cache_key := "orig/%s/%s" % [key, src.resource_name]
	if _mats.has(cache_key):
		return _mats[cache_key]
	var m := std.duplicate() as BaseMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.45
	if key == "hydrangea" and src.resource_name.to_lower().contains("leaf"):
		m.albedo_color = Color(1.6, 1.6, 1.6)
	if src.resource_name.to_lower().contains("soil"):
		# marcos: "algo que parezca tierra en la base": dark, damp potting soil.
		m.albedo_color = Color(0.36, 0.25, 0.18)
		m.roughness = 1.0
	_mats[cache_key] = m
	return m


func _material_for(src: Material, key: String, hanging: bool) -> ShaderMaterial:
	var cache_key := "%s/%s" % [key, src.resource_name if src != null else ""]
	if _mats.has(cache_key):
		var cached := _mats[cache_key] as ShaderMaterial
		_set_look(cached, key, hanging, src)
		return cached
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.resource_name = cache_key
	_set_look(m, key, hanging, src)
	_mats[cache_key] = m
	return m


func _set_look(m: ShaderMaterial, key: String, hanging: bool, src: Material) -> void:
	var std := src as BaseMaterial3D
	var tex: Texture2D = std.albedo_texture if std != null else null
	var col := std.albedo_color if std != null else Color.WHITE
	var name := src.resource_name.to_lower() if src != null else ""
	var is_pot := name.contains("stone") or name.contains("pot")
	var is_soil := name.contains("soil")
	if is_pot:
		col = pot_color
		tex = null
	m.set_shader_parameter(&"albedo_tex", tex if tex != null else _white())
	m.set_shader_parameter(&"albedo_color", col)
	m.set_shader_parameter(&"paint_tex", PAINT_TEX)
	m.set_shader_parameter(&"tint_color", Color.WHITE if (is_pot or is_soil) else leaf_tint)
	m.set_shader_parameter(&"saturation", 1.0 if (is_pot or is_soil) else leaf_saturation)
	# Hydrangea leaves were drawn with a x2 value boost in the source scene.
	m.set_shader_parameter(&"brightness", 1.6 if (key == "hydrangea" and name.contains("leaf")) else 1.0)
	m.set_shader_parameter(&"paint_strength", 0.55 if is_pot else 0.35)
	m.set_shader_parameter(&"contour_ink", 0.4 if is_pot else 0.26)
	m.set_shader_parameter(&"backlight_strength", 0.0 if (is_pot or is_soil) else 0.3)
	m.set_shader_parameter(&"sway_amount", 0.0 if (is_pot or is_soil) else sway)
	if hanging:
		# Origin at the top: the tips (furthest down) move most.
		m.set_shader_parameter(&"sway_base", 0.0)
		m.set_shader_parameter(&"sway_height", -0.45)
	elif key == "olive_tree":
		m.set_shader_parameter(&"sway_base", 0.5)
		m.set_shader_parameter(&"sway_height", 1.6)
	else:
		m.set_shader_parameter(&"sway_base", 0.0)
		m.set_shader_parameter(&"sway_height", 0.3)


static var _white_tex: ImageTexture


static func _white() -> Texture2D:
	if _white_tex == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex
