extends TestBase
## Manobras do dia a dia dos NPCs, uma por vez: vaga, ponto de ônibus, troca de
## faixa, buzina; e a travessia fora da faixa.

var r: Variant


func _open(cars := 0.0, peds := -1.0) -> void:
	r = load("res://tests/traffic_rig.gd").new()
	await r.open(self, "cidade", Vector3(0, 0, 400), cars, peds)


func _car(id: String, kind: StringName, lane: int, s: float, v: float) -> Variant:
	var c: Variant = r.traffic.pool.make(id, kind)
	c.set_profile(&"normal", r.traffic.rng)
	r.traffic.pool.place(c, lane, s)
	c.v = v
	return c


func _alive(lane: RoadLane, s: float) -> void:
	r.me.pos = lane.point(s) + lane.dir(s).cross(Vector3.UP) * 16.0


func t_estaciona_e_sai() -> bool:
	await _open()
	var pk: Variant = r.traffic.parking
	var c: Variant = null
	var spot := {}
	for id: int in pk._by_lane:
		for slot: Dictionary in pk._by_lane[id]:
			if c == null and slot.s > 28.0 and slot.len > 5.0:
				_alive(r.session.net.lanes[id], slot.s)
				await sim(0.6)           # os vizinhos de vaga aparecem
				c = _car("hatch_manual", &"car", id, slot.s - 23.0, 5.0)
				spot = slot
				if not pk._room_at(slot, c):
					r.traffic.pool.remove(c)
					c = null
	check(c != null, "há vaga livre para a prova")
	if c == null:
		return false
	spot.used = true
	c.slot = spot
	c.park_t = 0.0
	var signal_in := false
	for i in 60 * 40:
		await physics_frame
		signal_in = signal_in or c.user.signal_side == 1
		if c.user.parked:
			break
	check(c.user.parked, "estaciona de ré na vaga (t=%.0f)" % r.traffic.clock)
	check(signal_in, "com a seta da direita")
	check(c.user.pos.distance_to(spot.pos) < 0.6, "dentro da vaga (%.2f m do centro)" % c.user.pos.distance_to(spot.pos))
	c.park_t = 1.0
	var signal_out := false
	for i in 60 * 25:
		await physics_frame
		signal_out = signal_out or c.user.parked and c.user.signal_side == -1
		if not c.user.parked and absf(c.d) < 0.4 and c.v > 3.0:
			break
	check(signal_out, "avisa com a seta da esquerda antes de sair")
	check(not c.user.parked and absf(c.d) < 0.4 and c.v > 3.0, "volta para o centro da faixa e segue")
	check(not spot.used, "a vaga fica livre de novo")
	await r.close()
	return true


func t_ponto_de_onibus() -> bool:
	await _open()
	var stops: Dictionary = r.traffic.graph.bus_stops
	var id := -1
	for k: int in stops:
		if stops[k] > 20.0:
			id = k
	check(id >= 0, "o mapa tem ponto de ônibus na malha")
	_alive(r.session.net.lanes[id], stops[id])
	var c: Variant = _car("onibus_urbano", &"bus", id, maxf(stops[id] - 22.0, 13.0), 6.0)
	var still := 0.0
	var where := 0.0
	for i in 60 * 40:
		await physics_frame
		if c.v < 0.05 and c.bus_wait > 0.0:
			still += 1.0 / 60.0
			where = c.lane_s - c.length * 0.5
		elif still > 1.0 and c.v > 3.0:
			break
	near(where, stops[id], 1.5, "para com o meio do ônibus no ponto")
	check(still > 6.0 and still < 15.0, "espera o embarque (%.0f s)" % still)
	check(c.v > 3.0, "e segue viagem")
	await r.close()
	return true


func t_troca_de_faixa() -> bool:
	await _open()
	var from: RoadLane = null
	for l: RoadLane in r.session.net.lanes:
		if l.junction < 0 and l.kind == &"drive" and l.change_left and l.left >= 0 and l.length > 38.0 and (from == null or l.length > from.length):
			from = l
	check(from != null, "há via com duas faixas no mesmo sentido")
	_alive(from, 40.0)
	# Um lento à frente; quem vem atrás quer passar.
	var slow: Variant = _car("hatch_manual", &"car", from.id, 34.0, 2.0)
	slow.limit = 2.0
	var c: Variant = _car("hatch_manual", &"car", from.id, 14.0, 7.0)
	c.patience = 1.0
	var lit := 0.0
	var changed := false
	var jump := 0.0
	var last: Vector3 = c.user.pos
	for i in 60 * 30:
		await physics_frame
		slow.v = minf(slow.v, 2.0)
		jump = maxf(jump, last.distance_to(c.user.pos))
		last = c.user.pos
		if c.lane_id == from.left:
			changed = true
			break
		if c.user.signal_side == -1:
			lit += 1.0 / 60.0
	check(changed, "muda para a faixa da esquerda (t=%.0f)" % r.traffic.clock)
	check(lit > 1.0, "seta ligada antes (%.1f s)" % lit)
	await r.run(4.0)
	check(absf(c.d) < 0.5, "acaba no centro da faixa nova (%.2f m)" % c.d)
	check(jump < 0.5, "sem salto (%.2f m num passo)" % jump)
	check(r.hits.is_empty(), "sem encostar em ninguém")
	await r.close()
	return true


func t_buzina() -> bool:
	await _open()
	var l: RoadLane = null
	for k: RoadLane in r.session.net.lanes:
		if k.junction < 0 and k.kind == &"drive" and k.length > 60.0 and k.opposite >= 0 and not k.change_left and r.session.net.stops_of(k.id).size() > 0 and (l == null or k.length > l.length):
			l = k
	var line: float = r.session.net.stops_of(l.id)[0].s
	r.me.parked = false
	r.me.vel = Vector3.ZERO
	r.me.pos = l.point(line - r.me.half_len - 0.5)
	r.me.forward = l.dir(line)
	var c: Variant = _car("hatch_manual", &"car", l.id, line - 22.0, 5.0)
	var toots: Array[float] = []
	var last := -INF
	var shut := 0
	for i in 60 * 60:
		await physics_frame
		if r.traffic.last_honk > last and r.traffic.last_honk > 0.0:
			last = r.traffic.last_honk
			toots.append(last)
			for o: Variant in r.traffic.player.options:
				shut += int(r.traffic.junctions.closed(o))
	print("  buzinadas em 60 s: %s" % str(toots))
	check(toots.size() >= 1, "reclama de quem dorme com a passagem livre")
	check(toots.size() <= 5 and toots[0] > 5.0, "com paciência e sem insistir")
	check(shut == 0, "nunca com o sinal fechado")
	check(c.v < 0.1 or c.user.pos.distance_to(r.me.pos) > 4.0, "e não empurra o jogador")
	await r.close()
	return true


func t_fora_da_faixa() -> bool:
	await _open(0.2, 1.0)
	var spot: Vector3 = r.session.net.spots["exame_1"].origin
	r.me.pos = spot
	var tries := 0
	var odd: Array[String] = []
	var walking := {}
	var each := func(_dt: float) -> void:
		for w: Variant in r.people.walkers:
			if w.state == 2 and w.user.crosswalk == -1 and (w.user.crossing or walking.has(w)):
				if not walking.has(w):
					walking[w] = true
					var l: RoadLane = r.session.net.nearest(w.pos).lane
					if l.limit > 40.0 or l.junction >= 0:
						odd.append("via de %d" % l.limit)
					for k: Dictionary in r.session.net.crosswalks:
						if w.pos.distance_to((k.a + k.b) * 0.5) < 25.0:
							odd.append("havia faixa perto")
				var at: Dictionary = r.session.net.locate(w.pos, w.facing)
				if not at.is_empty() and at.inside and not w.user.crossing:
					odd.append("sem avisar os motoristas")
	for i in 40:
		tries += int(r.people._stray_cross())
		await r.run(3.0, each)
	print("  %d travessias fora da faixa" % tries)
	check(tries > 0, "às vezes alguém atravessa fora da faixa")
	check(odd.is_empty(), "só em rua local, longe de faixa e visível aos motoristas %s" % str(odd.slice(0, 3)))
	check(r.run_over.is_empty(), "e ninguém é atingido")
	await r.close()
	return true
