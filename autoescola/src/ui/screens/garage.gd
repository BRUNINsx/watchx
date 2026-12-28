extends Page
## Garagem: o veículo em 3D, aparência, ficha técnica e comparação.

var _ids: Array = []
var _id := ""
var _other := ""
var _tab := "look"
var _stage := GarageStage.new()
var _side: VBoxContainer
var _name := Ui.title("", 34)
var _note := Ui.label("", Ui.T_NOTE, Ui.BLACK, 700)
var _missing := Ui.label("O modelo 3D deste veículo não está nesta instalação.", Ui.T_BODY)
var _doors: Button
var _inside: Button
var _engine: Button
var _lights: Button


func title() -> String:
	return "Garagem"


func tone() -> Color:
	return Ui.BLUE


func compose() -> void:
	_ids = Catalog.ids("vehicles")
	_id = String(args.get("vehicle", SessionSetup.last_vehicle(menu.cat if menu.cat != "" else "B")))
	if _id not in _ids:
		_id = _ids[0]
	_other = _ids[(_ids.find(_id) + 1) % _ids.size()]
	menu.ground.hide()                       # O 3D aparece atrás da interface.
	tree_exiting.connect(menu.ground.show)
	add_child(_stage)
	var pad := DragPad.new()
	whole(pad)
	pad.turned.connect(_stage.turn)
	pad.pinched.connect(_stage.pinch)
	_heading()
	_missing.position = Vector2(24, 300)
	add_child(_missing)
	_buttons()
	var made := Ui.panel(Ui.sheet(Ui.GROUND, 10, 10), 8)
	var p: PanelContainer = made[0]
	p.mouse_filter = MOUSE_FILTER_STOP
	p.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	p.offset_left = -430
	p.offset_top = 8
	p.offset_bottom = -8
	add_child(p)
	var tabs := Choice.make([["look", "Visual"], ["specs", "Ficha"], ["versus", "Comparar"]], _tab)
	made[1].add_child(tabs)
	tabs.changed.connect(func(t: String) -> void:
		_tab = t
		_fill())
	_side = Ui.col(0)
	_side.size_flags_vertical = SIZE_EXPAND_FILL
	made[1].add_child(_side)
	_show(_id)


func _heading() -> void:
	var r := Ui.row(12)
	r.position = Vector2(8, 14)
	add_child(r)
	for by: int in [-1, 1]:
		var b := Ui.icon_button("voltar" if by < 0 else "avancar", "Veículo anterior" if by < 0 else "Próximo veículo")
		b.pressed.connect(func() -> void: _show(_ids[posmod(_ids.find(_id) + by, _ids.size())]))
		r.add_child(b)
		if by < 0:
			var c := Ui.col(-2)
			c.custom_minimum_size.x = 330
			c.alignment = BoxContainer.ALIGNMENT_CENTER
			c.add_child(Ui.centered(_name))
			c.add_child(Ui.centered(_note))
			r.add_child(c)


func _buttons() -> void:
	var r := Ui.row(8)
	r.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	r.grow_vertical = GROW_DIRECTION_BEGIN
	r.offset_left = 8
	r.offset_bottom = -8
	add_child(r)
	_doors = _tool(r, "Portas", "porta", func() -> void: _stage.doors = not _stage.doors)
	_inside = _tool(r, "Interior", "banco", func() -> void: _stage.set_inside(not _stage.inside))
	_engine = _tool(r, "Motor", "motor", func() -> void: _stage.set_engine(not _stage.engine))
	_lights = _tool(r, "Faróis", "farol_baixo", _stage.cycle_lights)


func _tool(parent: Control, text: String, picture: String, do: Callable) -> Button:
	var b := Ui.mark(Ui.button(text, "", Vector2(180, Ui.TOUCH)), picture)
	b.pressed.connect(func() -> void:
		do.call()
		_mark())
	parent.add_child(b)
	return b


func _mark() -> void:
	Ui.paint(_doors, "go" if _stage.doors else "")
	Ui.paint(_inside, "go" if _stage.inside else "")
	Ui.paint(_engine, "go" if _stage.engine else "")
	Ui.paint(_lights, ["", "go", "info"][_stage.lights])
	var ready := _stage.visual.has_mesh()
	_doors.visible = ready and _stage.has_doors()
	for b: Button in [_inside, _engine, _lights]:
		b.visible = ready
	_missing.visible = not ready


func _show(id: String) -> void:
	_id = id
	args["vehicle"] = id
	_stage.show_vehicle(id)
	var d := Catalog.get_def("vehicles", id)
	_name.text = d.name
	_note.text = "Categoria %s" % d.cat if Student.vehicle_unlocked(id) else "Dirigir: habilitação %s" % d.cat
	if _other == id:
		_other = _ids[(_ids.find(id) + 1) % _ids.size()]
	_fill()
	_mark()


func _fill() -> void:
	Ui.clear(_side)
	var c := roll(_side, 10)
	match _tab:
		"look": _look(c)
		"specs": _specs(c)
		"versus": _versus(c)


# --- Visual ---------------------------------------------------------------------------

func _look(c: Control) -> void:
	var now := Student.garage(_id)
	var opt := _stage.look_options()
	var colors: Array = opt.get("colors", [])
	if not colors.is_empty():
		c.add_child(Ui.title("Cor", 24))
		var g := GridContainer.new()
		g.columns = 4
		g.add_theme_constant_override(&"h_separation", 8)
		g.add_theme_constant_override(&"v_separation", 8)
		c.add_child(g)
		for x: Dictionary in colors:
			g.add_child(_swatch(x, String(now.get("color", colors[0].value)) == x.value))
	var wheels: Array = opt.get("wheels", [])
	if wheels.size() > 1:
		c.add_child(Ui.title("Rodas", 24))
		var w := Choice.make(wheels.map(func(x: Dictionary) -> Array: return [x.id, x.name]), now.get("wheels", wheels[0].id), 1, 72)
		w.changed.connect(func(id: String) -> void: _wear("wheels", id))
		c.add_child(w)
	var extras: Array = opt.get("accessories", [])
	if not extras.is_empty():
		c.add_child(Ui.title("Acessórios", 24))
	for x: Dictionary in extras:
		var r := Ui.row(8)
		r.add_child(Ui.para(x.name))
		var on: Array = now.get("accessories", [])
		var s := Choice.yes_no(x.id in on, x.name)
		s.changed.connect(func(yes: bool) -> void:
			var list: Array = (Student.garage(_id).get("accessories", []) as Array).duplicate()
			list.erase(x.id)
			if yes:
				list.append(x.id)
			_wear("accessories", list))
		r.add_child(s)
		c.add_child(r)
	if c.get_child_count() == 0:
		c.add_child(Ui.para("Este veículo só tem a pintura de fábrica.", Ui.T_BODY, Ui.MUTED))


func _swatch(x: Dictionary, on: bool) -> Button:
	var b := Ui.button("", "", Vector2(88, Ui.TOUCH), true)
	b.accessibility_name = "Cor %s" % x.name
	var box := SignBox.make(Color(String(x.value)), Ui.GREEN if on else Color(Ui.MUTED, 0.4), 10, 0, 6 if on else 2)
	for look: StringName in [&"normal", &"hover", &"pressed"]:
		b.add_theme_stylebox_override(look, box)
	b.pressed.connect(func() -> void:
		_wear("color", x.value)
		_fill())
	return b


func _wear(key: String, value: Variant) -> void:
	var look := Student.garage(_id).duplicate(true)
	look[key] = value
	Student.set_garage(_id, look)
	_stage.visual.set_look(look)


# --- Ficha e comparação -----------------------------------------------------------------

## [nome, valor escrito] na mesma ordem para qualquer veículo.
static func facts(id: String) -> Array:
	var d := Catalog.get_def("vehicles", id)
	var ph: Dictionary = d.get("physics", {})
	var size: Array = d.get("size", [0, 0, 0])
	var top := 0.0
	for p: Array in ph.get("torque_curve", []):
		top = maxf(top, float(p[0]) * float(p[1]) / 7023.5)       # rpm x Nm em cv.
	var out := [["Câmbio", Fmt.gearbox(d)], ["Energia", Fmt.ENERGIES.get(d.energy, d.energy)], ["Potência", "%d cv" % roundi(top) if top > 0.0 else ""],
		["Marchas", str((ph.get("gears", []) as Array).size()) if (ph.get("gears", []) as Array).size() > 1 else ""],
		["Peso", "%s kg" % Fmt.number(float(ph.get("mass", 0)), 0)], ["Comprimento", "%s m" % Fmt.number(float(size[2]), 2)],
		["Largura", "%s m" % Fmt.number(float(size[0]), 2)], ["Altura", "%s m" % Fmt.number(float(size[1]), 2)],
		["Freio ABS", "Sim" if ph.get("abs", false) else "Não"], ["Preço no jogo", Fmt.money(float(d.get("price", 0)))]]
	return out


func _specs(c: Control) -> void:
	c.add_child(Ui.para(Catalog.get_def("vehicles", _id).get("desc", "")))
	var k := card(c, 6, 16)
	for f: Array in facts(_id):
		if f[1] != "":
			var r := Ui.row(8)
			r.add_child(Ui.para(f[0], Ui.T_NOTE + 1, Ui.MUTED))
			r.add_child(Ui.label(f[1], Ui.T_NOTE + 1))
			k.add_child(r)


func _versus(c: Control) -> void:
	var r := Ui.row(6)
	c.add_child(r)
	for by: int in [-1, 1]:
		var b := Ui.icon_button("voltar" if by < 0 else "avancar", "Comparar com o anterior" if by < 0 else "Comparar com o próximo")
		b.pressed.connect(func() -> void:
			var i := posmod(_ids.find(_other) + by, _ids.size())
			if _ids[i] == _id:
				i = posmod(i + by, _ids.size())
			_other = _ids[i]
			_fill())
		r.add_child(b)
		if by < 0:
			var l := Ui.centered(Ui.para(Catalog.get_def("vehicles", _other).name, Ui.T_BODY, Ui.BLACK, 700))
			l.size_flags_vertical = SIZE_SHRINK_CENTER
			r.add_child(l)
	var mine := facts(_id)
	var them := facts(_other)
	var k := card(c, 8, 14)
	var head := Ui.row(8)
	head.add_child(Ui.para(Catalog.get_def("vehicles", _id).name, Ui.T_NOTE, Ui.BLUE, 900))
	head.add_child(_right(Catalog.get_def("vehicles", _other).name, Ui.BLUE, 900))
	k.add_child(head)
	for i in mine.size():
		if mine[i][1] == "" and them[i][1] == "":
			continue
		var x := Ui.col(-4)
		k.add_child(x)
		x.add_child(Ui.centered(Ui.para(mine[i][0], 17, Ui.MUTED)))
		var row := Ui.row(8)
		x.add_child(row)
		row.add_child(Ui.para(mine[i][1] if mine[i][1] != "" else "Não tem", Ui.T_NOTE + 1, Ui.BLACK, 700))
		row.add_child(_right(them[i][1] if them[i][1] != "" else "Não tem", Ui.BLACK, 700))


func _right(text: String, ink: Color, weight: int) -> Label:
	var l := Ui.para(text, Ui.T_NOTE + 1, ink, weight)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l
