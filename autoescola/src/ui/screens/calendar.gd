extends Page
## Calendário simulado: explica para que serve e avança os dias.

func title() -> String:
	return "Calendário"


func tone() -> Color:
	return Ui.BLUE


func compose() -> void:
	var row := whole(Ui.row(20))
	var left := Ui.panel(SignBox.make(Ui.BLUE, Ui.WHITE, 18, 7, 4).margin(30), 6)
	(left[0] as Control).custom_minimum_size.x = 380
	row.add_child(Ui.pad(left[0], 0, 8, 0, 8))
	var l: VBoxContainer = left[1]
	l.add_child(Ui.label("Hoje é", Ui.T_BODY, Ui.WHITE))
	var today := Ui.title(Fmt.day(int(Student.d.day)), 48, Ui.WHITE)
	today.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_child(today)
	l.add_child(Ui.label("Você tem %d anos" % Student.age(), Ui.T_BODY, Ui.WHITE))
	l.add_child(Ui.push(true))
	l.add_child(Ui.para("O tempo só passa quando você faz uma atividade ou avança aqui.", Ui.T_BODY, Ui.WHITE))
	var c := roll(row, 12)
	c.add_child(Ui.title("Para que serve avançar"))
	c.add_child(Ui.para("Alguns direitos dependem de tempo: a Permissão para Dirigir vale um ano antes da CNH definitiva, e as categorias C, D e E pedem anos de habilitação em outra categoria."))
	var waits := waiting()
	if waits.is_empty():
		c.add_child(Ui.para("Hoje nada seu depende de tempo.", Ui.T_BODY, Ui.MUTED))
	for w: Dictionary in waits:
		var b := ItemRow.make(w.title, "Falta esperar %s" % Fmt.span(w.days), "relogio", Ui.BLUE)
		b.note("Avançar", Ui.BLUE)
		b.sign_off("avancar", Ui.BLUE, 26)
		b.pressed.connect(_advance.bind(int(w.days)))
		c.add_child(b)
	c.add_child(Ui.label("Avançar por conta própria"))
	var r := Ui.row(10)
	c.add_child(r)
	for d: Array in [[7, "7 dias"], [30, "30 dias"], [180, "180 dias"]]:
		var b := Ui.button(d[1], "", Vector2(0, Ui.TOUCH))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(_advance.bind(int(d[0])))
		r.add_child(b)


## Direitos que só o tempo libera: [{title, days}], do mais próximo ao mais distante.
static func waiting() -> Array:
	var out := []
	var today := int(Student.d.day)
	var permit := int(Law.rules(Student.state_id()).permit_days)
	for id: String in NextStep.enrolled():
		var c := Student.cat(id)
		if int(c.licensed_day) >= 0 and not c.definitive:
			out.append({"title": "CNH definitiva na categoria %s" % id, "days": maxi(int(c.licensed_day) + permit - today, 1)})
	for def in Catalog.all("categories"):
		if Student.enrolled(def.id):
			continue
		var r := Law.requirement(def.id, Student.state_id())
		var best := -1
		for q: Dictionary in r.get("any_of", []):
			var since := int(Student.cat(q.cat).get("licensed_day", -1))
			if since >= 0:
				var left := since + int(q.days) - today
				best = left if best < 0 else mini(best, left)
		var birthday := (int(r.min_age) - int(Student.d.age)) * 365 - today
		if best >= 0 or (not r.has("any_of") and birthday > 0):
			best = maxi(best, birthday)
		if best > 0:
			out.append({"title": "Matrícula na categoria %s" % def.id, "days": best})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.days < b.days)
	return out


func _advance(days: int) -> void:
	Student.advance(days)
	menu.refresh()
