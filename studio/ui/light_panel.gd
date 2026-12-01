extends CanvasLayer
## The lights' sliders while the studio runs. Tab shows or hides it (hide it before recording).

@export var rig_path: NodePath
## The lo-fi pass, for its own slider.
@export var look_path: NodePath

var _rig: LightRig
var _look: CanvasItem


func _ready() -> void:
	_rig = get_node(rig_path) as LightRig
	_look = get_node_or_null(look_path) as CanvasItem
	var box := PanelContainer.new()
	box.position = Vector2(16, 16)
	add_child(box)
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(300, 0)
	box.add_child(list)
	var title := Label.new()
	title.text = "Luces  (Tab oculta)"
	list.add_child(title)
	for g in LightRig.GROUPS:
		_slider(list, LightRig.GROUPS[g], _rig.level(g), 3.0,
			func(v: float): _rig.set_level(g, v))
	if _look:
		var mat := (_look as CanvasItem).material as ShaderMaterial
		_slider(list, "Look lofi", float(mat.get_shader_parameter(&"amount")), 1.0,
			func(v: float): mat.set_shader_parameter(&"amount", v))


func _slider(list: VBoxContainer, label: String, value: float, top: float, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	var name_l := Label.new()
	name_l.text = label
	name_l.custom_minimum_size = Vector2(130, 0)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = top
	s.step = 0.01
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var val := Label.new()
	val.text = "%.2f" % value
	val.custom_minimum_size = Vector2(40, 0)
	s.value_changed.connect(func(v: float):
		val.text = "%.2f" % v
		on_change.call(v))
	row.add_child(name_l)
	row.add_child(s)
	row.add_child(val)
	list.add_child(row)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		visible = not visible
