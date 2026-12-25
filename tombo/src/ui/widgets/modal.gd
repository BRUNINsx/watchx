class_name Modal
extends Control
## Caixa de diálogo: confirmação ou pedido de texto. Prende o foco enquanto está
## aberta. Uso: `if await Modal.ask(self, "Apagar?", "...", "Apagar", true).closed: ...`

## true/false na confirmação; String (ou "" se cancelou) no pedido de texto.
signal closed(result: Variant)

## O diálogo aberto, para o botão voltar fechá-lo primeiro.
static var current: Modal

var _edit: LineEdit
var _cancel_value: Variant = false
var _previous_focus: Control
var _below: Array[Control] = []
var _done := false


static func ask(host: Control, title: String, text: String, ok_text: String, danger := false) -> Modal:
	var m := Modal.new()
	m._build(title, text, ok_text, danger)
	m._open(host)
	return m


static func prompt(host: Control, title: String, initial: String, ok_text: String) -> Modal:
	var m := Modal.new()
	m._cancel_value = ""
	m._edit = LineEdit.new()
	m._edit.text = initial
	m._edit.max_length = 32
	m._edit.custom_minimum_size = Vector2(0, 68)
	m._edit.select_all_on_focus = true
	m._edit.text_submitted.connect(func(_t: String) -> void: m._accept())
	m._build(title, "", ok_text, false)
	m._open(host)
	return m


func cancel() -> void:
	_close(_cancel_value)


func _build(title: String, text: String, ok_text: String, danger: bool) -> void:
	theme = UiKit.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(UiKit.INK, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	# O teclado do celular cobre a metade de baixo: o pedido de texto sobe.
	if _edit:
		center.anchor_bottom = 0.55
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 560
	var frame := UiKit.panel_box(UiKit.PANEL, 1.0, 0)
	panel.add_theme_stylebox_override("panel", frame)
	center.add_child(panel)
	var outer := UiKit.box(true, 0)
	panel.add_child(outer)
	if danger:
		outer.add_child(HazardTape.new(14))
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	outer.add_child(margin)
	var col := UiKit.box(true, 14)
	margin.add_child(col)
	col.add_child(UiKit.label(title, UiKit.T_HEAD, UiKit.PAPER, true))
	if not text.is_empty():
		col.add_child(UiKit.paragraph(text, UiKit.T_BODY, UiKit.PAPER))
	if _edit:
		col.add_child(_edit)
	var row := UiKit.box(false, 12)
	col.add_child(row)
	var no := UiKit.button("Cancelar", "", Vector2(200, 68))
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no.pressed.connect(cancel)
	row.add_child(no)
	var yes := UiKit.button(ok_text, "danger" if danger else "primary", Vector2(200, 68))
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes.pressed.connect(_accept)
	row.add_child(yes)
	# Em perigo o foco começa no caminho seguro.
	(no if danger else yes).set_meta("first", true)


func _open(host: Control) -> void:
	_previous_focus = host.get_viewport().gui_get_focus_owner()
	for c: Node in host.get_children():
		if c is Control and (c as Control).focus_behavior_recursive != Control.FOCUS_BEHAVIOR_DISABLED:
			_below.append(c)
			(c as Control).focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	host.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	current = self
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)
	if _edit:
		_edit.edit()
	else:
		for b: Node in find_children("*", "Button", true, false):
			if b.has_meta("first"):
				(b as Button).grab_focus()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel()


func _accept() -> void:
	if _edit:
		var t := _edit.text.strip_edges()
		if t.is_empty():
			return
		_close(t)
	else:
		_close(true)


func _close(result: Variant) -> void:
	if _done:
		return
	_done = true
	if current == self:
		current = null
	for c: Control in _below:
		if is_instance_valid(c):
			c.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if is_instance_valid(_previous_focus) and _previous_focus.is_inside_tree():
		_previous_focus.grab_focus()
	closed.emit(result)
	queue_free()


func _exit_tree() -> void:
	if current == self:
		current = null
