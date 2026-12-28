extends Page
## Simulado e exame de direção: requisitos, veículo, percurso, clima do dia, taxa
## e critérios. Tudo que é regra vem de `Law` e `Student`.

var _exam := false
var _cat := ""
var _route := ""
var _climate := "dia"


func title() -> String:
	return "Exame de direção" if args.get("kind", "simulado") == "exame" else "Simulado de direção"


func compose() -> void:
	_exam = args.get("kind", "simulado") == "exame"
	var cats := NextStep.enrolled()
	if cats.is_empty():
		nothing_yet(whole(Ui.col()), "As provas de direção aparecem depois da matrícula em uma categoria.", "Fazer matrícula", go.bind("school"))
		return
	if args.has("cat"):
		menu.cat = args.cat
	if menu.cat not in cats:
		menu.cat = NextStep.current_cat()
	_cat = menu.cat
	var col := whole(Ui.col(8))
	var top := Ui.row(16)
	col.add_child(Ui.pad(top, 8, 8, 8, 0))
	cat_choice(top, _cat, cats, func(id: String) -> void: menu.refresh({"kind": args.get("kind", "simulado"), "cat": id}))
	var row := Ui.row(16)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(row)
	var reasons := _reasons()
	var left := roll(row, 10)
	for w: String in reasons:
		notice(left, w)
	_choices(left)
	var right := roll(row, 10)
	_criteria(right)
	var foot := Ui.row(16)
	col.add_child(Ui.pad(foot, 8, 0, 8, 8))
	_footer(foot, reasons)


func _reasons() -> Array:
	if _exam:
		return Student.can_take_exam(_cat).reasons
	if Student.can_simulate(_cat):
		return []
	var step := Student.current_step(_cat)
	if step in ["praticas", "exame", ""]:
		return ["O simulado abre com metade das aulas: %d min." % (Law.lesson_minutes(_cat, Student.state_id()) / 2)]
	return ["Falta: %s." % String(Student.STEP_NAMES[step]).to_lower()]


var _cars: VehicleList


func _choices(c: VBoxContainer) -> void:
	c.add_child(Ui.title("Veículo"))
	_cars = VehicleList.make(Catalog.get_def("categories", _cat).exam_vehicles, SessionSetup.last_vehicle(_cat))
	c.add_child(_cars)
	var routes := SessionSetup.routes_for(_cat)
	c.add_child(Ui.title("Percurso"))
	if _exam:
		c.add_child(Ui.para("Sorteado na hora entre %s. O examinador indica o caminho." % Fmt.count(routes.size(), "percurso", "percursos")))
	else:
		for r: Dictionary in routes:
			var b := ItemRow.make(r.name, "%s km" % Fmt.number(float(r.get("km", 0)), 1), "road", Ui.GREEN)
			b.set_meta("route", r.id)
			b.pressed.connect(_pick_route.bind(r.id, c))
			c.add_child(b)
		if not routes.is_empty():
			_pick_route(routes[0].id, c)
	c.add_child(Ui.title("Clima"))
	if _exam:
		_climate = SessionSetup.climate_of_day(int(Student.d.day))
		var r := Ui.row(12)
		c.add_child(r)
		r.add_child(Ui.icon(Fmt.climate_icon(_climate), 34))
		r.add_child(Ui.para("%s, o clima de hoje no calendário." % Fmt.climate(_climate)))
	else:
		var s := Choice.make(Fmt.CLIMATES, _climate, 2, 72)
		s.changed.connect(func(id: String) -> void: _climate = id)
		c.add_child(s)


func _pick_route(id: String, parent: Control) -> void:
	_route = id
	for b: Node in parent.get_children():
		if b.has_meta("route"):
			(b as ItemRow).pick(b.get_meta("route") == id)


func _criteria(c: VBoxContainer) -> void:
	var st := Student.state_id()
	var p := Law.practical(st)
	var box := card(c, 8, 22)
	box.add_child(Ui.title("Como você é avaliado"))
	box.add_child(Ui.para("Começa com zero ponto. Cada infração soma:"))
	var g := Ui.row(8)
	box.add_child(g)
	for grav: String in ["leve", "media", "grave", "gravissima"]:
		var made := Ui.panel(Ui.sheet(Fmt.gravity_color(grav), 6, 10), -4)
		(made[0] as Control).size_flags_horizontal = SIZE_EXPAND_FILL
		g.add_child(made[0])
		var n := Ui.title(str(Law.weight(grav, st)), 34, Ui.WHITE)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		made[1].add_child(n)
		var l := Ui.label(Law.gravity_name(grav), Ui.T_NOTE, Ui.WHITE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		made[1].add_child(l)
	box.add_child(Ui.para("Passa quem termina com até %s." % Fmt.points(Law.max_points(st)), Ui.T_BODY, Ui.BLACK, 700))
	if not (p.eliminatory as Array).is_empty():
		box.add_child(Ui.para("Há faltas que reprovam na hora neste perfil.", Ui.T_BODY, Ui.RED))
	if not p.get("stop_on_limit", false):
		box.add_child(Ui.para("Passar do limite não encerra a prova: você dirige até o fim."))
	box.add_child(Ui.para("O examinador só indica o caminho. Não há dica nem pontos na tela." if _exam else "O instrutor avisa cada infração na hora."))
	box.add_child(Ui.para("Base: %s." % p.basis, Ui.T_NOTE, Ui.MUTED))
	c.add_child(Ui.para("%s: %s" % [Law.state(st).name, Law.state_note(st)], Ui.T_NOTE + 1, Ui.MUTED))


func _footer(foot: HBoxContainer, reasons: Array) -> void:
	if _exam:
		var fee := Student.next_fee(_cat, "exame")
		var t := Ui.col(0)
		foot.add_child(t)
		t.add_child(Ui.label("Tentativa %d" % (int(Student.cat(_cat).exam_tries) + 1)))
		t.add_child(Ui.label("Taxa simulada: %s" % ("gratuita" if fee == 0 else Fmt.money(fee)), Ui.T_NOTE + 1, Ui.MUTED))
	foot.add_child(Ui.push())
	var b := Ui.button("Começar o exame" if _exam else "Começar o simulado", "go", Vector2(380, 92))
	b.disabled = not reasons.is_empty()
	b.pressed.connect(_begin)
	foot.add_child(b)
	b.set_meta("start", true)


func entry() -> Control:
	for b: Node in find_children("*", "Button", true, false):
		if b.has_meta("start") and not (b as Button).disabled:
			return b
	return null


func _begin() -> void:
	var routes := SessionSetup.routes_for(_cat)
	if _exam:
		_route = "" if routes.is_empty() else String(routes.pick_random().id)
	menu.start(SessionSetup.practice(args.get("kind", "simulado"), _cat, _cars.chosen, _route, _climate))
