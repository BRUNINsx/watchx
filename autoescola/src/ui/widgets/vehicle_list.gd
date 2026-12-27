class_name VehicleList
extends VBoxContainer
## Escolha de veículo: uma linha por opção, com câmbio e combustível à vista.

signal picked(id: String)

var chosen := ""
var _rows := {}


static func make(ids: Array, current: String, locked := {}) -> VehicleList:
	var v := VehicleList.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	for id: String in ids:
		var def := Catalog.get_def("vehicles", id)
		if def.is_empty():
			continue
		var b := ItemRow.make(def.name, "%s, %s" % [Fmt.gearbox(def), String(Fmt.ENERGIES.get(def.energy, "")).to_lower()], Fmt.vehicle_icon(def), Ui.GREEN)
		if locked.has(id):
			b.lock(true)
			b.sign_off("cadeado", Ui.MUTED, 28)
		b.pressed.connect(v.choose.bind(id))
		v.add_child(b)
		v._rows[id] = b
		if v.chosen.is_empty() and not locked.has(id):
			v.chosen = id
	if v._rows.has(current) and not locked.has(current):
		v.chosen = current
	v._mark()
	return v


func choose(id: String) -> void:
	chosen = id
	_mark()
	picked.emit(id)


func _mark() -> void:
	for id: String in _rows:
		(_rows[id] as ItemRow).pick(id == chosen)
