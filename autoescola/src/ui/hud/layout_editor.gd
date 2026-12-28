class_name LayoutEditor
extends CanvasLayer
## Editor dos controles de toque: arrasta, aumenta e diminui. Mostra os do veículo
## da sessão ou, no menu, os de um carro manual.

const STEP := 0.1

var _moto := false
var _ids: Array[StringName] = []
var _stage := Control.new()
var _at := &""
var _grab := Vector2.ZERO
var _finger := -1


static func open(host: Node) -> LayoutEditor:
	var e := LayoutEditor.new()
	e.layer = 50
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(e)
	return e


func _ready() -> void:
	if Game.session:
		_moto = Game.session.vehicle.is_moto()
		_ids = TouchDeck.wanted(Game.session.vehicle)
	else:
		_ids.assign([&"throttle", &"brake", &"clutch", &"gate", &"blinker_left", &"blinker_right", &"hazard", &"look_left", &"look_right", &"look_back",
			&"horn", &"handbrake", &"engine", &"lights", &"wipers"])
		if Settings.get_value("controls/steer_mode") == "wheel":
			_ids.append(&"wheel")
		elif Settings.get_value("controls/steer_mode") == "buttons":
			_ids.append_array([&"steer_left", &"steer_right"])
	var back := ColorRect.new()
	back.color = Color("5b6663")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.theme = PlateTheme.shared()
	add_child(back)
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.draw.connect(_paint)
	_stage.gui_input.connect(_on_touch)
	var frame := ScreenFrame.make(Vector2(8, 8))    # A mesma área do HUD.
	back.add_child(frame)
	frame.add_child(_stage)
	_at = _ids[0]
	var made := Ui.panel(SignBox.make(Ui.WHITE, Ui.BLACK, 14, 5, 3).margin(18), 10)
	made[0].set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	made[0].grow_horizontal = Control.GROW_DIRECTION_BOTH
	made[0].custom_minimum_size.x = 560
	frame.add_child(made[0])
	made[1].add_child(Ui.para("Arraste cada controle. O escolhido fica amarelo.", 22, Ui.BLACK, 700))
	var r := Ui.row(8)
	made[1].add_child(r)
	for o: Array in [["menos", "Diminuir", _grow.bind(-STEP)], ["mais", "Aumentar", _grow.bind(STEP)]]:
		var b := Ui.icon_button(o[0], o[1])
		b.pressed.connect(o[2])
		r.add_child(b)
	for o: Array in [["Padrão", "", _forget], ["Concluir", "go", queue_free]]:
		var b := Ui.button(o[0], o[1], Vector2(160, Ui.TOUCH))
		Ui.wide(b)
		b.pressed.connect(o[2])
		r.add_child(b)
	_stage.resized.connect(_stage.queue_redraw)


func _spot(id: StringName) -> Rect2:
	return TouchLayout.place(id, _moto, _stage.size)


func _paint() -> void:
	for id in _ids:
		var r := _spot(id)
		var on := id == _at
		_stage.draw_style_box(SignBox.make(Ui.YELLOW if on else Ui.NIGHT, Ui.BLACK if on else Ui.WHITE, 12, 4, 2.5), r)
		var text: String = NAMES.get(id, String(id))
		var f := Ui.font(700)
		var lines := text.split(" ")
		for i in lines.size():
			var w := f.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			_stage.draw_string(f, r.get_center() + Vector2(-w * 0.5, 7 + (i - (lines.size() - 1) * 0.5) * 20.0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Ui.BLACK if on else Ui.WHITE)


const NAMES := {&"wheel": "Volante", &"steer_left": "Virar esquerda", &"steer_right": "Virar direita", &"throttle": "Acelerador", &"brake": "Freio",
	&"front_brake": "Freio dianteiro", &"clutch": "Embreagem", &"gate": "Câmbio", &"selector": "Câmbio", &"gear_up": "Subir marcha", &"gear_down": "Descer marcha",
	&"blinker_left": "Seta esq.", &"blinker_right": "Seta dir.", &"hazard": "Pisca", &"look_left": "Olhar esq.", &"look_right": "Olhar dir.", &"look_back": "Olhar trás",
	&"horn": "Buzina", &"handbrake": "Freio mão", &"engine": "Motor", &"lights": "Farol", &"wipers": "Limpador", &"lean": "Corpo"}


func _on_touch(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and _finger < 0:
		for id in _ids:
			if _spot(id).has_point(event.position):
				_at = id
				_finger = event.index
				_grab = event.position - _spot(id).get_center()
		_stage.queue_redraw()
	elif event is InputEventScreenTouch and not event.pressed and event.index == _finger:
		_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		var own: Dictionary = TouchLayout.saved().get(String(_at), {})
		var by: Vector2 = event.position - _grab - _spot(_at).get_center()
		TouchLayout.change(_at, {"dx": float(own.get("dx", 0.0)) + by.x, "dy": float(own.get("dy", 0.0)) + by.y})
		_stage.queue_redraw()


func _grow(by: float) -> void:
	var own: Dictionary = TouchLayout.saved().get(String(_at), {})
	TouchLayout.change(_at, {"s": clampf(float(own.get("s", 1.0)) + by, 0.7, 1.6)})
	_stage.queue_redraw()


func _forget() -> void:
	TouchLayout.forget_places()
	_stage.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
