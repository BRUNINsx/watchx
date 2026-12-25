extends SandboxTestBase
## Salvar e carregar: a cena volta igual, arquivo estranho carrega o que dá.

var item: Variant
var paint: Variant


func open(slot := "") -> void:
	await super.open(slot)
	item = load("res://src/sandbox/core/sandbox_item.gd")
	paint = load("res://src/sandbox/core/sandbox_paint.gd")


func _props() -> Array:
	return rig.mode.world.entities().filter(func(e: Node3D) -> bool: return e.get("prop_id") != null)


func t_round_trip() -> bool:
	await open()
	var m: Variant = rig.mode
	var save: Variant = root.get_node("Save")
	var a: Variant = rig.prop("t_caixa", Vector3(1, 3, 2))
	var b: Variant = rig.prop("t_viga", Vector3(1, 3.5, 2))
	var c: Variant = rig.prop("t_bloco", Vector3(5, 0.5, 0))
	var v: Variant = rig.car(Vector3(-6, 0.05, 0))
	item.set_scale(a, 2.0)
	paint.apply(a, "#ff4d3d")
	a.extra = 3
	item.set_frozen(a, true)
	m.links.connect_bodies("weld", b, Vector3(1, 3.4, 2), a, Vector3(1, 3.4, 2))
	m.links.connect_bodies("axle", c, Vector3(5, 1, 0), v, Vector3(-5, 1, 0), Vector3.UP, 6.0)
	var rope: Variant = m.links.connect_bodies("rope", c, c.global_position, null, Vector3(5, 5, 0))
	rope.length = 7.0
	item.set_solid(c, false)
	item.set_physics(c, false)
	m.physics.set_gravity("lua")
	var before := {}
	for e: Node3D in m.world.entities():
		before[m.world.uid_of(e)] = e.global_transform
	check(m.scene.save("Minha pista"), "salva")
	var slot: String = m.scene.slot
	check(save.list_scenes().size() >= 1 and save.list_scenes()[0].name == "Minha pista", "aparece na lista do menu")
	m.clear_all()
	await sim(0.1)
	check(m.world.entities().is_empty() and m.links.all().is_empty(), "limpar deixa vazio")
	near(PhysicsServer3D.area_get_param(rig.game.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY), 9.8, 0.001, "limpar volta a gravidade")
	await close()

	# Outra partida, como quem abriu pelo menu.
	await open(slot)
	m = rig.mode
	check(m.world.entities().size() == before.size(), "mesma contagem (%d)" % before.size())
	var worst := 0.0
	for uid: int in before:
		var e: Node3D = m.world.find(uid)
		if e == null:
			worst = INF
			break
		if not item.is_held_still(e):
			continue
		worst = maxf(worst, e.global_position.distance_to(before[uid].origin))
	check(worst < 0.01, "mesmas posições (pior %.4f m)" % worst)
	a = _props()[0]
	check(a.scale_factor == 2.0 and paint.color_of(a) == "#ff4d3d" and a.extra == 3 and item.is_frozen(a), "tamanho, cor, estado, congelado")
	c = _props()[2]
	check(not item.is_solid(c) and not item.has_physics(c), "colisão e física desligadas")
	var types: Array = m.links.all().map(func(l: Variant) -> String: return l.type)
	types.sort()
	check(types == ["axle", "rope", "weld"], "as três ligações")
	check(m.links.all().any(func(l: Variant) -> bool: return l.type == "rope" and is_equal_approx(l.length, 7.0)), "comprimento da corda")
	check(m.links.all().any(func(l: Variant) -> bool: return l.type == "axle" and is_equal_approx(l.motor, 6.0)), "motor do eixo")
	check(m.physics.gravity == "lua", "gravidade")
	b = _props()[1]
	var at: Vector3 = b.global_position
	await sim(1.5)
	near(b.global_position.distance_to(at), 0.0, 0.03, "viga soldada segue presa à caixa congelada")
	check(m.scene.slot == slot, "salvar de novo grava por cima")
	var count: int = save.list_scenes().size()
	m.scene.save()
	check(save.list_scenes().size() == count, "sem criar arquivo novo")
	m.scene.save("Outra")
	check(save.list_scenes().size() == count + 1, "salvar como cria outro")
	await close()
	return true


func t_unknown_content_is_skipped() -> bool:
	await open()
	var m: Variant = rig.mode
	var save: Variant = root.get_node("Save")
	rig.prop("t_caixa", Vector3(0, 0.25, 0))
	rig.prop("t_bloco", Vector3(3, 0.5, 0))
	var data: Dictionary = m.scene.to_dict("Do futuro")
	data["version"] = 99
	data["novidade"] = {"x": 1}
	data.objects.append({"uid": 50, "kind": "prop", "id": "nao_existe", "xf": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0]})
	data.objects.append({"uid": 51, "kind": "disco_voador"})
	data.objects.append("lixo")
	data.objects.append({"uid": 52, "kind": "prop", "id": "t_caixa", "xf": [1, "a"], "scale": "grande", "color": 7, "state": []})
	data.links.append({"uid": 9, "type": "weld", "a": 50, "b": 1})
	data.links.append({"uid": 10, "type": "teletransporte", "a": 1, "b": 2})
	save.save_scene("futuro", data)
	check(m.scene.open("futuro"), "abre mesmo assim")
	check(_props().size() == 3, "carrega o que conhece (%d)" % _props().size())
	var result: Dictionary = m.scene.apply(save.load_scene("futuro"))
	check(result.skipped == 5 and "5 item" in result.message, "conta e avisa o que pulou (%s)" % result.message)
	check(is_instance_valid(rig.game.player), "o jogador continua existindo")
	save.write_json("scenes/ruim.json", {"foo": 1})
	check(not m.scene.open("ruim") and _props().size() == 3, "arquivo sem cena não apaga a atual")
	check(not m.scene.open("inexistente"), "arquivo que falta não trava")
	await close()
	return true


func t_autosave() -> bool:
	await open()
	var m: Variant = rig.mode
	var save: Variant = root.get_node("Save")
	save.delete_scene("autosave")
	m.scene.tick(61.0)
	check(save.load_scene("autosave").is_empty(), "sem mudança, não grava")
	rig.prop("t_caixa", Vector3(0, 0.25, 0))
	m.touch()
	m.scene.tick(30.0)
	check(save.load_scene("autosave").is_empty(), "antes de 60 s, não grava")
	m.scene.tick(31.0)
	check((save.load_scene("autosave").get("objects", []) as Array).size() == 2, "aos 60 s grava")
	rig.prop("t_caixa", Vector3(2, 0.25, 0))
	m.touch()
	await close()
	check((save.load_scene("autosave").get("objects", []) as Array).size() == 3, "sair com mudança também grava")
	await open("autosave")
	check(_props().size() == 2 and rig.mode.scene.slot == "", "recuperação abre como cena nova")
	await close()
	return true


func t_actors_keep_pose_and_player() -> bool:
	await open()
	var m: Variant = rig.mode
	var a: Variant = rig.actor(Vector3(2, 0.1, 0))
	a.go_ragdoll(Vector3(1, 2, 0), Vector3.INF, 60.0)
	await sim(0.5)
	item.set_frozen(a, true)
	await sim(0.2)
	var hand: Vector3 = rig.bone(a, "hand_r").global_position
	await sim(0.5)
	near(rig.bone(a, "hand_r").global_position.distance_to(hand), 0.0, 0.001, "ragdoll congelado não se mexe")
	var b: Variant = rig.actor(Vector3(5, 0.1, 0))
	m.commands.possess(b)
	check(rig.game.player == b and b.is_player and rig.game.control_target == b, "assume outro personagem")
	m.scene.save("Gente")
	var slot: String = m.scene.slot
	var uid_a: int = m.world.uid_of(a)
	var uid_b: int = m.world.uid_of(b)
	await close()
	await open(slot)
	m = rig.mode
	await sim(0.5)
	a = m.world.find(uid_a)
	near(rig.bone(a, "hand_r").global_position.distance_to(hand), 0.0, 0.02, "pose de ragdoll volta igual")
	check(item.is_frozen(a), "ainda congelada")
	check(rig.game.player == m.world.find(uid_b), "o jogador volta no corpo certo")
	check(m.world.count("actor") == 3, "sem personagem sobrando (%d)" % m.world.count("actor"))
	m.selection.set_items([rig.game.player])
	m.select_tool("delete")
	rig.look(Vector3(0, 5, 20), Vector3(0, 30, 40))
	m.tool.primary_pressed()
	check(is_instance_valid(rig.game.player) and m.world.count("actor") == 3, "não exclui quem está no controle")
	await close()
	return true


func t_driving_and_flying() -> bool:
	await open()
	var m: Variant = rig.mode
	var v: Variant = rig.car(Vector3(0, 0.05, 0))
	rig.game.player.free()
	m.take_player(rig.actor(Vector3(8, 0.1, 0)))
	m.commands.drive(v)
	check(m.is_driving() and rig.game.control_target == v, "dirige o veículo")
	check(not m.tools_active(), "ferramentas guardadas ao volante")
	m.set_flying(true)
	check(m.is_flying() and rig.game.control_target == null and rig.game.camera.free_fly, "câmera livre")
	m.set_flying(false)
	check(m.is_driving() and not rig.game.camera.free_fly, "volta para o carro")
	m.world.remove(m.world.uid_of(v))
	check(rig.game.control_target == rig.game.player, "excluir o carro devolve o jogador")
	var a: Variant = rig.actor(Vector3(4, 0.1, 0))
	v = rig.car(Vector3(0, 0.05, 0))
	m.commands.sit(a)
	check(a.vehicle == v, "senta outro personagem no veículo mais próximo")
	m.physics.set_gravity("zero")
	await close()
	near(PhysicsServer3D.area_get_param(root.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY), 9.8, 0.001, "sair devolve a gravidade")
	return true


func t_map_objects() -> bool:
	await open()
	var m: Variant = rig.mode
	var p: Variant = load("res://tests/sandbox/crate.gd").new()
	p.setup("t_caixa")
	p.name = "CaixaDoMapa"
	rig.game.map.add_child(p)
	p.teleport(Transform3D(Basis.IDENTITY, Vector3(8, 0.25, 0)))
	var uid: int = m.world.uid_of(p)
	check(m.world.body_count() == 12, "objeto do mapa não gasta o limite do jogador")
	m.undo.begin("Excluir", [uid])
	m.world.remove(uid)
	m.undo.commit()
	check(not p.visible and p.collision_layer == 0, "excluir peça do mapa só a esconde")
	var data: Dictionary = m.scene.to_dict("x")
	check(data.removed == ["CaixaDoMapa"], "a cena lembra que ela saiu")
	m.undo_last()
	check(p.visible and p.collision_layer == 2, "desfazer devolve")
	m.world.remove(uid)
	m.clear_all()
	check(p.visible and p.collision_layer == 2, "limpar tudo devolve o mapa")
	m.scene.apply(data)
	check(not p.visible, "carregar tira de novo")
	await close()
	return true
