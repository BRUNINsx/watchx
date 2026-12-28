extends TestBase
## Pedestres na cidade: atravessam só com segurança, os motoristas cedem, a queda
## passa e a pessoa levanta, e a API da sessão funciona.

const S := {"CROSS": 2, "DOWN": 5}


func _rig(cars: float, peds: float, sd := 7) -> Variant:
	var r: Variant = load("res://tests/traffic_rig.gd").new()
	await r.open(self, "cidade", RoadNet.load_map("cidade").spots["exame_1"].origin, cars, peds, sd)
	return r


func t_convivio() -> bool:
	var r: Variant = await _rig(1.0, 1.0)
	print("  pessoas: %d de %d" % [r.people.count(), r.people.target()])
	var red: Array[String] = []
	var begun := {}
	var state := {}
	var each := func(_dt: float) -> void:
		for w: Variant in r.people.walkers:
			if w.state == S.CROSS and state.get(w, -1) != S.CROSS:
				var c: int = w.user.crosswalk
				begun[c] = begun.get(c, 0) + 1
				if c >= 0 and not r.people.watch.may_walk(c):       # semáforo ou agente
					red.append(str(c))
			state[w] = w.state
	var t0 := Time.get_ticks_msec()
	await r.run(180.0, each)
	var crossed := 0
	for k: int in begun:
		crossed += begun[k]
	print("  %.2f ms por passo; %d travessias (%d fora da faixa); %d freadas fortes; maior espera %.0f s %s" % [(Time.get_ticks_msec() - t0) / 10800.0, crossed, begun.get(-1, 0), r.hard, r.longest, r.stuck])
	check(r.people.count() >= int(r.people.target() * 0.8) and r.people.count() <= r.people.target() + 1, "calçadas povoadas conforme a densidade (%d)" % r.people.count())
	check(crossed > 15, "as pessoas atravessam (%d)" % crossed)
	check(red.is_empty(), "ninguém começa no vermelho do pedestre %s" % str(red))
	check(r.run_over.is_empty(), "nenhum NPC toca em pedestre %s" % str(r.run_over.slice(0, 4)))
	check(r.hits.is_empty(), "zero batidas entre NPCs %s" % str(r.hits.slice(0, 4)))
	check(r.red.is_empty() and r.ran_stop.is_empty(), "sinais respeitados com gente na rua")
	check(r.longest < 100.0, "nada trava (%.0f s)" % r.longest)
	await r.close()
	return true


## O jogador chega à faixa: quem espera só entra quando ele para.
func t_espera_e_atravessa() -> bool:
	var r: Variant = await _rig(0.0, 0.05)
	var net: RoadNet = r.session.net
	var id := -1
	for c in net.crosswalks:
		var ls: Array = c.lanes[0]
		if c.group == &"" and net.lanes[int(ls[0])].junction < 0 and float(ls[1]) > 45.0:
			id = c.id
			break
	check(id >= 0, "há faixa sem semáforo no meio de quadra ou na chegada")
	var l := net.lanes[int(net.crosswalks[id].lanes[0][0])]
	var at := float(net.crosswalks[id].lanes[0][1])
	r.people.make_wait_at(id)
	var w: Variant = r.people.walkers[-1]
	r.me.parked = false
	var place := func(s: float, v: float) -> void:
		r.me.pos = l.point(s)
		r.me.forward = l.dir(s)
		r.me.vel = l.dir(s) * v
	place.call(at - 42.0, 10.0)
	var s := at - 42.0
	var early := false
	var waited := false
	# Passa direto a 36 km/h: a pessoa não pode entrar na frente.
	for i in 240:
		s += 10.0 / 60.0
		place.call(s, 10.0)
		await physics_frame
		waited = waited or w.user.waiting
		if s < at + 4.0:
			early = early or w.user.crossing
	check(waited, "a pessoa sinaliza que quer atravessar")
	check(not early, "não entra na frente de quem não vai parar")
	# Nova pessoa; agora o jogador para antes da faixa.
	place.call(at - 60.0, 0.0)
	await sim(14.0)
	r.people.make_wait_at(id)
	w = r.people.walkers[-1]
	s = at - 8.0
	place.call(s, 6.0)
	await sim(2.0)
	check(not w.user.crossing, "espera enquanto o carro ainda anda")
	place.call(s + 2.5, 0.0)
	var far: Vector3 = w.curb_b
	for i in 1500:
		await physics_frame
		if not w.user.crossing and w.pos.distance_to(far) < 3.0:
			break
	check(w.pos.distance_to(far) < 3.0, "atravessa quando o carro para")
	check(not w.user.crossing and not w.user.waiting, "livra a faixa ao chegar")
	await r.close()
	return true


func t_queda_e_api() -> bool:
	var r: Variant = await _rig(0.0, 0.0)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	ground.collision_layer = 1
	r.session.add_child(ground)
	ground.global_position = r.me.pos
	var got: Array = []
	var events: Node = root.get_node("Events")
	events.connect("pedestrian_hit", func(_p: Node3D, _v: Node3D, speed: float) -> void: got.append(speed))
	r.me.parked = false
	for k: Array in [[1.2, "esbarrão"], [4.0, "leve"], [10.0, "forte"]]:
		got.clear()
		var at: Vector3 = r.me.pos + Vector3(300, 0, 0)
		var n: Node3D = r.people.spawn_at(at)
		var w: Variant = r.people.walkers[-1]
		w.pause = 99.0
		r.me.forward = Vector3.FORWARD
		var from: Vector3 = r.me.pos
		r.me.pos = at + Vector3(0, 0, 2.2)
		r.me.vel = Vector3.FORWARD * k[0]
		await physics_frame
		await physics_frame
		r.me.vel = Vector3.ZERO
		r.me.pos = from
		check(got.size() == 1, "%s: avisa uma vez (%s)" % [k[1], str(got)])
		var fell := false
		for i in 720:
			await physics_frame
			fell = fell or w.state == S.DOWN and w.human.global_basis.y.y < 0.4
		check(fell == (k[0] > 2.0), "%s: %s" % [k[1], "cai" if k[0] > 2.0 else "só se desequilibra"])
		check(w.human.global_basis.y.y > 0.95, "%s: termina na vertical" % k[1])
		check(w.on_feet() == (k[0] < 6.0), "%s: %s" % [k[1], "de pé" if k[0] < 6.0 else "sentado, esperando atendimento"])
		check(absf(w.pos.y - at.y) < 0.12, "%s: no nível do chão (%.2f)" % [k[1], w.pos.y - at.y])
		n.queue_free()
		await physics_frame
		await physics_frame
		check(not r.session.users.list.has(w.user) and r.people.count() == 0, "%s: liberar o nó limpa o registro" % k[1])
	await r.close()
	r = await _rig(0.0, 1.0)
	var c: Vector3 = r.people.walkers[0].pos
	r.people.clear_around(c, 15.0)
	var left: Array = r.people.walkers.filter(func(w: Variant) -> bool: return w.pos.distance_to(c) < 15.0)
	check(left.is_empty(), "clear_around esvazia o lugar")
	await r.close()
	return true


## Passagem tomada por um veículo parado: ninguém fica plantado no meio da pista.
func t_ninguem_para_no_meio() -> bool:
	for on_crosswalk: bool in [true, false]:
		var r: Variant = await _rig(0.0, 0.0)
		var net: RoadNet = r.session.net
		var id := -1
		for c in net.crosswalks:
			if c.group == &"" and c.lanes.size() == 2 and net.lanes[int(c.lanes[0][0])].junction < 0:
				id = c.id
				break
		var cw: Dictionary = net.crosswalks[id]
		r.me.pos = cw.a + (cw.a - cw.b).normalized() * 25.0
		r.people.make_wait_at(id)
		var w: Variant = r.people.walkers[-1]
		w.pinned = false
		for i in 60 * 8:
			await physics_frame
			if w.user.crossing and w.pos.distance_to(w.curb_a) > 2.5:
				break
		check(w.user.crossing, "entrou na pista")
		if not on_crosswalk:
			w.edge = -1
			w.set_flags(true, false, -1)
		# Um ônibus para atravessado bem na frente dela.
		var ahead: Vector3 = (w.curb_b - w.curb_a).normalized()
		var bus := RoadUser.new()
		bus.kind = &"bus"
		bus.half_len = 6.0
		bus.half_width = 1.25
		bus.pos = w.pos + ahead * 2.6
		bus.forward = ahead.cross(Vector3.UP)
		r.session.users.add(bus)
		var on_road := 0.0
		for i in 60 * 20:
			await physics_frame
			if w.user.crossing:
				on_road += 1.0 / 60.0
		check(w.human != null and on_road < 12.0 and not w.user.crossing, "%s: sai da pista em %.0f s" % ["na faixa" if on_crosswalk else "fora da faixa", on_road])
		await r.close()
	return true
