extends SandboxTestBase
## Cabeça dos bonecos: percebem, sentem, falam, brigam, se cuidam e se carregam.

const PLAYER_FAR := Vector3(30, 0.05, 30)

var heard: Array = []


func open(slot := "") -> void:
	await super.open(slot)
	heard.clear()
	var ev: Node = root.get_node("Events")
	if not ev.is_connected("said", _on_said):
		ev.connect("said", _on_said)
	_camera()


func _on_said(who: Node3D, text: String, _seconds: float) -> void:
	heard.append([who, text])


## Câmera por perto: longe dela os bonecos economizam a voz.
func _camera() -> void:
	rig.look(Vector3(0, 6, 14), Vector3(0, 1, 0))


## Boneco com o jeito escolhido, sem depender de sorteio.
func npc(at: Vector3, traits := {}) -> Variant:
	var a: Variant = rig.actor(at)
	var b: Variant = a.get_node("Brain")
	b.persona.courage = traits.get("courage", 0.5)
	b.persona.temper = traits.get("temper", 0.3)
	b.persona.humor = traits.get("humor", 0.2)
	b.persona.heart = traits.get("heart", 0.0)
	b.life._talk_wait = 999.0
	b.life._chatter = 999.0
	return b


func said(b: Variant, topic: String) -> bool:
	var lines: Array = root.get_node("Catalog").get_def("npc_lines", topic).lines
	return heard.any(func(h: Array) -> bool: return h[0] == b.a and lines.any(func(l: String) -> bool:
		return h[1] == l or (l.contains("{nome}") and (h[1] as String).begins_with(l.split("{nome}")[0]) and (h[1] as String).ends_with(l.split("{nome}")[1]))))


func until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds * 60):
		await physics_frame
		if cond.call():
			return true
	return false


func t_every_topic_has_lines() -> bool:
	await process_frame
	var cat: Node = root.get_node("Catalog")
	var used := {}
	var rx := RegEx.create_from_string("(?:say|_stop|flee_from)\\((?:by, )?\"([a-z_]+)\"")
	for f: String in DirAccess.get_files_at("res://src/npc"):
		if f.ends_with(".gd"):
			for m: RegExMatch in rx.search_all(FileAccess.get_file_as_string("res://src/npc/" + f)):
				used[m.get_string(1)] = true
	var body: Variant = load("res://src/npc/npc_body_talk.gd")
	for t: String in body.PAIN.values() + ["empurrado_1", "empurrado_2", "empurrado_3", "atropelado", "solto", "perdeu"]:
		used[t] = true
	var missing := used.keys().filter(func(t: String) -> bool: return cat.get_def("npc_lines", t).get("lines", []).size() < 3)
	check(used.size() > 35 and missing.is_empty(), "toda fala usada existe, com variação (%d assuntos, faltam %s)" % [used.size(), missing])
	return true


func t_push_is_remembered_and_returned() -> bool:
	await open()
	var me: Variant = rig.game.player
	me.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)))
	var b: Variant = npc(Vector3(0, 0.05, -1.0), {"courage": 1.0, "temper": 1.0})
	await sim(0.4)
	var pushed_back := false
	for k in 2:
		me.teleport(Transform3D(Basis.looking_at(Vector3(b.a.global_position.x - me.global_position.x, 0, b.a.global_position.z - me.global_position.z)), b.a.global_position + (me.global_position - b.a.global_position).normalized() * 1.0))
		await sim(0.1)
		me.intent.grab_pressed = true
		await sim(0.1)
		if await until(func() -> bool: return me.mode == 4, 7.0):
			pushed_back = true
			break
		await until(func() -> bool: return b.a.mode == 0, 6.0)
	check(b.offences >= 1 and b.trust < -0.1, "lembra quem empurrou (%d, %.2f)" % [b.offences, b.trust])
	check(said(b, "empurrado_1") or said(b, "empurrado_2"), "reclama do empurrão")
	check(pushed_back, "o valente devolve o empurrão")
	await close()
	return true


func t_coward_runs_from_explosion() -> bool:
	await open()
	rig.game.player.teleport(Transform3D(Basis.IDENTITY, PLAYER_FAR))
	var b: Variant = npc(Vector3(0, 0.05, 0), {"courage": 0.0})
	await sim(0.3)
	(load("res://src/world/explosion.gd") as GDScript).call("blast", rig.game, Vector3(9, 0.5, 0), 60000.0)
	var ran := await until(func() -> bool: return b.a.global_position.x < -6.0, 6.0)
	check(ran, "foge para longe da explosão (x=%.1f)" % b.a.global_position.x)
	check(said(b, "explosao") or said(b, "medo"), "grita")
	var back := await until(func() -> bool: return b.a.global_position.length() < 2.0, 30.0)
	check(back, "calmo, volta para onde estava (%.1f m)" % b.a.global_position.length())
	await close()
	return true


func t_jumps_out_of_the_way() -> bool:
	await open()
	rig.game.player.teleport(Transform3D(Basis.IDENTITY, PLAYER_FAR))
	var b: Variant = npc(Vector3(0.3, 0.05, -14))
	var car: Variant = rig.car(Vector3(0, 0.1, 6))
	await sim(1.0)
	car.linear_velocity = Vector3(0, 0, -13)
	var hit := await until(func() -> bool: return b.a.mode == 4, 2.6)
	check(not hit and absf(b.a.global_position.x) > 1.5, "sai da frente do carro (x=%.2f)" % b.a.global_position.x)
	check(said(b, "carro_vindo"), "avisa")
	await close()
	return true


func t_fight_ends_with_someone_down() -> bool:
	await open()
	rig.game.player.teleport(Transform3D(Basis.IDENTITY, PLAYER_FAR))
	var one: Variant = npc(Vector3(-1.5, 0.05, 0), {"courage": 1.0, "temper": 1.0})
	var two: Variant = npc(Vector3(1.5, 0.05, 0), {"courage": 1.0, "temper": 1.0})
	await sim(0.4)
	one.anger = 0.9
	one.start_fight(two.a)
	var both := await until(func() -> bool: return one.a.fight.grit < 0.95 and two.a.fight.grit < 0.95, 8.0)
	check(both, "os dois trocam socos")
	var out := await until(func() -> bool: return (one.a.mode == 4 and one.a.ragdoll.is_out()) or (two.a.mode == 4 and two.a.ragdoll.is_out()), 24.0)
	check(out, "alguém é nocauteado")
	check(one.regard(two.a) < 0.0 or two.regard(one.a) < 0.0, "fica a rixa")
	var calm := await until(func() -> bool: return one.doing != 3 and two.doing != 3 and one.a.mode == 0 and two.a.mode == 0, 25.0)
	check(calm, "a briga acaba e os dois voltam a ficar em pé")
	await close()
	return true


func t_helper_carries_and_heals() -> bool:
	await open()
	rig.game.player.teleport(Transform3D(Basis.IDENTITY, PLAYER_FAR))
	var hurt: Variant = npc(Vector3(0, 0.05, 0))
	var kind: Variant = npc(Vector3(6, 0.05, 0), {"heart": 1.0})
	await sim(0.4)
	hurt.a.go_ragdoll(Vector3(-2, 1, 0), Vector3.INF, 2.0)
	hurt.a.ragdoll.knock_out(3.0)
	hurt.a.damage.bruise(&"cabeca", 0.6)
	var up := 0.0
	var moved := 0.0
	var from := Vector3.INF
	var stretch := 0.0
	var knelt := false
	for i in 60 * 22:
		await physics_frame
		if hurt.a.carried_by:
			if from == Vector3.INF:
				from = hurt.a.ragdoll.center()
			up = maxf(up, hurt.a.ragdoll.center().y)
			moved = maxf(moved, hurt.a.ragdoll.center().distance_to(from))
			var hip: Vector3 = hurt.a.ragdoll.center()
			stretch = maxf(stretch, hip.distance_to(hurt.a.ragdoll.by_name["spine_03"].global_position))
		knelt = knelt or kind.care.is_kneeling()
		if knelt and hurt.a.mode == 0:
			break
	check(up > 0.85, "levanta no colo (%.2f m)" % up)
	check(moved > 2.0, "leva para outro lugar (%.1f m)" % moved)
	check(stretch < 0.55, "o corpo não estica (%.2f m)" % stretch)
	check(knelt and hurt.a.mode == 0, "ajoelha, cuida e a pessoa levanta")
	check(hurt.a.damage.worst() < 0.1, "curado (%.2f)" % hurt.a.damage.worst())
	await sim(0.6)
	check(said(hurt, "obrigado") and hurt.regard(kind.a) > 0.3, "agradece e vira amigo")
	check(hurt.a.carried_by == null and kind.a.carry.who == null, "ninguém fica preso")
	await close()
	return true


func t_rests_until_healed() -> bool:
	await open()
	rig.game.player.teleport(Transform3D(Basis.IDENTITY, PLAYER_FAR))
	var b: Variant = npc(Vector3(0, 0.05, 0))
	await sim(0.3)
	b.a.damage.bruise(&"bracos_e", 0.5)
	await sim(1.0)
	check(b.a.emotes.current == "pose_sentado", "senta para se cuidar")
	var healed := await until(func() -> bool: return b.a.damage.values.is_empty() and b.a.mode == 0, 12.0)
	await sim(0.6)
	check(healed and said(b, "curado"), "levanta curado")
	await close()
	return true


func t_orders_and_save() -> bool:
	await open()
	var m: Variant = rig.mode
	var me: Variant = rig.game.player
	me.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)))
	var b: Variant = npc(Vector3(10, 0.05, 0))
	await sim(0.3)
	m.commands.next_orders(b.a)
	m.commands.next_orders(b.a)
	check(b.orders == 2, "segue é a terceira ordem")
	check(await until(func() -> bool: return b.a.global_position.distance_to(me.global_position) < 3.0, 6.0), "vem até o jogador")
	var car: Variant = rig.car(Vector3(4, 0.1, 0))
	await sim(0.5)
	me.enter_vehicle(car)
	check(await until(func() -> bool: return b.a.vehicle == car, 6.0), "entra de carona")
	me.exit_vehicle()
	check(await until(func() -> bool: return b.a.vehicle == null, 3.0), "desce quando o jogador desce")
	b.trust = -0.5
	var id: int = b.persona.id
	var data: Dictionary = m.world.capture(b.a)
	m.world.remove(m.world.uid_of(b.a))
	await sim(0.1)
	var again: Variant = m.world.restore(JSON.parse_string(JSON.stringify(data))).get_node("Brain")
	check(again.persona.id == id and again.orders == 2 and absf(again.trust + 0.5) < 0.01, "salvar guarda a pessoa, a ordem e a mágoa")
	again.set_orders(4)
	heard.clear()
	again.a.shove(Vector3(2, 0, 0))
	await sim(2.0)
	check(heard.is_empty(), "sem reação fica calado")
	await close()
	return true


func t_two_chat_and_bubbles_show() -> bool:
	await open()
	rig.game.player.teleport(Transform3D(Basis.IDENTITY, PLAYER_FAR))
	var one: Variant = npc(Vector3(-1.5, 0.05, 0), {"temper": 0.0})
	var two: Variant = npc(Vector3(1.5, 0.05, 0), {"temper": 0.0})
	one.life._talk_wait = 0.0
	two.life._talk_wait = 0.0
	var spoke := await until(func() -> bool: return heard.any(func(h: Array) -> bool: return h[0] == one.a) and heard.any(func(h: Array) -> bool: return h[0] == two.a), 12.0)
	check(spoke, "um fala, o outro responde")
	var f: Vector3 = one.a.forward()
	check(f.dot((two.a.global_position - one.a.global_position).normalized()) > 0.6, "de frente um para o outro")
	var bubbles: Array = rig.game.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.has_method("text_of"))
	check(bubbles.size() == 1 and (bubbles[0].text_of(one.a) + bubbles[0].text_of(two.a)) != "", "o balão aparece")
	check(await until(func() -> bool: return one.life._partner == null and two.life._partner == null, 20.0), "a conversa termina")
	check(one.regard(two.a) > 0.0, "e aproxima os dois")
	await close()
	return true


## Mira na altura `up` do boneco e puxa o gatilho uma vez.
func shoot(target: Vector3) -> void:
	var m: Variant = rig.mode
	m.select_tool("pistol")
	rig.look(target + Vector3(0, 0.3, 5), target)
	await sim(0.1)
	m.tool.primary_pressed()
	m.tool.primary_released()
	await sim(0.1)


func t_gunshot_scatters_everyone() -> bool:
	await open()
	var me: Variant = rig.game.player
	me.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 4)))
	var brave: Variant = npc(Vector3(0, 0.05, -2), {"courage": 1.0, "temper": 1.0})
	var other: Variant = npc(Vector3(-5, 0.05, -2), {"courage": 0.5})
	await sim(0.4)
	await shoot(Vector3(4, 0.0, -3))
	check(brave.doing == 2 and other.doing == 2, "até o valente corre do tiro (%d, %d)" % [brave.doing, other.doing])
	check(said(brave, "tiro") or said(other, "tiro"), "gritam")
	await sim(3.0)
	check(brave.a.global_position.distance_to(me.global_position) > 14.0 and other.a.global_position.distance_to(me.global_position) > 14.0, "para longe de quem atirou")
	check(not brave.a.dead and not other.a.dead, "bala no chão não machuca")
	await close()
	return true


func t_death_and_witness() -> bool:
	await open()
	var me: Variant = rig.game.player
	me.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 4)))
	var victim: Variant = npc(Vector3(0, 0.05, -2))
	var witness: Variant = npc(Vector3(-6, 0.05, -2), {"heart": 1.0, "courage": 1.0})
	await sim(0.4)
	await shoot(victim.a.global_position + Vector3.UP * 1.66)
	check(victim.a.dead and victim.a.mode == 4, "tiro na cabeça mata")
	check(witness.doing == 2 and witness.terrified and witness.trust < -0.4, "quem viu foge e marca o assassino")
	await sim(9.0)
	check(victim.a.mode == 4, "morto não levanta")
	check(witness.care.who == null, "ninguém trata quem morreu")
	heard.clear()
	await until(func() -> bool: return witness.doing == 0 and witness.a.mode == 0, 6.0)
	me.teleport(Transform3D(Basis.IDENTITY, witness.a.global_position + Vector3(4, 0, 0)))
	var from: Vector3 = witness.a.global_position
	await sim(2.5)
	check(said(witness, "fica_longe") and witness.a.global_position.distance_to(from) > 1.0, "e não deixa mais chegar perto")
	rig.mode.undo.undo()
	await sim(1.0)
	check(not victim.a.dead and victim.a.mode == 0, "desfazer traz de volta")
	await close()
	return true


func t_wound_then_revive() -> bool:
	await open()
	rig.game.player.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 6)))
	var b: Variant = npc(Vector3(0, 0.05, -2), {"courage": 1.0})
	await sim(0.4)
	await shoot(b.a.global_position + Vector3.UP * 1.2)
	# O braço balança na frente do peito: a bala pode pegar em qualquer um dos dois.
	check(b.a.mode == 4 and not b.a.dead and b.a.fight.health <= 0.8, "no corpo derruba, não mata (%.2f)" % b.a.fight.health)
	check(await until(func() -> bool: return b.doing == 2, 12.0), "levanta e foge")
	b.a.die(rig.game.player)
	await sim(1.0)
	rig.mode.commands.toggle_ragdoll(b.a)
	check(await until(func() -> bool: return b.a.mode == 0, 4.0) and not b.a.dead and b.a.damage.values.is_empty(), "Levantar ressuscita inteiro")
	await close()
	return true


func t_bullets_on_things() -> bool:
	await open()
	rig.game.player.teleport(Transform3D(Basis.IDENTITY, Vector3(9, 0.05, 9)))
	var car: Variant = rig.car(Vector3(0, 0.1, 0))
	await sim(1.0)
	var w: Variant = car.dynamics.wheels[0]
	var out: Vector3 = car.global_basis.x * signf(w.anchor.x)
	var hub: Vector3 = car.to_global(w.anchor)
	rig.mode.select_tool("pistol")
	rig.look(hub + out * 5.0, hub)
	await sim(0.1)
	rig.mode.tool.primary_pressed()
	rig.mode.tool.primary_released()
	check(car.damage.wheels[0] > 0.2, "fura o pneu (%.2f)" % car.damage.wheels[0])
	var pane: StringName = car.damage.glass.states.keys()[0]
	car.damage.on_bullet(car.to_global(car.visual.panes[pane].center), Vector3.FORWARD)
	check(car.damage.glass.states.values().has(1), "trinca o vidro")
	car.damage.on_bullet(car.to_global(car.visual.panes[pane].center), Vector3.FORWARD)
	check(car.damage.glass.states.values().has(2), "o segundo tiro estoura")
	await close()
	return true


func t_player_can_punch_back() -> bool:
	await open()
	var me: Variant = rig.game.player
	me.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)))
	var b: Variant = npc(Vector3(0, 0.05, -1.0), {"courage": 1.0, "temper": 1.0})
	await sim(0.3)
	b.offences = 3
	b.anger = 1.0
	b.start_fight(me)
	me.intent.grab_pressed = true
	await sim(0.7)
	check(b.a.fight.grit < 0.95 and b.a.mode == 0, "o botão de empurrar vira soco (%.2f)" % b.a.fight.grit)
	check(await until(func() -> bool: return me.fight.grit < 0.95, 5.0), "e ele revida no soco")
	await close()
	return true


## Pose montada pelo jogador é cena: o boneco não sai dela.
func t_posed_doll_stays() -> bool:
	await open()
	var me: Variant = rig.game.player
	me.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)))
	var b: Variant = npc(Vector3(0, 0.05, -3), {"courage": 0.0})
	await sim(0.2)
	rig.mode.commands.emote(b.a, "pose_heroi")
	await sim(0.2)
	b.feel(1.0, 0.0)
	await sim(2.0)
	check(b.a.emotes.current == "pose_heroi" and b.a.global_position.distance_to(Vector3(0, 0, -3)) < 0.3, "continua na pose")
	await close()
	return true
