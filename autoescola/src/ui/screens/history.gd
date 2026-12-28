extends Page
## Painel do aluno (números, categorias, evolução, faltas comuns) e registro das
## sessões, que reabre cada relatório.

var _body: Control


func title() -> String:
	return "Histórico"


func tone() -> Color:
	return Ui.BLUE


func compose() -> void:
	var col := whole(Ui.col(8))
	var seg := Choice.make([["painel", "Painel", "grafico"], ["registro", "Registro", "relogio"]], args.get("tab", "painel"))
	seg.size_flags_horizontal = SIZE_SHRINK_BEGIN
	for id: String in ["painel", "registro"]:
		seg.cell(id).custom_minimum_size.x = 220
	seg.changed.connect(_show)
	col.add_child(Ui.pad(seg, 8, 8, 8, 0))
	_body = Ui.col(0)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(_body)
	_show(args.get("tab", "painel"))


func _show(tab: String) -> void:
	args["tab"] = tab
	Ui.clear(_body)
	var c := roll(_body, 12)
	if tab == "painel":
		_panel(c)
	else:
		_log(c)


func _panel(c: Control) -> void:
	var st: Dictionary = Student.d.stats
	var lessons := 0
	for id: String in Student.d.cats:
		for l: Dictionary in Student.d.cats[id].lessons.values():
			lessons += int(l.passed)
	var nums := card(c, 0, 18)
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 18)
	nums.add_child(g)
	for f: Array in [[Fmt.number(st.km, 1), "km dirigidos"], [Fmt.duration(float(st.seconds)), "ao volante"], [str(lessons), "aulas concluídas"],
			[str(int(st.approved)), "aprovações"], [str(int(st.failed)), "reprovações"], [str(int(st.crashes)), "batidas"]]:
		var x := Ui.col(-4)
		x.size_flags_horizontal = SIZE_EXPAND_FILL
		g.add_child(x)
		x.add_child(Ui.title(f[0], 32))
		x.add_child(Ui.label(f[1], Ui.T_NOTE, Ui.MUTED, 500))
	var row := Ui.row(12)
	c.add_child(row)
	var ev := card(row, 8)
	ev.add_child(Ui.title("Evolução das notas"))
	var notes := Student.evolution()
	if notes.size() < 2:
		ev.add_child(Ui.para("O gráfico aparece depois de duas sessões avaliadas.", Ui.T_BODY, Ui.MUTED))
	else:
		ev.add_child(LineChart.make(notes))
	var cm := card(row, 8)
	cm.add_child(Ui.title("Faltas mais comuns"))
	_common(cm)
	var ct := card(c, 10)
	ct.add_child(Ui.title("Categorias"))
	var cats := NextStep.enrolled()
	if cats.is_empty():
		ct.add_child(Ui.para("Nenhuma matrícula ainda.", Ui.T_BODY, Ui.MUTED))
	for id: String in cats:
		_cat(ct, id)


func _cat(parent: Control, id: String) -> void:
	var rec := Student.cat(id)
	var r := Ui.row(16)
	parent.add_child(r)
	r.add_child(CatPlate.make(id, 54))
	var x := Ui.col(0)
	x.size_flags_horizontal = SIZE_EXPAND_FILL
	r.add_child(x)
	var step := Student.current_step(id)
	var status := "Falta: %s" % String(Student.STEP_NAMES.get(step, "")).to_lower()
	if Student.licensed(id):
		status = ("Autorização definitiva" if id == "ACC" else "CNH definitiva") if rec.definitive else "Permissão para Dirigir"
	x.add_child(Ui.label(status))
	x.add_child(Ui.para("%d min de aula, %s, %s de exame" % [int(rec.minutes), Fmt.count(int(rec.sims), "simulado", "simulados"),
		Fmt.count(int(rec.exam_tries), "tentativa", "tentativas")], Ui.T_NOTE, Ui.MUTED))
	var pr := NextStep.progress(id)
	var bar := StepBar.make(pr.x, pr.y, Ui.GREEN, Ui.YELLOW)
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	r.add_child(bar)


func _common(parent: Control) -> void:
	var n := {}
	for i: Dictionary in Student.d.infractions:
		n[i.id] = int(n.get(i.id, 0)) + 1
	var ids := n.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return n[a] > n[b])
	if ids.is_empty():
		parent.add_child(Ui.para("Nenhuma infração registrada.", Ui.T_BODY, Ui.MUTED))
	for id: String in ids.slice(0, 4):
		var e := Law.infraction(id)
		var r := Ui.row(12)
		parent.add_child(r)
		var t := Ui.title(str(n[id]), 26, Fmt.gravity_color(e.gravity))
		t.custom_minimum_size.x = 36
		r.add_child(t)
		r.add_child(Ui.para(e.title))
	if not ids.is_empty():
		var b := Ui.button("Ver na biblioteca", "", Vector2(0, Ui.TOUCH))
		b.pressed.connect(go.bind("library", {"id": ids[0]}))
		parent.add_child(b)


func _log(c: Control) -> void:
	if (Student.d.history as Array).is_empty():
		nothing_yet(c, "Aulas, simulados e exames aparecem aqui depois da primeira sessão.", "Ver a próxima etapa", menu.home)
		return
	for h: Dictionary in (Student.d.history as Array).slice(0, 60):
		var kind: String = h.get("kind", "")
		var name: String = Fmt.KINDS.get(kind, kind)
		if h.get("lesson", "") != "":
			name = Catalog.get_def("lessons", h.lesson).get("title", name)
		elif h.get("cat", "") != "":
			name += ", categoria %s" % h.cat
		var res: String = h.get("result", "")
		var sub := "%s, %s" % [Fmt.day(int(h.day)), String(Fmt.RESULTS.get(res, res)).to_lower()]
		var icon_name: String = {"aula": "volante", "simulado": "prova", "exame": "prancheta", "teorico": "livro", "livre": "mapa"}.get(kind, "volante")
		if kind == "teorico":
			var r := PanelContainer.new()
			r.add_theme_stylebox_override("panel", Ui.sheet(Ui.WHITE, 8, 14))
			var x := Ui.row(16)
			r.add_child(x)
			x.add_child(Ui.badge(icon_name, Ui.BLUE))
			var t := Ui.col(0)
			t.size_flags_horizontal = SIZE_EXPAND_FILL
			x.add_child(t)
			t.add_child(Ui.label(name, 24))
			t.add_child(Ui.label(sub, Ui.T_NOTE, Ui.MUTED, 500))
			x.add_child(Ui.label("%d de %d" % [int(h.right), int(h.total)]))
			c.add_child(r)
			continue
		var b := ItemRow.make(name, sub, icon_name, Ui.BLUE)
		if h.has("score") and kind == "aula":
			b.note("nota %d" % int(h.score))
		elif kind in ["simulado", "exame"] and h.has("points"):
			b.note(Fmt.points(int(h.points)))
		b.sign_off("avancar", Ui.BLUE, 26)
		b.pressed.connect(go.bind("report", {"report": h}))
		c.add_child(b)
