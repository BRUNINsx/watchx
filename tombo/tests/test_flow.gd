extends TestBase
## O ciclo do jogo pelas telas de verdade: todos os menus, passeio, pausa,
## garagem com efeito na física, personagem, e o progresso ao reabrir.

var game: Node
var profile: Node


func _begin(screen := "") -> void:
	game = root.get_node("Game")
	profile = root.get_node("Profile")
	root.size = Vector2i(1280, 720)
	await game.call("goto_menu", screen)
	await _settle()


func _settle() -> void:
	await process_frame
	while game.get("_busy"):
		await process_frame
	await sim(0.1)


func _gp() -> Variant:
	return game.get("gameplay")


func _ui() -> GDScript:
	return load("res://tests/ui/ui_cases.gd")


## Aperta o botão visível que começa com o texto (ou tem esse nome acessível).
func _press(where: Node, text: String) -> bool:
	for b: Node in where.find_children("*", "BaseButton", true, false):
		var c := b as BaseButton
		if not c.is_visible_in_tree() or c.disabled:
			continue
		var words: Array[String] = [c.accessibility_name, c.tooltip_text]
		if c is Button:
			words.append((c as Button).text)
		for l: Node in c.find_children("*", "Label", true, false):
			words.append((l as Label).text)
		for w in words:
			if not text.is_empty() and w.begins_with(text):
				if c.toggle_mode:
					c.button_pressed = true
				c.pressed.emit()
				await process_frame
				return true
	return false


func _no_dead_buttons(where: Node, label: String) -> void:
	var dead: Array = _ui().call("dead_buttons", where)
	check(dead.is_empty(), "%s: todo botão faz algo %s" % [label, dead])


func t_every_menu_screen() -> bool:
	await _begin()
	profile.call("reset")
	profile.call("add_money", 50000)
	var menu: Variant = current_scene
	_no_dead_buttons(menu, "início")
	var doors := {"Jogar": "play", "Carreira": "career", "Sandbox": "sandbox", "Garagem": "garage", "Loja": "shop",
		"Personagem": "character", "Estatísticas": "stats", "Configurações": "settings"}
	for text: String in doors:
		check(await _press(menu, text) and menu.screen_id == doors[text], "início → %s" % text)
		await sim(0.1)
		_no_dead_buttons(menu, text)
		check(await _press(menu, "Voltar"), "%s: voltar" % text)
		check(menu.screen_id == "home", "%s: volta ao início" % text)
	menu.open("garage")
	for tab: String in ["Melhorias", "Pintura", "Atributos"]:
		check(await _press(menu.screen, tab), "garagem: aba %s" % tab)
		_no_dead_buttons(menu, "garagem, " + tab)
	menu.open("shop")
	for tab: String in ["Mapas", "Aparência", "Veículos"]:
		check(await _press(menu.screen, tab), "loja: aba %s" % tab)
		_no_dead_buttons(menu, "loja, " + tab)
	menu.open("character")
	for slot: String in (load("res://src/ui/menu/look_slots.gd") as GDScript).get("SLOTS"):
		menu.screen._open(slot)
		await process_frame
		_no_dead_buttons(menu, "personagem, " + slot)
	return true


func t_free_ride_pause_and_back() -> bool:
	await _begin("play")
	check(await _press(current_scene.screen, "Começar"), "passeio: começar")
	await _settle()
	check(game.call("is_playing"), "passeio aberto")
	await sim(1.0)
	var gp: Variant = _gp()
	var start: Vector3 = gp.player.global_position
	_no_dead_buttons(gp.hud, "HUD")
	Input.action_press("move_forward")
	await sim(1.5)
	Input.action_release("move_forward")
	check(gp.player.global_position.distance_to(start) > 2.0, "o personagem anda")
	game.call("set_paused", true)
	await process_frame
	var pause: Control = gp.hud.find_children("*", "PauseMenu", true, false)[0]
	check(paused and pause.visible, "pausa abre")
	_no_dead_buttons(pause, "pausa")
	check(await _press(pause, "Configurações"), "pausa: configurações")
	_no_dead_buttons(pause, "pausa, configurações")
	pause.call("back")
	check(await _press(pause, "Continuar") and not paused and not pause.visible, "pausa: continuar")
	game.call("set_paused", true)
	await process_frame
	check(await _press(pause, "Reiniciar"), "pausa: reiniciar")
	await sim(0.5)
	check(not paused and gp.player.global_position.distance_to(start) < 1.5, "reiniciar devolve ao começo")
	game.call("set_paused", true)
	await process_frame
	check(await _press(pause, "Sair"), "pausa: sair")
	await _settle()
	check(not paused and not game.call("is_playing") and current_scene.screen_id == "play", "sair volta ao passeio livre no menu")
	return true


## Compra, melhora e pinta pelos botões; depois mede no mapa.
func t_garage_changes_the_real_car() -> bool:
	await _begin("shop")
	profile.call("reset")
	profile.call("add_money", 60000)
	current_scene.reload()
	await process_frame
	check(await _press(current_scene.screen, "Comprar"), "loja: comprar o primeiro da lista")
	var id: String = profile.get("data").selected_vehicle
	check(id != "compacto" and profile.call("owns", "vehicles", id), "loja: comprou e passou a usar (%s)" % id)
	var stock := await _sprint_speed()
	await _begin("garage")
	var menu: Variant = current_scene
	check(await _press(menu.screen, "Melhorias"), "garagem: melhorias")
	for i in 3:
		for row: Node in menu.screen.find_children("*", "UpgradeRow", true, false):
			if row.get("slot") == "motor":
				(row.call("action_button") as Button).pressed.emit()
				break
		await process_frame
	check(int(profile.call("vehicle_setup", id).upgrades.get("motor", 0)) == 3, "garagem: motor no nível 3")
	check(await _press(menu.screen, "Pintura"), "garagem: pintura")
	check(await _press(menu.screen, "Cor #1f8a70"), "garagem: escolher cor")
	check(profile.call("vehicle_setup", id).paint.get("body", "") == "#1f8a70", "garagem: cor gravada")
	var tuned := await _sprint_speed()
	check(tuned > stock * 1.1, "motor nível 3 anda mais: %.1f -> %.1f m/s em 4 s" % [stock, tuned])
	check(_has_color(_gp().vehicle, Color("#1f8a70")), "o carro da partida sai pintado")
	return true


## Velocidade depois de 4 s de acelerador, no passeio livre.
func _sprint_speed() -> float:
	await game.call("start_free", "vila_tombo", "")
	await _settle()
	var gp: Variant = _gp()
	gp.player.enter_vehicle(gp.vehicle)
	await sim(1.0)
	check(gp.player.mode == 6, "motorista sentado")
	# Ao pé da ladeira do Primeiro Tombo, em linha reta.
	gp.vehicle.teleport(gp.map.get_spawn(&"ladeira_topo"))
	await sim(0.5)
	Input.action_press("veh_accel")
	await sim(4.0)
	Input.action_release("veh_accel")
	return gp.vehicle.linear_velocity.length()


func _has_color(node: Node, want: Color) -> bool:
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in mi.get_surface_override_material_count():
			var m := mi.get_active_material(i)
			if m is BaseMaterial3D and (m as BaseMaterial3D).albedo_color.is_equal_approx(want):
				return true
			if m is ShaderMaterial:
				for p: Dictionary in (m as ShaderMaterial).shader.get_shader_uniform_list():
					var v: Variant = (m as ShaderMaterial).get_shader_parameter(p.name)
					if v is Color and (v as Color).is_equal_approx(want):
						return true
	return false


func t_character_and_save_survive_reopening() -> bool:
	await _begin("character")
	profile.call("reset")
	profile.call("add_money", 20000)
	current_scene.reload()
	await process_frame
	var screen: Variant = current_scene.screen
	var bought := ""
	for slot: String in ["hat", "head", "top", "torso", "shirt", "legs", "shoes", "hair"]:
		if not screen._slots.has(slot):
			continue
		screen._open(slot)
		for key: String in screen._items:
			if not profile.call("owns", "cosmetics", key):
				(screen._items[key] as Button).pressed.emit()
				await process_frame
				if await _press(screen, "Comprar"):
					bought = key
				break
		if bought:
			check(profile.get("data").look.get(slot, "") == bought, "personagem: comprou e vestiu %s em %s" % [bought, slot])
			break
	check(not bought.is_empty(), "personagem: há peça à venda")
	screen._open("body")
	for s: Node in screen.find_children("*", "TouchSlider", true, false):
		if s.accessibility_name == "Altura":
			s.set("value", 1.08)
			break
	await process_frame
	near(float(profile.get("data").look.get("height", 1.0)), 1.08, 0.011, "personagem: altura gravada")
	await sim(1.0)
	# Reabrir: lê do disco como um jogo novo.
	var before: Dictionary = (profile.get("data") as Dictionary).duplicate(true)
	profile.call("flush")
	profile.set("data", {})
	profile.call("load_profile")
	var after: Dictionary = profile.get("data")
	check(int(after.money) == int(before.money) and after.owned == before.owned, "reabrir: dinheiro e posses")
	check(after.look.size() == before.look.size() and after.look.get("height") == before.look.get("height"), "reabrir: aparência")
	await game.call("start_free", "vila_tombo", "")
	await _settle()
	near(float(_gp().player.look.get("height", 1.0)), 1.08, 0.011, "a partida usa a altura escolhida")
	return true


func t_matches_leave_nothing_behind() -> bool:
	await _begin()
	var base := 0
	for i in 3:
		await game.call("start_level", "engavetamento")
		await sim(1.0)
		await game.call("start_sandbox", "vila_tombo")
		await sim(0.5)
		await game.call("goto_menu")
		await _settle()
		var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		if i == 0:
			base = nodes
		check(nodes == base, "volta %d ao menu: %d nós (eram %d)" % [i + 1, nodes, base])
	check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) == 0, "nenhum nó órfão")
	return true


## Sandbox no mapa de verdade: monta, salva, sai, e reabre pela lista do menu.
func t_sandbox_scene_from_menu_to_menu() -> bool:
	await _begin("sandbox")
	check(await _press(current_scene.screen, "Abrir cena vazia"), "sandbox: cena nova")
	await _settle()
	var m: Variant = _gp().mode
	var item: GDScript = load("res://src/sandbox/core/sandbox_item.gd")
	_no_dead_buttons(_gp().hud, "HUD do sandbox")
	var info: Variant = _gp().hud.get("_info")
	_gp().hud.set_pads_visible(false)
	check(not info.left.visible, "sandbox: o boneco do HUD não cobre a gaveta aberta")
	_gp().hud.set_pads_visible(true)
	check(info.left.visible, "sandbox: e volta quando ela fecha")
	var at: Vector3 = _gp().player.global_position + Vector3(6, 0.5, 0)
	var made: Array = []
	for i in 2:
		made.append(m.world.spawn("prop", "caixote", Transform3D(Basis(), at + Vector3(i * 2.0, 0, 0))))
	made.append(m.world.spawn("actor", "", Transform3D(Basis(), at + Vector3(0, 0, 4))))
	made.append(m.world.spawn("prop", "caixote", Transform3D(Basis(), at + Vector3(0, 3.0, -3))))
	check(made.all(func(e: Variant) -> bool: return e != null), "sandbox: cria objetos e boneco")
	item.call("set_frozen", made[3], true)
	var mid: Vector3 = (made[0].global_position + made[1].global_position) * 0.5
	m.links.connect_bodies("weld", made[0], mid, made[1], mid)
	await sim(1.5)
	check(made[3].global_position.y > at.y + 2.5, "sandbox: congelado fica no ar")
	var box: Variant = made[0]
	m.gun.grab(box, box, box.global_position)
	check(m.gun.is_holding(), "sandbox: pegar")
	m.gun.release()
	m.selection.set_items([made[3]])
	m.select_tool("duplicate")
	var count: int = m.world.entities().size()
	m.tool.primary_pressed()
	m.tool.primary_released()
	await sim(0.2)
	check(m.world.entities().size() == count + 1, "sandbox: duplicar")
	m.undo_last()
	await sim(0.2)
	check(m.world.entities().size() == count, "sandbox: desfazer")
	check(m.links.all().size() == 1, "sandbox: solda feita")
	check(m.scene.save("Cena do robô"), "sandbox: salvar")
	game.call("set_paused", true)
	await process_frame
	var pause: Control = _gp().hud.find_children("*", "PauseMenu", true, false)[0]
	await _press(pause, "Sair")
	await process_frame
	var modal: Node = pause.find_children("*", "Modal", true, false)[0]
	check(await _press(modal, "Sair"), "sandbox: sair pede confirmação")
	await _settle()
	check(current_scene.name == "MainMenu" and current_scene.screen_id == "sandbox", "sandbox: volta à lista de cenas")
	check(await _press(current_scene.screen, "Cena do robô"), "sandbox: a cena está na lista")
	await _settle()
	m = _gp().mode
	await sim(1.0)
	check(m.world.entities().size() == count, "sandbox: reabre com tudo (%d de %d)" % [m.world.entities().size(), count])
	check(m.links.all().size() == 1, "sandbox: a solda volta")
	var frozen: Array = m.world.entities().filter(func(e: Variant) -> bool: return item.call("is_frozen", e))
	check(frozen.size() == 1 and frozen[0].global_position.y > at.y + 2.5, "sandbox: o congelado volta no ar")
	return true
