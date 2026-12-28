extends Page
## Modo livre: veículo liberado, mapa, ponto de partida, clima, hora, movimento.

const SPOT_NAMES := {"start": "Entrada", "start_moto": "Área de motos", "start_pesado": "Área de pesados", "recepcao": "Recepção", "exame_pesado": "Rota de pesados", "exame_moto": "Rota de motos"}

var _cat := ""
var _cars: VehicleList
var _map := "pista"
var _spot := "start"
var _climate := "dia"
var _hour := 10.0
var _traffic := 0.5
var _peds := 0.5
var _sandbox := false
var _spots: Control
var _hour_slider: Gauge
var _go: Button


func title() -> String:
	return "Modo livre"


func tone() -> Color:
	return Ui.BROWN


func entry() -> Control:
	return _go if _go and not _go.disabled else null


func compose() -> void:
	var cats: Array = Catalog.ids("categories").filter(func(c: String) -> bool: return not _unlocked(c).is_empty())
	if cats.is_empty():
		nothing_yet(whole(Ui.col()), "Os veículos do modo livre abrem com a matrícula: os da autoescola primeiro, todos os outros com a habilitação.", "Fazer matrícula", go.bind("school"))
		return
	var last := Game.last_config if Game.last_config.get("kind", "") == "livre" else {}
	_cat = args.get("cat", last.get("cat", cats.back() if menu.cat not in cats else menu.cat))
	if _cat not in cats:
		_cat = cats[0]
	_map = args.get("map", last.get("map", "cidade" if SessionSetup.has_map("cidade") else "pista"))
	_climate = last.get("climate", "dia")
	_hour = float(last.get("hour", Climate.PRESETS.get(_climate, {"hour": 10.0}).hour))
	_traffic = float(last.get("traffic", 0.5))
	_peds = float(last.get("peds", 0.5))
	_sandbox = bool(last.get("sandbox", false))
	var col := whole(Ui.col(8))
	var row := Ui.row(16)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(row)
	var left := Ui.col(8)
	left.custom_minimum_size.x = 500
	row.add_child(left)
	if cats.size() > 1:
		left.add_child(Ui.pad(_cat_picker(cats), 8, 8, 16, 0))
	var list := roll(left, 8)
	_vehicles(list, String(last.get("vehicle", "")))
	var c := roll(row, 10)
	_places(c)
	_weather(c)
	_life(c)
	var foot := Ui.row(16)
	col.add_child(Ui.pad(foot, 8, 0, 8, 8))
	var gar := Ui.mark(Ui.button("Garagem", "", Vector2(220, 92)), "garagem")
	gar.pressed.connect(func() -> void: go("garage", {"vehicle": _cars.chosen}))
	foot.add_child(gar)
	foot.add_child(Ui.push())
	_go = Ui.button("Dirigir", "tour", Vector2(340, 92))
	_go.pressed.connect(func() -> void: menu.start(config()))
	foot.add_child(_go)


static func _unlocked(cat: String) -> Array:
	return Catalog.all("vehicles").filter(func(v: Dictionary) -> bool: return v.cat == cat and Student.vehicle_unlocked(v.id))


func _cat_picker(cats: Array) -> Control:
	var s := Choice.make(cats.map(func(c: String) -> Array: return [c, c]), _cat)
	s.changed.connect(func(c: String) -> void: menu.refresh({"cat": c, "map": _map}))
	return s


func _vehicles(list: Control, last: String) -> void:
	var locked := {}
	var ids := []
	for v in Catalog.all("vehicles"):
		if v.cat == _cat:
			ids.append(v.id)
			if not Student.vehicle_unlocked(v.id):
				locked[v.id] = true
	var open := ids.filter(func(i: String) -> bool: return not locked.has(i))
	_cars = VehicleList.make(open + ids.filter(func(i: String) -> bool: return locked.has(i)), last, locked)
	list.add_child(_cars)
	if not locked.is_empty():
		list.add_child(Ui.para("Os veículos com cadeado abrem com a habilitação na categoria.", Ui.T_NOTE, Ui.MUTED))


func _places(c: Control) -> void:
	c.add_child(Ui.title("Lugar"))
	var opts := Catalog.all("maps").map(func(m: Dictionary) -> Array: return [m.id, m.name])
	var s := Choice.make(opts, _map)
	c.add_child(s)
	s.changed.connect(func(id: String) -> void:
		_map = id
		_fill_spots())
	_spots = Ui.col(8)
	c.add_child(_spots)
	_fill_spots()


func _fill_spots() -> void:
	Ui.clear(_spots)
	_spots.add_child(Ui.para(Catalog.get_def("maps", _map).get("desc", ""), Ui.T_NOTE + 1, Ui.MUTED))
	var ids: Array = SessionSetup.map_info(_map).spots
	_spot = "start"
	if ids.size() < 2:
		return
	_spots.add_child(Ui.label("Ponto de partida"))
	var opts := []
	for id: String in ids:
		opts.append([id, spot_name(id)])
	var s := Choice.make(opts, _spot, 3, 72)
	s.changed.connect(func(id: String) -> void: _spot = id)
	_spots.add_child(s)


static func spot_name(id: String) -> String:
	if SPOT_NAMES.has(id):
		return SPOT_NAMES[id]
	if id.begins_with("exame_"):
		return "Percurso " + id.trim_prefix("exame_")
	return id.replace("_", " ").capitalize()


func _weather(c: Control) -> void:
	c.add_child(Ui.title("Clima"))
	var s := Choice.make(Fmt.CLIMATES, _climate, 2, 72)
	c.add_child(s)
	s.changed.connect(func(id: String) -> void:
		_climate = id
		_hour_slider.bar.value = float(Climate.PRESETS[id].hour))
	_hour_slider = Gauge.make(0.0, 23.5, 0.5, _hour)
	_hour_slider.text_of = func(v: float) -> String: return "%02d:%02d" % [int(v), int(fposmod(v, 1.0) * 60)]
	_hour_slider.moved.connect(func(v: float) -> void: _hour = v)
	_line(c, "Hora", _hour_slider)


func _life(c: Control) -> void:
	c.add_child(Ui.title("Movimento"))
	var t := Gauge.make(0.0, 1.0, 0.1, _traffic)
	t.moved.connect(func(v: float) -> void: _traffic = v)
	_line(c, "Trânsito", t)
	var p := Gauge.make(0.0, 1.0, 0.1, _peds)
	p.moved.connect(func(v: float) -> void: _peds = v)
	_line(c, "Pedestres", p)
	var sw := Choice.yes_no(_sandbox, "Montar exercício")
	sw.changed.connect(func(on: bool) -> void: _sandbox = on)
	_line(c, "Montar exercício", sw, "Ponha cones, barreiras e veículos parados e treine do seu jeito.")


func _line(parent: Control, text: String, control: Control, hint := "") -> void:
	var r := Ui.row(16)
	parent.add_child(r)
	var x := Ui.col(0)
	x.alignment = BoxContainer.ALIGNMENT_CENTER
	x.custom_minimum_size.x = 150
	r.add_child(x)
	x.add_child(Ui.label(text))
	if not hint.is_empty():
		x.size_flags_horizontal = SIZE_EXPAND_FILL
		x.add_child(Ui.para(hint, Ui.T_NOTE, Ui.MUTED))
	else:
		control.size_flags_horizontal = SIZE_EXPAND_FILL
	r.add_child(control)


func config() -> Dictionary:
	return {"kind": "livre", "cat": _cat, "vehicle": _cars.chosen, "map": _map, "spot": _spot, "climate": _climate, "hour": _hour,
		"traffic": _traffic, "peds": _peds, "sandbox": _sandbox}
