class_name ResultScreen
extends Control
## Laudo do ensaio: carimbo, estrelas, pontos e dinheiro contando, objetivos e o
## que fazer agora.

const MEDALS := {"bronze": "Medalha de bronze", "prata": "Medalha de prata", "ouro": "Medalha de ouro"}

var _data: Dictionary = {}
var _content: Control
var _first: Button


func _init() -> void:
	visible = false
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _ready() -> void:
	theme = UiKit.theme()
	Events.level_finished.connect(show_result)


func show_result(data: Dictionary) -> void:
	_data = data
	if _content:
		_content.queue_free()
	_content = Control.new()
	_content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	var dim := ColorRect.new()
	dim.color = Color(UiKit.INK, 0.66)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	_content.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_content.add_child(center)
	var sheet := PanelContainer.new()
	sheet.custom_minimum_size = Vector2(980, 0)
	var paper := UiKit.panel_box(UiKit.PAPER, 1.0, 32)
	paper.set_corner_radius_all(3)
	paper.content_margin_top = 24
	paper.content_margin_bottom = 26
	sheet.add_theme_stylebox_override("panel", paper)
	center.add_child(sheet)
	var col := UiKit.box(true, 14)
	sheet.add_child(col)
	var stars := _heading(col)
	var row := UiKit.box(false, 44)
	col.add_child(row)
	var numbers := _numbers(row)
	_objectives(row)
	_buttons(col)
	visible = true
	Sfx.ui("ui_win" if data.get("won", false) else "ui_lose")
	_animate(sheet, stars, numbers)


func _heading(col: Control) -> StarRow:
	var won: bool = _data.get("won", false)
	var row := UiKit.box(false, 20)
	col.add_child(row)
	var words := UiKit.box(true, 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	words.add_child(UiKit.label(Catalog.get_def("levels", _data.get("level", "")).get("name", ""), 28, UiKit.GRAPHITE, true))
	words.add_child(UiKit.label("Ensaio aprovado" if won else "Ensaio reprovado", 60, UiKit.INK if won else Color("c22a1c"), true))
	var stars := StarRow.new(92, 0, true, 8)
	row.add_child(stars)
	return stars


func _numbers(row: Control) -> Array[CountLabel]:
	var col := UiKit.box(true, 2)
	col.custom_minimum_size.x = 370
	row.add_child(col)
	var score := _figure(col, "Pontos", func(v: int) -> String: return UiKit.number(v))
	var note := "Recorde novo!" if _data.get("new_best", false) else "Recorde: %s" % UiKit.number(int(_data.get("best", 0)))
	var n := UiKit.label(note, UiKit.T_BODY, UiKit.INK if _data.get("new_best", false) else UiKit.GRAPHITE)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(n)
	var money := _figure(col, "Dinheiro", func(v: int) -> String: return "T$ " + UiKit.number(v))
	for line: Dictionary in _data.get("money_lines", []):
		var r := UiKit.box(false, 8)
		col.add_child(r)
		var l := UiKit.label(line.get("label", ""), UiKit.T_NOTE, UiKit.GRAPHITE)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		r.add_child(UiKit.label(UiKit.number(int(line.get("amount", 0))), UiKit.T_NOTE, UiKit.INK))
	var medal := String(_data.get("medal", ""))
	if MEDALS.has(medal):
		col.add_child(UiKit.label(MEDALS[medal], 24, UiKit.INK, true))
	return [score, money]


func _figure(col: Control, text: String, format: Callable) -> CountLabel:
	var r := UiKit.box(false, 10)
	col.add_child(r)
	var l := UiKit.label(text, 24, UiKit.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(l)
	var c := CountLabel.make(48, UiKit.INK, format)
	r.add_child(c)
	return c


func _objectives(row: Control) -> void:
	var col := UiKit.box(true, 8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	for o: Dictionary in _data.get("objectives", []):
		var done: bool = o.get("done", false)
		var r := UiKit.box(false, 10)
		col.add_child(r)
		r.add_child(UiKit.icon("ok" if done else "fechar", 26, Color("1d7a3c") if done else Color("c22a1c")))
		var text := String(o.get("label", ""))
		if o.get("secret", false):
			text += " (secreto)"
		elif o.get("optional", false):
			text += " (extra)"
		r.add_child(UiKit.paragraph(text, 22, UiKit.INK if done else UiKit.GRAPHITE))


func _buttons(col: Control) -> void:
	var row := UiKit.box(false, 12)
	col.add_child(row)
	var menu := UiKit.button("Menu", "paper", Vector2(170, 76))
	menu.pressed.connect(func() -> void: Game.goto_menu("career"))
	row.add_child(menu)
	row.add_child(UiKit.spacer())
	var next := String(_data.get("next_level", ""))
	var can_next := not next.is_empty() and Profile.owns("levels", next)
	var again := UiKit.button("Repetir", "paper" if can_next else "primary", Vector2(210, 76))
	UiKit.with_icon(again, "reiniciar", 32)
	again.pressed.connect(func() -> void:
		visible = false
		Game.restart())
	row.add_child(again)
	_first = again
	if can_next:
		_first = UiKit.button("Próximo ensaio", "primary", Vector2(280, 76))
		_first.pressed.connect(func() -> void: Game.start_level(next))
		row.add_child(_first)
	elif not next.is_empty():
		# Ainda não comprado: leva à carreira, onde a compra acontece.
		var price := int(Catalog.get_def("levels", next).get("price", 0))
		var go := UiKit.button("Próximo ensaio: %s" % UiKit.money(price), "paper", Vector2(300, 76))
		go.pressed.connect(func() -> void: Game.goto_menu("career"))
		row.add_child(go)


func _animate(sheet: Control, stars: StarRow, numbers: Array[CountLabel]) -> void:
	sheet.modulate.a = 0.0
	sheet.offset_transform_enabled = true
	sheet.offset_transform_position = Vector2(0, 70)
	var t := sheet.create_tween()
	t.tween_property(sheet, "modulate:a", 1.0, 0.16)
	t.parallel().tween_property(sheet, "offset_transform_position", Vector2.ZERO, 0.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		stars.reveal(int(_data.get("stars", 0)))
		numbers[0].count_to(float(_data.get("score", 0)), 0.9)
		numbers[1].count_to(float(_data.get("money", 0)), 1.3)
		if int(_data.get("money", 0)) > 0:
			Sfx.ui("ui_money")
		UiKit.focus(_first))


func _notification(what: int) -> void:
	# No resultado o voltar leva à carreira em vez de pausar por cima.
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree() and _content:
		_content.queue_free()
		_content = null
