extends SandboxTestBase
## Interface do Sandbox: monta e desmonta sem vazar, responde a toque de verdade
## (vários dedos), não invade o espaço do HUD e não tem botão sem função.

const HUD_BASE := Vector2(1280, 720)

var panel: Variant
var holder: Control
var size := Vector2(1280, 720)


func open(slot := "") -> void:
	root.size = Vector2i(size)
	await process_frame
	await super.open(slot)
	_mount()
	await process_frame
	await process_frame


func close() -> void:
	holder.free()
	await super.close()


func _mount() -> void:
	# O HUD do jogo pode já ter montado um; o teste usa o seu.
	for n: Node in rig.game.find_children("*", "Control", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with("sandbox_panel.gd"):
			n.free()
			break
	holder = Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = rig.mode.make_hud_panel()
	holder.add_child(panel)


func touch(at: Vector2, down: bool, finger := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = at
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame


func drag(from: Vector2, to: Vector2, finger := 0, steps := 6) -> void:
	var last := from
	for i in steps:
		var e := InputEventScreenDrag.new()
		e.index = finger
		e.position = from.lerp(to, float(i + 1) / steps)
		e.relative = e.position - last
		last = e.position
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame


func tap(c: Control, finger := 0) -> void:
	var at := c.get_global_rect().get_center()
	await touch(at, true, finger)
	await touch(at, false, finger)
	await process_frame


func buttons(from: Node = panel) -> Array:
	return from.find_children("*", "BaseButton", true, false).filter(func(b: Node) -> bool: return b.is_visible_in_tree())


func button(text: String, from: Node = panel) -> Variant:
	for b: Variant in buttons(from):
		if b.get("text") == text:
			return b
	return null


func settle(seconds := 0.4) -> void:
	for i in int(seconds * 60):
		await process_frame


# --- Testes -------------------------------------------------------------------------

func t_mount_and_unmount_without_leaks() -> bool:
	await open()
	rig.prop("t_caixa", Vector3(0, 0.3, 0))
	# Um ciclo completo de aquecimento: caches e fontes só nascem uma vez.
	for i in 2:
		await _cycle()
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	for i in 5:
		await _cycle()
	near(Performance.get_monitor(Performance.OBJECT_NODE_COUNT), nodes, 0.0, "mesma contagem de nós após 5 ciclos")
	near(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), orphans, 0.0, "nenhum nó órfão")
	near(Performance.get_monitor(Performance.OBJECT_COUNT), objects, 4.0, "nenhum objeto esquecido")
	check(not rig.mode.menu_open, "desmontar com gaveta aberta solta o bloqueio")
	await close()
	return true


func _cycle() -> void:
	panel.free()
	_mount_again()
	await process_frame
	for id: String in rig.mode.tools:
		rig.mode.select_tool(id)
	rig.mode.selection.set_items(rig.mode.world.entities())
	for run: String in ["open_catalog", "open_scenes", "open_world"]:
		panel.call(run)
		await settle(0.3)
		if run != "open_world":
			panel._drawer.close()
			await settle(0.3)
	# Desmonta com a última gaveta ainda aberta.
	rig.mode.selection.clear()
	panel.free()
	_mount_again()
	rig.mode.select_tool("gun")
	await settle(0.1)


func _mount_again() -> void:
	panel = rig.mode.make_hud_panel()
	holder.add_child(panel)


func t_layout_fits_every_tool() -> bool:
	for wide: Vector2 in [Vector2(1280, 720), Vector2(1600, 720)]:
		size = wide
		await open()
		rig.mode.choose_item({"kind": "prop", "id": "t_caixa", "name": "Caixa"})
		var box: Variant = rig.prop("t_caixa", Vector3(0, 0.3, 0))
		var other: Variant = rig.prop("t_bloco", Vector3(3, 0.5, 0))
		rig.mode.links.connect_bodies("weld", box, box.global_position, other, other.global_position)
		var man: Variant = rig.actor(Vector3(-3, 0, 0))
		var problems := PackedStringArray()
		for pick: Array in [[], [box], [box, other], [man]]:
			for id: String in rig.mode.tools:
				rig.mode.select_tool(id)
				rig.mode.selection.set_items(pick)
				await process_frame
				await process_frame
				_inspect_layout("%s com %d" % [id, pick.size()], problems)
		check(problems.is_empty(), "%dx%d: nada fora da tela, pequeno ou por cima do HUD %s" % [int(wide.x), int(wide.y), "; ".join(problems.slice(0, 6))])
		await close()
	size = HUD_BASE
	return true


func _inspect_layout(label: String, problems: PackedStringArray) -> void:
	var screen := root.get_visible_rect().size
	var taken: Array[Rect2] = [
		Rect2(0, screen.y - 330, 330, 330), Rect2(screen.x - 400, screen.y - 400, 400, 400),
		Rect2(screen.x - 220, 0, 220, 72), Rect2(0, 0, 330, 190),
	]
	var seen: Array[Rect2] = []
	for b: Variant in buttons():
		var r: Rect2 = b.get_global_rect()
		var who := "%s: \"%s\"" % [label, b.get("text")]
		if r.size.x < 64.0 or r.size.y < 64.0:
			problems.append("%s pequeno %s" % [who, r.size])
		if not Rect2(Vector2.ZERO, screen).encloses(r):
			problems.append("%s fora %s" % [who, r])
		for t: Rect2 in taken:
			if t.intersects(r):
				problems.append("%s sobre o HUD %s" % [who, r])
		for s: Rect2 in seen:
			if s.intersects(r.grow(-1.0)) and s.intersection(r).get_area() > 700.0:
				problems.append("%s sobre outro botão %s" % [who, r])
		seen.append(r)


func t_no_dead_buttons() -> bool:
	await open()
	var box: Variant = rig.prop("t_caixa", Vector3(0, 0.3, 0))
	rig.mode.choose_item({"kind": "prop", "id": "t_caixa", "name": "Caixa"})
	var dead := PackedStringArray()
	var look := func(where: String) -> void:
		for b: Variant in buttons():
			# BaseButton sem nenhum ouvinte nem ação é botão falso.
			var ears: int = b.pressed.get_connections().size() + b.button_down.get_connections().size()
			ears -= int(b.get("look") != null)    # o botão sempre se ouve, para redesenhar
			var action := String(b.get("action")) if b.get("action") != null else ""
			var sound_only: bool = b.pressed.get_connections().size() == 1 and where in ["cenas", "mundo", "poses"]
			if (ears <= 0 and action.is_empty()) or sound_only:
				dead.append("%s/%s" % [where, b.get("text")])
	for id: String in rig.mode.tools:
		rig.mode.select_tool(id)
		rig.mode.selection.set_items([box])
		await process_frame
		look.call(id)
	rig.mode.scene.save("Cena de teste")
	for run: Array in [["open_scenes", "cenas"], ["open_world", "mundo"], ["open_catalog", "catalogo"]]:
		panel.call(run[0])
		await settle(0.3)
		look.call(run[1])
		panel._drawer.close()
		await settle(0.3)
	panel.open_poses(rig.game.player)
	await settle(0.3)
	look.call("poses")
	check(dead.is_empty(), "todo botão faz alguma coisa " + ", ".join(dead))
	await close()
	return true


func t_touch_picks_tools_and_grabs() -> bool:
	await open()
	var m: Variant = rig.mode
	var box: Variant = rig.prop("t_caixa", Vector3(0, 0.3, 0))
	await sim(0.3)
	await tap(button("Mover"))
	check(m.tool.id == "move", "tocar no grupo escolhe a ferramenta")
	await tap(button("Tamanho"))
	check(m.tool.id == "scale", "tocar na etiqueta troca dentro do grupo")
	await tap(button("Mão"))
	await tap(button("Mover"))
	check(m.tool.id == "scale", "o grupo lembra a última ferramenta")
	await tap(button("Mão"))
	rig.look(Vector3(0, 1.5, 4), box.global_position)
	await process_frame
	await physics_frame
	# Dedo 0 anda no joystick (área do HUD), dedo 1 segura o objeto.
	await touch(Vector2(160, 560), true, 0)
	var grab := button("Pegar") as Control
	check(grab != null, "o botão principal diz Pegar")
	await touch(grab.get_global_rect().get_center(), true, 1)
	check(m.gun.is_holding(), "segura com um dedo enquanto o outro anda")
	await sim(0.5)
	root.get_node("Controls").consume_look()
	var at := grab.get_global_rect().get_center()
	await touch(at, false, 1)
	await physics_frame
	await process_frame
	check(not m.gun.is_holding(), "segurar e soltar o dedo solta o objeto")
	await touch(Vector2(160, 560), false, 0)
	# Arrastar a partir do botão mira junto.
	await touch(at, true, 1)
	root.get_node("Controls").consume_look()
	await drag(at, at + Vector2(-80, 0), 1, 1)
	check((root.get_node("Controls").consume_look() as Vector2).length() > 0.1, "arrastar a partir do botão move a mira")
	await touch(at + Vector2(-80, 0), false, 1)
	check(not Input.is_action_pressed("tool_primary"), "soltar fora do botão não deixa a ação presa")
	await close()
	return true


func t_catalog_by_touch() -> bool:
	await open()
	var m: Variant = rig.mode
	await tap(button("Criar"))
	if panel._drawer == null:
		await tap(button("Catálogo"))
	await settle()
	check(panel._drawer != null and m.menu_open, "abre a gaveta e suspende as ferramentas")
	var d: Variant = panel._drawer
	await tap(d._search)
	check(d._search.has_focus(), "tocar na busca abre o teclado")
	d._search.text = "BLÓCO DE CONCRÉTO"
	d._search.text_changed.emit("BLÓCO DE CONCRÉTO")
	await process_frame
	var cards: Array = d._cards.filter(func(c: Variant) -> bool: return c.visible)
	check(cards.any(func(c: Variant) -> bool: return c.item.id == "t_bloco") and cards.size() < 4, "busca sem ligar para acento e maiúscula")
	d._search.text = "xyz"
	d._search.text_changed.emit("xyz")
	await process_frame
	check(d._empty.visible, "avisa quando não acha nada")
	d._search.text = ""
	d._search.text_changed.emit("")
	await process_frame
	await process_frame
	cards = d._cards.filter(func(c: Variant) -> bool: return c.visible)
	# Rolar a lista a partir de um cartão não o escolhe.
	var from: Vector2 = cards[0].get_global_rect().get_center()
	await touch(from, true)
	await drag(from, from + Vector2(0, -90))
	await touch(from + Vector2(0, -90), false)
	check(panel._drawer != null, "arrastar para rolar não escolhe o cartão")
	var tabs: Variant = d.body.find_children("*", "ScrollContainer", true, false)[0]
	from = tabs.get_global_rect().get_center()
	await touch(from, true)
	await drag(from, from + Vector2(-120, 0))
	await touch(from + Vector2(-120, 0), false)
	var room: float = tabs.get_child(0).size.x - tabs.size.x
	check(tabs.scroll_horizontal >= minf(room, 100.0) - 1.0, "categorias correm para o lado (%d de %d)" % [tabs.scroll_horizontal, room])
	check(d._category == "", "e correr não troca de categoria")
	d._scroll.scroll_vertical = 0
	await process_frame
	await process_frame
	var picked: String = cards[0].item.id
	await tap(cards[0])
	await settle()
	check(panel._drawer == null and not m.menu_open, "escolher fecha a gaveta")
	check(m.tool.id == "spawn" and m.tool.item.id == picked, "o item fica na mira")
	rig.look(Vector3(0, 2, 4), Vector3(0, 0, 0))
	await physics_frame
	await process_frame
	var before: int = m.world.entities().size()
	await tap(button("Criar", panel._tools.get_child(2)))
	await physics_frame
	check(m.world.entities().size() == before + 1, "tocar em Criar põe o objeto no mundo")
	await tap(button("Desfazer"))
	check(m.world.entities().size() == before, "botão Desfazer tira")
	await close()
	return true


func t_menu_key_and_outside_tap() -> bool:
	await open()
	await press("sandbox_menu")
	await settle()
	check(panel._drawer != null, "a tecla do menu abre o catálogo")
	await press("sandbox_menu")
	await settle()
	check(panel._drawer == null, "a mesma tecla fecha")
	panel.open_world()
	await settle()
	await touch(Vector2(1000, 400), true)
	await touch(Vector2(1000, 400), false)
	await settle()
	check(panel._drawer == null and not rig.mode.menu_open, "tocar fora fecha")
	await close()
	return true


func t_world_menu() -> bool:
	await open()
	var m: Variant = rig.mode
	panel.open_world()
	await settle()
	await tap(button("Lua"))
	check(m.physics.gravity == "lua", "gravidade da lua")
	await tap(button("Câmera lenta"))
	check(m.physics.time == "lento" and Engine.time_scale < 1.0, "câmera lenta")
	rig.prop("t_caixa", Vector3(0, 0.3, 0))
	var wipe: Variant = button("Limpar a cena inteira")
	await tap(wipe)
	check(m.world.count("prop") == 1 and wipe.text == "Confirmar", "limpar pede confirmação")
	await tap(wipe)
	await settle()
	check(m.world.count("prop") == 0, "confirmar limpa")
	check(is_equal_approx(Engine.time_scale, 1.0), "limpar volta o tempo ao normal")
	check(is_instance_valid(rig.game.player), "o jogador continua na partida")
	await close()
	return true


func t_scenes_by_touch() -> bool:
	await open()
	var m: Variant = rig.mode
	rig.prop("t_caixa", Vector3(2, 0.3, 0))
	panel.open_scenes()
	await settle()
	panel._drawer._field.text = "Feita no dedo"
	await tap(button("Salvar"))
	await settle()
	var save: Variant = root.get_node("Save")
	check(m.scene.name == "Feita no dedo" and not m.scene.dirty, "salvar com nome")
	rig.prop("t_caixa", Vector3(4, 0.3, 0))
	m.touch()
	panel.open_scenes()
	await settle()
	var files: int = save.list_scenes().size()
	await tap(button("Salvar por cima"))
	await settle()
	check(save.list_scenes().size() == files, "salvar por cima não cria outro arquivo")
	rig.prop("t_caixa", Vector3(6, 0.3, 0))
	panel.open_scenes()
	await settle()
	await tap(button("Abrir"))
	await settle()
	check(m.world.count("prop") == 2, "abrir volta ao que foi salvo")
	panel.open_scenes()
	await settle()
	var bin: Variant = buttons(panel._drawer._list).filter(func(b: Variant) -> bool: return b.icon == "trash")[0]
	await tap(bin)
	check(save.list_scenes().size() == files, "excluir pede confirmação")
	await tap(bin)
	check(save.list_scenes().size() == files - 1, "confirmar exclui o arquivo")
	await close()
	return true


func t_inspector_actions() -> bool:
	await open()
	var m: Variant = rig.mode
	var item: Variant = load("res://src/sandbox/core/sandbox_item.gd")
	var box: Variant = rig.prop("t_caixa", Vector3(0, 0.3, 0))
	m.select_tool("select")
	m.selection.set_items([box])
	await process_frame
	await tap(button("Congelar"))
	check(item.is_frozen(box) and button("Congelar").lit, "congelar pelo painel acende o botão")
	await tap(button("Colisão"))
	check(not item.is_solid(box), "desliga a colisão")
	await tap(button("Desfazer"))
	check(item.is_solid(box), "desfazer volta a colisão")
	await tap(button("Excluir"))
	await process_frame
	check(m.world.count("prop") == 0 and button("Excluir") == null, "excluir some com o objeto e o painel")
	var man: Variant = rig.actor(Vector3(2, 0, 0))
	m.selection.set_items([man])
	await process_frame
	await tap(button("Assumir"))
	check(rig.game.player == man and rig.game.control_target == man, "assumir o controle")
	await close()
	return true


func t_driving_clears_the_tools() -> bool:
	await open()
	var car: Variant = rig.car(Vector3(3, 0.05, 0))
	rig.game.set_control_target(car)
	await process_frame
	check(button("Mão") == null and button("Pegar") == null, "dirigindo, as ferramentas saem da frente")
	check(button("Mundo") != null, "o menu do mundo continua à mão")
	rig.game.set_control_target(rig.game.player)
	await process_frame
	check(button("Mão") != null, "a pé, elas voltam")
	await close()
	return true
