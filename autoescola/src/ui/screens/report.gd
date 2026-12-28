extends Page
## Relatório de uma sessão de direção: resultado, infrações com motivo e correção,
## comentários, metas e o que fazer depois.

var _r: Dictionary


func title() -> String:
	return Fmt.KINDS.get(args.report.get("kind", ""), "Relatório")


func tone() -> Color:
	return Ui.BROWN if args.report.get("kind", "") == "livre" else Ui.GREEN


func compose() -> void:
	_r = args.report
	var row := whole(Ui.row(18))
	_verdict(row)
	var c := roll(row, 10)
	for t: String in _r.get("comments", []):
		var q := card(c, 4, 16)
		q.add_child(Ui.para(t))
	_goals(c)
	_infractions(c)
	_tips(c)


func _good() -> int:
	match String(_r.get("result", "")):
		"aprovado", "concluida":
			return 1
		"reprovado", "incompleta", "nao_concluido":
			return -1
	return 0


func _verdict(row: Control) -> void:
	var good := _good()
	var fillc: Color = [Ui.RED, Ui.BLUE, Ui.GREEN][good + 1]
	var made := Ui.panel(SignBox.make(fillc, Ui.WHITE, 18, 7, 4).margin(22), 3)
	(made[0] as Control).custom_minimum_size.x = 420
	row.add_child(Ui.pad(made[0], 0, 8, 0, 8))
	var c: VBoxContainer = made[1]
	c.add_child(Ui.title(Fmt.RESULTS.get(_r.get("result", ""), "Encerrado"), 44, Ui.WHITE))
	var sub := String(Catalog.get_def("lessons", _r.get("lesson", "")).get("title", ""))
	if sub.is_empty() and _r.get("cat", "") != "":
		sub = Fmt.cat_title(_r.cat)
	if not sub.is_empty():
		c.add_child(Ui.para(sub, Ui.T_BODY, Ui.WHITE))
	if _r.get("kind", "") in ["simulado", "exame"] and _r.get("result", "") in ["aprovado", "reprovado"]:
		c.add_child(Ui.title(Fmt.points(int(_r.get("points", 0))), 40, Ui.WHITE))
		c.add_child(Ui.para("O limite é %d." % int(_r.get("max_points", Law.max_points(Student.state_id()))), Ui.T_BODY, Ui.WHITE))
	elif _r.has("score") and _r.get("kind", "") == "aula":
		c.add_child(Ui.title("Nota %d" % int(_r.score), 40, Ui.WHITE))
	var car := Catalog.get_def("vehicles", _r.get("vehicle", ""))
	c.add_child(Ui.para("%s, %s km em %s" % [car.get("name", ""), Fmt.number(float(_r.get("km", 0)), 1), Fmt.duration(float(_r.get("seconds", 0)))], Ui.T_NOTE + 1, Ui.WHITE))
	c.add_child(Ui.push(true))
	for b: Array in _next():
		var x := Ui.button(b[0], b[1], Vector2(0, Ui.TOUCH))
		x.pressed.connect(b[2])
		c.add_child(x)


## Só os caminhos que fazem sentido para este resultado: [texto, papel, ação].
func _next() -> Array:
	var cat: String = _r.get("cat", "")
	var out := []
	match String(_r.get("kind", "")):
		"aula":
			if _r.get("result", "") == "concluida":
				var n := NextStep.of(cat)
				out.append([n.button, "warn", go.bind(n.screen, n.args)])
				out.append(["Repetir a aula", "", _again])
			else:
				out.append(["Tentar de novo", "warn", _again])
			out.append(["Todas as aulas", "", go.bind("lessons", {"cat": cat})])
		"simulado":
			if Student.can_take_exam(cat).ok:
				out.append(["Marcar o exame", "warn", go.bind("practice", {"kind": "exame", "cat": cat})])
			out.append(["Repetir o simulado", "" if not out.is_empty() else "warn", _again])
			out.append(["Aulas práticas", "", go.bind("lessons", {"cat": cat})])
		"exame":
			if _r.get("result", "") == "aprovado":
				out.append(["Ver o documento", "warn", go.bind("documents")])
				out.append(["Modo livre", "", go.bind("free")])
			elif Student.can_take_exam(cat).ok:
				out.append(["Marcar outra data", "warn", go.bind("practice", {"kind": "exame", "cat": cat})])
			else:
				out.append(["Treinar nas aulas", "warn", go.bind("lessons", {"cat": cat})])
				if Student.can_simulate(cat):
					out.append(["Fazer um simulado", "", go.bind("practice", {"kind": "simulado", "cat": cat})])
		_:
			out.append(["Dirigir de novo", "warn", _again])
	out.append(["Início", "", menu.home])
	return out


## Repete com a mesma configuração. Vindo do histórico, a configuração é a do registro.
func _again() -> void:
	var cfg := Game.last_config
	if cfg.is_empty() or cfg.get("kind", "") != _r.get("kind", "") or cfg.get("lesson", "") != _r.get("lesson", ""):
		if _r.get("lesson", "") != "":
			go("lessons", {"cat": _r.cat, "lesson": _r.lesson})
		else:
			go("free" if _r.get("kind", "") == "livre" else "practice", {"kind": _r.get("kind", ""), "cat": _r.get("cat", "")})
		return
	menu.start(cfg.duplicate(true))


func _goals(c: Control) -> void:
	if (_r.get("goals", []) as Array).is_empty():
		return
	var box := card(c, 6)
	box.add_child(Ui.title("Metas"))
	for g: Dictionary in _r.goals:
		var r := Ui.row(12)
		box.add_child(r)
		r.add_child(Ui.icon("ok" if g.ok else "fechar", 26, Ui.GREEN if g.ok else Ui.RED))
		r.add_child(Ui.para(g.text))


func _infractions(c: Control) -> void:
	var list: Array = _r.get("infractions", [])
	if list.is_empty():
		var ok := Ui.row(12)
		c.add_child(ok)
		ok.add_child(Ui.icon("ok", 30, Ui.GREEN))
		ok.add_child(Ui.para("Nenhuma infração registrada.", 24, Ui.BLACK, 700))
		return
	c.add_child(Ui.title(Fmt.count(list.size(), "infração", "infrações")))
	for e: Dictionary in list:
		c.add_child(InfractionCard.make(e))


## Aulas que corrigem o que foi errado aqui.
func _tips(c: Control) -> void:
	var cat: String = _r.get("cat", "")
	if not Student.enrolled(cat):
		return
	var wrong := {}
	for e: Dictionary in _r.get("infractions", []):
		wrong[e.id] = true
	var found := Student.lessons_for(cat).filter(func(l: Dictionary) -> bool:
		return l.id != _r.get("lesson", "") and (l.get("trains", []) as Array).any(func(t: String) -> bool: return wrong.has(t)))
	if found.is_empty():
		return
	c.add_child(Ui.title("Aulas que treinam isso"))
	for l: Dictionary in found.slice(0, 3):
		var b := ItemRow.make(l.title, l.get("desc", ""), Fmt.lesson_icon(l), Ui.GREEN)
		b.sign_off("avancar", Ui.GREEN, 26)
		b.pressed.connect(go.bind("lessons", {"cat": cat, "lesson": l.id}))
		c.add_child(b)
