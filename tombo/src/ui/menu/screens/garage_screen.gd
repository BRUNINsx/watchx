extends MenuScreen
## Garagem: o veículo em 3D (arraste para girar), atributos, melhorias e pintura.

const TABS := [["stats", "Atributos"], ["upgrades", "Melhorias"], ["paint", "Pintura"]]

var _id := ""
var _tab := "stats"
var _body: VBoxContainer
var _tabs: Segmented
var _picker: VehiclePicker
var _use: Button
var _in_use: Control


func title() -> String:
	return "Garagem"


func view() -> StringName:
	return &"vehicle"


func first_focus() -> Control:
	return _tabs.button_of(_tab)


func build() -> void:
	_tab = args.get("tab", "stats")
	var owned: Array[String] = Catalog.ids("vehicles").filter(func(id: String) -> bool: return Profile.owns("vehicles", id))
	_id = args.get("vehicle", Profile.data.selected_vehicle)
	if not owned.has(_id) and not owned.is_empty():
		_id = owned[0]
	var col := side_slab(520, 18, 190.0)
	_tabs = Segmented.make(TABS, _tab)
	_tabs.selected.connect(func(t: String) -> void:
		_tab = t
		_fill())
	col.add_child(_tabs)
	_body = scroll_into(col, 10)
	var corner := action_corner(420)
	_in_use = _badge("Em uso")
	corner.add_child(_in_use)
	_use = UiKit.button("Usar este veículo", "primary", Vector2(420, 80))
	_use.add_theme_font_size_override("font_size", 34)
	_use.pressed.connect(func() -> void:
		Profile.select_vehicle(_id)
		_refresh_use()
		_fill())
	corner.add_child(_use)
	_picker = VehiclePicker.make(owned, _id)
	_picker.changed.connect(_change)
	corner.add_child(_picker)
	_change(_id)


func _badge(text: String) -> Control:
	var row := UiKit.box(false, 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(UiKit.icon("ok", 30, UiKit.GREEN))
	row.add_child(UiKit.label(text, 28, UiKit.PAPER, true))
	return row


func _change(id: String) -> void:
	_id = id
	stage().show_vehicle(id)
	_refresh_use()
	_fill()


func _refresh_use() -> void:
	var active: bool = Profile.data.selected_vehicle == _id
	_use.visible = not active
	_in_use.visible = active


func _fill() -> void:
	for c: Node in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	match _tab:
		"stats": _fill_stats()
		"upgrades": _fill_upgrades()
		"paint": _fill_paint()


func _fill_stats() -> void:
	var def := Catalog.get_def("vehicles", _id)
	var desc := String(def.get("desc", ""))
	if not desc.is_empty():
		_body.add_child(UiKit.paragraph(desc, UiKit.T_BODY, UiKit.PAPER))
		var gap := Control.new()
		gap.custom_minimum_size.y = 6
		_body.add_child(gap)
	var ref := {}
	var active := String(Profile.data.selected_vehicle)
	if active != _id:
		ref = VehicleStats.effective(Catalog.get_def("vehicles", active), Profile.vehicle_setup(active).upgrades)
	VehicleStats.bars(_body, def, Profile.vehicle_setup(_id).upgrades, ref)
	var foot := "Massa: %s kg" % UiKit.number(int(def.get("mass", 0)))
	_body.add_child(UiKit.label(foot, UiKit.T_BODY, UiKit.MUTED))
	if not ref.is_empty():
		_body.add_child(UiKit.paragraph("A marca amarela é o seu veículo atual, %s." % Catalog.get_def("vehicles", active).get("name", ""), UiKit.T_NOTE, UiKit.MUTED))


func _fill_upgrades() -> void:
	var list := Catalog.all("upgrades")
	if list.is_empty():
		empty_note(_body, "A oficina ainda não tem peças para vender.")
		return
	for entry: Dictionary in list:
		var row := UpgradeRow.make(entry, int(Profile.vehicle_setup(_id).upgrades.get(entry.slot, 0)))
		row.buy.connect(_buy_upgrade)
		_body.add_child(row)


func _buy_upgrade(slot: String, tier: int, price: int) -> void:
	if not Profile.try_spend(price):
		Sfx.ui("ui_error")
		return
	Sfx.ui("ui_buy")
	Controls.vibrate(25)
	Profile.set_vehicle_upgrade(_id, slot, tier)
	stage().show_vehicle(_id)
	_fill()
	for c: Node in _body.get_children():
		if c is UpgradeRow and (c as UpgradeRow).slot == slot:
			UiKit.focus((c as UpgradeRow).action_button())


func _fill_paint() -> void:
	var setup := Profile.vehicle_setup(_id)
	var paint: Dictionary = setup.paint
	var factory: Dictionary = Catalog.get_def("vehicles", _id).get("colors", {})
	_body.add_child(UiKit.label("Carroceria", 28, UiKit.PAPER, true))
	_palette("body", _with_factory(Swatches.CAR_BODY, factory.get("body", "")), paint.get("body", factory.get("body", "")))
	_body.add_child(UiKit.label("Rodas", 28, UiKit.PAPER, true))
	_palette("rim", _with_factory(Swatches.CAR_RIM, factory.get("rim", "")), paint.get("rim", factory.get("rim", "")))
	if not paint.is_empty():
		var reset := UiKit.button("Voltar à cor de fábrica", "", Vector2(0, 64))
		reset.pressed.connect(func() -> void:
			Profile.set_vehicle_paint(_id, {})
			stage().show_vehicle(_id)
			_fill()
			UiKit.focus(first_focus()))
		_body.add_child(reset)


## A cor de fábrica abre a paleta.
func _with_factory(colors: Array, factory: String) -> Array:
	return colors if factory.is_empty() or colors.has(factory) else [factory] + colors


func _palette(key: String, colors: Array, current: String) -> void:
	var s := Swatches.make(colors, current)
	s.picked.connect(func(hex: String) -> void:
		var had: bool = not (Profile.vehicle_setup(_id).paint as Dictionary).is_empty()
		var paint: Dictionary = (Profile.vehicle_setup(_id).paint as Dictionary).duplicate()
		paint[key] = hex
		Profile.set_vehicle_paint(_id, paint)
		stage().show_vehicle(_id)
		if not had:
			_fill())
	_body.add_child(s)
