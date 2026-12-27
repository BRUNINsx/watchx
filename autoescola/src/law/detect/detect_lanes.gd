class_name DetectLanes
extends RefCounted
## Posição na pista: calçada, contramão, ultrapassagem, faixa, mudança de faixa
## sem seta, faixa exclusiva e marcha à ré.

const REVERSE_MAX := 30.0

var _off := 0.0
var _wrong := 0.0
var _straddle := 0.0
var _bus := 0.0
var _back := 0.0
var _last_lane := -1
var _wrong_done := false
var _shoulder := 0.0
var _swerved: RoadUser               ## Quem estava à frente quando saiu para a direita.
var _swerved_from := -1


func reset(_m: LawMonitor) -> void:
	_off = 0.0
	_wrong = 0.0
	_straddle = 0.0
	_bus = 0.0
	_back = 0.0
	_last_lane = -1
	_wrong_done = false
	_shoulder = 0.0
	_swerved = null


func tick(m: LawMonitor, dt: float) -> void:
	_sidewalk(m, dt)
	_against(m, dt)
	_change(m)
	_keep(m, dt)
	_reverse(m, dt)
	_shoulder_pass(m, dt)


func _sidewalk(m: LawMonitor, dt: float) -> void:
	var bad := false
	for f in m.v.surfaces:
		bad = bad or f == &"sidewalk" or (f == &"grass" and not m.in_yard())
	if not bad or m.speed < 1.0:
		_off = 0.0 if not bad else _off
		return
	_off += dt
	if _off > 0.12:
		var bike := m.net.nearest(m.pos)
		m.commit("193", "Ciclofaixa." if not bike.is_empty() and bike.lane.kind == &"bike" and bike.inside else "")


## Contramão e ultrapassagem. Só ultrapassar um veículo mais lento onde o eixo é
## seccionado justifica usar a faixa contrária.
func _against(m: LawMonitor, dt: float) -> void:
	var near := m.net.nearest(m.pos)
	var against: bool = not near.is_empty() and near.inside and near.lane.junction < 0 and m.v.forward_speed > 1.4 \
		and near.lane.dir(near.s).dot(m.fwd) < -0.5 and near.lane.kind != &"bike"
	if not against:
		_wrong = maxf(_wrong - dt * 2.0, 0.0)
		if _wrong <= 0.0:
			_wrong_done = false
		return
	_wrong += dt
	var l: RoadLane = near.lane
	if Others.head_on_time(m) < 2.5 and _wrong > 0.4:
		m.commit("191")
	if _wrong < 1.0 or _wrong_done:
		return
	if l.one_way or l.opposite < 0:
		_wrong_done = true
		m.commit("186_II")
		return
	var slow := _being_passed(m, l.opposite)
	if slow == null:
		if _wrong > 2.0:
			_wrong_done = true
			m.commit("186_I")
		return
	var mine := m.net.lanes[l.opposite]
	var ms := mine.project(m.pos).x
	var id := ""
	for c: Array in m.net.crosswalks_of(mine.id):
		if absf(float(c[0]) - ms) < 15.0:
			id = "203_II"
	if id.is_empty() and slow.speed() < 0.5 and not m.net.stop_ahead(mine.id, ms).is_empty():
		id = "203_IV"
	if id.is_empty() and mine.length - ms < 18.0 and not mine.next.is_empty() and m.net.lanes[mine.next[0]].junction >= 0:
		id = "202_II"
	if id.is_empty() and not mine.overtake:
		id = "203_V"
	if not id.is_empty():
		_wrong_done = true
		m.commit(id)
	elif not m.signaled(-1, 0.3) and _wrong < 1.3:
		m.commit("196", "Ultrapassou sem ligar a seta.")
	elif _wrong > 14.0:
		_wrong_done = true
		m.commit("186_I", "Demorou demais na contramão.")


## Veículo da nossa mão que o jogador está ultrapassando.
func _being_passed(m: LawMonitor, my_lane: int) -> RoadUser:
	for u in m.session.users.near(m.pos + m.fwd * 6.0, 24.0, m.session.users.player):
		if u.kind != &"ped" and u.forward.dot(m.fwd) > 0.5 and (u.lane == my_lane or u.parked) and u.speed() * 3.6 < m.speed + 8.0:
			return u
	return null


func _change(m: LawMonitor) -> void:
	if m.lane == null or m.lane.junction >= 0:
		_last_lane = -1 if m.lane == null else _last_lane
		return
	if _last_lane >= 0 and m.lane.id != _last_lane and _last_lane < m.net.lanes.size():
		var old := m.net.lanes[_last_lane]
		var side := -1 if old.left == m.lane.id else (1 if old.right == m.lane.id else 0)
		if side != 0 and m.speed > 5.0:
			if not m.signaled(side, 0.8):
				m.commit("196", "Mudou de faixa sem seta." if m.blink_side != side else "Ligou a seta tarde demais.", 4.0)
			if not m.session.driver.looked_recently(&"left" if side < 0 else &"right"):
				m.commit("169_retrovisor", "Mudou de faixa sem conferir o retrovisor e o ponto cego.", 20.0)
			_right_pass(m, old, side)
	_last_lane = m.lane.id


## Art. 199: sair da faixa pela direita, passar e voltar à frente do outro. Seguir
## mais rápido na faixa ao lado, sem voltar, é "passagem" e é permitido.
func _right_pass(m: LawMonitor, old: RoadLane, side: int) -> void:
	if side > 0:
		for u in m.session.users.near(m.pos + m.fwd * 15.0, 25.0, m.session.users.player):
			if u.kind != &"ped" and u.lane == old.id and not u.parked and (u.pos - m.pos).dot(m.fwd) > 0.0:
				_swerved = u
				_swerved_from = old.id
				return
	elif _swerved and m.lane.id == _swerved_from:
		if _swerved.speed() > 1.0 and (_swerved.pos - m.pos).dot(m.fwd) < 0.0 and _swerved.signal_side != -1:
			m.commit("199")
		_swerved = null


## Fora da faixa da direita, sobre o acostamento, deixando alguém para trás (art. 202, I).
func _shoulder_pass(m: LawMonitor, dt: float) -> void:
	var near := m.net.nearest(m.pos)
	if near.is_empty() or m.speed < 20.0 or near.lane.right >= 0 or near.lane.limit < 60.0 or float(near.side) < near.lane.width * 0.5 or near.lane.junction >= 0:
		_shoulder = 0.0
		return
	_shoulder += dt
	if _shoulder < 0.5:
		return
	for u in m.session.users.near(m.pos, 10.0, m.session.users.player):
		if u.kind != &"ped" and u.lane == near.lane.id and u.speed() < m.speed / 3.6 and absf((u.pos - m.pos).dot(m.fwd)) < 4.0:
			m.commit("202_I", "", 20.0)


func _keep(m: LawMonitor, dt: float) -> void:
	if m.lane == null or m.lane.junction >= 0 or m.speed < 15.0:
		_straddle = 0.0
		_bus = 0.0
		return
	if m.lane.kind == &"bus" and m.v.kind != &"bus":
		_bus += dt
		if _bus > 5.0:
			m.commit("184_III", "", 30.0)
	else:
		_bus = 0.0
	var out := absf(float(m.loc.side)) + m.v.size().x * 0.5 - m.lane.width * 0.5
	var toward := 1 if float(m.loc.side) > 0.0 else -1
	if out > 0.4 and m.blink_side != toward and m.junction_ahead() > 15.0:
		_straddle += dt
		if _straddle > 4.0:
			_straddle = 0.0
			m.commit("185_I", "", 20.0)
	else:
		_straddle = 0.0
	# Pesado e ciclomotor ficam à direita (arts. 29, IV, e 185, II).
	if m.lane.right >= 0 and m.v.kind in [&"truck", &"articulated"] and m.lane.change_right and m.moving > 25.0 and m.junction_ahead() > 80.0 and m.blink_side == 0:
		if Others.leader(m, 30.0).is_empty():
			m.commit("185_II", "", 60.0)


func _reverse(m: LawMonitor, dt: float) -> void:
	if m.v.forward_speed < -0.3 and m.lane != null and not m.in_yard():
		_back += -m.v.forward_speed * dt
		if _back > REVERSE_MAX:
			_back = -INF
			m.commit("194")
	elif m.v.forward_speed > 1.0:
		_back = 0.0
