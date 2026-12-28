extends Page
## Aulas práticas: lista por categoria, estado, nota e detalhe com o veículo.

var _detail: VBoxContainer
var _rows := {}
var _chosen := ""
var _start: Button


func title() -> String:
	return "Aulas práticas"


func entry() -> Control:
	return _start if _start and not _start.disabled else null


func compose() -> void:
	var cats := NextStep.enrolled()
	if cats.is_empty():
		nothing_yet(whole(Ui.col()), "As aulas práticas aparecem depois da matrícula em uma categoria.", "Fazer matrícula", go.bind("school"))
		return
	if args.has("cat"):
		menu.cat = args.cat
	if menu.cat not in cats:
		menu.cat = NextStep.current_cat()
	var cat: String = menu.cat
	var col := whole(Ui.col(10))
	var top := Ui.row(16)
	col.add_child(top)
	cat_choice(top, cat, cats, func(id: String) -> void: menu.refresh({"cat": id}))
	_progress(top, cat)
	if not Student.lesson_open(cat, _first_id(cat)):
		notice(col, "As aulas abrem depois da etapa que falta: %s." % String(NextStep.of(cat).title).to_lower())
	var row := Ui.row(16)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(row)
	var list := roll(row, 8)
	var tips := _suggested(cat)
	var pick: String = args.get("lesson", "")
	for l in Student.lessons_for(cat):
		list.add_child(_row(cat, l, l.id in tips))
		if pick.is_empty() and Student.lesson_open(cat, l.id) and not Student.lesson_state(cat, l.id).passed:
			pick = l.id
	if list.get_child_count() == 0:
		nothing_yet(list, "Nenhuma aula cadastrada para esta categoria.")
		return
	_detail = Ui.col(10)
	_detail.custom_minimum_size.x = 540
	row.add_child(_detail)
	_pick(pick if _rows.has(pick) else String(_rows.keys()[0]))


func _first_id(cat: String) -> String:
	var all := Student.lessons_for(cat)
	return "" if all.is_empty() else String(all[0].id)


static func _suggested(cat: String) -> Array:
	var out := []
	if Student.has_method("suggestions"):
		for s: Variant in Student.call("suggestions", cat):
			out.append(s.id if s is Dictionary else str(s))
	return out


func _progress(parent: Control, cat: String) -> void:
	var need := Law.lesson_minutes(cat, Student.state_id())
	var have := int(Student.cat(cat).minutes)
	var c := Ui.col(0)
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(c)
	if need == 0:
		c.add_child(Ui.para("A categoria ACC não exige aula. Treine se quiser.", Ui.T_BODY, Ui.MUTED))
		return
	c.add_child(Ui.label("%d de %d min de aula" % [mini(have, need), need]))
	c.add_child(StepBar.make(mini(have * 12 / need, 12), 12, Ui.GREEN, Ui.STEEL))


func _row(cat: String, l: Dictionary, tip: bool) -> Control:
	var st := Student.lesson_state(cat, l.id)
	var open := Student.lesson_open(cat, l.id)
	var sub := "%d min" % int(l.minutes)
	if l.get("optional", false):
		sub += ", opcional"
	if tip:
		sub += ", indicada para você"
	var b := ItemRow.make(l.title, sub, Fmt.lesson_icon(l), Ui.GREEN if open else Ui.MUTED)
	if int(st.times) > 0:
		b.note(str(int(st.best)), Ui.GREEN if st.passed else Ui.RED)
	if st.passed:
		b.sign_off("ok", Ui.GREEN)
	elif not open:
		b.sign_off("cadeado", Ui.MUTED, 26)
	b.pressed.connect(_pick.bind(l.id))
	_rows[l.id] = b
	return b


func _pick(id: String) -> void:
	_chosen = id
	for k: String in _rows:
		(_rows[k] as ItemRow).pick(k == id)
	Ui.clear(_detail)
	var cat: String = menu.cat
	var l := Catalog.get_def("lessons", id)
	var st := Student.lesson_state(cat, id)
	var open := Student.lesson_open(cat, id)
	var c := roll(_detail, 10)
	c.add_child(Ui.title(l.title, Ui.T_TITLE - 4))
	(c.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(Ui.para(l.get("desc", "")))
	var where := Catalog.get_def("maps", l.get("map", "pista"))
	c.add_child(Ui.para("%s, %s, %d min de curso." % [where.get("name", ""), Fmt.climate(l.get("climate", "dia")).to_lower(), int(l.minutes)], Ui.T_NOTE + 1, Ui.MUTED))
	if int(st.times) > 0:
		c.add_child(Ui.para("Melhor nota %d em %s." % [int(st.best), Fmt.count(int(st.times), "tentativa", "tentativas")], Ui.T_NOTE + 1, Ui.MUTED))
	var fixes := _fixes(l)
	if not fixes.is_empty():
		c.add_child(Ui.para("Treina: %s." % fixes, Ui.T_NOTE + 1, Ui.MUTED))
	var ids := SessionSetup.lesson_vehicles(cat, l)
	c.add_child(Ui.label("Veículo"))
	var cars := VehicleList.make(ids, SessionSetup.last_vehicle(cat))
	c.add_child(cars)
	_start = Ui.button("Começar a aula" if open else _why_locked(cat), "go", Vector2(0, 92))
	_start.disabled = not open
	_start.pressed.connect(func() -> void: menu.start(SessionSetup.lesson(cat, l, cars.chosen)))
	_detail.add_child(Ui.pad(_start, 8, 0, 16, 8))


func _why_locked(cat: String) -> String:
	return "Conclua a aula anterior" if Student.current_step(cat) in ["praticas", "exame", ""] else "Conclua a etapa que falta"


## Até três faltas que a aula ajuda a corrigir, escritas por extenso.
func _fixes(l: Dictionary) -> String:
	var out := PackedStringArray()
	for id: String in l.get("trains", []):
		var e := Law.infraction(id)
		if not e.is_empty() and out.size() < 3:
			out.append(String(e.title).to_lower())
	return "; ".join(out)
