class_name CabinPanel
extends Control
## Preparação em primeira pessoa. A fileira mostra o que falta e só aponta a peça:
## quem conclui é o gesto na cabine. Com uma peça em foco, a barra de baixo traz o
## texto do gesto, os ajustes finos e "Pronto".

var session: Session
var pending := false               ## Há item por fazer com o veículo parado.
var _row := Ui.row(8)
var _bar: PanelContainer
var _hint := Ui.para("", 24, Ui.WHITE, 700)
var _tools := Ui.row(8)
var _listed: Array = []
var _held: Array = []              ## [[botão, ação], ...] que repetem enquanto apertados.
var _focused := ""


func setup(s: Session) -> void:
	session = s
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_row.anchor_right = 1.0
	_row.offset_top = 112
	_row.offset_bottom = 112 + Ui.TOUCH
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_row)
	var made := Ui.panel(SignBox.make(Ui.NIGHT, Ui.WHITE, 14, 5, 3).margin(18), 10)
	_bar = made[0]
	_bar.mouse_filter = MOUSE_FILTER_STOP
	_bar.anchor_left = 0.5
	_bar.anchor_right = 0.5
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.grow_horizontal = GROW_DIRECTION_BOTH
	_bar.grow_vertical = GROW_DIRECTION_BEGIN
	add_child(_bar)
	var top := Ui.row(16)
	made[1].add_child(top)
	_hint.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(_hint)
	var ok := Ui.button("Pronto", "go", Vector2(170, Ui.TOUCH))
	ok.pressed.connect(func() -> void: session.cabin.unfocus())
	top.add_child(ok)
	made[1].add_child(_tools)
	_bar.hide()


func update(delta: float) -> void:
	var cab := session.cabin
	var still := session.vehicle.speed_kmh < 1.0
	if cab.focused != _focused:
		_focused = cab.focused
		_show_tools()
	if not _focused.is_empty():
		_hint.text = cab.hint()
		# Andando, a barra sobe para não cobrir painel e pedais.
		_bar.offset_bottom = -10.0 if still else -250.0
		_bar.offset_top = _bar.offset_bottom
		_bar.custom_minimum_size.x = 1000.0 if still else 620.0
		for h: Array in _held:
			if (h[0] as Button).button_pressed:
				cab.act(h[1], delta)
	_list(still)


func _list(still: bool) -> void:
	var todo: Array = cab_items().filter(func(i: Dictionary) -> bool: return not i.done)
	pending = still and not todo.is_empty()
	_row.visible = pending and _focused.is_empty()
	var ids := todo.map(func(i: Dictionary) -> String: return i.id)
	if ids == _listed:
		return
	_listed = ids
	Ui.clear(_row)
	for i: Dictionary in todo:
		var b := Ui.button(i.label, "warn", Vector2(150, Ui.TOUCH), true)
		b.add_theme_font_size_override(&"font_size", 20)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(_touch_item.bind(String(i.id)))
		_row.add_child(b)


## Itens da cabine e, no ônibus parado, as portas dos passageiros (um comando de painel).
func cab_items() -> Array:
	var out: Array = session.cabin.items()
	if session.vehicle.kind == &"bus":
		out = out.filter(func(i: Dictionary) -> bool: return i.id != "porta")
		for p in session.driver.prep_list():
			if p.id == &"portas":
				out.append({"id": "portas", "label": p.label, "done": false, "hint": ""})
	return out


func _touch_item(id: String) -> void:
	if id == "portas":
		session.driver.do_prep(&"portas")
		_listed = []
	else:
		session.cabin.focus(id)


func _show_tools() -> void:
	_bar.visible = not _focused.is_empty()
	_held.clear()
	Ui.clear(_tools)
	var list := session.cabin.actions()
	_tools.visible = not list.is_empty()
	for a: Dictionary in list:
		var b := Ui.button(a.label, "", Vector2(0, Ui.TOUCH), true)
		b.add_theme_font_size_override(&"font_size", 20)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Ui.wide(b)
		if a.get("hold", false):
			_held.append([b, a.id])
		else:
			b.pressed.connect(func() -> void: session.cabin.act(a.id, 1.0))
		_tools.add_child(b)
	if Controls.using_gamepad and _bar.visible:
		_bar.find_next_valid_focus().grab_focus()
