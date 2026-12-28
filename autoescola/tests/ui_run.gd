class_name UiRun
extends RefCounted
## Corpo dos testes de interface. Fica fora do arquivo de teste porque os autoloads
## só existem depois que a árvore nasce.

var t: TestBase
var menu: MainMenu


func setup(test: TestBase) -> UiRun:
	t = test
	return self


func _open_menu() -> void:
	Game.mode = Game.Mode.MENU
	menu = load(Game.MENU_SCENE).instantiate()
	t.root.add_child(menu)
	t.current_scene = menu
	await t.process_frame


func _all(node: Node, kind: String) -> Array:
	return node.find_children("*", kind, true, false)


func _button(text: String, inside: Node = null) -> BaseButton:
	for b: BaseButton in _all(inside if inside else menu, "BaseButton"):
		if b.is_visible_in_tree() and (b.accessibility_name.begins_with(text) or (b is Button and (b as Button).text.begins_with(text))):
			return b
	return null


## O utilitário já liga o som em todo botão: a ação de verdade é a segunda ligação.
func _dead() -> Array:
	var out := []
	for b: BaseButton in _all(menu, "BaseButton"):
		if b.is_visible_in_tree() and not b.disabled and b.pressed.get_connections().size() < 2 and not b.get_parent() is ItemRow:
			out.append((b as Button).text if b is Button else b.name)
		elif b.get_parent() is ItemRow and (b.get_parent() as ItemRow).pressed.get_connections().is_empty():
			out.append(b.accessibility_name)
	return out


func _visit(ids: Array, who: String) -> void:
	for id: String in ids:
		menu.open(id)
		for i in 3:
			await t.process_frame
		var dead := _dead()
		t.check(menu.here() == id and menu.page.get_child_count() > 0 and dead.is_empty(), "%s: %s abre. Botões sem ação: %s" % [who, id, dead])


func telas_aluno_novo() -> bool:
	Student.reset()
	await _open_menu()
	t.check(menu.here() == "signup", "sem aluno, abre o cadastro")
	Student.create("Teste", "SP", 20, {})
	menu.home()
	await _visit(MainMenu.PAGES.keys().filter(func(p: String) -> bool: return p not in ["report", "reader", "signup"] and ResourceLoader.exists("res://src/ui/screens/%s.gd" % MainMenu.PAGES[p])), "novo")
	menu.free()
	return true


func telas_aluno_adiantado() -> bool:
	Student.reset()
	Student.create("Teste", "RJ", 30, {})
	Student.d.cats["B"] = {"steps": ["requerimento", "biometria", "psicologica", "medico", "toxicologico", "teorico_exame"], "minutes": 200, "lessons": {},
		"theory_tries": 1, "exam_tries": 1, "theory_best": 24, "sims": 1, "licensed_day": 60, "definitive": true, "needs_training": false}
	Student.d.day = 500
	Student.enroll("A")
	await _open_menu()
	await _visit(MainMenu.PAGES.keys().filter(func(p: String) -> bool: return p not in ["report", "reader", "signup"] and ResourceLoader.exists("res://src/ui/screens/%s.gd" % MainMenu.PAGES[p])), "adiantado")
	menu.open("reader", {"module": Catalog.ids("theory")[0]})
	await t.process_frame
	t.check(_dead().is_empty(), "leitor de teoria abre")
	menu.free()
	return true


# --- Toque de verdade ----------------------------------------------------------------

func finger(at: Vector2, down: bool, index := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = down
	t.root.push_input(e, true)
	await t.process_frame


func drag(from: Vector2, to: Vector2, index := 0) -> void:
	for i in 6:
		var e := InputEventScreenDrag.new()
		e.index = index
		e.position = from.lerp(to, (i + 1) / 6.0)
		e.relative = (to - from) / 6.0
		t.root.push_input(e, true)
	await t.process_frame


## Toca no botão pelo texto; rola a lista até ele, como a pessoa faria.
func tap(text: String, inside: Node = null) -> bool:
	var b := _button(text, inside)
	if b == null or b.disabled:
		return false
	var p := b.get_parent()
	while p and not p is ScrollContainer:
		p = p.get_parent()
	if p:
		(p as ScrollContainer).ensure_control_visible(b)
		await t.process_frame
	var at := b.get_global_transform_with_canvas() * (b.size * 0.5)
	await finger(at, true)
	await finger(at, false)
	for i in 3:
		await t.process_frame
	return true


func _wait_session() -> bool:
	for i in 1500:
		await t.process_frame
		if Game.mode == Game.Mode.SESSION and Game.session and Game.session.running:
			return true
	return false


func _wait_menu() -> bool:
	for i in 200:
		await t.process_frame
		if t.current_scene is MainMenu and is_instance_valid(t.current_scene):
			menu = t.current_scene
			return true
	return false


func _end(more: Dictionary) -> void:
	Game.session.mode.finish(Game.session.base_report().merged(more, true))


## Só com o dedo: ficha, matrícula, aula, relatório e exame.
func fluxo_completo() -> bool:
	Student.reset()
	await _open_menu()
	var edit: LineEdit = _all(menu, "LineEdit")[0]
	edit.text = "Joana"                      # O teclado do sistema não existe no teste.
	edit.text_changed.emit("Joana")
	t.check(await tap("Criar ficha") and Student.created() and menu.here() == "home", "ficha criada com um toque; abre o início")
	t.check(await tap("Autoescola") and menu.here() == "school", "início leva à recepção")
	await tap("Carro")
	await tap("Fazer matrícula")
	if Placard.top:
		await tap(((Placard.top._buttons[-1]) as Button).text, Placard.top)
	t.check("B" in NextStep.enrolled(), "matrícula em B")
	Student.d.theory_read = Catalog.ids("theory").duplicate()
	Student.d.cats.B.steps = ["requerimento", "biometria", "psicologica", "medico", "toxicologico", "teorico_exame"]
	menu.cat = "B"
	menu.home()
	await t.process_frame
	t.check(await tap("Aulas práticas") and menu.here() == "lessons", "início leva às aulas práticas")
	var first: Dictionary = Catalog.all("lessons").filter(func(l: Dictionary) -> bool: return "B" in l.cats)[0]
	await tap(first.title)
	var started := await tap("Começar")
	t.check(started, "a primeira aula tem botão de começar %s" % ("" if started else str([first.id, Student.current_step("B"), Student.lesson_open("B", first.id), _all(menu.page, "Button").slice(-3).map(func(b: Button) -> String: return b.text)])))
	t.check(await _wait_session(), "a aula abre")
	if Game.session == null:
		return true
	t.check(Game.session.config.kind == "aula" and Game.session.config.lesson == first.id, "aula certa: %s" % first.id)
	_end({"result": "concluida", "score": 80, "comments": [], "goals": []})
	t.check(await _wait_menu() and menu.here() == "report", "ao terminar, abre o relatório")
	Student.d.cats.B.minutes = 5000
	menu.home()
	await t.process_frame
	t.check(await tap("Exames") and menu.here() == "practice", "início leva ao exame de direção")
	t.check(await tap("Começar") or await tap("Fazer") or await tap("Iniciar"), "exame liberado tem botão")
	if Placard.top:
		await tap(((Placard.top._buttons[-1]) as Button).text, Placard.top)
	t.check(await _wait_session() and Game.session.config.kind == "exame", "o exame abre")
	if Game.session:
		_end({"result": "aprovado", "points": 0, "comments": [], "goals": []})
		t.check(await _wait_menu() and menu.here() == "report", "fim do exame abre o relatório")
	return true


# --- HUD -----------------------------------------------------------------------------

func _drive(vehicle: String, kind := "livre") -> Hud:
	Game.start_session({"kind": kind, "cat": "B", "vehicle": vehicle, "map": "pista", "climate": "dia", "traffic": 0.0, "peds": 0.0, "hud": true, "sandbox": kind == "livre"})
	await _wait_session()
	for i in 3:
		await t.process_frame
	return Game.session.hud


func hud_por_veiculo() -> bool:
	for c: Array in [["hatch_manual", [&"clutch", &"gate", &"handbrake", &"wipers"], [&"selector", &"lean", &"front_brake"]],
			["eletrico", [&"selector", &"handbrake"], [&"clutch", &"gate", &"gear_up"]],
			["moto_street", [&"clutch", &"front_brake", &"lean", &"gear_up", &"horn"], [&"gate", &"handbrake", &"wipers"]],
			["scooter", [&"front_brake", &"lean"], [&"clutch", &"gear_up", &"selector"]],
			["caminhao_truck", [&"clutch", &"gear_up", &"gear_down"], [&"gate", &"selector"]]]:
		var h: Hud = await _drive(c[0])
		var ids: Array = h.deck.parts.keys()
		t.check(c[1].all(func(i: StringName) -> bool: return i in ids) and not c[2].any(func(i: StringName) -> bool: return i in ids), "%s tem só os controles dele: %s" % [c[0], ids])
		var clash := []
		for a: StringName in ids:
			for b: StringName in ids:
				if a < b and Rect2(h.deck.parts[a].position, h.deck.parts[a].size).grow(-2).intersects(Rect2(h.deck.parts[b].position, h.deck.parts[b].size)):
					clash.append([a, b])
		t.check(clash.is_empty(), "%s: nada se sobrepõe %s" % [c[0], clash])
	return true


func hud_dedos() -> bool:
	var h: Hud = await _drive("hatch_manual")
	var s := Game.session
	s.cabin.auto()
	for i in 3:
		await t.process_frame
	var mid := func(id: StringName) -> Vector2:
		var p: TouchPart = h.deck.parts[id]
		return p.get_global_transform_with_canvas() * (p.size * 0.5)
	var gas: Vector2 = mid.call(&"throttle")
	var clutch: Vector2 = mid.call(&"clutch")
	var wheel: Vector2 = mid.call(&"wheel")
	await finger(gas, true, 0)
	await finger(clutch + Vector2(0, -60), true, 1)
	await finger(wheel + Vector2(0, -85), true, 2)
	await drag(wheel + Vector2(0, -85), wheel + Vector2(85, 0), 2)
	t.check(Controls.pedal(&"throttle") > 0.3 and Controls.pedal(&"throttle") < 0.8, "meio pedal = meio curso (%.2f)" % Controls.pedal(&"throttle"))
	t.check(Controls.pedal(&"clutch") > 0.95, "embreagem no fundo com o segundo dedo")
	t.check(Controls.steer() > 0.2, "terceiro dedo gira o volante para a direita (%.2f)" % Controls.steer())
	await t.sim(0.5)
	# Abre a alavanca e leva à primeira, com a embreagem no fundo.
	var gate: PartGears = h.deck.parts[&"gate"]
	var knob: Vector2 = mid.call(&"gate")
	await finger(knob, true, 3)
	t.check(gate.open, "tocar na alavanca abre o H")
	var one: Vector2 = gate.get_global_transform_with_canvas() * gate.spot(1)
	await drag(knob, one, 3)
	await finger(one, false, 3)
	t.check(s.vehicle.gear == 1 and not gate.open, "arrastar até o 1 engata a primeira")
	await finger(gas, false, 0)
	await finger(wheel, false, 2)
	await finger(clutch, false, 1)
	await t.sim(1.2)
	t.check(Controls.pedal(&"throttle") == 0.0 and Controls.pedal(&"clutch") == 0.0 and absf(Controls.steer()) < 0.01, "soltos, pedais e volante voltam")
	var left: Vector2 = mid.call(&"blinker_left")
	await finger(left, true)
	await finger(left, false)
	t.check(s.vehicle.blinker == -1, "botão liga a seta esquerda")
	# Foco na cabine esconde os controles; "Pronto" devolve.
	s.cabin.focus("espelho_l")
	for i in 3:
		await t.process_frame
	t.check(not (h.deck.parts[&"wheel"] as Control).visible and h.cabin_panel._bar.visible, "peça em foco: volante sai, painel de ajuste entra")
	var turn := _button("Para a esquerda", h)
	var at := turn.get_global_transform_with_canvas() * (turn.size * 0.5)
	var was: Dictionary = s.cabin.state.to_dict().duplicate(true)
	await finger(at, true)
	await t.sim(0.3)
	await finger(at, false)
	t.check(s.cabin.state.to_dict() != was, "segurar o botão gira o espelho")
	t.check(await tap("Pronto", h) and s.cabin.focused == "", "Pronto tira o foco")
	# Caixa de diálogo trava a direção até a resposta.
	s.mode.dialog.emit({"id": "x", "title": "Teste", "text": "Pergunta", "buttons": [{"id": "a", "label": "Uma"}, {"id": "b", "label": "Outra", "primary": true}]})
	await t.process_frame
	t.check(s.driver.controls_locked, "diálogo trava a direção")
	t.check(await tap("Outra", h) and not s.driver.controls_locked and Placard.top == null, "resposta destrava")
	t.check(await tap("Pausar", h) and t.paused, "botão pausa")
	t.check(await tap("Configurações", h) and _button("Voltar à pausa", h) != null, "ajustes abrem na pausa")
	await tap("Voltar à pausa", h)
	t.check(await tap("Continuar", h) and not t.paused, "continuar despausa")
	return true


func hud_prova_oficial() -> bool:
	Game.start_session({"kind": "exame", "cat": "B", "vehicle": "hatch_manual", "map": "cidade", "route": "B:0", "climate": "dia", "traffic": 0.0, "peds": 0.0, "hud": true, "seed": 3})
	await _wait_session()
	var h: Hud = Game.session.hud
	for i in 3:
		await t.process_frame
	Events.infraction.emit(Law.record(Law.infractions()[0].id, ""))
	await t.process_frame
	t.check(h.map == null and h.dash.limit == 0 and h.overlay.marker == null and not h.notices.busy_corner(), "prova oficial: sem mapa, limite, marcador nem aviso de infração")
	return true


func editor_de_botoes() -> bool:
	if Game.session:
		Game.goto_menu()
		await _wait_menu()
	Settings.set_value(TouchLayout.KEY, {})
	var e := LayoutEditor.open(t.root)
	await t.process_frame
	var from: Vector2 = e._stage.get_global_transform_with_canvas() * e._spot(&"throttle").get_center()
	await finger(from, true)
	await drag(from, from + Vector2(-80, -120))
	await finger(from + Vector2(-80, -120), false)
	var own: Dictionary = TouchLayout.saved().get("throttle", {})
	t.check(absf(float(own.get("dx", 0)) + 80.0) < 2.0 and absf(float(own.get("dy", 0)) + 120.0) < 2.0, "arrastar muda o lugar do acelerador %s" % own)
	await tap("Aumentar", e)
	t.check(is_equal_approx(float(TouchLayout.saved().throttle.s), 1.1), "aumentar muda o tamanho")
	await tap("Padrão", e)
	t.check(not TouchLayout.saved().has("throttle"), "padrão desfaz")
	t.check(await tap("Concluir", e) and not is_instance_valid(e), "concluir fecha")
	return true


# --- Exame teórico e garagem -----------------------------------------------------------

## Responde a prova inteira (certa ou errada), revisa e entrega com toques.
func _sit_theory(official: bool, right: bool) -> Page:
	menu.open("quiz", {"cat": "B", "official": official})
	await t.process_frame
	await tap("Começar o")
	var q: Page = menu.page
	for i in q.paper.items.size():
		var good := int(q.paper.items[i].answer)
		q.paper.answers[i] = good if right else (good + 1) % 4
	await tap("Revisar e entregar")
	await tap("Entregar a prova")
	return q


func exame_teorico() -> bool:
	Student.reset()
	Student.create("Rui", "BR", 20, {})
	await _open_menu()
	Student.enroll("B")
	Student.d.theory_read = Catalog.ids("theory").duplicate()
	Student.d.cats.B.steps = ["requerimento", "biometria", "psicologica", "medico", "toxicologico"]
	var rule := Law.theory("BR")
	var q := await _sit_theory(false, true)
	t.check(q.approved and "teorico_exame" not in Student.d.cats.B.steps, "simulado certo não grava aprovação")
	t.check(q.paper.items.size() == int(rule.questions), "a prova tem %d questões" % q.paper.items.size())
	q = await _sit_theory(true, false)
	t.check(not q.approved and "teorico_exame" not in Student.d.cats.B.steps, "exame errado reprova")
	q = await _sit_theory(true, true)
	t.check(q.approved and "teorico_exame" in Student.d.cats.B.steps, "exame certo aprova e grava")
	return true


func garagem() -> bool:
	Student.reset()
	Student.create("Rui", "BR", 20, {})
	await _open_menu()
	menu.open("garage", {"vehicle": "hatch_manual"})
	await t.process_frame
	var g: Page = menu.page
	var s: GarageStage = g._stage
	t.check(not menu.ground.visible, "o fundo do menu sai da frente do 3D")
	var from := s.yaw
	await finger(Vector2(420, 380), true)
	await drag(Vector2(420, 380), Vector2(560, 380))
	await finger(Vector2(560, 380), false)
	t.check(absf(s.yaw - from) > 0.1, "arrastar gira o veículo")
	if s.visual.has_mesh():
		await tap("Motor")
		await tap("Interior")
		t.check(s.engine and s.inside, "motor e interior respondem ao toque")
	g._wear("color", "#1d4f91")
	t.check(Student.garage("hatch_manual").color == "#1d4f91", "a cor fica guardada")
	for id: String in Catalog.ids("vehicles"):
		g._show(id)
		for tab: String in ["look", "specs", "versus"]:
			g._tab = tab
			g._fill()
	t.check(true, "ficha e comparação de todos os veículos")
	menu.home()
	await t.process_frame
	t.check(menu.ground.visible, "o fundo volta ao sair")
	return true
