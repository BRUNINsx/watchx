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


func fluxo_ate_o_relatorio() -> bool:
	Student.reset()
	await _open_menu()
	(_all(menu, "LineEdit")[0] as LineEdit).text = "Joana"
	(_all(menu, "LineEdit")[0] as LineEdit).text_changed.emit("Joana")
	await t.process_frame
	var b := _button("Criar ficha")
	t.check(b != null and not b.disabled, "cadastro com nome libera o botão (%s)" % (b as Button).text if b else "sem botão")
	if b == null:
		return true
	b.pressed.emit()
	await t.process_frame
	t.check(Student.created() and menu.here() != "signup", "aluno criado, menu em '%s'" % menu.here())
	menu.open("school", {"cat": "B"})
	await t.process_frame
	var enroll := _button("Fazer matrícula", menu.page)
	t.check(enroll != null, "recepção oferece matrícula em B")
	if enroll:
		enroll.pressed.emit()
		for i in 3:
			await t.process_frame
		if Placard.top:
			Placard.top.answer(true)
		await t.process_frame
	t.check("B" in NextStep.enrolled(), "matriculado em B")
	Student.d.cats.B.steps = ["requerimento", "biometria", "psicologica", "medico", "toxicologico", "teorico_exame"]
	menu.cat = "B"
	var cfg := SessionSetup.lesson("B", Catalog.all("lessons")[0], "hatch_manual")
	cfg["hud"] = true
	menu.start(cfg)
	for i in 400:
		await t.process_frame
		if Game.mode == Game.Mode.SESSION and Game.session.running:
			break
	t.check(Game.session != null and Game.session.hud != null, "a aula abre com o HUD")
	Game.session.mode.finish(Game.session.base_report().merged({"result": "concluida", "score": 80, "comments": [], "goals": []}, true))
	for i in 60:
		await t.process_frame
		if t.current_scene is MainMenu:
			break
	menu = t.current_scene as MainMenu
	t.check(menu != null and menu.here() == "report", "ao terminar, o menu abre no relatório")
	return true
