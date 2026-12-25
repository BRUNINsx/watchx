extends MenuScreen
## Passeio livre: escolhe o mapa e o veículo que já são do jogador e sai.

var _map := ""
var _rows: Dictionary = {}
var _picker: VehiclePicker
var _go: Button


func title() -> String:
	return "Passeio livre"


func view() -> StringName:
	return &"vehicle"


func first_focus() -> Control:
	return _go


func build() -> void:
	var col := side_slab(440, 18, 190.0)
	col.add_child(UiKit.label("Onde", UiKit.T_HEAD, UiKit.PAPER, true))
	var list := scroll_into(col)
	var locked := 0
	for def: Dictionary in Catalog.all("maps"):
		if not Profile.owns("maps", def.id):
			locked += 1
			continue
		var card := MapCard.make(def)
		card.pressed.connect(_pick_map.bind(def.id))
		list.add_child(card)
		_rows[def.id] = card
		if _map.is_empty():
			_map = def.id
	if locked > 0:
		var more := RowButton.make("Mais mapas na loja", "", "loja", 68, 26)
		more.add_note(str(locked), UiKit.MUTED)
		more.pressed.connect(menu.open.bind("shop", {"tab": "maps"}))
		list.add_child(more)
	var corner := action_corner(420)
	_picker = VehiclePicker.make(_owned_vehicles(), Profile.data.selected_vehicle)
	_picker.changed.connect(func(id: String) -> void: stage().show_vehicle(id))
	corner.add_child(_picker)
	stage().show_vehicle(_picker.current)
	_go = UiKit.button("Começar", "primary", Vector2(420, 88))
	_go.add_theme_font_size_override("font_size", 40)
	_go.pressed.connect(_start)
	corner.add_child(_go)
	_pick_map(_map)


func _owned_vehicles() -> Array[String]:
	return Catalog.ids("vehicles").filter(func(id: String) -> bool: return Profile.owns("vehicles", id))


func _pick_map(id: String) -> void:
	_map = id
	for key: String in _rows:
		(_rows[key] as RowButton).set_selected(key == id)
	_go.disabled = _map.is_empty()


func _start() -> void:
	if not _map.is_empty():
		Game.start_free(_map, _picker.current)
