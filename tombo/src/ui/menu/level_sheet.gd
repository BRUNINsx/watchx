class_name LevelSheet
extends PanelContainer
## Ficha de ensaio: a fase escolhida, em papel. Objetivos, critério de cada
## estrela, recorde e a ação (começar ou comprar).

signal action(level_id: String)

var _level := ""
var _tween: Tween


static func record_of(id: String) -> Dictionary:
	return (Profile.data.levels as Dictionary).get(id, {})


func _init() -> void:
	var paper := UiKit.panel_box(UiKit.PAPER, 1.0, 0)
	paper.set_corner_radius_all(3)
	paper.content_margin_left = 34
	paper.content_margin_right = 34
	paper.content_margin_top = 24
	paper.content_margin_bottom = 24
	add_theme_stylebox_override("panel", paper)


func show_level(id: String) -> void:
	_level = id
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	var def := Catalog.get_def("levels", id)
	var col := UiKit.box(true, 14)
	add_child(col)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var body := UiKit.box(true, 12)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	_heading(body, def)
	_objectives(body, def.get("objectives", []))
	_stars(body, def)
	_footer(col, def)
	_flip_in()


## Troca de ficha: a folha nova entra de cima, curta.
func _flip_in() -> void:
	if not is_inside_tree():
		return
	if _tween:
		_tween.kill()
	offset_transform_enabled = true
	offset_transform_position = Vector2(0, -26)
	modulate.a = 0.4
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "offset_transform_position", Vector2.ZERO, 0.22)
	_tween.tween_property(self, "modulate:a", 1.0, 0.16)


func _heading(body: Control, def: Dictionary) -> void:
	var row := UiKit.box(false, 16)
	body.add_child(row)
	var words := UiKit.box(true, 2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	words.add_child(UiKit.label(def.get("name", ""), 48, UiKit.INK, true))
	var desc := String(def.get("desc", ""))
	if not desc.is_empty():
		words.add_child(UiKit.paragraph(desc, UiKit.T_BODY, UiKit.GRAPHITE))
	var got := StarRow.new(44, int(record_of(def.id).get("stars", 0)), true, 6)
	got.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(got)
	var facts := HFlowContainer.new()
	facts.add_theme_constant_override("h_separation", 26)
	body.add_child(facts)
	_fact(facts, "mapa", Catalog.get_def("maps", def.get("map", "")).get("name", "?"))
	var ride := String(def.get("vehicle", ""))
	if def.get("start", "") == "foot":
		_fact(facts, "personagem", "A pé")
	else:
		_fact(facts, "carro", Catalog.get_def("vehicles", ride if not ride.is_empty() else Profile.data.selected_vehicle).get("name", "Seu veículo"))
	if int(def.get("reward", 0)) > 0:
		_fact(facts, "moeda", UiKit.money(int(def.reward)))
	var best := int(record_of(def.id).get("best", 0))
	if best > 0:
		_fact(facts, "recorde", UiKit.number(best))


func _fact(row: Control, icon_name: String, text: String) -> void:
	var item := UiKit.box(false, 8)
	item.add_child(UiKit.icon(icon_name, 28, UiKit.INK))
	var l := UiKit.label(text, UiKit.T_BODY, UiKit.INK)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item.add_child(l)
	row.add_child(item)


func _objectives(body: Control, list: Array) -> void:
	if list.is_empty():
		return
	body.add_child(_rule())
	for o: Variant in list:
		var text := ""
		var extra := ""
		if o is Dictionary:
			if o.get("secret", false):
				continue
			text = String(o.get("label", o.get("name", "")))
			if o.get("optional", false):
				extra = "Extra"
				if int(o.get("bonus", 0)) > 0:
					extra = "Extra, %s" % UiKit.money(int(o.bonus))
		else:
			text = str(o)
		if text.is_empty():
			continue
		var row := UiKit.box(false, 12)
		var square := ReferenceRect.new()
		square.editor_only = false
		square.border_color = UiKit.INK
		square.border_width = 3.0
		square.custom_minimum_size = Vector2(20, 20)
		square.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(square)
		var l := UiKit.paragraph(text, 22, UiKit.INK)
		row.add_child(l)
		if not extra.is_empty():
			var e := UiKit.label(extra, UiKit.T_NOTE, UiKit.GRAPHITE)
			e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(e)
		body.add_child(row)


func _stars(body: Control, def: Dictionary) -> void:
	var limits: Array = def.get("stars", [])
	if limits.size() < 3:
		return
	body.add_child(_rule())
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 28)
	body.add_child(row)
	for i in 3:
		var item := UiKit.box(false, 8)
		item.add_child(UiKit.icon("estrela", 24, UiKit.INK))
		var need := int(limits[i])
		var text := "Cumprir os objetivos" if need <= 0 else "%s pontos" % UiKit.number(need)
		item.add_child(UiKit.label(("%d: " % (i + 1)) + text, UiKit.T_BODY, UiKit.INK))
		row.add_child(item)


func _footer(col: Control, def: Dictionary) -> void:
	var price := int(def.get("price", 0))
	var owned := Profile.owns("levels", def.id)
	var row := UiKit.box(false, 16)
	col.add_child(row)
	row.add_child(UiKit.spacer())
	var b: Button
	if owned:
		b = UiKit.button("Começar ensaio", "primary", Vector2(300, 80))
	else:
		b = MenuScreen.price_button(price, "Liberar")
		b.custom_minimum_size = Vector2(300, 80)
	b.add_theme_font_size_override("font_size", 34)
	b.pressed.connect(func() -> void: action.emit(_level))
	row.add_child(b)


func _rule() -> Control:
	var r := ColorRect.new()
	r.color = Color(UiKit.INK, 0.22)
	r.custom_minimum_size.y = 2
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
