extends Page
## Recepção da autoescola: categorias, matrícula, etapas do processo e balcão.

const DESK_TEXT := {
	"requerimento": "Abre o processo no DETRAN do seu estado.",
	"biometria": "Foto e digitais, usadas para conferir quem faz as provas.",
	"psicologica": "Avaliação psicológica com profissional credenciado.",
	"medico": "Exame de aptidão física e mental.",
	"toxicologico": "Exame toxicológico exigido pelo CTB, art. 148-A.",
	"permissao": "Emitida após a aprovação no exame de direção.",
	"cnh": "Emitida após a aprovação no exame de direção.",
}

var _right: Control


func title() -> String:
	return "Autoescola"


func tone() -> Color:
	return Ui.BLUE


func compose() -> void:
	if String(args.get("cat", "")) != "":
		menu.cat = args.cat
	if String(menu.cat).is_empty():
		menu.cat = "B"
	var row := whole(Ui.row(18))
	var left := Ui.col(8)
	left.custom_minimum_size.x = 372
	row.add_child(left)
	var list := roll(left, 8)
	for c in Catalog.all("categories"):
		list.add_child(_cat_row(c))
	var tools := Ui.row(8)
	left.add_child(Ui.pad(tools, 8, 0, 16, 8))
	for t: Array in [["Calendário", "calendar"], ["Documentos", "documents"]]:
		var b := Ui.button(t[0], "", Vector2(0, Ui.TOUCH))
		Ui.paint(b, "", true)
		b.add_theme_font_size_override("font_size", 21)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(go.bind(t[1]))
		tools.add_child(b)
	_right = Ui.col(0)
	_right.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_right)
	_show_cat()


func entry() -> Control:
	return _right.find_next_valid_focus()


func _cat_row(c: Dictionary) -> Control:
	var b := ItemRow.make(c.title, _status(c.id), "", Ui.BLUE)
	b.lead(CatPlate.make(c.id, 58, true))
	b.pick(c.id == menu.cat)
	b.pressed.connect(func() -> void:
		menu.cat = c.id
		menu.refresh({}))
	return b


func _status(id: String) -> String:
	if Student.licensed(id):
		return "Habilitado"
	if Student.enrolled(id):
		var p := NextStep.progress(id)
		return "Etapa %d de %d" % [mini(p.x + 1, p.y), p.y]
	return "Pode se matricular" if Student.can_enroll(id).ok else "Bloqueada por enquanto"


func _show_cat() -> void:
	var id: String = menu.cat
	var def := Catalog.get_def("categories", id)
	var c := roll(_right, 12)
	c.add_child(Ui.title("%s: %s" % [Fmt.cat_title(id), String(def.title).to_lower()], Ui.T_TITLE - 4))
	c.add_child(Ui.para(def.desc, Ui.T_BODY, Ui.MUTED))
	if Student.enrolled(id):
		_steps(c, id)
	else:
		_enroll(c, id)
	c.add_child(Ui.para("%s: %s" % [Law.state(Student.state_id()).name, Law.state_note(Student.state_id())], Ui.T_NOTE, Ui.MUTED))


# --- Matrícula ----------------------------------------------------------------------

func _enroll(c: VBoxContainer, id: String) -> void:
	var can := Student.can_enroll(id)
	var r := Law.requirement(id, Student.state_id())
	var box := card(c, 8)
	box.add_child(Ui.title("Requisitos"))
	_check(box, "Ter %d anos ou mais (você tem %d)" % [int(r.min_age), Student.age()], Student.age() >= int(r.min_age))
	for why: String in can.reasons:
		if not why.begins_with("Idade mínima"):
			_check(box, why, false)
	if r.has("any_of") and can.ok:
		_check(box, "Tempo de habilitação cumprido", true)
	box.add_child(Ui.para("Base legal: %s." % r.basis, Ui.T_NOTE, Ui.MUTED))
	var way := card(c, 6)
	way.add_child(Ui.title("O que você vai fazer"))
	var names: Array = Student.process(id).map(func(s: String) -> String: return Student.STEP_NAMES[s])
	way.add_child(Ui.para(Fmt.list(names) + "."))
	way.add_child(Ui.para("Base legal: %s." % Law.rules(Student.state_id()).process.basis[Student.process_kind(id)], Ui.T_NOTE, Ui.MUTED))
	var minutes := Law.lesson_minutes(id, Student.state_id())
	way.add_child(Ui.para("Aulas práticas dispensadas para esta categoria." if minutes == 0 else "Mínimo de %s de aula prática." % Fmt.duration(minutes * 60)))
	way.add_child(Ui.para("Taxa simulada do exame de direção: %s. A segunda tentativa é gratuita." % Fmt.money(Law.attempt_fee("exame", 1, Student.state_id())), Ui.T_NOTE, Ui.MUTED))
	var b := Ui.button("Fazer matrícula", "info", Vector2(300, 92))
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.disabled = not can.ok
	b.pressed.connect(func() -> void:
		if Student.enroll(id):
			menu.refresh({}))
	c.add_child(b)
	if not can.ok and _waits(id):
		c.add_child(Ui.para("O tempo de habilitação conta no calendário simulado: use o Calendário para avançar os dias.", Ui.T_NOTE + 1, Ui.MUTED))


## Falta só tempo? Aí o calendário resolve.
func _waits(id: String) -> bool:
	for q: Dictionary in Law.requirement(id, Student.state_id()).get("any_of", []):
		if Student.licensed(q.cat):
			return true
	return false


func _check(parent: Control, text: String, ok: bool) -> void:
	var r := Ui.row(12)
	parent.add_child(r)
	r.add_child(Ui.icon("ok" if ok else "fechar", 26, Ui.GREEN if ok else Ui.RED))
	r.add_child(Ui.para(text))


# --- Etapas -------------------------------------------------------------------------

func _steps(c: VBoxContainer, id: String) -> void:
	var list := Student.steps(id)
	for i in list.size():
		c.add_child(_step_row(id, list[i], i + 1))
	if Student.licensed(id):
		var b := Ui.button("Ver documento", "info", Vector2(280, Ui.TOUCH))
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		b.pressed.connect(go.bind("documents"))
		c.add_child(b)


func _step_row(id: String, s: Dictionary, n: int) -> Control:
	var p := PanelContainer.new()
	var box := Ui.sheet(Ui.WHITE, 8, 12)
	box.content_margin_left = 18
	if s.open:
		box.set_border_width_all(4)
		box.border_color = Ui.BLUE
	elif not s.done:
		box.bg_color = Color(Ui.WHITE, 0.55)
	p.add_theme_stylebox_override("panel", box)
	var r := Ui.row(16)
	p.add_child(r)
	if s.done:
		r.add_child(Ui.icon("ok", 34, Ui.GREEN))
	else:
		var num := Ui.title(str(n), Ui.T_HEAD, Ui.BLUE if s.open else Ui.MUTED)
		num.custom_minimum_size.x = 34
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r.add_child(num)
	var t := Ui.col(0)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(t)
	t.add_child(Ui.para(s.title, 24, Ui.BLACK, 700))
	var info: String = s.info if s.info != "" else (DESK_TEXT.get(s.id, "") if s.open else "")
	if not info.is_empty() and not s.done:
		t.add_child(Ui.para(info, Ui.T_NOTE, Ui.MUTED))
	if s.open:
		var next := NextStep.of(id)
		var desk: bool = s.id in Student.DESK_STEPS
		var b := Ui.button("Fazer agora" if desk else next.button, "info", Vector2(200, Ui.TOUCH))
		b.pressed.connect(func() -> void:
			if desk:
				Student.do_desk_step(id, s.id)
				menu.refresh({})
			else:
				go(next.screen, next.args))
		r.add_child(b)
	else:
		p.custom_minimum_size.y = 62
	return p
