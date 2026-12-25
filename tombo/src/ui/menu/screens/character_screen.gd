extends MenuScreen
## Personagem: peça por peça, cor por cor, com o voluntário ao lado. Tudo é
## gravado na hora; peça não comprada só veste na prévia.

var _slot := "hair"
var _strip: VBoxContainer
var _slots: Dictionary = {}
var _body: VBoxContainer
var _corner: VBoxContainer
var _items: Dictionary = {}


func title() -> String:
	return "Personagem"


func view() -> StringName:
	return LookSlots.view_of(_slot)


func first_focus() -> Control:
	return _slots.get(_slot)


func build() -> void:
	_slot = args.get("slot", "hair")
	if not LookSlots.SLOTS.has(_slot):
		_slot = "hair"
	var col := side_slab(560)
	var row := UiKit.box(false, 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(row)
	_strip = UiKit.box(true, 0) as VBoxContainer
	_strip.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_child(_strip)
	for id: String in LookSlots.SLOTS:
		_strip.add_child(_slot_button(id))
	_body = scroll_into(row, 10)
	_corner = action_corner(420)
	_open(_slot)


func _slot_button(id: String) -> Button:
	var b := UiKit.icon_button(LookSlots.icon_of(id), LookSlots.name_of(id), "", 66)
	b.pressed.connect(_open.bind(id))
	_slots[id] = b
	return b


func _open(id: String) -> void:
	_slot = id
	for key: String in _slots:
		var on := key == id
		var b: Button = _slots[key]
		var box := UiKit.panel_box(UiKit.PAPER, 1.0 if on else 0.0, 14)
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, box)
		for key_c: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			b.add_theme_color_override(key_c, UiKit.INK if on else UiKit.PAPER)
	stage().view(view())
	stage().show_actor(Profile.data.look)
	_fill()


func _fill() -> void:
	for c: Node in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_items.clear()
	_offer({})
	_body.add_child(UiKit.label(LookSlots.name_of(_slot), UiKit.T_HEAD, UiKit.PAPER, true))
	if _slot == "body":
		_slider("Altura", "height", 0.9, 1.1, func(v: float) -> String: return "%.2f m" % (1.8 * v))
		_slider("Porte", "build", 0.9, 1.15, func(v: float) -> String: return "%d%%" % roundi(v * 100.0))
		return
	var spec: Array = LookSlots.SLOTS[_slot]
	var color_key := String(spec[2])
	if not color_key.is_empty():
		var s := Swatches.make(spec[3], Profile.data.look.get(color_key, ""))
		s.picked.connect(_set_look.bind(color_key))
		_body.add_child(s)
	if _slot == "skin":
		return
	var list := LookSlots.items(_slot)
	if list.is_empty():
		empty_note(_body, "Nenhuma peça para esta parte ainda.")
		return
	var worn := String(Profile.data.look.get(_slot, ""))
	if _slot in ["hat", "face", "hair"] and not list.any(func(d: Dictionary) -> bool: return String(d.id) in ["nenhum", "none", "hat_none", "face_none", "hair_none"]):
		var none := RowButton.make("Nenhum", "", "", 68)
		none.pressed.connect(_wear.bind({}))
		_body.add_child(none)
		_items[""] = none
	for def: Dictionary in list:
		var row := RowButton.make(def.get("name", def.id), "", "", 68)
		if not Profile.owns("cosmetics", def.id):
			row.add_note(UiKit.money(int(def.get("price", 0))), UiKit.YELLOW)
			row.add_trailing_icon("cadeado", 22, UiKit.MUTED)
		row.pressed.connect(_wear.bind(def))
		_body.add_child(row)
		_items[def.id] = row
	_mark(worn)


func _mark(id: String) -> void:
	for key: String in _items:
		(_items[key] as RowButton).set_selected(key == id)


## Veste o que é do jogador; o que não é, só mostra e oferece.
func _wear(def: Dictionary) -> void:
	if def.is_empty() or Profile.owns("cosmetics", def.id):
		_set_look(def.get("id", ""), _slot)
		_mark(def.get("id", ""))
		_offer({})
	else:
		_mark(def.id)
		stage().show_actor(LookSlots.with_item(Profile.data.look, def))
		_offer(def)


func _set_look(value: Variant, key: String) -> void:
	var look: Dictionary = (Profile.data.look as Dictionary).duplicate(true)
	if value is String and value.is_empty():
		look.erase(key)
	else:
		look[key] = value
	Profile.set_look(look)
	stage().show_actor(look)


func _offer(def: Dictionary) -> void:
	for c: Node in _corner.get_children():
		_corner.remove_child(c)
		c.queue_free()
	if def.is_empty():
		return
	var b := price_button(int(def.get("price", 0)))
	b.add_theme_font_size_override("font_size", 34)
	b.pressed.connect(func() -> void:
		if try_buy("cosmetics", def.id):
			_set_look(def.id, _slot)
			_fill()
			UiKit.focus(_items.get(def.id)))
	_corner.add_child(b)


func _slider(text: String, key: String, from: float, to: float, format: Callable) -> void:
	_body.add_child(UiKit.label(text, UiKit.T_BODY))
	var s := TouchSlider.make(from, to, 0.01, float(Profile.data.look.get(key, 1.0)))
	s.format = format
	s.accessibility_name = text
	s.value_changed.connect(func(v: float) -> void: _set_look(v, key))
	_body.add_child(s)
