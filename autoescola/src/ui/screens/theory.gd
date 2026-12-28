extends Page
## Curso teórico: módulos, biblioteca de infrações, simulado e exame.

func title() -> String:
	return "Aulas teóricas"


func compose() -> void:
	var row := whole(Ui.row(18))
	var list := roll(row, 8)
	var all := Catalog.all("theory")
	var read: Array = Student.d.theory_read
	list.add_child(Ui.para("%d de %d módulos lidos" % [all.filter(func(m: Dictionary) -> bool: return m.id in read).size(), all.size()], Ui.T_BODY, Ui.BLACK, 700))
	for m in all:
		var done: bool = m.id in read
		var b := ItemRow.make(m.title, "%s, %d min de curso" % [Fmt.count(m.pages.size(), "página", "páginas"), int(m.minutes)], m.icon, Ui.GREEN)
		if done:
			b.sign_off("ok", Ui.GREEN)
		b.pressed.connect(go.bind("reader", {"module": m.id}))
		list.add_child(b)
	var side := Ui.col(14)
	side.custom_minimum_size.x = 400
	row.add_child(Ui.pad(side, 0, 8, 0, 8))
	var t := Law.theory(Student.state_id())
	_plate(side, "Biblioteca de infrações", "Artigo, motivo e o jeito certo", "busca", "info", go.bind("library"))
	_plate(side, "Simulado teórico", "Treino com a resposta na hora", "prova", "go", go.bind("quiz", {"official": false}))
	var cat := _exam_cat()
	var ready := not cat.is_empty()
	var sub := "%d questões, mínimo de %d acertos" % [int(t.questions), int(t.pass)]
	if not ready:
		sub = "Já aprovado" if _passed() else "Abre quando as etapas anteriores terminarem"
	var b := _plate(side, "Exame teórico", sub, "prancheta", "warn", go.bind("quiz", {"official": true, "cat": cat}))
	b.lock(not ready)
	side.add_child(Ui.push(true))


static func _exam_cat() -> String:
	for id: String in NextStep.enrolled():
		if Student.can_take_theory(id):
			return id
	return ""


static func _passed() -> bool:
	return NextStep.enrolled().any(func(id: String) -> bool: return Student.step_done(id, "teorico_exame"))


func _plate(parent: Control, text: String, sub: String, icon_name: String, kind: String, do: Callable) -> ItemRow:
	var b := ItemRow.make(text, sub, icon_name, Ui.PAPERS[kind][0], 110)
	b.pressed.connect(do)
	parent.add_child(b)
	return b
