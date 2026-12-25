extends MenuScreen
## Loja: veículos, mapas e peças de aparência. O escolhido aparece em 3D.

const TABS := [["vehicles", "Veículos"], ["maps", "Mapas"], ["cosmetics", "Aparência"]]

var _tab := "vehicles"
var _item := ""
var _list: VBoxContainer
var _tabs: Segmented
var _rows: Dictionary = {}
var _detail: VBoxContainer


func title() -> String:
	return "Loja"


func view() -> StringName:
	if _tab == "cosmetics" and not _item.is_empty():
		return LookSlots.view_of(Catalog.get_def("cosmetics", _item).get("slot", ""))
	return {"vehicles": &"vehicle", "maps": &"wall", "cosmetics": &"actor"}.get(_tab, &"vehicle")


func first_focus() -> Control:
	return _tabs.button_of(_tab)


func build() -> void:
	_tab = args.get("tab", "vehicles")
	var col := side_slab(520, 18, 340.0 if _tab == "vehicles" else 0.0)
	_tabs = Segmented.make(TABS, _tab)
	_tabs.selected.connect(_switch)
	col.add_child(_tabs)
	_list = scroll_into(col)
	_detail = action_corner(460)
	_fill(args.get("item", ""))


func _switch(tab: String) -> void:
	_tab = tab
	_item = ""
	stage().show_vehicle(Profile.data.selected_vehicle)
	stage().show_actor(Profile.data.look)
	_fill("")
	stage().set_free(544.0, 0.0, 340.0 if _tab == "vehicles" else 0.0)
	stage().view(view())


func _fill(keep: String) -> void:
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_rows.clear()
	# O que falta comprar vem primeiro; o que já é seu desce para o fim.
	var sale: Array[Dictionary] = []
	var mine: Array[Dictionary] = []
	for def: Dictionary in Catalog.all(_tab):
		(mine if Profile.owns(_tab, def.id) else sale).append(def)
	sale.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("price", 0)) < int(b.get("price", 0)))
	if _tab == "cosmetics":
		mine = mine.filter(func(d: Dictionary) -> bool: return int(d.get("price", 0)) > 0)
	if sale.is_empty():
		empty_note(_list, "Você já tem tudo desta seção." if not mine.is_empty() else "Nada à venda aqui por enquanto.")
	for def: Dictionary in sale + mine:
		_add(def, mine.has(def))
	var first: String = keep
	if not _rows.has(first):
		first = _rows.keys()[0] if not _rows.is_empty() else ""
	_select(first)


func _add(def: Dictionary, owned: bool) -> void:
	var row: RowButton
	match _tab:
		"maps":
			row = MapCard.make(def)
		"cosmetics":
			row = RowButton.make(def.get("name", def.id), LookSlots.name_of(def.get("slot", "")), LookSlots.icon_of(def.get("slot", "")))
		_:
			row = RowButton.make(def.get("name", def.id), def.get("category", ""), "carro")
	if owned:
		row.add_note("Seu", UiKit.GREEN)
	else:
		row.add_note(UiKit.money(int(def.get("price", 0))), UiKit.YELLOW)
	row.pressed.connect(_select.bind(def.id))
	_list.add_child(row)
	_rows[def.id] = row


func _select(id: String) -> void:
	_item = id
	for key: String in _rows:
		(_rows[key] as RowButton).set_selected(key == id)
	for c: Node in _detail.get_children():
		_detail.remove_child(c)
		c.queue_free()
	if id.is_empty():
		return
	var def := Catalog.get_def(_tab, id)
	var owned := Profile.owns(_tab, id)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.panel_box(UiKit.INK, 0.9, 18))
	_detail.add_child(card)
	var col := UiKit.box(true, 8)
	card.add_child(col)
	match _tab:
		"vehicles":
			stage().show_vehicle(id)
			var active := String(Profile.data.selected_vehicle)
			var ref := {} if active == id else VehicleStats.effective(Catalog.get_def("vehicles", active), Profile.vehicle_setup(active).upgrades)
			if not String(def.get("desc", "")).is_empty():
				col.add_child(UiKit.paragraph(def.desc, UiKit.T_NOTE + 1))
			VehicleStats.bars(col, def, {}, ref)
		"maps":
			var photo := MapCard.thumbnail(def, Vector2(424, 238))
			col.add_child(photo)
			col.add_child(UiKit.paragraph(def.get("desc", ""), UiKit.T_BODY))
		"cosmetics":
			stage().show_actor(LookSlots.with_item(Profile.data.look, def))
			stage().view(LookSlots.view_of(def.get("slot", "")))
			col.add_child(UiKit.label(def.get("name", ""), UiKit.T_HEAD, UiKit.PAPER, true))
	_detail.add_child(_action(def, owned))


func _action(def: Dictionary, owned: bool) -> Button:
	var b: Button
	if not owned:
		b = price_button(int(def.get("price", 0)))
		b.pressed.connect(_buy.bind(def.id))
	else:
		var text: String = {"vehicles": "Ver na garagem", "maps": "Jogar neste mapa", "cosmetics": "Ver no personagem"}[_tab]
		b = UiKit.button(text, "", Vector2(260, 76))
		match _tab:
			"vehicles": b.pressed.connect(menu.open.bind("garage", {"vehicle": def.id}))
			"maps": b.pressed.connect(func() -> void: Game.start_free(def.id, Profile.data.selected_vehicle))
			"cosmetics": b.pressed.connect(menu.open.bind("character", {"slot": def.get("slot", "")}))
	b.add_theme_font_size_override("font_size", 34)
	return b


func _buy(id: String) -> void:
	if not try_buy(_tab, id):
		return
	var def := Catalog.get_def(_tab, id)
	if _tab == "vehicles":
		Profile.select_vehicle(id)
	elif _tab == "cosmetics":
		Profile.set_look(LookSlots.with_item(Profile.data.look, def))
	_fill(id)
	UiKit.focus(_rows.get(id))
