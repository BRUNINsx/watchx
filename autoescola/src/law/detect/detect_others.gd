class_name DetectOthers
extends RefCounted
## Relação com os outros: pedestres, distância, ciclistas, ambulância, saída da
## vaga e batidas.

const PATH_MARGIN := 1.4           ## Folga lateral exigida do pedestre (m).

var _close := 0.0
var _emergency := 0.0
var _since_start := INF
var _was_parked := true
var _passed: Dictionary = {}       ## Travessias já julgadas nesta passagem.


func reset(_m: LawMonitor) -> void:
	_close = 0.0
	_emergency = 0.0
	_since_start = INF
	_was_parked = true
	_passed.clear()


func tick(m: LawMonitor, dt: float) -> void:
	for u in m.session.users.near(m.pos, 60.0, m.session.users.player):
		if u.kind != &"ped":
			var sp := u.speed()
			u.accel = lerpf(u.accel, (sp - u.seen_speed) / dt, 0.4)
			u.seen_speed = sp
	_pedestrians(m)
	_distance(m, dt)
	_bikes(m)
	_ambulance(m, dt)
	_leaving(m, dt)


func _pedestrians(m: LawMonitor) -> void:
	var sp := m.speed / 3.6
	if sp < 1.2 or m.lane == null:
		return
	for c: Array in m.net.crosswalks_of(m.lane.id):
		var cw: Dictionary = m.net.crosswalks[c[1]]
		var at := float(c[0]) - float(cw.width) * 0.5
		if m.front_s < at - 0.3:
			_passed.erase(c[1])
			continue
		if _passed.has(c[1]) or m.front_s > at + float(cw.width) + 1.0:
			continue
		for u in m.session.users.pedestrians_on(c[1]):
			if not u.crossing or not _in_way(m, u):
				continue
			_passed[c[1]] = true
			var id := "214_I"
			if u.vulnerable:
				id = "214_III"
			elif cw.group != &"" or DetectStops.signalized(m, cw):
				id = "214_II"
			elif m.lane.junction >= 0 and m.lane.turn != &"straight":
				id = "214_V"
			m.commit(id, "", 3.0)
			return
	# Fora da faixa, quem já começou a atravessar também tem preferência.
	for u in m.session.users.near(m.pos + m.fwd * 4.0, 5.0, null):
		if u.kind == &"ped" and u.crossing and u.crosswalk < 0 and _in_way(m, u):
			m.commit("214_IV")


## O pedestre está, ou vai estar em 1,5 s, no caminho do veículo?
func _in_way(m: LawMonitor, u: RoadUser) -> bool:
	var right := m.v.global_basis.x
	var side := (u.pos - m.pos).dot(right)
	var later := side + u.vel.dot(right) * 1.5
	var lim := m.v.size().x * 0.5 + PATH_MARGIN
	return absf(side) < lim or absf(later) < lim * 0.8 or signf(side) != signf(later)


func _distance(m: LawMonitor, dt: float) -> void:
	var l := Others.leader(m, 30.0)
	if l.is_empty() or m.speed < 18.0:
		_close = 0.0
		return
	var need := 1.0 if Climate.wet < 0.5 else 1.5
	if float(l.gap) / (m.speed / 3.6) < need:
		_close += dt
		if _close > 2.5:
			_close = 0.0
			m.commit("192", "Você estava a %d m do veículo da frente, a %d km/h." % [roundi(l.gap), roundi(m.speed)], 20.0)
	else:
		_close = 0.0


func _bikes(m: LawMonitor) -> void:
	if m.speed < 12.0:
		return
	for u in m.session.users.near(m.pos, m.v.size().z * 0.5 + 1.5, m.session.users.player):
		if u.kind != &"bike" or u.parked or u.speed() < 0.3 or m.speed / 3.6 < u.speed() + 0.8:
			continue
		var gap := absf((u.pos - m.pos).dot(m.v.global_basis.x)) - m.v.size().x * 0.5 - u.half_width
		if m.speed > 45.0 and m.speed - u.speed() * 3.6 > 28.0:
			m.commit("220_XIII", "Passou a %d km/h ao lado de um ciclista." % roundi(m.speed))
		if gap < 1.35:
			m.commit("201", "Passou a %.1f m do ciclista." % maxf(gap, 0.0))


func _ambulance(m: LawMonitor, dt: float) -> void:
	for u in m.session.users.near(m.pos, 28.0, m.session.users.player):
		if not u.emergency or u.forward.dot(m.fwd) < 0.4:
			continue
		var d := (u.pos - m.pos).dot(m.fwd)
		if d > 0.0:
			continue
		var gave: bool = m.speed < 3.0 or (m.lane and float(m.loc.side) > 0.5)
		if not gave and u.speed() < m.speed / 3.6 + 2.0:
			_emergency += dt
			if _emergency > 9.0:
				_emergency = 0.0
				m.commit("189", "", 60.0)
		return
	_emergency = maxf(_emergency - dt, 0.0)


## Saiu da vaga ou de um imóvel e alguém teve de frear (arts. 216 e 217).
func _leaving(m: LawMonitor, dt: float) -> void:
	if m.stopped > 2.0 and (m.v.handbrake > 0.5 or not m.v.engine_on):
		_was_parked = true
		_since_start = INF
	elif _was_parked and m.speed > 3.0:
		_was_parked = false
		_since_start = 0.0
	_since_start += dt
	if _since_start > 5.0 or m.lane == null or m.lane.junction >= 0:
		return
	for u in m.session.users.near(m.pos - m.fwd * 8.0, 18.0, m.session.users.player):
		if u.kind != &"ped" and u.lane == m.lane.id and u.accel < -3.2 and (u.pos - m.pos).dot(m.fwd) < 0.0:
			_since_start = INF
			m.commit("216" if not m.net.zone_at(m.pos, &"driveway").is_empty() else "217")
			return


func on_crash(kind: StringName, speed: float, other: Node, m: LawMonitor) -> void:
	if kind == &"ped":
		m.commit("214_IV", "Atingiu um pedestre.", 2.0)
	elif kind in [&"car", &"moto"]:
		# Batida na traseira é falta de distância; o resto, falta de cuidado.
		var front: bool = other is Node3D and ((other as Node3D).global_position - m.pos).dot(m.fwd) > m.v.size().z * 0.3
		m.commit("192" if front and speed > 1.0 else "169_atencao", "Houve colisão.", 4.0)
	elif speed > 1.0 and not (other and other.is_in_group(&"treino")):
		m.commit("169_atencao", "Houve colisão.", 4.0)
