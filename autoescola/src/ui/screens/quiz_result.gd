class_name QuizResult
extends RefCounted
## Resultado da prova teórica: placa com os acertos e a explicação de cada erro.


static func fill(screen: Page, root: Control, paper: QuizPaper, need: int, approved: bool) -> void:
	var row := Ui.row(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(row)
	var tone := Ui.GREEN if approved else Ui.RED
	var made := Ui.panel(SignBox.make(tone, Ui.WHITE, 18, 7, 4).margin(30), 6)
	(made[0] as Control).custom_minimum_size.x = 400
	row.add_child(Ui.pad(made[0], 0, 8, 0, 8))
	var c: VBoxContainer = made[1]
	var verdict := "Aprovado" if approved else "Reprovado"
	if not paper.official:
		verdict = "Você passaria" if approved else "Ainda não passaria"
	c.add_child(Ui.title(verdict, Ui.T_TITLE, Ui.WHITE))
	(c.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(Ui.title("%d de %d" % [paper.right(), paper.items.size()], 68, Ui.WHITE))
	c.add_child(Ui.para("O mínimo é %d acertos." % need, Ui.T_BODY, Ui.WHITE))
	c.add_child(Ui.push(true))
	if paper.official and approved:
		_button(c, "Próxima etapa", "warn", screen.menu.home)
	else:
		_button(c, "Fazer outra", "warn", screen.menu.refresh)
	_button(c, "Aulas teóricas", "", screen.go.bind("theory"))
	var list := screen.roll(row, 10)
	var wrong := range(paper.items.size()).filter(func(i: int) -> bool: return not paper.is_right(i))
	if wrong.is_empty():
		list.add_child(Ui.title("Nenhum erro"))
		list.add_child(Ui.para("Você acertou todas as questões."))
		return
	list.add_child(Ui.title("O que rever"))
	for i: int in wrong:
		var q := paper.items[i]
		var b := screen.card(list, 6)
		b.add_child(Ui.para("%d. %s" % [i + 1, q.text], Ui.T_BODY, Ui.BLACK, 700))
		b.add_child(Ui.para("Sua resposta: %s" % (q.options[paper.answers[i]] if paper.answers[i] >= 0 else "em branco"), Ui.T_BODY, Ui.RED))
		b.add_child(Ui.para("Certo: %s" % q.options[int(q.answer)], Ui.T_BODY, Ui.GREEN, 700))
		b.add_child(Ui.para("%s (%s)" % [q.why, q.art], Ui.T_NOTE + 1, Ui.MUTED))


static func _button(parent: Control, text: String, kind: String, do: Callable) -> void:
	var b := Ui.button(text, kind, Vector2(0, Ui.TOUCH))
	b.pressed.connect(do)
	parent.add_child(b)
