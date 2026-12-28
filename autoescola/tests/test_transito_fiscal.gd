extends TestBase
## Fiscalização visível: agente que comanda o cruzamento, viatura e radar.

const HOLD := 4.5


func _rig(at: Vector3, cars: float, peds := -1.0, sd := 7) -> Variant:
	var r: Variant = load("res://tests/traffic_rig.gd").new()
	await r.open(self, "cidade", at, cars, peds, sd)
	return r


## Quem comanda: gesto e ordem batem, o semáforo pisca, e ele não fica no caminho.
func t_ordens() -> bool:
	var r: Variant = await _rig(Vector3(0, 0, 300), 0.0)
	var placed := 0
	for l: Dictionary in r.session.net.lights:
		placed += int(r.traffic.post_agent(l.junction) != null)
	print("  %d de %d cruzamentos com lugar para o agente" % [placed, r.session.net.lights.size()])
	check(placed >= 3, "há cruzamentos com lugar seguro para o agente")
	await r.run(0.2)
	var a: Variant = null
	for l: Dictionary in r.session.net.lights:
		a = a if a else r.traffic.agent_at(l.junction)
	var by_axis := [PackedInt32Array(), PackedInt32Array()]
	for st: Dictionary in r.session.net.stops:
		if st.junction == a.junction:
			by_axis[a.axis_of(r.session.net.lanes[st.lane].dir(9999.0))].append(st.lane)
	check(by_axis[0].size() > 0 and by_axis[1].size() > 0, "o agente enxerga os dois sentidos que se cortam")
	var wrong := 0
	var gestures := {}
	var opened := [0, 0]
	var lights := {}
	for i in 60 * 45:
		await physics_frame
		gestures[a.human.anim] = true
		var go := [r.traffic.agent_order(by_axis[0][0]) == &"go", r.traffic.agent_order(by_axis[1][0]) == &"go"]
		wrong += int(go[0] and go[1]) + int((go[0] or go[1]) == (a.human.anim == &"arm_up"))
		for k in 2:
			opened[k] += int(go[k])
			if go[k] and a.human.anim == &"arms_wide":
				# Braços na direção do fluxo: param quem os corta.
				var arms: Vector3 = a.human.global_basis.x
				wrong += int(r.traffic.agent_held(by_axis[1 - k][0]) > 7.0 and absf(arms.dot(r.session.net.lanes[by_axis[k][0]].dir(9999.0))) < 0.7)
		for st: Dictionary in r.session.net.stops:
			if st.junction == a.junction:
				lights[r.session.net.light(st.group)] = true
	check(wrong == 0, "gesto e ordem sempre combinam (%d erros)" % wrong)
	check(opened[0] > 300 and opened[1] > 300, "os dois eixos ganham a vez %s" % str(opened))
	check(gestures.size() == 3, "usa os três gestos %s" % str(gestures.keys()))
	check(lights.keys().size() == 2 and lights.has(&"yellow") and lights.has(&"off"), "semáforo em amarelo piscante")
	await r.close()
	return true


func t_todos_obedecem() -> bool:
	var probe: Variant = await _rig(Vector3(0, 0, 300), 0.0)
	var where := -1
	for l: Dictionary in probe.session.net.lights:
		if probe.traffic.post_agent(l.junction):
			where = l.junction
	var center: Vector3 = probe.session.net.junctions[where].center
	await probe.close()
	var r: Variant = await _rig(center + Vector3(24, 0, 24), 1.0, 0.8)
	var a: Variant = r.traffic.post_agent(where)
	var passed_by := {}
	var bad: Array[String] = []
	var walked := [0]
	var state := {}
	var each := func(_dt: float) -> void:
		for c: Variant in r.traffic.cars:
			if r.session.net.lanes[c.lane_id].junction == where:
				passed_by[c.id] = true
		for w: Variant in r.people.walkers:
			var c: int = w.user.crosswalk
			if w.state == 2 and state.get(w, -1) != 2 and c >= 0 and r.traffic.lights.junction_of(r.session.net.crosswalks[c].group) == where:
				walked[0] += 1
				var cw: Dictionary = r.session.net.crosswalks[c]
				if a.holds(cw.b - cw.a):
					bad.append("t=%.0f faixa %d" % [r.traffic.clock, c])
			state[w] = w.state
	await r.run(150.0, each)
	print("  %d veículos e %d pedestres passaram pelo agente" % [passed_by.size(), walked[0]])
	check(passed_by.size() >= 8, "o cruzamento anda (%d)" % passed_by.size())
	check(r.ran_agent.is_empty(), "nenhum motorista desobedece %s" % str(r.ran_agent.slice(0, 3)))
	check(bad.is_empty(), "nenhum pedestre começa contra a ordem %s" % str(bad))
	check(r.hits.is_empty() and r.run_over.is_empty(), "sem batida nem atropelamento %s" % str(r.hits.slice(0, 3) + r.run_over.slice(0, 3)))
	check(r.longest < 100.0, "nada trava (%.0f s) %s" % [r.longest, r.stuck])
	await r.close()
	return true


## Aula e exame: o robô ainda não lê gestos, então ninguém assume o semáforo.
func t_so_no_livre() -> bool:
	for kind: String in ["livre", "exame_b"]:
		var s: Variant = load("res://src/school/session.gd").new()
		s.config = {"map": "cidade", "traffic": 0.3, "seed": 3, "kind": kind}
		s.net = RoadNet.load_map("cidade")
		root.add_child(s)
		var t: Variant = load("res://src/traffic/traffic_system.gd").new()
		s.add_child(t)
		t.setup(s)
		var n: int = t.junctions.agents.size()
		check(n == (2 if kind == "livre" else 0), "%s: %d agentes" % [kind, n])
		s.queue_free()
		await process_frame
	return true


func t_viatura() -> bool:
	var r: Variant = await _rig(RoadNet.load_map("cidade").spots["exame_1"].origin, 0.5)
	var p: Variant = r.traffic.patrol
	p._next = 9999.0
	var ok := false
	for i in 40:
		ok = ok or p.cruise()
		if ok:
			break
		await physics_frame
	check(ok and p.car in r.traffic.cars, "a viatura entra no trânsito")
	check(p.car.body.kit != null and p.car.body.kit.visible and not p.car.body.kit.working, "pintada, com as luzes apagadas em patrulha")
	var body: Variant = p.car.body
	var from: Vector3 = p.car.user.pos
	await r.run(30.0)
	check(p.car == null or p.car.user.pos.distance_to(from) > 15.0, "circula como os outros")
	if p.car:
		r.traffic.pool.remove(p.car)
	check(body.kit == null, "o corpo devolvido volta a ser um carro comum")
	p.car = null
	# Parada: procura a vaga à frente do jogador, em qualquer trecho com vagas livres.
	ok = false
	for l: RoadLane in r.session.net.lanes:
		if l.junction >= 0 or l.length < 60.0:
			continue
		r.traffic.focus = l.point(5.0)
		r.traffic.focus_dir = l.dir(5.0)
		if p.stand():
			ok = true
			break
	check(ok, "acha uma vaga à vista para ficar parada")
	if ok:
		check(p.car.user.parked and p.car.body.kit.working, "parada com as luzes ligadas")
		check(r.session.users.list.has(p.car.user), "conta como veículo estacionado")
		r.traffic.clear_around(p.car.user.pos, 20.0)
		check(p.car.body == null, "sai se o jogador for recolocado ali")
	await r.close()
	return true


## Radar injetado: só quem passa do limite com a tolerância do equipamento.
func t_radar() -> bool:
	var r: Variant = await _rig(Vector3.ZERO, 0.0)
	var lane: RoadLane = null
	for l: RoadLane in r.session.net.lanes:
		if l.junction < 0 and l.kind == &"drive" and l.length > 80.0 and l.limit >= 40.0:
			lane = l
			break
	r.session.net.cameras.append({"lane": lane.id, "s": 45.0, "limit": 60.0, "pos": lane.point(45.0)})
	r.me.parked = false
	var shots: Array = []
	var seen := func(_v: Node3D, kmh: float, limit: float) -> void: shots.append([kmh, limit])
	var bus: Node = root.get_node("Events")
	bus.connect("speed_camera", seen)
	for row: Array in [[58.0, 0], [66.0, 0], [69.0, 1], [95.0, 1]]:
		shots.clear()
		var s := 20.0
		while s < 70.0:
			r.me.pos = lane.point(s)
			r.me.forward = lane.dir(s)
			r.me.vel = lane.dir(s) * float(row[0]) / 3.6
			await physics_frame
			s += float(row[0]) / 3.6 / 60.0
		check(shots.size() == row[1], "a %d km/h numa via de 60: %d foto(s)" % [row[0], row[1]])
		if row[1] == 1 and shots.size() == 1:
			near(shots[0][0], row[0], 0.5, "velocidade registrada")
	# De ré ou parado em cima do laço não gera foto.
	shots.clear()
	r.me.vel = Vector3.ZERO
	r.me.pos = lane.point(45.0 - r.me.half_len)
	for i in 30:
		await physics_frame
	check(shots.is_empty(), "parado sobre o laço não fotografa")
	bus.disconnect("speed_camera", seen)
	await r.close()
	return true
