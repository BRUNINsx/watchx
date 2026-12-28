extends TestBase
## Opções e telas que existiam na tela mas não faziam efeito fora do computador.


func t_sensor_do_volante() -> bool:
	check(ProjectSettings.get_setting("input_devices/sensors/enable_accelerometer") == true, "direção por inclinação: o sensor está ligado no projeto")
	return true


func _press(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
		await process_frame


func _open(cfg: Dictionary) -> Variant:
	var game := root.get_node("Game")
	game.start_session(cfg)
	for i in 1500:
		await process_frame
		if game.session and game.session.running:
			break
	await sim(0.2)
	return game.session


func _close() -> void:
	var game := root.get_node("Game")
	game.session.free()
	game.session = null
	await process_frame


const FREE := {"kind": "livre", "cat": "B", "vehicle": "hatch_manual", "map": "pista", "climate": "dia", "traffic": 0.0, "peds": 0.0, "seed": 5}


func t_pausa_pelo_teclado() -> bool:
	root.get_node("Student").create("Rui", "BR", 30, {})
	var s: Variant = await _open(FREE)
	var p: Node = load("res://src/ui/hud/pause_menu.gd").open(root, s)
	await process_frame
	await _press(KEY_DOWN)
	var c := root.gui_get_focus_owner()
	check(c is Button and p.is_ancestor_of(c), "seta entra na pausa")
	await _press(KEY_DOWN)
	await _press(KEY_DOWN)
	c = root.gui_get_focus_owner()
	check(c is Button and (c as Button).text == "Configurações", "setas andam pelos botões")
	await _press(KEY_ENTER)
	await _press(KEY_DOWN)
	c = root.gui_get_focus_owner()
	check(c != null and p.is_ancestor_of(c), "e também dentro das configurações")
	p.free()
	await _close()
	return true


func t_cabine_guardada() -> bool:
	root.get_node("Student").create("Rui", "BR", 30, {})
	var s: Variant = await _open(FREE)
	var cab: Variant = s.vehicle.get_node("Cabin")
	cab.state.fit()
	var mine: Dictionary = cab.state.to_dict()
	await _close()
	s = await _open(FREE)
	cab = s.vehicle.get_node("Cabin")
	check(cab.state.seat_ok() and cab.state.mirrors_ok(), "banco e espelhos voltam como a pessoa deixou")
	check(is_equal_approx(cab.state.slide, mine.slide), "mesma posição do banco")
	await _close()
	var exam: Dictionary = FREE.duplicate()
	exam.merge({"kind": "exame", "map": "cidade", "route": "B:0"}, true)
	s = await _open(exam)
	cab = s.vehicle.get_node("Cabin")
	check(not cab.state.seat_ok(), "no exame o carro vem desajustado")
	await _close()
	s = await _open(FREE)
	cab = s.vehicle.get_node("Cabin")
	check(cab.state.seat_ok(), "o desajuste do exame não apaga o que estava guardado")
	await _close()
	return true


func t_texto_longo_rola() -> bool:
	root.get_node("Student").create("Rui", "BR", 30, {})
	var menu: Node = load("res://src/ui/menu.gd").new()
	root.add_child(menu)
	await process_frame
	menu.open("about", {})
	for i in 5:
		await process_frame
	var s: ScrollContainer = menu.page.find_children("*", "ScrollContainer", true, false)[0]
	for i in 6:
		await _press(KEY_DOWN)
	check(s.scroll_vertical > 0, "seta para baixo rola a página sem botões")
	menu.free()
	return true


## Disco cheio só aparece quando o arquivo fecha: /dev/full aceita abrir e falha ao gravar.
func t_disco_cheio_avisa() -> bool:
	if not FileAccess.file_exists("/dev/full") and OS.get_name() != "Linux":
		return true
	var save := root.get_node("Save")
	var dir := ProjectSettings.globalize_path(save.root)
	DirAccess.make_dir_recursive_absolute(dir)
	for slot: String in [".a", ".b"]:
		OS.execute("ln", ["-sf", "/dev/full", dir.path_join("cheio" + slot + ".json")])
	check(not save.write_json("cheio.json", {"a": 1}), "gravação que não coube no disco não passa por boa")
	for slot: String in [".a", ".b"]:
		DirAccess.remove_absolute(dir.path_join("cheio" + slot + ".json"))
	return true


func _menu() -> Node:
	root.get_node("Student").create("Rui", "BR", 30, {})
	var menu: Node = load("res://src/ui/menu.gd").new()
	root.add_child(menu)
	for i in 3:
		await process_frame
	return menu


## Os atalhos do Início são uma constante, só de leitura: a tela não pode travar nela.
func t_atalhos_do_inicio() -> bool:
	var menu: Node = await _menu()
	for name_: String in ["Garagem", "Histórico"]:
		menu.home()
		await process_frame
		for b: Button in menu.page.find_children("*", "Button", true, false):
			if b.text == name_:
				b.pressed.emit()
				break
		for i in 3:
			await process_frame
		if name_ == "Garagem":
			check(menu.page._name.text != "", "Garagem abre com um veículo")
		else:
			check(menu.page._body.get_child_count() > 0, "Histórico abre com o painel")
	menu.free()
	return true


func t_clima_acerta_a_hora() -> bool:
	var menu: Node = await _menu()
	menu.open("free", {})
	for i in 3:
		await process_frame
	var st := root.get_node("Student")
	st.enroll("B")
	st.d.cats.B.licensed_day = 0
	menu.open("free", {})
	for i in 3:
		await process_frame
	for b: Button in menu.page.find_children("*", "Button", true, false):
		if b.text.begins_with("Noite"):
			b.pressed.emit()
			break
	await process_frame
	check(menu.page._climate.begins_with("noite"), "escolheu noite: %s" % menu.page._climate)
	check(menu.page._hour >= 18.0 or menu.page._hour < 6.0, "a hora acompanha o clima: %.1f" % menu.page._hour)
	menu.free()
	return true
