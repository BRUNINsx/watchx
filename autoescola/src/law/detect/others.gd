class_name Others
## Perguntas sobre os outros usuários da via, do ponto de vista do jogador.


## Veículo à frente na mesma faixa: {user, gap (m entre para-choques)} ou {}.
static func leader(m: LawMonitor, dist: float) -> Dictionary:
	var best := {}
	var half := m.v.size().z * 0.5
	var wide := m.v.size().x * 0.5
	for u in m.session.users.near(m.pos, dist + half + 8.0, m.session.users.player):
		if u.kind == &"ped" or u.parked:
			continue
		var d := u.pos - m.pos
		var along := d.dot(m.fwd)
		if along <= 0.0 or absf(d.dot(m.v.global_basis.x)) > wide + u.half_width - 0.1 or u.forward.dot(m.fwd) < 0.5:
			continue
		var gap := along - half - u.half_len
		if gap < dist and (best.is_empty() or gap < best.gap):
			best = {"user": u, "gap": maxf(gap, 0.0)}
	return best


static func people_ahead(m: LawMonitor, dist: float) -> int:
	var n := 0
	for u in m.session.users.near(m.pos + m.fwd * dist * 0.6, dist, null):
		if u.kind == &"ped":
			n += 1
	return n


## Quem vinha com preferência e precisou frear forte por causa do jogador.
static func forced_to_brake(m: LawMonitor, junction: Dictionary, from_lane: int) -> RoadUser:
	for u in m.session.users.near(junction.center, float(junction.radius) + 18.0, m.session.users.player):
		if u.kind == &"ped" or u.lane < 0 or u.accel > -3.2:
			continue
		if u.lane == from_lane or _controlled(m.net, u.lane):
			continue
		var d := m.pos - u.pos
		if d.length() < 16.0 and d.normalized().dot(u.forward) > 0.35:
			return u
	return null


## O outro também tinha Pare ou Dê a preferência? Então não tinha prioridade.
static func _controlled(net: RoadNet, lane_id: int) -> bool:
	for st: Dictionary in net.stops_of(lane_id):
		if st.control in [&"stop", &"yield"]:
			return true
	return false


static func from_right(m: LawMonitor, from_lane: int, u: RoadUser) -> bool:
	var l := m.net.lanes[from_lane]
	var d := l.dir(l.length)
	return u.forward.dot(d.cross(Vector3.UP)) < -0.5


## Alguém vindo de frente na faixa que o jogador ocupa: tempo até o encontro.
static func head_on_time(m: LawMonitor) -> float:
	var best := INF
	for u in m.session.users.near(m.pos + m.fwd * 40.0, 60.0, m.session.users.player):
		if u.kind == &"ped" or u.forward.dot(m.fwd) > -0.6:
			continue
		var d := u.pos - m.pos
		if d.dot(m.fwd) <= 0.0 or absf(d.dot(m.v.global_basis.x)) > 2.0:
			continue
		best = minf(best, d.length() / maxf(u.speed() + m.speed / 3.6, 0.1))
	return best
