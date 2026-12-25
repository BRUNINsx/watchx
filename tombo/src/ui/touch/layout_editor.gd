class_name LayoutEditor
extends Control
## Editor dos controles: arraste para mover, toque para escolher, ajuste tamanho
## e transparência na barra. Grava na hora em `controls/layout`.

signal closed()

static var current: LayoutEditor

const GROUPS := [["actor", "A pé", "personagem"], ["car", "Veículo", "carro"]]

var selected := ""
var group := "actor"

var _area: Control
var _items: Dictionary = {}
var _finger := -1
var _grab := Vector2.ZERO
var _size: TouchSlider
var _alpha: TouchSlider
var _name: Label
var _one: Button
var _loading := false
var _below: Array[Control] = []
var _bar: PanelContainer


static func open(host: Control) -> LayoutEditor:
	var e := LayoutEditor.new()
	for c: Node in host.get_children():
		if c is Control:
			e._below.append(c)
			(c as Control).focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	host.add_child(e)
	return e


func _ready() -> void:
	current = self
	theme = UiKit.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(UiKit.PANEL, 0.97)
	back.set_anchors_preset(PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	var safe := SafeArea.new(Vector2.ZERO)
	add_child(safe)
	_area = Control.new()
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(_area)
	_area.resized.connect(_arrange)
	_build_bar(safe)
	_fill()


func _build_bar(safe: Control) -> void:
	_bar = PanelContainer.new()
	_bar.add_theme_stylebox_override("panel", UiKit.panel_box(UiKit.INK, 1.0, 14))
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	safe.add_child(_bar)
	var col := UiKit.box(true, 6)
	_bar.add_child(col)
	var top := UiKit.box(false, 10)
	col.add_child(top)
	var tabs := Segmented.make(GROUPS, group, 150)
	tabs.selected.connect(func(g: String) -> void:
		group = g
		_fill())
	top.add_child(tabs)
	top.add_child(UiKit.spacer())
	var all := UiKit.button("Restaurar tudo", "", Vector2(180, 64))
	all.pressed.connect(func() -> void:
		Settings.set_value("controls/layout", {})
		_arrange()
		_select(selected))
	top.add_child(all)
	var done := UiKit.button("Pronto", "primary", Vector2(140, 64))
	done.pressed.connect(close)
	top.add_child(done)
	done.set_meta("done", true)
	var low := UiKit.box(false, 14)
	col.add_child(low)
	_name = UiKit.label("", 24, UiKit.YELLOW, true)
	_name.custom_minimum_size.x = 172
	_name.clip_text = true
	_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	low.add_child(_name)
	low.add_child(UiKit.label("Tamanho", UiKit.T_NOTE, UiKit.MUTED))
	_size = TouchSlider.make(0.6, 1.8, 0.05, 1.0)
	_size.custom_minimum_size.x = 230
	_size.accessibility_name = "Tamanho"
	_size.value_changed.connect(func(v: float) -> void: _store({"s": v}))
	low.add_child(_size)
	low.add_child(UiKit.label("Visível", UiKit.T_NOTE, UiKit.MUTED))
	_alpha = TouchSlider.make(0.2, 1.3, 0.05, 1.0)
	_alpha.custom_minimum_size.x = 230
	_alpha.accessibility_name = "Visibilidade"
	_alpha.value_changed.connect(func(v: float) -> void: _store({"o": v}))
	low.add_child(_alpha)
	_one = UiKit.icon_button("reiniciar", "Restaurar este botão")
	_one.pressed.connect(func() -> void:
		TouchLayout.set_tweak(selected, {})
		_arrange()
		_select(selected))
	low.add_child(_one)


func _fill() -> void:
	for id: String in _items:
		(_items[id] as Control).queue_free()
	_items.clear()
	selected = ""
	var steer := String(Settings.get_value("controls/steer_mode"))
	for id: String in TouchLayout.names(group):
		if (id == "steer_stick" and steer != "stick") or (id in ["steer_left", "steer_right"] and steer != "buttons"):
			continue
		var c: TouchControl
		if TouchLayout.DEFS[id][7] == "stick":
			c = TouchStick.make(id, id == "steer_stick")
		else:
			c = TouchButton.make(id)
			(c as TouchButton).text = "Interagir"
		c.editing = true
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_area.add_child(c)
		_items[id] = c
	_arrange()
	_select(_items.keys()[0])


func _arrange() -> void:
	for id: String in _items:
		(_items[id] as TouchControl).place(_area.size)
	queue_redraw()


func _select(id: String) -> void:
	selected = id
	_loading = true
	_name.text = TouchLayout.DEFS[id][6]
	_size.value = float(TouchLayout.tweak(id).get("s", 1.0))
	_alpha.value = float(TouchLayout.tweak(id).get("o", 1.0))
	_loading = false
	_mark()


func _mark() -> void:
	for id: String in _items:
		var c: TouchControl = _items[id]
		var frame := c.get_node_or_null("Frame") as Panel
		if frame == null:
			frame = Panel.new()
			frame.name = "Frame"
			frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			frame.add_theme_stylebox_override("panel", UiKit.focus_ring(7))
			c.add_child(frame)
		frame.visible = id == selected


func _store(change: Dictionary) -> void:
	if _loading or selected.is_empty():
		return
	var t := TouchLayout.tweak(selected).duplicate()
	t.merge(change, true)
	TouchLayout.set_tweak(selected, t)
	_arrange()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0:
			var id := _hit(event.position)
			if not id.is_empty():
				_finger = event.index
				_grab = _local(event.position) - _center_of(id)
				_select(id)
		elif not event.pressed and event.index == _finger:
			_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		_move_to(_local(event.position) - _grab)


func _local(p: Vector2) -> Vector2:
	return p - (_area.global_position - global_position)


func _center_of(id: String) -> Vector2:
	return TouchLayout.rect(id, _area.size).get_center()


func _hit(p: Vector2) -> String:
	var best := ""
	var best_d := INF
	for id: String in _items:
		var r := TouchLayout.rect(id, _area.size)
		var d := r.get_center().distance_to(_local(p))
		if r.grow(10).has_point(_local(p)) and d < best_d:
			best = id
			best_d = d
	return best


func _move_to(center: Vector2) -> void:
	var half := TouchLayout.rect(selected, _area.size).size * 0.5
	var at := center.clamp(half, _area.size - half)
	var d: Array = TouchLayout.DEFS[selected]
	var home: Vector2 = (d[1] as Vector2) * _area.size + (d[2] as Vector2) * float(Settings.get_value("controls/scale"))
	_store({"dx": roundf(at.x - home.x), "dy": roundf(at.y - home.y)})


func close() -> void:
	for c: Control in _below:
		if is_instance_valid(c):
			c.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if current == self:
		current = null
	closed.emit()
	queue_free()


func _exit_tree() -> void:
	if current == self:
		current = null


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
