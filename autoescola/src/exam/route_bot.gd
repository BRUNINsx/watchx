class_name RouteBot
extends RefCounted
## Motorista exemplar: faz um percurso inteiro pelos pedais, respeitando a
## sinalização. O instrutor usa para demonstrar e os testes para provar que cada
## categoria consegue ser aprovada.

const BRAKE := 1.7                 ## m/s²: frenagem confortável.
const GAP := 2.2                   ## s até o veículo da frente.

var session: Session
var guide: RouteGuide
var pilot: RefCounted
var state := ""                    ## Texto do que está fazendo (diagnóstico).
var _wait := 0.0
var _cleared := {}                 ## Retenções já respeitadas: índice da faixa -> true
var _clock := 0.0
var _off := false                  ## Já saiu do lugar com a seta.
var _merge := 0.0                  ## Há quanto tempo a seta avisa a mudança de faixa.
var _stop_in := INF                ## Metros até a parada obrigatória mais próxima.


func setup(s: Session, g: RouteGuide) -> void:
	session = s
	guide = g
	pilot = load("res://src/vehicles/vehicle_pilot.gd").new()


func prepare() -> void:
	session.driver.prepare_all()
	var v := session.vehicle
	v.headlight = 1
	v.wiper = 1 if Climate.is_raining() else 0
	v.start_engine()


func drive(v: SimVehicle, dt: float) -> void:
	_clock += dt
	var law := session.law
	# Olha os espelhos o tempo todo, alternando os lados.
	session.driver.note_look(&"left")
	session.driver.note_look(&"right")
	if law.lane == null or guide.path.is_empty():
		pilot.target_speed = 1.5
		pilot.drive(v, dt)
		return
	if v.handbrake > 0.0 or not _off:
		# Saída: seta, espelhos e só depois o freio de mão. Moto não tem, mas sinaliza igual.
		v.blinker = -1
		_wait += dt
		if _wait > 3.2 and v.engine_on:
			v.handbrake = 0.0
			_off = true
			_wait = 0.0
		pilot.target_speed = 0.0
		pilot.drive(v, dt)
		return
	_stop_in = INF
	# Só conta o tempo com a seta certa já piscando.
	_merge = _merge + dt if _merging(law) and v.blinker == _next_hop(law) else 0.0
	var ahead := _scan(law, dt)
	pilot.target_point = ahead.point
	pilot.target_speed = ahead.speed
	if _stop_in == INF:
		pilot.resume()
	elif pilot.stop_distance == INF or _stop_in > pilot.stop_distance + 3.0:
		pilot.stop_at(_stop_in)    # Nova, ou outra mais longe: recomeça a conta da freada.
	else:
		pilot.stop_distance = maxf(_stop_in, 0.0)
	_blink(v, law)
	pilot.drive(v, dt)


## Percorre o trajeto à frente e devolve {point, speed}.
func _scan(law: LawMonitor, dt: float) -> Dictionary:
	var v := session.vehicle
	var net := session.net
	var sp := absf(v.forward_speed)
	var look := clampf(2.5 + v.size().z * 0.45 + sp * 0.75, 4.0, 22.0)
	var speed := net.limit_at(law.lane, law.pos) / 3.6 * 0.88 * (0.8 if Climate.wet > 0.5 else 1.0)
	state = "livre"
	var i := guide.index
	var s := law.s
	var dist := -s                  # Distância do veículo ao começo da faixa i.
	var point := v.front_point() - v.global_basis.z * 4.0
	var got := false
	while i < guide.path.size() and dist < 75.0:
		var l := net.lanes[guide.path[i]]
		var hop := i + 1 < guide.path.size() and not l.next.has(guide.path[i + 1])
		if hop and i == guide.index and _can_merge(law, net.lanes[guide.path[i + 1]]):
			# Mudança de faixa: a partir daqui segue a vizinha, na mesma altura.
			i += 1
			continue
		if hop:
			# Ainda sinalizando ou sem espaço: segue nesta e, no fim dela, espera.
			state = "esperando para mudar de faixa"
			_stop_in = minf(_stop_in, maxf(dist + maxf(l.length - 14.0, l.length * 0.7) - v.size().z * 0.5, 0.0))
			speed = minf(speed, _controls(l, dist, i, dt))
			if not got:
				point = l.point(clampf(look - dist, 0.0, l.length))
			got = true
			break
		if not got and dist + l.length >= look:
			var ps := maxf(look - dist, 0.0)
			point = l.point(ps) + _inside(l, ps)
			got = true
		var k := maxf(-dist, 0.0)
		while k < l.length and dist + k < 45.0:
			var c := l.curvature(k)
			if c > 0.008:
				var vmax := sqrt((1.5 if v.size().z < 7.0 else 0.9) / c)
				speed = minf(speed, sqrt(vmax * vmax + 2.0 * 1.2 * maxf(dist + k, 0.0)))
			k += 4.0
		speed = minf(speed, _controls(l, dist, i, dt))
		dist += l.length
		i += 1
	if not got and guide.path.size() > 0:
		var last := net.lanes[guide.path[-1]]
		point = last.point(last.length) + last.dir(last.length) * 6.0
	var lead := Others.leader(law, 45.0)
	if not lead.is_empty():
		var want: float = lead.user.speed() + (float(lead.gap) - 3.0 - sp * GAP) * 0.35
		if want < speed:
			state = "seguindo"
		speed = minf(speed, maxf(want, 0.0))
	speed = minf(speed, _corridor())
	return {"point": _around_bike(law, point), "speed": minf(speed, _bike_speed)}


## Veículo comprido leva o meio da carroceria um pouco para dentro da curva.
func _inside(l: RoadLane, at: float) -> Vector3:
	var v := session.vehicle
	var here := session.law.lane
	if v.trailer_body or v.size().z < 6.5:
		return Vector3.ZERO
	# Vale também enquanto o corpo ainda está saindo da curva.
	if l.curvature(at) < 0.02:
		at = session.law.s
		l = here
		if l.curvature(at) < 0.02:
			return Vector3.ZERO
	var side := l.dir(at).cross(Vector3.UP)
	var turn := (l.dir(minf(at + 2.0, l.length)) - l.dir(maxf(at - 2.0, 0.0))).dot(side)
	# Reparte a varredura: a frente sobra para fora e a traseira corta por dentro.
	var give := lerpf(0.8, 0.5, clampf((l.curvature(at) - 0.05) / 0.05, 0.0, 1.0)) if turn > 0.0 else 0.35
	return side * signf(turn) * give


## Quem está, ou vai estar, no caminho dos próximos metros: pedestre fora da faixa,
## carro que cruza, veículo parado torto. Freia para parar antes.
func _corridor() -> float:
	var v := session.vehicle
	var sp := absf(v.forward_speed)
	var nose := v.size().z * 0.5
	var reach := nose + sp * 1.2 + sp * sp / (2.0 * BRAKE) + 4.0
	var out := INF
	# Se ninguém pode sair do lugar, passa devagar com a folga que existe de verdade.
	_care = move_toward(_care, 0.0 if sp < 0.1 else 1.0, 1.0 / Engine.physics_ticks_per_second * (0.12 if sp < 0.1 else 0.05))
	var who := session.users.near(v.global_position, reach + 12.0, session.users.player)
	if who.is_empty():
		return out
	var i := guide.index
	var dist := -session.law.s
	var bent := -INF               # Onde foi a última curva do caminho.
	while i < guide.path.size() and dist < reach:
		var l := session.net.lanes[guide.path[i]]
		if i + 1 < guide.path.size() and not l.next.has(guide.path[i + 1]):
			i += 1                 # Vai trocar de faixa: vigia a de destino.
			continue
		var k := maxf(-nose - dist, 0.0)
		while k < l.length and dist + k < nose:
			if l.curvature(k) > 0.03:
				bent = dist + k
			k += 1.0
		while k < l.length and dist + k < reach:
			var at := l.point(k)
			var d := dist + k
			# Veículo comprido abre a frente na curva: precisa de mais lado livre.
			if l.curvature(k) > 0.03:
				bent = d
			var swing := clampf((v.size().z - 5.0) * 0.24, 0.0, 1.8) * _care if d - bent < v.size().z else 0.0
			var t := minf((d - nose) / maxf(sp, 2.0), 2.5)
			for u in who:
				if u.kind == &"bike":
					continue
				var need := v.size().x * 0.5 + ((0.8 if u.crossing else 0.25) if u.kind == &"ped" else 0.2 + swing) + u.half_width
				var ends := maxf(u.half_len - u.half_width, 0.0)
				for q: Vector3 in [u.pos, u.pos + u.forward * ends, u.pos - u.forward * ends, u.pos + u.forward * (u.speed() * t + ends)]:
					var gap := Vector2(at.x - q.x, at.z - q.z).length()
					if gap < need:
						var room := d - nose - 1.5 - (0.0 if u.kind == &"ped" else 1.0 + swing)
						var lim := sqrt(2.0 * BRAKE * maxf(room, 0.0)) if room > 0.4 else 0.0
						if lim < out:
							out = lim
							if lim < 3.0:
								state = "caminho ocupado: %s" % u.kind
			k += 1.0
		dist += l.length
		i += 1
	return out


var _bike_speed := INF
var _care := 1.0                   ## Folga extra na curva, de 0 a 1.

var _passing: RoadUser             ## Bicicleta sendo ultrapassada agora.
var _beside := 0.0                 ## s parado ao lado de uma bicicleta também parada.

## Bicicleta na mesma faixa: abre 1,5 m (CTB, art. 201) em trecho reto e com a mão
## contrária livre; senão segue atrás. Começou a passar, só volta depois de deixá-la para trás.
func _around_bike(law: LawMonitor, point: Vector3) -> Vector3:
	_bike_speed = INF
	var v := session.vehicle
	var right := v.global_basis.x
	var ahead := -v.global_basis.z
	var nose := v.size().z * 0.5
	var best: RoadUser = null
	var best_along := INF
	for u in session.users.near(v.global_position, 34.0, session.users.player):
		if u.kind != &"bike" or u.forward.dot(ahead) < 0.5:
			continue
		var rel := u.pos - v.global_position
		var along := rel.dot(ahead)
		var behind := along < -(nose + u.half_len + 2.0)
		if u == _passing and behind:
			_passing = null
		if behind or along > nose + 22.0 or along > best_along or absf(rel.dot(right)) > 4.5:
			continue
		best = u
		best_along = along
	if best == null:
		_passing = null
		_beside = 0.0
		return point
	var side := (best.pos - v.global_position).dot(right)
	var need := v.size().x * 0.5 + best.half_width + (1.65 if v.size().z < 6.5 else 2.0)
	var level := best_along < nose + best.half_len
	if _passing == null and not level:
		# Quanto se anda até poder voltar, na diferença de velocidade entre os dois.
		var go := minf(session.net.limit_at(law.lane, law.pos) / 3.6 * 0.88, 30.0 / 3.6)
		var time := (best_along + nose + best.half_len + 4.0) / maxf(go - best.speed(), 0.5)
		if absf(side) < need and _straight(law, go * time + 6.0) and _way_free(law, go * time + 14.0 * time):
			_passing = best
	if _passing == best:
		if not level and not _way_free(law, best_along + nose + 25.0):
			_passing = null        # Ainda atrás dela e surgiu alguém: desiste.
		else:
			state = "passando bicicleta"
			_bike_speed = 30.0 / 3.6
			return _keep_off(point, best, need, right)
	if absf(side) >= need:
		return point
	state = "bicicleta"
	if not level:
		var gap := maxf(best_along - nose - best.half_len - 3.0, 0.0)
		_bike_speed = minf(sqrt(best.speed() * best.speed() + 2.0 * 1.4 * gap), best.speed() + gap * 0.5)
		return point
	# Emparelhada sem ultrapassagem: ela que chegou. Deixa seguir; parada, sai devagar.
	var still := best.speed() < 0.3
	_beside = _beside + 1.0 / Engine.physics_ticks_per_second if still else 0.0
	_bike_speed = 1.5 if _beside > 2.0 or best_along < -nose * 0.5 else maxf(best.speed() - 1.5, 0.0)
	return point


## Mantém a distância lateral enquanto ela ainda está ao lado.
func _keep_off(point: Vector3, u: RoadUser, need: float, right: Vector3) -> Vector3:
	var gap := (u.pos - point).dot(right)
	return point + right * minf(gap - need, 0.0) if gap >= 0.0 else point + right * maxf(gap + need, 0.0)


## O caminho à frente é reto e sem cruzamento por `dist` metros?
func _straight(law: LawMonitor, dist: float) -> bool:
	if law.lane.junction >= 0:
		return false
	var i := guide.index
	var left := dist + law.s
	while i < guide.path.size() and left > 0.0:
		var l := session.net.lanes[guide.path[i]]
		if l.junction >= 0 or (i + 1 < guide.path.size() and not l.next.has(guide.path[i + 1])):
			return false
		var k := law.s if i == guide.index else 0.0
		while k < minf(l.length, left):
			if l.curvature(k) > 0.02:
				return false
			k += 4.0
		left -= l.length
		i += 1
	return left <= 0.0


## Dá para usar a faixa ao lado pelos próximos metros?
func _way_free(law: LawMonitor, dist: float) -> bool:
	var v := session.vehicle
	for u in session.users.near(v.global_position, dist + 45.0, session.users.player):
		if u.kind in [&"ped", &"bike"] or u.parked:
			continue
		var rel := u.pos - v.global_position
		var side := rel.dot(v.global_basis.x)
		var along := rel.dot(-v.global_basis.z)
		if side < -0.8 and side > -5.5 and along > -8.0 and (along < dist or u.forward.dot(v.global_basis.z) > 0.5):
			return false
	return law.lane.junction < 0


func _merging(law: LawMonitor) -> bool:
	return guide.index + 1 < guide.path.size() and guide.path[guide.index] == law.lane.id and not law.lane.next.has(guide.path[guide.index + 1])


## Seta ligada há tempo, espelho conferido e ninguém ao lado ou chegando.
func _can_merge(law: LawMonitor, to: RoadLane) -> bool:
	if _merge < 1.8:
		return false
	var v := session.vehicle
	for u in session.users.near(v.global_position, 40.0, session.users.player):
		if u.kind == &"ped" or u.lane != to.id:
			continue
		var along := (u.pos - v.global_position).dot(-v.global_basis.z)
		var need := v.size().z * 0.5 + u.half_len + 3.0
		if along < 0.0:
			need += maxf(u.speed() - v.forward_speed, 0.0) * 4.0 + 3.0
		if absf(along) < need:
			return false
	return true


## Retenção e faixa de pedestres desta faixa do trajeto.
func _controls(l: RoadLane, dist: float, i: int, dt: float) -> float:
	var out := INF
	var v := session.vehicle
	var nose := v.size().z * 0.5
	for st: Dictionary in session.net.stops_of(l.id):
		var d := dist + float(st.s) - nose - 0.6
		if d < -2.0 or _cleared.has(i):
			continue
		var must := false
		var order: StringName = session.traffic.agent_order(l.id) if session.traffic else &""
		match st.control if order == &"" else &"agent":
			&"agent":
				must = order == &"stop"
			&"light":
				var c := session.net.light(st.group)
				must = c == &"red" or (c == &"yellow" and d > v.forward_speed * v.forward_speed / 5.0)
			&"stop":
				if d < 1.8 and v.speed_kmh < 0.4:
					_wait += dt
				must = _wait < 1.3 or not _clear(l, st)
				if not must:
					_cleared[i] = true
					_wait = 0.0
			&"yield", &"none":
				must = d < 25.0 and not _clear(l, st)
				if not must and d < 1.0:
					_cleared[i] = true
				out = minf(out, sqrt(25.0 + 2.0 * BRAKE * maxf(d, 0.0)))
		if must:
			state = "parando: %s" % st.control
			_stop_in = minf(_stop_in, maxf(d, 0.0))
	for c: Array in session.net.crosswalks_of(l.id):
		var cw: Dictionary = session.net.crosswalks[c[1]]
		var d := dist + float(c[0]) - float(cw.width) * 0.5 - nose - 1.0
		if d < -1.5:
			continue
		for u in session.users.pedestrians_on(c[1]):
			if u.crossing or (u.waiting and cw.group == &""):
				state = "pedestre"
				_stop_in = minf(_stop_in, maxf(d, 0.0))
				break
	return out


## Alguém com preferência chega ao cruzamento nos próximos segundos?
func _clear(l: RoadLane, st: Dictionary) -> bool:
	if int(st.junction) < 0:
		return true
	var j: Dictionary = session.net.junctions[int(st.junction)]
	var r := float(j.radius)
	# Quem é comprido, ou tem um cruzamento largo pela frente, precisa de mais tempo livre.
	var time := 5.0 + r / 8.0 + session.vehicle.size().z / 6.0
	for u in session.users.near(j.center, r + 60.0, session.users.player):
		if u.kind == &"ped" or u.parked or u.lane == l.id or u.lane < 0:
			continue
		var ul := session.net.lanes[u.lane]
		var to: Vector3 = j.center - u.pos
		if ul.junction == int(st.junction):
			return false
		if to.dot(u.forward) < 0.0 or Others._controlled(session.net, u.lane) and st.control != &"none":
			continue
		if to.length() / maxf(u.speed(), 1.0) < time and u.speed() > 0.8:
			return false
	return true


func _blink(v: SimVehicle, law: LawMonitor) -> void:
	if _merging(law):
		v.blinker = _next_hop(law)
	elif _passing:
		v.blinker = -1             # Sai da linha para passar a bicicleta.
	elif guide.next_turn.has("kind") and float(guide.next_turn.dist) < 38.0:
		match guide.next_turn.kind:
			&"left":
				v.blinker = -1
			&"right":
				v.blinker = 1
	else:
		var to := _next_hop(law)
		if to != 0 or law.lane.junction < 0 and law.s > 12.0:
			v.blinker = to


## Lado da próxima mudança de faixa, se ela está a menos de uns 50 m: -1, 1 ou 0.
func _next_hop(law: LawMonitor) -> int:
	var dist := -law.s
	for i in range(guide.index, guide.path.size() - 1):
		var l := session.net.lanes[guide.path[i]]
		if l.left == guide.path[i + 1] or l.right == guide.path[i + 1]:
			return -1 if l.left == guide.path[i + 1] else 1
		dist += l.length
		if dist > 25.0 or l.junction >= 0:
			break
	return 0
