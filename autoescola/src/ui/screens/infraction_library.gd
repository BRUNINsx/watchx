extends Page
## Biblioteca de infrações: busca, filtro por gravidade, motivo e jeito certo.

const PAGE := 24
const GRAVITIES := [["", "Todas"], ["leve", "Leve"], ["media", "Média"], ["grave", "Grave"], ["gravissima", "Gravíssima"]]

var _list: VBoxContainer
var _detail: VBoxContainer
var _find: LineEdit
var _gravity := ""
var _shown := 0
var _found: Array = []


func title() -> String:
	return "Biblioteca de infrações"


func tone() -> Color:
	return Ui.BLUE


func compose() -> void:
	var col := whole(Ui.col(8))
	var top := Ui.row(12)
	col.add_child(Ui.pad(top, 8, 8, 8, 0))
	_find = LineEdit.new()
	_find.placeholder_text = "Buscar por palavra ou artigo"
	_find.custom_minimum_size = Vector2(420, Ui.TOUCH)
	_find.clear_button_enabled = true
	_find.text_changed.connect(func(_t: String) -> void: _search())
	_find.text_submitted.connect(func(_t: String) -> void: _find.release_focus())
	top.add_child(_find)
	var seg := Choice.make(GRAVITIES, "")
	seg.changed.connect(func(g: String) -> void:
		_gravity = g
		_search())
	top.add_child(seg)
	var row := Ui.row(16)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(row)
	_list = roll(row, 8)
	_detail = Ui.col(0)
	_detail.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_detail)
	_search()
	if args.has("id"):
		_show_one(args.id)


static func plain(t: String) -> String:
	var s := t.to_lower()
	for p: Array in [["áàâã", "a"], ["éê", "e"], ["í", "i"], ["óôõ", "o"], ["ú", "u"], ["ç", "c"]]:
		for ch: String in p[0]:
			s = s.replace(ch, p[1])
	return s


func _search() -> void:
	var q := plain(_find.text.strip_edges())
	_found = Law.infractions().filter(func(e: Dictionary) -> bool:
		return (_gravity.is_empty() or e.gravity == _gravity) and (q.is_empty() or plain("%s %s %s" % [e.title, e.why, e.how]).contains(q) or String(e.art).to_lower().begins_with(q)))
	Ui.clear(_list)
	_shown = 0
	if _found.is_empty():
		_list.add_child(Ui.para("Nada encontrado. Tente outra palavra ou outra gravidade.", Ui.T_BODY, Ui.MUTED))
	else:
		_more()
		_show_one(_found[0].id)


## A lista cresce aos poucos: montar mais de cem linhas de uma vez trava o celular.
func _more() -> void:
	for e: Dictionary in _found.slice(_shown, _shown + PAGE):
		var b := ItemRow.make(e.title, "Art. %s, %s" % [e.art, Law.gravity_name(e.gravity)], "", Ui.BLUE)
		var mark := ColorRect.new()
		mark.color = Fmt.gravity_color(e.gravity)
		mark.custom_minimum_size = Vector2(8, 0)
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		b.lead(mark)
		b.pressed.connect(_show_one.bind(e.id))
		_list.add_child(b)
	_shown += PAGE
	if _shown < _found.size():
		var b := Ui.button("Mostrar mais %d" % mini(PAGE, _found.size() - _shown), "", Vector2(0, Ui.TOUCH))
		b.pressed.connect(func() -> void:
			b.queue_free()
			_more())
		_list.add_child(b)


func _show_one(id: String) -> void:
	Ui.clear(_detail)
	var e := Law.infraction(id)
	if e.is_empty():
		return
	var c := roll(_detail, 10)
	c.add_child(Ui.title(e.title, Ui.T_TITLE - 4))
	(c.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(Ui.label("Infração %s, CTB art. %s" % [Law.gravity_name(e.gravity), e.art], Ui.T_BODY, Fmt.gravity_color(e.gravity)))
	var w := card(c, 4)
	w.add_child(Ui.title("Por quê"))
	w.add_child(Ui.para(e.why))
	var h := card(c, 4)
	h.add_child(Ui.title("Como fazer certo"))
	h.add_child(Ui.para(e.how))
	var g := card(c, 6)
	for f: Array in [["No exame de direção", "+" + Fmt.points(Law.weight(e.gravity, Student.state_id()))],
			["Na CNH", Fmt.points(Law.cnh_points(e.gravity))], ["Multa", Fmt.money(Law.fine(id))]]:
		var r := Ui.row()
		g.add_child(r)
		r.add_child(Ui.para(f[0]))
		r.add_child(Ui.label(f[1]))
