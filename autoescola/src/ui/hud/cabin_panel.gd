class_name CabinPanel
extends Control
## Preparação em primeira pessoa. A fileira mostra o que falta e só aponta a peça:
## quem conclui é o gesto na cabine. Com uma peça em foco, a barra de baixo traz o
## texto do gesto, os ajustes finos e "Pronto". Quem joga sem tocar na tela abre a
## mesma barra com a ação `cabin` e percorre peças e botões pelo foco (CabinKeys).

var session: Session
var pending := false               ## Há item por fazer com o veículo parado.
var _row := Ui.row(2)
var _bar: PanelContainer
var _hint := Ui.para("", 24, Ui.WHITE, 700)
var _tools := Ui.row(8)
var _listed: Array = []
var _live := {}                    ## Ação do botão apertado agora e o próprio botão.
var _focused := ""
var _keys := false                 ## Barra montada para teclado ou controle.
var _labels: Array = []
var _was_done := false
var _ok: Button
var _tip := Ui.label("", 20, Ui.WHITE)
var _typed := false                ## A última mão estava no teclado.
var _due := 0.0                    ## A lista de preparação é refeita 10 vezes por segundo.


func setup(s: Session) -> void:
	session = s
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_row.anchor_right = 1.0
	_row.offset_top = 92
	_row.offset_bottom = 92 + Ui.TOUCH
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_row)
	_tip.set_anchors_preset(PRESET_CENTER_TOP)
	_tip.grow_horizontal = GROW_DIRECTION_BOTH
	_tip.offset_top = 92 + Ui.TOUCH
	add_child(_tip)
	var made := Ui.panel(SignBox.make(Color(Ui.NIGHT, 0.72), Ui.WHITE, 14, 5, 2.5).margin(16), 10)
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
	_ok = Ui.button("Pronto", "go", Vector2(170, Ui.TOUCH))
	_ok.pressed.connect(func() -> void: session.cabin.unfocus())
	top.add_child(_ok)
	made[1].add_child(_tools)
	_bar.hide()


func update(delta: float) -> void:
	var cab := session.cabin
	var still := session.vehicle.speed_kmh < 1.0
	if not _live.is_empty():
		if is_instance_valid(_live.button) and (_live.button as Button).button_pressed:
			CabinKeys.keep(cab, _live.do, delta)
		else:
			_let_go()
	if cab.by_keys and session.vehicle.speed_kmh > Cabin.BUSY_SPEED:
		cab.unfocus()
	if cab.focused != _focused or cab.by_keys != _keys or _keys and _names() != _labels:
		_show_tools()
	if not _focused.is_empty():
		_hint.text = CabinKeys.hint(cab) if _keys else cab.hint()
		# Andando, a barra sobe para não cobrir painel e pedais.
		_bar.offset_bottom = -10.0 if still else -250.0
		_bar.offset_top = _bar.offset_bottom
		_bar.custom_minimum_size.x = 1000.0 if still else 620.0
	_due -= delta
	if _due <= 0.0:
		_due = 0.1
		_list(still)


func _list(still: bool) -> void:
	var items := cab_items()
	pending = still and items.any(func(i: Dictionary) -> bool: return not i.done)
	_row.visible = pending and _focused.is_empty()
	_tip.visible = _row.visible and (_typed or Controls.using_gamepad)
	if _tip.visible:
		_tip.text = "%s: arrumar sem tocar na tela" % Controls.name_of("cabin", Controls.using_gamepad)
	var now := items.map(func(i: Dictionary) -> Array: return [i.id, i.done])
	if now == _listed:
		return
	_listed = now
	Ui.clear(_row)
	for i: Dictionary in items:
		var c := PrepChip.make(i.label, i.done)
		c.focus_mode = FOCUS_NONE       # Sem toque, o caminho é a ação `cabin`.
		c.pressed.connect(_touch_item.bind(String(i.id)))
		_row.add_child(c)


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


func _actions() -> Array[Dictionary]:
	return CabinKeys.actions(session.cabin) if session.cabin.by_keys else session.cabin.actions()


func _names() -> Array:
	return _actions().map(func(a: Dictionary) -> String: return a.label + ("*" if a.get("on", false) else ""))


func _show_tools() -> void:
	var cab := session.cabin
	_let_go()
	var same := cab.focused == _focused and _keys and cab.by_keys
	var here := _spot()
	var on_next := here > 0 and here == _tools.get_child_count() - 1
	var finished := same and not _was_done and cab.is_done(cab.focused)
	_focused = cab.focused
	_keys = cab.by_keys
	_was_done = not _focused.is_empty() and cab.is_done(_focused)
	_labels = _names()
	_bar.visible = not _focused.is_empty()
	Ui.clear(_tools)
	var list := _actions()
	_tools.visible = _keys or not list.is_empty()
	if _keys:
		_step_button("Peça anterior", -1)
	for a in list:
		var b := Ui.button(a.label, "go" if a.get("on", false) else "", Vector2(0, Ui.TOUCH), true)
		b.add_theme_font_size_override(&"font_size", 20)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Ui.wide(b)
		if a.get("hold", false):
			b.button_down.connect(_press_down.bind(b, a))
		else:
			b.pressed.connect(func() -> void: CabinKeys.press(session.cabin, a))
		_tools.add_child(b)
	if not _keys:
		return
	_step_button("Próxima peça", 1)
	var ring := _ring()
	for i in ring.size():
		var b := ring[i]
		b.focus_neighbor_left = ring[i - 1].get_path()
		b.focus_neighbor_right = ring[(i + 1) % ring.size()].get_path()
		b.focus_previous = b.focus_neighbor_left
		b.focus_next = b.focus_neighbor_right
		b.focus_neighbor_top = b.get_path()     # Sem saída para cima: a tecla ligaria o farol.
		b.focus_neighbor_bottom = b.get_path()
	# Feito o gesto, o foco já espera na próxima peça.
	var at := 1
	if finished or on_next:
		at = ring.size() - 2
	elif here >= 0:
		at = mini(here, ring.size() - 2)
	ring[at].grab_focus()


func _step_button(label: String, by: int) -> void:
	var b := Ui.button(label, "info", Vector2(150, Ui.TOUCH), true)
	b.add_theme_font_size_override(&"font_size", 20)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(func() -> void: session.cabin.focus(CabinKeys.next(session.cabin, _focused, by)))
	_tools.add_child(b)


## Botões na ordem do foco: anterior, ações, próxima, Pronto.
func _ring() -> Array[Button]:
	var out: Array[Button] = []
	out.assign(_tools.get_children())
	out.append(_ok)
	return out


func _spot() -> int:
	return _ring().find(get_viewport().gui_get_focus_owner()) if _keys else -1


func _press_down(b: Button, a: Dictionary) -> void:
	_let_go()
	_live = {"button": b, "do": a}
	CabinKeys.press(session.cabin, a)


func _let_go() -> void:
	if not _live.is_empty():
		CabinKeys.drop(session.cabin, _live.do)
		_live = {}


# --- Teclado e controle ---------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventScreenTouch:
		_typed = event is InputEventKey
	if get_tree().paused or session.driver.pilot or session.driver.controls_locked:
		return
	var cab := session.cabin
	var toggled := event.is_action_pressed("cabin")
	if cab.by_keys and (toggled or event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		cab.unfocus()
	elif toggled and session.vehicle.speed_kmh > 1.0:
		Events.toast.emit("Pare o veículo para mexer nisso.")
	elif toggled:
		cab.focus(CabinKeys.first(cab))
		cab.by_keys = true
	else:
		return
	get_viewport().set_input_as_handled()
