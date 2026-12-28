extends Page
## Simulado e exame teórico: regras, prova com relógio, revisão e resultado.
## No simulado a resposta vem na hora; no exame, só no fim.

enum At { INTRO, RUN, REVIEW, RESULT }

var paper: QuizPaper
var at := At.INTRO
var index := 0
var approved := false
var _official := false
var _cat := ""
var _root: VBoxContainer
var _clock: Label
var _shown_s := -1


func title() -> String:
	return "Exame teórico" if args.get("official", false) else "Simulado teórico"


func compose() -> void:
	_official = args.get("official", false)
	_cat = args.get("cat", "")
	_root = whole(Ui.col(10))
	set_process(false)
	_intro()


func _clear(state: At) -> void:
	at = state
	Ui.clear(_root)
	_clock = null


func leaving() -> bool:
	if at not in [At.RUN, At.REVIEW]:
		return false
	_leave()
	return true


func _leave() -> void:
	var text := "As respostas deste simulado serão descartadas."
	if _official:
		text = "O exame em andamento não é corrigido nem conta como tentativa. Você começa outro quando quiser."
	if await Placard.confirm(menu, "Sair da prova?", text, "Sair da prova", "stop", "Continuar"):
		at = At.INTRO
		set_process(false)
		menu.back()


# --- Regras -------------------------------------------------------------------------

func _intro() -> void:
	_clear(At.INTRO)
	var rules := Law.theory(Student.state_id())
	var c := roll(_root, 12)
	if _official and not Student.can_take_theory(_cat):
		nothing_yet(c, "O exame teórico abre depois do curso teórico e das etapas de saúde.", "Ver as etapas", go.bind("school"))
		return
	var bank := Catalog.all("questions")
	var n := mini(int(rules.questions), bank.size())
	if n == 0:
		nothing_yet(c, "O banco de questões não está nesta instalação.")
		return
	var box := card(c, 6, 26)
	box.add_child(Ui.title("Como funciona"))
	for f: Array in [["Questões", str(n)], ["Mínimo para passar", Fmt.count(int(rules.pass), "acerto", "acertos")], ["Tempo", Fmt.duration(float(rules.minutes) * 60.0)],
			["Resposta certa", "só no fim" if _official else "na hora, com explicação"]]:
		var r := Ui.row()
		box.add_child(r)
		r.add_child(Ui.para(f[0], 24))
		r.add_child(Ui.label(f[1], 24))
	if _official:
		var fee := Student.next_fee(_cat, "teorico")
		var r := Ui.row()
		box.add_child(r)
		r.add_child(Ui.para("Taxa simulada", 24))
		r.add_child(Ui.label("gratuita nesta tentativa" if fee == 0 else Fmt.money(fee), 24))
	box.add_child(Ui.para("Base: %s." % rules.basis, Ui.T_NOTE, Ui.MUTED))
	c.add_child(Ui.para("Questões próprias do jogo, com o artigo citado. Não são do banco oficial.", Ui.T_NOTE + 1, Ui.MUTED))
	var b := Ui.button("Começar o exame" if _official else "Começar o simulado", "go", Vector2(360, 92))
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.pressed.connect(begin)
	c.add_child(b)


func begin() -> void:
	var rules := Law.theory(Student.state_id())
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	paper = QuizPaper.make(Catalog.all("questions"), int(rules.questions), float(rules.minutes), rng)
	paper.official = _official
	set_process(true)
	_question(0)


# --- Prova --------------------------------------------------------------------------

func _process(delta: float) -> void:
	paper.time_left -= delta
	var s := int(ceilf(paper.time_left))
	if s == _shown_s:
		return
	_shown_s = s
	if _clock:
		_clock.text = Fmt.clock(paper.time_left)
		if s <= 300:
			_clock.add_theme_color_override("font_color", Ui.RED)
	if paper.time_left <= 0.0:
		if Placard.top:
			Placard.top.answer(false)
		deliver()


func _status_row(left: String) -> HBoxContainer:
	var top := Ui.row(14)
	_root.add_child(Ui.pad(top, 8, 6, 8, 0))
	top.add_child(Ui.title(left, Ui.T_HEAD - 3))
	top.add_child(Ui.push())
	top.add_child(Ui.icon("relogio", 28))
	_clock = Ui.title(Fmt.clock(paper.time_left), Ui.T_HEAD - 3)
	_clock.custom_minimum_size.x = 92
	top.add_child(_clock)
	return top


func _question(i: int) -> void:
	_clear(At.RUN)
	index = i
	var q := paper.items[i]
	_status_row("Questão %d de %d" % [i + 1, paper.items.size()])
	var row := Ui.row(20)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	_root.add_child(row)
	var c := roll(row, 10)
	c.add_child(Ui.para(q.text, 26, Ui.BLACK, 700))
	var shown := not _official and paper.answers[i] >= 0
	for k in q.options.size():
		c.add_child(_option(i, k, shown))
	if shown:
		notice(c, "%s %s (%s)" % ["Certo." if paper.is_right(i) else "Não é essa.", q.why, q.art], "ok" if paper.is_right(i) else "aviso", "go" if paper.is_right(i) else "warn")
	var code := str(q.get("sign", ""))
	if RoadSign.exists(code):
		var sign := RoadSign.make(code, 230, str(q.get("value", "")))
		sign.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(Ui.pad(sign, 0, 0, 20, 0))
	var foot := Ui.row(12)
	_root.add_child(Ui.pad(foot, 8, 0, 8, 8))
	var prev := Ui.button("Anterior", "", Vector2(180, Ui.TOUCH))
	prev.disabled = i == 0
	prev.pressed.connect(_question.bind(i - 1))
	foot.add_child(prev)
	foot.add_child(Ui.push())
	var rev := Ui.button("Revisar e entregar", "", Vector2(280, Ui.TOUCH))
	rev.pressed.connect(review)
	foot.add_child(rev)
	var next := Ui.button("Próxima", "go", Vector2(220, Ui.TOUCH))
	next.disabled = i == paper.items.size() - 1
	next.pressed.connect(_question.bind(i + 1))
	foot.add_child(next)


func _option(i: int, k: int, shown: bool) -> Control:
	var q := paper.items[i]
	var mine := paper.answers[i] == k
	var b := ItemRow.make(q.options[k], "", "", Ui.GREEN)
	var letter := Ui.title("ABCDEF"[k], 26, Ui.GREEN)
	letter.custom_minimum_size.x = 34
	letter.size_flags_vertical = SIZE_SHRINK_CENTER
	letter.mouse_filter = MOUSE_FILTER_IGNORE
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.lead(letter)
	if shown and k == int(q.answer):
		b.sign_off("ok", Ui.GREEN)
	elif shown and mine:
		b.tone = Ui.RED
		b.sign_off("fechar", Ui.RED)
	b.pick(mine)
	if not shown:
		b.pressed.connect(choose.bind(k))
	else:
		b.focus_mode = FOCUS_NONE
		b.mouse_filter = MOUSE_FILTER_IGNORE
	return b


func choose(k: int) -> void:
	paper.answers[index] = k
	_question(index)


# --- Revisão e resultado ------------------------------------------------------------

func review() -> void:
	_clear(At.REVIEW)
	var missing := paper.answers.count(-1)
	_status_row("Revisão")
	var c := roll(_root, 12)
	if missing > 0:
		notice(c, "%s sem resposta. Em branco conta como erro." % Fmt.count(missing, "questão", "questões"))
	else:
		c.add_child(Ui.para("Todas respondidas. Toque num número para voltar à questão."))
	var g := GridContainer.new()
	g.columns = 10
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	c.add_child(g)
	for i in paper.items.size():
		var b := Ui.button(str(i + 1), "go" if paper.answers[i] >= 0 else "", Vector2(100, Ui.TOUCH))
		b.accessibility_name = "Questão %d, %s" % [i + 1, "respondida" if paper.answers[i] >= 0 else "em branco"]
		b.pressed.connect(_question.bind(i))
		g.add_child(b)
	var foot := Ui.row(12)
	_root.add_child(Ui.pad(foot, 8, 0, 8, 8))
	var backb := Ui.button("Voltar às questões", "", Vector2(280, Ui.TOUCH))
	backb.pressed.connect(func() -> void: _question(maxi(paper.answers.find(-1), 0)))
	foot.add_child(backb)
	foot.add_child(Ui.push())
	var b := Ui.button("Entregar a prova", "go", Vector2(300, Ui.TOUCH))
	b.pressed.connect(_ask_deliver)
	foot.add_child(b)


func _ask_deliver() -> void:
	var missing := paper.answers.count(-1)
	if missing == 0 or await Placard.confirm(menu, "Entregar com questões em branco?", "Faltam %d. Elas contam como erro." % missing, "Entregar", "warn", "Voltar"):
		if at == At.REVIEW:
			deliver()


func deliver() -> void:
	set_process(false)
	var need := int(Law.theory(Student.state_id()).pass)
	approved = paper.right() >= need
	if _official:
		approved = Student.record_theory(_cat, paper.right(), paper.items.size(), paper.wrong_ids())
	_clear(At.RESULT)
	QuizResult.fill(self, _root, paper, need, approved)
