extends MenuScreen
## Sandbox: cena nova em qualquer mapa, ou uma das cenas salvas.

var _map := ""
var _maps: Dictionary = {}
var _scenes: VBoxContainer
var _go: Button


func title() -> String:
	return "Sandbox"


func view() -> StringName:
	return &"yard"


func first_focus() -> Control:
	return _go


func build() -> void:
	var col := side_slab(440)
	col.add_child(UiKit.label("Cena nova", UiKit.T_HEAD, UiKit.PAPER, true))
	var list := scroll_into(col)
	for def: Dictionary in Catalog.all("maps"):
		var card := MapCard.make(def)
		card.pressed.connect(_pick.bind(def.id))
		list.add_child(card)
		_maps[def.id] = card
	_go = UiKit.button("Abrir cena vazia", "primary", Vector2(0, 80))
	_go.add_theme_font_size_override("font_size", 34)
	_go.pressed.connect(func() -> void: Game.start_sandbox(_map))
	col.add_child(_go)
	if not Catalog.ids("maps").is_empty():
		_pick(Catalog.ids("maps")[0])
	else:
		_go.disabled = true
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(UiKit.INK, 0.9, 18))
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 464
	add_child(panel)
	var right := UiKit.box(true, 12)
	panel.add_child(right)
	right.add_child(UiKit.label("Cenas salvas", UiKit.T_HEAD, UiKit.PAPER, true))
	_scenes = scroll_into(right)
	_fill_scenes()


func _pick(id: String) -> void:
	_map = id
	for key: String in _maps:
		(_maps[key] as RowButton).set_selected(key == id)


func _fill_scenes() -> void:
	for c: Node in _scenes.get_children():
		_scenes.remove_child(c)
		c.queue_free()
	var saved := Save.list_scenes()
	if saved.is_empty():
		empty_note(_scenes, "Nenhuma cena salva. Monte algo no Sandbox e salve pelo menu de lá: ela aparece aqui.")
		return
	for info: Dictionary in saved:
		_scenes.add_child(_scene_row(info))


func _scene_row(info: Dictionary) -> Control:
	var row := UiKit.box(false, 6)
	var map_name := String(Catalog.get_def("maps", info.map).get("name", "Mapa removido"))
	var n := int(info.count)
	var sub := "%s, %s. Salva em %s" % [map_name, "1 objeto" if n == 1 else "%d objetos" % n, _date(info.saved_at)]
	var open := RowButton.make(info.name, sub, "", 80)
	open.add_trailing_icon("jogar", 26, UiKit.YELLOW)
	open.disabled = not Catalog.has("maps", info.map)
	open.pressed.connect(func() -> void: Game.start_sandbox(info.map, info.slot))
	row.add_child(open)
	_action(row, "editar", "Renomear", _rename.bind(info))
	_action(row, "copiar", "Duplicar", _duplicate.bind(info))
	_action(row, "lixeira", "Excluir", _delete.bind(info))
	return row


func _action(row: Control, icon_name: String, hint: String, what: Callable) -> void:
	var b := UiKit.icon_button(icon_name, hint, "", 80)
	b.pressed.connect(what)
	row.add_child(b)


func _rename(info: Dictionary) -> void:
	var typed: String = await Modal.prompt(menu, "Novo nome da cena", info.name, "Renomear").closed
	if not typed.is_empty():
		Save.rename_scene(info.slot, typed)
		_fill_scenes()


func _duplicate(info: Dictionary) -> void:
	Save.duplicate_scene(info.slot)
	_fill_scenes()


func _delete(info: Dictionary) -> void:
	if await Modal.ask(menu, "Excluir \"%s\"?" % info.name, "A cena some deste aparelho e não dá para desfazer.", "Excluir", true).closed:
		Save.delete_scene(info.slot)
		_fill_scenes()


func _date(unix: float) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(int(unix) + bias)
	return "%02d/%02d às %02d:%02d" % [d.day, d.month, d.hour, d.minute]
