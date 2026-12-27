class_name CarParking
extends RefCounted
## De vez em quando alguém estaciona de ré numa vaga paralela ou sai dela. A
## manobra é uma curva em S medida ao longo da faixa.

const RUN := 6.8                    ## Comprimento da curva em S (m).
const EVERY := 38.0                 ## Intervalo médio entre manobras (s).

var sys: TrafficSystem
var _by_lane := {}                  ## faixa -> vagas paralelas livres, à direita.
var _next := 20.0


func setup(s: TrafficSystem) -> void:
	sys = s
	for p in s.net.parking:
		var ok: bool = p.get("free", true) and p.get("kind", "") == "parallel" and p.get("curb", "") == "right" and p.get("reserved", "") == ""
		var lane := int(p.get("lane", -1))
		if ok and lane >= 0 and not _is_goal(String(p.id)):
			var pr := s.net.lanes[lane].project(p.pos)
			if pr.y > 1.8 and pr.y < 3.6 and pr.x > 16.0:
				_by_lane.get_or_add(lane, []).append({"s": pr.x, "side": pr.y, "len": float(p.len), "pos": p.pos, "used": false, "zone": float(p.len) * 1.5})


## Vaga que o examinador vai pedir não é ocupada por NPC.
func _is_goal(id: String) -> bool:
	for r in sys.net.routes:
		if String(r.get("park", "")) == id:
			return true
	return false


func step(dt: float) -> void:
	_next -= dt
	if _next > 0.0:
		return
	_next = EVERY * sys.rng.randf_range(0.5, 1.5)
	for c in sys.cars:
		if c.kind != &"car" or c.mode != TrafficCar.Mode.DRIVE or c.emergency or not c.slot.is_empty() or c.odd() or c.v < 2.0:
			continue
		for slot: Dictionary in _by_lane.get(c.lane_id, []):
			var ahead: float = slot.s - c.lane_s
			if ahead > 22.0 and ahead < 70.0 and not slot.used and slot.len > c.length + 1.0 and _room_at(slot, c):
				slot.used = true
				c.slot = slot
				c.park_t = 0.0
				return


## Vaga e a da frente vazias: sem isso a frente do carro raspa no vizinho ao entrar.
func _room_at(slot: Dictionary, c: TrafficCar) -> bool:
	for u in sys.session.users.list:
		if u != c.user and u.pos.distance_to(slot.pos) < slot.zone + u.half_len and (u.parked or u.is_player or u.kind == &"ped"):
			return false
	return true


## Aceleração de quem está procurando a vaga ou manobrando; INF = dirige normal.
func drive(c: TrafficCar, dt: float) -> float:
	var slot := c.slot
	if slot.is_empty():
		return INF
	if c.mode == TrafficCar.Mode.PARKED:
		_wait_inside(c, dt)
		return 0.0
	var xs := c.path.x_of(sys.net.lanes[c.lane_id].id, slot.s, c.rear_x() - 12.0) + c.length * 0.5
	if is_nan(xs) or c.park_t > 12.0:
		_give_up(c)
		return INF
	c.sig = 1
	c.sig_time = 0.5
	if c.mode == TrafficCar.Mode.DRIVE:
		var gap := xs + RUN - c.x
		if gap < -1.5:
			_give_up(c)
			return INF
		if gap < 0.4 and c.v < 0.1:
			c.park_t += dt
			if c.park_t > 0.8 and sys.mind.moves.clear_behind(c, RUN + 1.0) and _room_at(slot, c):
				c.mode = TrafficCar.Mode.PARKING
				c.pass_user = null
				c.park_t = 0.0
		c.stop_reason = &"park"
		return CarRules.stop_at(c, gap)
	return 0.0


## Ré em S: chamado a cada passo no lugar de `TrafficCar.move`.
func reverse(c: TrafficCar, dt: float) -> void:
	var xs := c.path.x_of(sys.net.lanes[c.lane_id].id, c.slot.s, c.rear_x() - 12.0) + c.length * 0.5
	c.back = true
	c.v = move_toward(c.v, 0.0 if _someone_close(c) else 1.1, dt)
	c.x = maxf(c.x - c.v * dt, xs)
	c.d = c.slot.side * smoothstep(0.0, 1.0, (xs + RUN - c.x) / RUN)
	c.dr = c.slot.side * smoothstep(0.0, 1.0, minf((xs + RUN - c.x + c.wheelbase) / RUN, 1.0))
	c.place()
	if c.x <= xs + 0.02:
		c.back = false
		c.d_goal = c.d
		c.rest_at(c.transform(), TrafficCar.Mode.PARKED)
		c.user.parked = true
		c.park_t = sys.rng.randf_range(25.0, 70.0)


func _someone_close(c: TrafficCar) -> bool:
	for u in sys.session.users.list:
		if u != c.user and not u.parked and u.pos.distance_to(c.user.pos - c.user.forward * c.length * 0.6) < u.half_len + 1.6:
			return true
	return false


func _wait_inside(c: TrafficCar, dt: float) -> void:
	c.park_t -= dt
	if c.park_t > 0.0:
		return
	c.user.signal_side = -1
	c.sig = -1
	c.sig_time = 3.5
	if c.park_t > -2.0 or not _room_at(c.slot, c) or not sys.mind.moves.gap_in(c, sys.net.lanes[c.lane_id]):
		return
	c.mode = TrafficCar.Mode.DRIVE
	c.user.parked = false
	c.d_goal = 0.0
	c.slot.used = false
	c.slot = {}
	c.stall = 0.0


func _give_up(c: TrafficCar) -> void:
	c.slot.used = false
	c.slot = {}
	c.sig_time = 0.0


func forget(c: TrafficCar) -> void:
	if not c.slot.is_empty():
		_give_up(c)
