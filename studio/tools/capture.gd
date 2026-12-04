extends SceneTree
## Renders preview pictures of the studio from a few shots, for reviews:
##   godot --path studio --script res://tools/capture.gd -- <out_dir> [width] [height]
## The lights' panel is hidden; each shot waits for the light to settle.

const SHOTS := {
	"front": [Vector3(0, 1.55, 2.8), Vector3(-4.5, 0, 0), 68.0],
	"front-wide": [Vector3(2.0, 1.7, 3.0), Vector3(-6, 22, 0), 80.0],
	"back": [Vector3(0.3, 1.55, -2.4), Vector3(-2, 180, 0), 72.0],
	"left": [Vector3(1.8, 1.5, -0.6), Vector3(-6, 110, 0), 75.0],
	"frame-detail": [Vector3(-1.2, 2.3, -2.4), Vector3(20.6, 38.7, 0), 55.0],
	"ceiling": [Vector3(0, 1.3, 0.2), Vector3(35, 0, 0), 80.0],
	"floor": [Vector3(1.2, 1.5, -2.4), Vector3(-50, 35, 0), 60.0],
	"door": [Vector3(-0.35, 1.25, 0.60), Vector3(-2, 90, 0), 54.0],
	"corner-detail": [Vector3(-0.3, 2.05, -0.5), Vector3(24, 38, 0), 52.0],
	"desk-monitors": [Vector3(2.00, 1.35, -2.85), Vector3(-14, 40, 0), 62.0],
	"monitors-front": [Vector3(1.06, 1.12, -2.68), Vector3(-2.5, 0, 0), 56.0],
	"monitors-close": [Vector3(1.23, 0.94, -3.35), Vector3(-7.5, 11.0, 0), 48.0],
	"kitchen-wide": [Vector3(0.15, 1.52, -0.30), Vector3(-4.0, 180.0, 0.0), 74.0],
	"kitchen-bar": [Vector3(0.25, 1.30, 2.25), Vector3(-11.0, -148.0, 0.0), 62.0],
	"kitchen-detail": [Vector3(-0.35, 1.50, 2.05), Vector3(-20.0, 145.0, 0.0), 62.0],
	"kitchen-pecera": [Vector3(1.90, 0.94, 2.55), Vector3(-7.0, -152.0, 0.0), 58.0],
	"kitchen-fridge": [Vector3(-0.70, 1.55, 1.45), Vector3(-4.0, 142.0, 0.0), 64.0],
	"stool-detail": [Vector3(1.85, 1.12, 1.45), Vector3(-14.0, 152.0, 0.0), 56.0],
	"hydro-wide": [Vector3(-0.35, 1.52, 0.85), Vector3(-5.0, -118.0, 0.0), 66.0],
	"hydro-front": [Vector3(0.30, 1.45, 1.35), Vector3(-1.5, -111.2, 0.0), 64.0],
	"hydro-tank": [Vector3(1.15, 1.02, 2.65), Vector3(-8.0, -94.0, 0.0), 56.0],
	"hydro-plants": [Vector3(1.65, 1.85, 2.40), Vector3(-4.0, -90.0, 0.0), 48.0],
	"mate-close": [Vector3(1.06, 1.24, 3.44), Vector3(-6.0, -170.0, 0.0), 42.0],
	"mate-detail": [Vector3(0.88, 1.38, 3.55), Vector3(-21.5, -150.5, 0.0), 40.0],
	"mate-led": [Vector3(0.76, 1.25, 3.92), Vector3(-5.8, -105.6, 0.0), 42.0],
	"plants-shelf": [Vector3(0.0, 1.65, 0.6), Vector3(13.0, 180.0, 0.0), 72.0],
	"plants-shelf-detail": [Vector3(-1.0, 2.25, 2.35), Vector3(10.0, 180.0, 0.0), 52.0],
	"olive-tree": [Vector3(1.4, 1.45, 2.3), Vector3(-3.0, 93.0, 0.0), 66.0],
	"plants-below": [Vector3(0.6, 1.45, 2.55), Vector3(42.0, 160.0, 0.0), 70.0],
	"planter-below": [Vector3(1.3, 1.45, 2.55), Vector3(42.0, -128.0, 0.0), 66.0],
	"planter-front": [Vector3(1.2, 1.75, 1.2), Vector3(14.0, -140.0, 0.0), 60.0],
	"plants-below-l": [Vector3(1.6, 1.45, 2.4), Vector3(40.0, -70.0, 0.0), 70.0],
}


var _only := PackedStringArray()
var _flags := PackedStringArray()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "res://renders"
	var w := int(args[1]) if args.size() > 1 else 1920
	var h := int(args[2]) if args.size() > 2 else 1080
	# Optional: only these shots (comma separated), and "noglow"/"noglass"/"nolofi" for debugging.
	_only = args[3].split(",") if args.size() > 3 and args[3] != "all" else PackedStringArray()
	_flags = args[4].split(",") if args.size() > 4 else PackedStringArray()
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(w, h)
	var studio: Node = load("res://main.tscn").instantiate()
	root.add_child(studio)
	await process_frame
	(studio.get_node("Panel") as CanvasLayer).visible = false
	var cam := studio.get_node("Camera") as Camera3D
	var env := (studio.get_node("WorldEnvironment") as WorldEnvironment).environment
	if "noglow" in _flags: env.glow_enabled = false
	if "nogi" in _flags: env.sdfgi_enabled = false
	if "nolofi" in _flags: (studio.get_node("Look") as CanvasLayer).visible = false
	if "noglass" in _flags: studio.get_node("Room/Glass").visible = false
	_run(cam, out)


func _run(cam: Camera3D, out: String) -> void:
	for shot in SHOTS:
		if not _only.is_empty() and not shot in _only:
			continue
		var s: Array = SHOTS[shot]
		cam.position = s[0]
		cam.rotation_degrees = s[1]
		cam.fov = s[2]
		for i in (90 if not "fast" in _flags else 12):
			await process_frame
		var img := root.get_texture().get_image()
		img.save_png(out.path_join("%s.png" % shot))
		print("saved ", shot)
	quit()
