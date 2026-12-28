extends Page
## Leitor de um módulo: uma ideia por página, placa ao lado quando houver, e voz.

var _m: Dictionary
var _page := 0
var _body: Control
var _bar: StepBar
var _prev: Button
var _next: Button
var _voice := false


func title() -> String:
	return String(_module().get("title", "Aula teórica"))


func _module() -> Dictionary:
	return Catalog.get_def("theory", args.get("module", ""))


func entry() -> Control:
	return _next


func compose() -> void:
	_m = _module()
	if _m.is_empty():
		nothing_yet(whole(Ui.col()), "Este módulo não está disponível.", "Ver os módulos", go.bind("theory"))
		return
	var col := whole(Ui.col(10))
	_body = Ui.col(0)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(_body)
	var foot := Ui.row(16)
	col.add_child(Ui.pad(foot, 8, 0, 8, 8))
	_prev = Ui.button("Anterior", "", Vector2(180, Ui.TOUCH))
	_prev.pressed.connect(_turn.bind(-1))
	foot.add_child(_prev)
	var listen := Ui.icon_button("mudo", "Ouvir a página")
	listen.pressed.connect(func() -> void:
		_voice = not _voice
		Ui.swap(listen, "som" if _voice else "mudo", "go" if _voice else "")
		if _voice: _speak()
		else: Voice.stop())
	foot.add_child(listen)
	_bar = StepBar.make(1, _m.pages.size(), Ui.GREEN, Ui.STEEL)
	_bar.size_flags_vertical = SIZE_SHRINK_CENTER
	foot.add_child(_bar)
	_next = Ui.button("Próxima", "go", Vector2(260, Ui.TOUCH))
	_next.pressed.connect(_turn.bind(1))
	foot.add_child(_next)
	tree_exiting.connect(Voice.stop)
	_show_page(int(args.get("page", 0)))


func _turn(by: int) -> void:
	if _page + by >= _m.pages.size():
		Student.mark_theory_read(_m.id)
		_finish()
		return
	_show_page(clampi(_page + by, 0, _m.pages.size() - 1))


## Módulo lido: segue para o próximo ou volta à lista.
func _finish() -> void:
	for m in Catalog.all("theory"):
		if m.id not in Student.d.theory_read:
			menu.refresh({"module": m.id})
			return
	go("theory")


func _show_page(n: int) -> void:
	_page = n
	Ui.clear(_body)
	var p: Dictionary = _m.pages[n]
	var row := Ui.row(28)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_child(row)
	var c := roll(row, 14)
	c.add_child(Ui.title(p.title, Ui.T_TITLE))
	(c.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(Ui.para(p.text, 25))
	for b: String in p.get("bullets", []):
		var r := Ui.row(14)
		c.add_child(r)
		var dot := ColorRect.new()
		dot.color = Ui.GREEN
		dot.custom_minimum_size = Vector2(16, 6)
		dot.size_flags_vertical = SIZE_SHRINK_BEGIN
		r.add_child(Ui.pad(dot, 0, 13, 0, 0))
		r.add_child(Ui.para(b, 24))
	var code := String(p.get("sign", "") if p.get("sign") != null else "")
	if RoadSign.exists(code):
		var s := Ui.col(10)
		s.custom_minimum_size.x = 330
		s.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(s)
		var sign := RoadSign.make(code, 270)
		sign.size_flags_horizontal = SIZE_SHRINK_CENTER
		s.add_child(sign)
		var l := Ui.para("%s, %s" % [code, RoadSign.title_of(code).to_lower()], Ui.T_NOTE + 1, Ui.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.add_child(l)
	_bar.set_done(n + 1)
	_prev.disabled = n == 0
	_next.text = "Concluir módulo" if n == _m.pages.size() - 1 else "Próxima"
	if _voice:
		_speak()


func _speak() -> void:
	var p: Dictionary = _m.pages[_page]
	Voice.stop()
	Voice.speak(&"instrutor", "%s. %s %s" % [p.title, p.text, ". ".join(PackedStringArray(p.get("bullets", [])))])
