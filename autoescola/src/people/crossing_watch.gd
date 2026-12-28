class_name CrossingWatch
extends RefCounted
## O olhar de quem vai atravessar: só vai com o verde do pedestre ou quando cada
## veículo está longe, parado ou claramente parando.

const SPARE := 2.0                  ## Folga depois de chegar do outro lado (s).
const BRAKES := 2.4                 ## Freada com que o pedestre conta (m/s²).

var session: Session
var net: RoadNet


func setup(s: Session) -> void:
	session = s
	net = s.net


## Todos na via, com o reboque do jogador se houver.
func everyone() -> Array[RoadUser]:
	var t := _traffic()
	return t.road if t and not t.road.is_empty() else session.users.list


## Pode começar a atravessar a faixa `id` andando a `pace`?
func clear(id: int, pace: float) -> bool:
	var c := net.crosswalks[id]
	var need := (c.a as Vector3).distance_to(c.b) / pace + 0.8
	if c.group != &"":
		if not may_walk(id):
			return false
		var t := _traffic()
		var agent := _agent(id)
		if agent:
			if agent.walk_left(c.b - c.a) < need:
				return false
		elif t and (t.lights.green_left(c.group) < 0.5 or t.lights.clearance_left(c.group) < need):
			return false
	var t := _traffic()
	if t:
		for car in t.cars:
			if car.mode == TrafficCar.Mode.DRIVE and car.path and not _car_ok(car, c, need):
				return false
	for u in everyone():
		if (u.is_player or u.node is SimVehicle) and not _stranger_ok(u, c.a, c.b, need):
			return false
	return true


## O sinal do pedestre, ou o agente no lugar dele, deixa começar?
func may_walk(id: int) -> bool:
	var c := net.crosswalks[id]
	if c.group == &"":
		return true
	var agent := _agent(id)
	return agent.walk_left(c.b - c.a) > 0.0 if agent else net.light(c.group) == &"green"


func _agent(id: int) -> TrafficAgent:
	var t := _traffic()
	return t.agent_at(t.lights.junction_of(net.crosswalks[id].group)) if t else null


## Trecho qualquer da rua livre por `need` segundos (travessia fora da faixa)?
func street_empty(a: Vector3, b: Vector3, need: float) -> bool:
	for u in everyone():
		if u.kind == &"ped" or u.parked:
			continue
		var gap := u.pos.distance_to((a + b) * 0.5)
		if gap < 20.0 + u.speed() * (need + 4.0) or gap < 32.0:
			return false
	return true


func _traffic() -> TrafficSystem:
	return session.traffic as TrafficSystem


func _car_ok(car: TrafficCar, c: Dictionary, need: float) -> bool:
	if car.user.pos.distance_squared_to(c.a) > 10000.0:
		return true
	for ls: Array in c.lanes:
		var at := car.path.x_of(int(ls[0]), float(ls[1]), car.rear_x())
		if is_nan(at):
			continue
		var half: float = c.width * 0.5
		if car.rear_x() > at + half + 0.3:
			continue
		if not _gap_ok(at - half - car.x, car.v, need, car.stop_reason == &"ped" and car.a <= 0.0):
			return false
	return true


func _gap_ok(gap: float, v: float, need: float, yielding: bool) -> bool:
	if gap < 0.25:
		return false                 # em cima da faixa
	if v < 0.4 or yielding and v < 2.0 and gap > v * v / (2.0 * BRAKES) + 0.8:
		return true
	return gap / v > need + SPARE and gap > v * v / (2.0 * BRAKES) + v


## Quem não é NPC: não se sabe para onde vai, então basta poder chegar na faixa.
func _stranger_ok(u: RoadUser, a: Vector3, b: Vector3, need: float) -> bool:
	var speed := u.vel.dot(u.forward)
	var near := Geometry3D.get_closest_point_to_segment(u.pos, a, b)
	var d := near - u.pos
	var dir := u.forward if speed > -0.3 else -u.forward
	var along := d.dot(dir) - u.half_len
	var side := absf(d.dot(dir.cross(Vector3.UP)))
	if along < -u.half_len * 2.0 - 0.5 or side > u.half_width + 3.0 + maxf(along, 0.0) * 0.9:
		return true
	if absf(speed) < 0.15 and along > 0.2:
		return true                  # parado antes de mim: posso passar pela frente
	return _gap_ok(along - 2.0, absf(speed), need, false)


## Um veículo parado em cima da faixa tapa a passagem: quem espera deixa ele sair.
func covered(id: int) -> bool:
	var c := net.crosswalks[id]
	for u in everyone():
		if u.kind == &"ped" or u.vel.length_squared() > 0.1:
			continue
		var near := Geometry3D.get_closest_point_to_segment(u.pos, c.a, c.b)
		var d := near - u.pos
		if absf(d.dot(u.forward)) < u.half_len + 0.2 and absf(d.dot(u.forward.cross(Vector3.UP))) < u.half_width:
			return true
	return false


## Alguém vai passar por aqui já? Devolve [segundos, bate se eu seguir, bate se eu
## parar, para que lado saio] ou vazio.
func danger(pos: Vector3, vel: Vector3) -> Array:
	var out: Array = []
	for u in everyone():
		if u.kind == &"ped" or u.parked:
			continue
		var speed := u.vel.length()
		if speed < 1.0 or u.pos.distance_squared_to(pos) > 900.0:
			continue
		var dir := u.vel / speed
		var d := pos - u.pos
		var along := d.dot(dir) - u.half_len
		var t := along / speed
		if along < -0.3 or t > 1.7:
			continue
		var right := dir.cross(Vector3.UP)
		var lat := d.dot(right)
		var reach := u.half_width + 0.45
		var go := absf(lat + vel.dot(right) * maxf(t, 0.0)) < reach
		var stay := absf(lat) < reach
		if (go or stay) and (out.is_empty() or t < out[0]):
			out = [t, go, stay, right * (1.0 if lat >= 0.0 else -1.0)]
	return out
