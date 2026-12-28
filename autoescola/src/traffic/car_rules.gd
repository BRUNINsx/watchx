class_name CarRules
extends RefCounted
## Onde o motorista precisa parar por regra: linha de retenção, semáforo,
## pedestre na faixa e ponto de ônibus.

var sys: TrafficSystem
var net: RoadNet
var control: JunctionControl


func setup(s: TrafficSystem) -> void:
	sys = s
	net = s.net
	control = s.junctions


## Mantém o próximo cruzamento e solta os que a traseira já deixou.
func track(c: TrafficCar) -> void:
	for i in range(c.tail.size() - 1, -1, -1):
		if c.rear_x() > c.tail[i].exit_x + 0.3:
			control.release(c.tail[i])
			c.tail.remove_at(i)
	if c.cross and c.x > c.cross.exit_x:
		if c.cross.granted:
			c.tail.append(c.cross)
		c.cross = null
		c.forgetful = c.forgetful and sys.rng.randf() < 0.5
	if c.cross == null:
		c.cross = control.plan(c, c.x)
		if c.cross and c.cross.lane_x[0] < c.x:      # nasceu já dentro
			control.grant(c.cross)


## Larga tudo o que segurava em cruzamentos (saiu do trânsito).
func drop(c: TrafficCar) -> void:
	if c.cross:
		control.release(c.cross)
	for t in c.tail:
		control.release(t)
	c.cross = null
	c.tail.clear()


## Aceleração para chegar parado em `gap` metros, com freada constante e suave.
static func stop_at(c: TrafficCar, gap: float) -> float:
	if gap <= 0.08:
		return -3.0 if c.v > 0.0 else 0.0
	var need := c.v * c.v / (2.0 * gap)
	if need > 1.35:
		return -need
	return clampf((sqrt(2.1 * gap) - c.v) / 0.6, -1.35, c.accel_max)


func stops(c: TrafficCar, dt: float, lead_gap: float, lead_v: float) -> float:
	var acc := INF
	if c.cross and c.x < c.cross.lane_x[0]:
		acc = _line(c, dt)
	acc = minf(acc, _crosswalks(c, lead_gap, lead_v))
	if c.kind == &"bus":
		acc = minf(acc, _bus_stop(c, dt))
	if c.path.end - c.x < c.v * c.v / 3.0 + 12.0:
		acc = minf(acc, stop_at(c, c.path.end - c.x - 1.0))
		c.hold_x = minf(c.hold_x, c.path.end - 0.5)
	return acc


func _line(c: TrafficCar, dt: float) -> float:
	var k := c.cross
	var gap := k.line_x - 0.35 - c.x
	var can_stop := gap > 0.05 and c.v * c.v / (2.0 * gap) < 2.6
	if k.granted:
		# Amarelo é ordem de parar, salvo se já não dá para parar com segurança.
		var barely := c.v < 0.8 and gap > -0.1      # ainda nem saiu do lugar
		if (gap > 0.3 and can_stop or barely) and (control.closed(k) and not c.emergency or c.v < 0.2 and c.stall > 3.0):
			control.release(k)
		else:
			return INF
	if k.shy == 0.0 and gap > 4.5 and _long_player_near(k):
		k.shy = 2.6 if k.control == &"stop" else 3.5
	gap -= k.shy
	if gap > c.v * c.v / 3.2 + c.v * 1.3 + 7.0:
		return INF
	if c.v < 0.3 and gap < 3.0:
		k.wait += dt
		if k.arrived < 0.0:
			k.arrived = sys.clock
	if c.v < 0.05 and gap < 1.6 and k.wait > 0.7 + c.delay * 0.5:
		k.stopped = true
	var ready := k.control != &"stop" or k.stopped or c.emergency
	if ready and (control.can_enter(k) or c.emergency and _force_way(c, k)):
		control.grant(k)
		return INF
	c.stop_reason = &"light" if control.closed(k) else &"turn"
	if gap > -0.6:
		c.hold_x = minf(c.hold_x, maxf(k.line_x - k.shy - 0.2, c.x))
	elif c.x < k.lane_x[0] - 0.2:
		c.hold_x = minf(c.hold_x, maxf(k.lane_x[0] - 0.2, c.x))
	return stop_at(c, gap)


## Ônibus e carreta do jogador abrem a curva e varrem a faixa de quem espera.
func _long_player_near(k: Crossing) -> bool:
	var p := sys.player
	if p.user == null or p.tail.length < 8.0:
		return false
	var to := (net.junctions[k.junction].center as Vector3) - p.user.pos
	return to.length_squared() < 4900.0 and to.dot(p.user.forward) > -5.0


## Sirene ligada: passa no vermelho, devagar e só com o cruzamento livre.
func _force_way(c: TrafficCar, k: Crossing) -> bool:
	if c.v > 6.0:
		return false
	for h: Crossing in control.holders.get(k.junction, []):
		if h.car != c and control.touches(k, h, true):
			return false
	return not control.player_blocks(k) and not control.people_block(k)


func _crosswalks(c: TrafficCar, lead_gap: float, lead_v: float) -> float:
	var acc := INF
	var reach := c.v * c.v / 3.2 + c.v * 1.2 + 9.0
	var p := c.path
	for i in p.ids.size():
		if p.starts[i] > c.x + reach:
			break
		for cw: Array in net.crosswalks_of(p.ids[i]):
			var info: Dictionary = net.crosswalks[cw[1]]
			var at: float = p.starts[i] + cw[0] - info.width * 0.5 - 1.0
			var gap := at - c.x
			if gap < -0.7 or gap > reach:
				continue
			var hard := c.v * c.v / (2.0 * maxf(gap, 0.05))
			var why := _ped_conflict(c, cw[1], info)
			# Fila parada logo depois: não para em cima da faixa.
			var jam: bool = lead_v < 0.8 and lead_gap > gap and lead_gap < gap + info.width + c.length + 3.5
			if why == 0 and not jam:
				continue
			if why == 1 and hard > 3.0 or why == 0 and hard > 2.0:
				continue            # não dá mais para parar com calma e ninguém está na pista
			acc = minf(acc, stop_at(c, gap) if hard < 7.0 else -7.0)
			c.stop_reason = &"ped" if why > 0 else &"lead"
			if hard < 3.0:
				c.hold_x = minf(c.hold_x, maxf(at, c.x))
	return acc


## 0 livre, 1 alguém esperando para atravessar, 2 alguém na pista.
func _ped_conflict(c: TrafficCar, id: int, info: Dictionary) -> int:
	var out := 0
	var turning := c.cross != null and c.cross.turn != &"straight" and c.cross.granted
	for u: RoadUser in sys.people_on[id]:
		if u.crossing:
			var pr := c.path.project(u.pos, c.x - 2.0, c.x + 60.0)
			var side := pr.y - c.d
			var sv := u.vel.dot(c.path.dir(pr.x).cross(Vector3.UP))
			# Já passou da minha frente e está indo embora.
			if absf(side) > c.width * 0.5 + 0.9 and signf(sv) == signf(side) and absf(sv) > 0.2:
				continue
			return 2
		if u.waiting and (info.group == &"" or turning):
			out = 1
	return out


func _bus_stop(c: TrafficCar, dt: float) -> float:
	if c.bus_wait > 0.0:
		c.bus_wait -= dt
		c.stop_reason = &"bus"
		c.sig = -1 if c.bus_wait < 2.5 else 1
		c.sig_time = 0.5
		c.hold_x = minf(c.hold_x, c.x)
		return -2.0
	for i in c.path.ids.size():
		var id := c.path.ids[i]
		if not sys.graph.bus_stops.has(id) or c.bus_done == id:
			continue
		var gap: float = c.path.starts[i] + sys.graph.bus_stops[id] + c.length * 0.5 - c.x
		if gap < -2.0 or gap > 45.0:
			continue
		if gap < 0.8 and c.v < 0.3:
			c.bus_wait = sys.rng.randf_range(7.0, 13.0)
			c.bus_done = id
		if gap < 25.0:
			c.sig = 1
			c.sig_time = 0.5
		return stop_at(c, gap)
	return INF
