class_name StudioCamera
extends Camera3D
## A free camera for placing a shot (marcos, 2026-12-01: "poner la camara donde quiera").
## Hold the right mouse button to look, WASD to move, Q/E down/up, Shift faster, wheel zooms.
## Number keys 1-9 jump to the shots saved under `shots`; Ctrl + a number saves the current one.

@export var speed := 1.2
@export var look_rad_px := 0.0035
## Saved shots: position and rotation (degrees) for keys 1-9.
@export var shots: Array[Transform3D] = []

var _looking := false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_looking = mb.pressed
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _looking else Input.MOUSE_MODE_VISIBLE
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			fov = clampf(fov - 2.0, 15.0, 100.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			fov = clampf(fov + 2.0, 15.0, 100.0)
	elif event is InputEventMouseMotion and _looking:
		var mm := event as InputEventMouseMotion
		rotation.y -= mm.relative.x * look_rad_px
		rotation.x = clampf(rotation.x - mm.relative.y * look_rad_px, -1.45, 1.45)
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k >= KEY_1 and k <= KEY_9:
			var i := k - KEY_1
			if event.ctrl_pressed:
				while shots.size() <= i:
					shots.append(transform)
				shots[i] = transform
			elif i < shots.size():
				transform = shots[i]


func _process(delta: float) -> void:
	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): dir.z -= 1
	if Input.is_key_pressed(KEY_S): dir.z += 1
	if Input.is_key_pressed(KEY_A): dir.x -= 1
	if Input.is_key_pressed(KEY_D): dir.x += 1
	if Input.is_key_pressed(KEY_Q): dir.y -= 1
	if Input.is_key_pressed(KEY_E): dir.y += 1
	if dir == Vector3.ZERO:
		return
	var fast := 3.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0
	var move := global_basis * Vector3(dir.x, 0, dir.z)
	move.y += dir.y
	global_position += move.normalized() * speed * fast * delta
