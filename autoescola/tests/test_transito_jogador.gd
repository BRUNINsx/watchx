extends TestBase
## O trânsito em volta do jogador: guarda distância, contorna quem parou mal,
## dá passagem à ambulância e nunca causa a batida.

var r: Variant
var lane: RoadLane


## Uma faixa longa; o jogador nela, com um carro atrás.
func _road(behind: float, v: float) -> Variant:
	r = load("res://tests/traffic_rig.gd").new()
	await r.open(self, "cidade", Vector3.ZERO, 0.0)
	for l: RoadLane in r.session.net.lanes:
		if l.junction < 0 and l.kind == &"drive" and l.length > 85.0 and l.limit >= 40.0 and l.width < 4.0 and l.opposite >= 0 and (lane == null or l.length > lane.length):
			lane = l
	lane = r.session.net.lanes[lane.id]
	_me(behind + 6.0, v)
	r.me.parked = false
	await physics_frame
	var c: Variant = r.traffic.pool.make("hatch_manual", &"car")
	c.set_profile(&"apressado", r.traffic.rng)
	r.traffic.pool.place(c, lane.id, 6.0)
	c.v = v
	return c


func _me(s: float, v: float) -> void:
	r.me.pos = lane.point(s)
	r.me.forward = lane.dir(s)
	r.me.vel = lane.dir(s) * v


func t_freada_forte() -> bool:
	for v: float in [8.0, 11.0]:
		var c: Variant = await _road(4.0 + v * 1.5, v)
		var s: float = 10.0 + v * 1.5
		var mine := v
		var gap := INF
		for i in 60 * 7:
			if i > 90:
				mine = maxf(mine - 8.0 / 60.0, 0.0)      # pé no fundo do freio
			s += mine / 60.0
			_me(s, mine)
			await physics_frame
			gap = minf(gap, s - r.me.half_len - c.lane_s)
		check(gap > 0.8, "a %.0f km/h, quem vem atrás para sem encostar (sobra %.1f m)" % [v * 3.6, gap])
		check(c.v < 0.1, "fica parado atrás")
		await r.close()
	return true


func t_parado_no_caminho() -> bool:
	var c: Variant = await _road(24.0, 8.0)
	r.me.vel = Vector3.ZERO
	var close := INF
	var passed := false
	for i in 60 * 40:
		await physics_frame
		if load("res://src/traffic/traffic_impacts.gd").boxes_touch(c.user, r.me, 0.0):
			close = 0.0
		if (c.user.pos - r.me.pos).dot(r.me.forward) > 6.0:
			passed = true
			break
	check(passed, "contorna o jogador parado no meio da faixa (t=%.0f)" % r.traffic.clock)
	check(close > 0.0, "sem encostar")
	await r.close()
	return true


func t_ambulancia_e_limpeza() -> bool:
	r = load("res://tests/traffic_rig.gd").new()
	await r.open(self, "cidade", Vector3.ZERO, 0.7, 0.0)
	r.me.parked = false
	var l: RoadLane = r.session.net.lanes[lane.id] if lane else r.session.net.lanes[0]
	lane = l
	_me(l.length * 0.6, 0.0)
	await sim(1.0)
	check(r.traffic.spawn_emergency(), "a ambulância entra")
	var a: Variant = r.traffic.emergency_car
	check(a.user.emergency and (a.user.pos - r.me.pos).dot(r.me.forward) < 0.0, "vem por trás com a sirene ligada")
	await r.run(15.0)
	check(r.hits.is_empty(), "ninguém bate nela %s" % str(r.hits))
	r.traffic.clear_around(r.me.pos, 30.0)
	check(not r.traffic.cars.any(func(c: Variant) -> bool: return c.user.pos.distance_to(r.me.pos) < 28.0), "clear_around esvazia o lugar")
	await r.close()
	return true


func t_batida_do_jogador() -> bool:
	var c: Variant = await _road(30.0, 0.0)
	c.surprise = 99.0
	c.v = 0.0
	await sim(0.3)
	var s: float = c.lane_s + 12.0
	for i in 200:
		s -= 6.0 / 60.0              # ré a 21 km/h em cima dele
		r.me.pos = lane.point(s)
		r.me.vel = -r.me.forward * 6.0
		await physics_frame
		if c.mode == 3:
			break
	check(c.mode == 3 and not c.body.freeze, "batido, vira corpo solto")
	await r.close()
	return true


## Carreta dobrada: os blocos seguem o reboque e o NPC para antes dele.
func t_reboque() -> bool:
	var c: Variant = await _road(60.0, 8.0)
	var v: Variant = load("res://src/vehicles/vehicle_factory.gd").build("carreta")
	r.session.add_child(v)
	v.freeze = true
	v.trailer_body.freeze = true
	var s: float = c.lane_s + 38.0
	# O cavalo já dobrou para fora da via; só o reboque continua nela.
	var pin := lane.point(s + 9.0)
	var fwd := lane.dir(s)
	v.global_transform = Transform3D(Basis.looking_at(fwd.rotated(Vector3.UP, -1.2), Vector3.UP), pin + fwd.cross(Vector3.UP) * 3.0)
	v.trailer_body.global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), pin)
	r.me.node = v
	r.me.half_len = v.size().z * 0.5
	r.me.pos = v.global_position
	r.me.forward = -v.global_basis.z
	r.me.vel = Vector3.ZERO
	await sim(0.2)
	var tail: Variant = r.traffic.player.tail
	check(tail.parts.size() == 3 and r.me.half_len < 5.0, "reboque em 3 blocos, cavalo com o próprio tamanho (%.1f m)" % (r.me.half_len * 2.0))
	var rear := INF
	for t: RoadUser in tail.parts:
		rear = minf(rear, lane.project(t.pos).x - t.half_len)
	var gap := INF
	for i in 60 * 5:
		await physics_frame
		gap = minf(gap, rear - c.lane_s)
	check(gap > 0.8 and gap < 12.0, "o carro para atrás do reboque (%.1f m)" % gap)
	check(not c.body.knocked, "sem raspar nele")
	await r.close()
	return true


## Preso de frente para um NPC: ele dá ré uns metros.
func t_da_espaco() -> bool:
	var c: Variant = await _road(60.0, 6.0)
	var s: float = c.lane_s + 16.0
	r.me.pos = lane.point(s)
	r.me.forward = -lane.dir(s)
	r.me.half_width = 4.5            # sem passagem pelo lado
	r.me.vel = Vector3.ZERO
	await sim(5.0)
	var was: float = c.lane_s
	await sim(12.0)
	check(was - c.lane_s > 3.0, "recua para abrir espaço (%.1f m)" % (was - c.lane_s))
	await r.close()
	return true
