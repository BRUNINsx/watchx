extends MenuScreen
## Tela inicial: a marca e uma placa de destinos, como na estrada. À direita de
## cada destino vai o número que importa ali, no lugar dos quilômetros.

const WIDTH := 452.0

var _first: Button


func view() -> StringName:
	return &"home"


func first_focus() -> Control:
	return _first


func build() -> void:
	var col := UiKit.box(true, 12)
	col.anchor_bottom = 1.0
	col.offset_right = WIDTH
	# A marca sobe para a linha do cabeçalho, que na tela inicial fica livre.
	col.offset_top = -86.0
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	stage().set_free(WIDTH + 30.0, 0.0)
	_brand(col)
	col.add_child(UiKit.spacer(true))
	_play(col)
	_sign(col)


func _brand(col: Control) -> void:
	var row := UiKit.box(false, 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	var mark := TargetMark.new(76)
	row.add_child(mark)
	var words := UiKit.label("TOMBO", 92, UiKit.PAPER, true)
	words.add_theme_color_override("font_shadow_color", Color(UiKit.INK, 0.7))
	words.add_theme_constant_override("shadow_outline_size", 14)
	words.custom_minimum_size.y = 90
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(words)
	mark.spin_in.call_deferred()


func _play(col: Control) -> void:
	_first = UiKit.button("", "primary", Vector2(0, 96))
	_first.accessibility_name = "Jogar"
	var row := UiKit.box(false, 14)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_left = 26
	row.offset_right = -24
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_first.add_child(row)
	var name_label := UiKit.label("Jogar", 52, UiKit.INK, true)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_label)
	row.add_child(UiKit.spacer())
	var hint := UiKit.label("Passeio livre", UiKit.T_BODY, UiKit.INK)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hint)
	row.add_child(UiKit.icon("direita", 40, UiKit.INK))
	_first.pressed.connect(menu.open.bind("play"))
	col.add_child(_first)


func _sign(col: Control) -> void:
	var board := PanelContainer.new()
	var plate := PlateBox.make(Color(UiKit.INK, 0.93), UiKit.PAPER, 10, 3, 6.0)
	plate.set_margins(12, 13)
	board.add_theme_stylebox_override("panel", plate)
	col.add_child(board)
	var rows := UiKit.box(true, 0)
	board.add_child(rows)
	_destination(rows, "career", "Carreira", "carreira", _stars_text())
	_destination(rows, "sandbox", "Sandbox", "sandbox", _count(Save.list_scenes().size(), "cena", "cenas"))
	_destination(rows, "garage", "Garagem", "garagem", _count(_owned("vehicles"), "veículo", "veículos"))
	_destination(rows, "shop", "Loja", "loja", "")
	_destination(rows, "character", "Personagem", "personagem", "")
	_destination(rows, "stats", "Estatísticas", "estatisticas", "")


func _destination(rows: Control, id: String, text: String, icon_name: String, note: String) -> void:
	var b := RowButton.make(text, "", icon_name, 64, 34)
	b.set_selected(false, UiKit.PANEL_HI, 0.0)
	if not note.is_empty():
		b.add_note(note, UiKit.MUTED, 24)
	b.pressed.connect(menu.open.bind(id))
	rows.add_child(b)


func _stars_text() -> String:
	var got := 0
	for id: String in Profile.data.levels:
		got += int((Profile.data.levels[id] as Dictionary).get("stars", 0))
	return "%d de %d estrelas" % [got, Catalog.ids("levels").size() * 3]


func _owned(kind: String) -> int:
	return Catalog.ids(kind).filter(func(id: String) -> bool: return Profile.owns(kind, id)).size()


func _count(n: int, one: String, many: String) -> String:
	return "" if n == 0 else "%d %s" % [n, one if n == 1 else many]
