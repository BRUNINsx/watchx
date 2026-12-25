class_name VehiclePicker
extends HBoxContainer
## Troca de veículo com setas: nome e categoria no meio.

signal changed(id: String)

var ids: Array[String] = []
var current := ""

var _name: Label
var _category: Label
var _arrows: Array[Button] = []


static func make(options: Array[String], selected: String) -> VehiclePicker:
	var p := VehiclePicker.new()
	p.ids = options
	p._build()
	p.select(selected if options.has(selected) else (options[0] if not options.is_empty() else ""))
	return p


func _build() -> void:
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_arrow("voltar", "Veículo anterior", -1))
	var plate := PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.add_theme_stylebox_override("panel", UiKit.panel_box(UiKit.INK, 0.85, 8))
	add_child(plate)
	var col := UiKit.box(true, -4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	plate.add_child(col)
	_name = UiKit.label("", 30, UiKit.PAPER, true)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_name)
	_category = UiKit.label("", UiKit.T_NOTE, UiKit.MUTED)
	_category.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_category)
	add_child(_arrow("avancar", "Próximo veículo", 1))


func _arrow(icon_name: String, hint: String, dir: int) -> Button:
	var b := UiKit.icon_button(icon_name, hint, "", 72)
	b.pressed.connect(_step.bind(dir))
	_arrows.append(b)
	return b


func select(id: String) -> void:
	current = id
	var def := Catalog.get_def("vehicles", id)
	_name.text = def.get("name", "")
	_category.text = def.get("category", "")
	# Com um veículo só, seta não levaria a lugar nenhum.
	for b: Button in _arrows:
		b.visible = ids.size() > 1


func _step(dir: int) -> void:
	select(ids[posmod(ids.find(current) + dir, ids.size())])
	changed.emit(current)
