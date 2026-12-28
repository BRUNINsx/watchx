extends "res://tests/ui_run.gd"
## A vida inteira de um aluno só com toques, sempre pelo botão que o jogo indica.
## Dentro do carro, quem encerra a sessão é o teste: dirigir de verdade é coberto
## por test_aulas_todas e test_exame_ciclo.

var log_: Array = []


func _here() -> String:
	return menu.here()


## Uma passada: Início, botão Iniciar, e resolve a tela em que cair.
func _step(cat: String) -> String:
	menu.home()
	await t.process_frame
	var step := Student.current_step(cat)
	if not await tap("Iniciar"):
		return "sem botão Iniciar"
	match _here():
		"school":
			if not await tap("Fazer agora"):
				return "recepção sem 'Fazer agora' em %s" % step
		"reader":
			for i in 40:
				if _here() != "reader" or Student.theory_course_done():
					break
				if not await tap("Concluir módulo") and not await tap("Próxima"):
					return "leitor sem botão"
		"quiz":
			await _theory(true)
		"lessons":
			if not await _lesson():
				return "aula não abriu"
		"practice":
			return "exame"
		_:
			return "tela inesperada: " + _here()
	return ""


func _theory(right: bool) -> void:
	await tap("Começar o exame")
	var q: Page = menu.page
	for i in q.paper.items.size():
		var good := int(q.paper.items[i].answer)
		var pick := good if right else (good + 1) % 4
		await tap(String(q.paper.items[i].options[pick]))
		if i < q.paper.items.size() - 1:
			await tap("Próxima")
	await tap("Revisar e entregar")
	await tap("Entregar a prova")
	if Placard.top:
		await tap((Placard.top._buttons[-1] as Button).text, Placard.top)


func _lesson() -> bool:
	if not await tap("Começar a aula") or not await _wait_session():
		return false
	_end({"result": "concluida", "score": 90, "comments": [], "goals": []})
	return await _wait_menu() and menu.here() == "report"


## Resolve tudo até o exame de direção. Devolve as etapas vencidas, na ordem.
func _walk(cat: String) -> Array:
	var did: Array = []
	for i in 60:
		var step := Student.current_step(cat)
		var got := await _step(cat)
		if got == "exame":
			return did
		if got != "":
			did.append("PAROU: " + got)
			return did
		if Student.current_step(cat) != step:
			did.append(step)
	did.append("PAROU: não anda")
	return did


func _enroll(title: String, cat: String) -> bool:
	menu.home()
	await t.process_frame
	await tap("Autoescola")
	await tap(title)
	return await tap("Fazer matrícula") and Student.enrolled(cat)


## Começa a prova oficial e termina como pedido. `faults`: faltas de verdade.
func _exam(result: String, faults: Array = []) -> bool:
	if not await tap("Começar o exame") or not await _wait_session():
		return false
	if Game.session.config.kind != "exame":
		return false
	for i in 3:
		await t.process_frame
	await tap("Estou pronto", Game.session.hud) if Game.session.hud else Game.session.mode.answer("inicio", "pronto")
	for id: String in faults:
		Game.session.law.commit(id, "", 0.0)
	await t.process_frame
	if result == "desiste":
		Game.session.mode.quit()
	else:
		Game.session.mode.phase = ExamMode.Phase.END
		Game.session.mode.answer("fim", "ok")
	return await _wait_menu() and menu.here() == "report"


## `first`: categoria de estreia; depois tira a outra e segue para C, D e E.
func carreira(first: String) -> bool:
	var other := "A" if first == "B" else "B"
	var names := {"A": "Motocicletas", "B": "Automóveis", "C": "Caminhões", "D": "Ônibus", "E": "Articulados"}
	Student.reset()
	await _open_menu()
	var edit: LineEdit = _all(menu, "LineEdit")[0]
	edit.text = "Joana"
	edit.text_changed.emit("Joana")
	t.check(await tap("Criar ficha") and _here() == "home", first + ": cadastro")
	t.check(await _enroll(names[first], first), first + ": matrícula pela recepção")
	var did := await _walk(first)
	t.check(did == ["teorico_curso", "biometria", "psicologica", "medico", "toxicologico", "teorico_exame", "praticas"], "%s: etapas na ordem da lei %s" % [first, did])
	t.check(_here() == "practice" and Student.can_take_exam(first).ok, first + ": Iniciar leva ao exame de direção")
	# Reprovação: relatório, aulas, simulado, reteste gratuito.
	t.check(await _exam("fim", ["208_pare", "214_I"]) and Game.last_report.is_empty(), first + ": exame com 12 pontos termina no relatório")
	t.check(not Student.licensed(first) and Student.d.history[0].result == "reprovado", first + ": reprovado")
	t.check(not Student.suggestions(first).is_empty() and _button(Student.suggestions(first)[0].title) != null, first + ": relatório indica aulas")
	t.check(not Student.can_take_exam(first).ok, first + ": reteste só depois de treinar")
	t.check(await tap("Treinar nas aulas") and _here() == "lessons", first + ": relatório leva às aulas")
	t.check(await _lesson(), first + ": aula de reforço")
	menu.home()
	await t.process_frame
	await tap("Iniciar")
	t.check(_here() == "practice" and _button("Começar o exame") != null and Student.next_fee(first, "exame") == 0, first + ": reteste aberto e gratuito (Res. 1.020, art. 47)")
	t.check(await _exam("desiste"), first + ": desistir no meio abre o relatório")
	t.check(Student.d.history[0].result == "nao_concluido", first + ": não concluído registrado")
	t.check(await tap("Fazer um simulado") and _here() == "practice", first + ": relatório leva ao simulado")
	t.check(await tap("Começar o simulado") and await _wait_session() and Game.session.config.kind == "simulado", first + ": simulado abre")
	_end({"result": "aprovado", "points": 0, "comments": []})
	await _wait_menu()
	t.check(await tap("Marcar o exame"), first + ": simulado leva ao exame")
	t.check(await _exam("fim") and Student.licensed(first), first + ": aprovado")
	t.check(await tap("Ver o documento") and _here() == "documents", first + ": documento")
	# Adição.
	t.check(await _enroll(names[other], other), other + ": matrícula")
	did = await _walk(other)
	t.check(did == ["praticas"], "%s: adição pede só aula e exame %s" % [other, did])
	t.check(await _exam("fim") and Student.licensed(other), other + ": aprovado na adição")
	# Mudança: o calendário libera.
	for cat: String in ["C", "D", "E"]:
		menu.home()
		await t.process_frame
		await tap("Autoescola")
		await tap(names[cat])
		if cat != "E":                   # A espera da D já cobre a da E.
			t.check(_button("Fazer matrícula").disabled, cat + ": fechada antes do prazo")
		await tap("Calendário")
		for i in 6:
			if Student.can_enroll(cat).ok or not await tap("Matrícula na categoria " + cat):
				break
		t.check(Student.can_enroll(cat).ok, cat + ": calendário libera a matrícula no prazo")
		t.check(await _enroll(names[cat], cat), cat + ": matrícula")
		did = await _walk(cat)
		t.check(did.slice(-1) == ["praticas"] and "toxicologico" in did, "%s: etapas %s" % [cat, did])
		t.check(await _exam("fim") and Student.licensed(cat) and Student.cat(cat).definitive, cat + ": aprovado, CNH")
	return true
