extends Page
## Cadastro do aluno. O campo de nome fica no alto porque o teclado do celular
## cobre a metade de baixo.

var _name: LineEdit
var _age := 18
var _age_label: Label
var _state := "BR"
var _state_button: Button
var _note: Label
var _ok: Button


func bare() -> bool:
	return true


func compose() -> void:
	var row := whole(Ui.row(24)) as HBoxContainer
	var side := Ui.panel(SignBox.make(Ui.GREEN, Ui.WHITE, 22, 9, 5).margin(34), 14)
	(side[0] as Control).custom_minimum_size.x = 400
	row.add_child(Ui.pad(side[0], 0, 8, 0, 8))
	var s: VBoxContainer = side[1]
	s.add_child(Ui.icon("escola", 96, Ui.WHITE))
	(s.get_child(0) as Control).size_flags_horizontal = SIZE_SHRINK_BEGIN
	var t := Ui.title("Autoescola 3D", 44, Ui.WHITE)
	s.add_child(t)
	s.add_child(Ui.para("Você começa do zero: matrícula, curso teórico, exames, aulas na pista e prova de direção na rua.", Ui.T_BODY, Ui.WHITE))
	s.add_child(Ui.push(true))
	s.add_child(Ui.para("As regras seguem a Resolução CONTRAN 1.020/2025. O jogo é um treino e não substitui o curso de verdade.", Ui.T_NOTE, Ui.WHITE))
	var right := Ui.col(0)
	Ui.wide(right)
	row.add_child(right)
	var form := roll(right, 14)
	form.add_child(Ui.title("Ficha do aluno", Ui.T_TITLE))
	form.add_child(Ui.label("Nome"))
	_name = LineEdit.new()
	_name.max_length = 24
	_name.placeholder_text = "Como o instrutor vai chamar você"
	_name.custom_minimum_size.y = Ui.TOUCH
	_name.accessibility_name = "Nome"
	_name.text_changed.connect(func(_t: String) -> void: _refresh())
	_name.text_submitted.connect(func(_t: String) -> void: _name.release_focus())
	form.add_child(_name)
	var two := Ui.row(24)
	form.add_child(two)
	var a := Ui.col(6)
	two.add_child(a)
	a.add_child(Ui.label("Idade"))
	a.add_child(_age_row())
	var b := Ui.col(6)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	two.add_child(b)
	b.add_child(Ui.label("Estado"))
	_state_button = Ui.button("", "", Vector2(0, Ui.TOUCH))
	_state_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	Ui.mark(_state_button, "mapa")
	_state_button.pressed.connect(_pick_state)
	b.add_child(_state_button)
	_note = Ui.para("", Ui.T_NOTE + 1, Ui.MUTED)
	form.add_child(_note)
	_ok = Ui.button("Criar ficha", "go", Vector2(300, 92))
	_ok.size_flags_horizontal = SIZE_SHRINK_END
	_ok.pressed.connect(_create)
	var path := card(form, 10)
	path.add_child(Ui.title("O que vem pela frente", 24))
	var steps := Ui.row(8)
	path.add_child(steps)
	for item: Array in [["prancheta", "Matrícula e exames de saúde"], ["livro", "Curso e prova teórica"], ["volante", "Aulas de direção"], ["documento", "Exame e permissão"]]:
		var one := Ui.col(6)
		Ui.wide(one)
		one.add_child(Ui.badge(item[0], Ui.GREEN, 52))
		one.add_child(Ui.centered(Ui.para(item[1], Ui.T_NOTE)))
		steps.add_child(one)
	right.add_child(Ui.pad(_ok, 8, 0, 16, 10))
	_refresh()


func _age_row() -> Control:
	var r := Ui.row(8)
	var less := Ui.icon_button("menos", "Diminuir idade")
	less.pressed.connect(_step_age.bind(-1))
	r.add_child(less)
	_age_label = Ui.title("18", Ui.T_TITLE)
	_age_label.custom_minimum_size.x = 70
	_age_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_child(_age_label)
	var more := Ui.icon_button("mais", "Aumentar idade")
	more.pressed.connect(_step_age.bind(1))
	r.add_child(more)
	return r


func _step_age(by: int) -> void:
	_age = clampi(_age + by, 18, 90)
	_refresh()


func _refresh() -> void:
	_age_label.text = str(_age)
	_state_button.text = String(Law.state(_state).name)
	_note.text = Law.state_note(_state)
	_ok.disabled = _name.text.strip_edges().length() < 2
	_ok.text = "Escreva seu nome" if _ok.disabled else "Criar ficha"


func _pick_state() -> void:
	var id: String = await StateList.choose(menu, _state)
	if is_inside_tree():
		_state = id
		_refresh()


func _create() -> void:
	Student.create(_name.text, _state, _age, {})
	menu.cat = ""
	menu.home()
