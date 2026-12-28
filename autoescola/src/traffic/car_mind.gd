class_name CarMind
extends RefCounted
## A cabeça de um motorista: rota, velocidade segura e distância de quem vai à
## frente (modelo IDM mais uma reserva de emergência). Roda de 5 a 20 vezes por
## segundo; o movimento fica com `TrafficCar.move`.

const SOFT_BRAKE := 2.3             ## Freada normal nunca passa disto (a fiscalização usa 3,2).
const HARD_BRAKE := 8.0
const HORIZON := 130.0

var sys: TrafficSystem
var net: RoadNet
var graph: LaneGraph
var rules: CarRules
var moves: CarManeuver
var lead_gap := INF                 ## Do carro em análise: folga e velocidade do obstáculo mais perto.
var lead_v := 0.0
var _acc := 0.0


func setup(s: TrafficSystem) -> void:
	sys = s
	net = s.net
	graph = s.graph
	rules = CarRules.new()
	rules.setup(s)
	moves = CarManeuver.new()
	moves.setup(s, self)


func think(c: TrafficCar, dt: float) -> void:
	extend(c)
	rules.track(c)
	var want := target_speed(c)
	if c.v < want:
		_acc = c.accel_max * (1.0 - pow(c.v / maxf(want, 0.5), 4.0))
	else:
		_acc = maxf(-1.6, (want - c.v) * 0.8)
	c.stop_reason = &""
	c.hold_x = INF
	_look_ahead(c, want)
	_acc = minf(_acc, rules.stops(c, dt, lead_gap, lead_v))
	var was_back := c.back
	var push := moves.step(c, want, dt)
	_acc = push if c.back else minf(_acc, push)
	if was_back and not c.back and c.v > 0.05:      # termina a ré antes de engatar a primeira
		c.back = true
		_acc = -2.0
	if c.surprise > 0.0:
		c.surprise -= dt
		_acc = minf(_acc, -3.0)
	_react(c, dt)
	c.a = clampf(_acc, -HARD_BRAKE * Climate.grip(), c.accel_max)
	c.stall = c.stall + dt if c.v < 0.2 and c.stop_reason in [&"", &"lead", &"turn"] else 0.0
	_signal(c, dt)


# --- Rota ------------------------------------------------------------------------

func extend(c: TrafficCar) -> void:
	c.path.trim(c.rear_x() - 6.0)
	while c.path.end - c.x < HORIZON and c.path.ids.size() < 40:
		var last := c.path.ids[c.path.ids.size() - 1]
		var opts := graph.choices(last, c.length)
		if opts.is_empty():
			break
		c.path.append(_choose(c, opts))


func _choose(c: TrafficCar, opts: PackedInt32Array) -> int:
	if opts.size() == 1:
		return opts[0]
	var total := 0.0
	var weights := PackedFloat32Array()
	for id in opts:
		var t := net.lanes[id].turn
		var w := 1.0 if t == &"straight" else (0.65 if t in [&"left", &"right"] else 0.04)
		if c.length > 7.0:
			w *= clampf(graph.min_radius[id] / 14.0, 0.15, 2.0)
		if net.lanes[id].next.size() > 0 and c.kind == &"bus" and graph.bus_stops.has(net.lanes[id].next[0]):
			w *= 3.0
		weights.append(w)
		total += w
	var r := sys.rng.randf() * total
	for i in opts.size():
		r -= weights[i]
		if r <= 0.0:
			return opts[i]
	return opts[opts.size() - 1]


# --- Velocidade -------------------------------------------------------------------

func target_speed(c: TrafficCar) -> float:
	if sys.clock > c.limit_t:
		c.limit_t = sys.clock + 0.7
		c.limit = net.limit_at(net.lanes[c.lane_id], c.user.pos) / 3.6
	var top := c.limit * (1.25 if c.emergency else c.desire)
	if c.kind == &"bike":
		top = minf(top, 4.6 * c.desire)
	top *= 1.0 - 0.15 * Climate.rain
	top = minf(top, sqrt(2.2 * Climate.visibility()))
	var bend := 0.8 if c.length > 7.0 else 1.0
	var reach := c.v * c.v / 2.6 + 14.0
	var xx := c.x + 1.0
	var p := c.path
	var i := p.index_at(xx)
	while xx < c.x + reach and xx < p.end:
		while i < p.ids.size() - 1 and xx >= p.starts[i + 1]:
			i += 1
			var next_limit := net.lanes[p.ids[i]].limit / 3.6 * c.desire
			if next_limit < top and not c.emergency:
				top = minf(top, sqrt(next_limit * next_limit + 2.6 * (xx - c.x)))
		var cs := graph.curve_speed(p.ids[i], xx - p.starts[i]) * bend
		if cs < top:
			top = minf(top, sqrt(cs * cs + 2.4 * maxf(xx - c.x - 2.0, 0.0)))
		for b: float in graph.bumps.get(p.ids[i], []):
			var gap := b + p.starts[i] - c.x
			if gap > -c.length and gap < reach:
				top = minf(top, sqrt(25.0 + 2.4 * maxf(gap - 2.0, 0.0)))
		xx += LaneGraph.STEP
	return top


# --- Quem está à frente ----------------------------------------------------------

func _look_ahead(c: TrafficCar, want: float) -> void:
	lead_gap = INF
	lead_v = 0.0
	var old := c.blocker
	c.blocker = null
	var reach := c.v * c.v / 4.0 + c.v * 1.6 + 16.0
	var far2 := (reach + 10.0) * (reach + 10.0)
	for o in sys.cars:
		if o == c or o.user.pos.distance_squared_to(c.user.pos) > far2 + o.length * o.length:
			continue
		if (o.user.pos - c.user.pos).dot(c.user.forward) < -c.length * 0.5:
			continue
		if o.mode == TrafficCar.Mode.DRIVE and not o.odd():
			var ox := c.path.x_of(o.lane_id, o.lane_s, c.rear_x())
			if not is_nan(ox):
				if ox > c.x - 0.5 and absf(o.d - c.d_goal) < (o.width + c.width) * 0.5 + 0.3:
					_follow(c, o.user, ox - o.length - c.x, o.v, o.a, 2.0, want)
				continue
			if o.user.forward.dot(c.user.forward) < -0.5:
				continue             # vem na outra mão, na faixa dele
		_obstacle(c, o.user, o.v, o.a, reach, want)
	var pw := sys.player
	if pw.user and pw.user.pos.distance_squared_to(c.user.pos) < far2:
		_obstacle(c, pw.user, pw.speed, pw.accel, reach, want)
		_player_threat(c, pw.user, want)
	for t in pw.tail.parts:
		if t.pos.distance_squared_to(c.user.pos) < far2:
			_obstacle(c, t, t.vel.dot(t.forward), pw.accel, reach, want)
			_player_threat(c, t, want)
	for u in sys.loose_people:
		if u.pos.distance_squared_to(c.user.pos) < far2:
			_ped_ahead(c, u, want)
	c.blocked = c.blocked if c.blocker != null and c.blocker == old else 0.0


## Obstáculo medido pela geometria: serve para o jogador, carros tortos, parados
## ou entrando em outra faixa.
func _obstacle(c: TrafficCar, u: RoadUser, uv: float, ua: float, reach: float, want: float) -> void:
	var pr := c.path.project(u.pos, c.x - c.length, c.x + reach)
	if pr.z > 64.0:
		return
	var along := c.path.dir(pr.x)
	var cosine := u.forward.dot(along)
	var sine := sqrt(maxf(1.0 - cosine * cosine, 0.0))
	var half_len := absf(cosine) * u.half_len + sine * u.half_width
	var half_wid := absf(cosine) * u.half_width + sine * u.half_len * 0.85
	var gap := pr.x - half_len - c.x
	if gap < -minf(half_len, 2.0) - 0.5 or not _in_way(c, pr.y, half_wid, gap):
		return
	var vl := uv * cosine
	if vl < -0.5:
		# De frente na minha faixa: para antes do meio do caminho, sem contar com a sorte.
		if c.pass_user and gap > (c.pass_until - c.x) * 2.0 + 8.0:
			return
		_follow(c, u, gap * 0.55 - 3.0, 0.0, 0.0, 2.0, want)
		return
	var jam := 2.8 if u.is_player else 2.2
	if uv < 0.3 and gap > 7.5 and (sys.player.still > 2.0 if u.is_player else (u.parked or u.lane != c.lane_id)):
		jam = 6.0                        # sobra para contornar
	_follow(c, u, gap, maxf(vl, 0.0), ua, jam, want)


func _in_way(c: TrafficCar, side: float, half_wid: float, gap: float) -> bool:
	# Onde vou estar quando chegar lá, virando no máximo que esta velocidade permite.
	var at := move_toward(c.d, c.d_goal, maxf(gap, 0.0) * c.slope() * 0.85)
	var lo := minf(at, c.d_goal)
	var hi := maxf(at, c.d_goal)
	var reach := c.width * 0.5 + half_wid + 0.25
	return side > lo - reach and side < hi + reach


## O jogador vai cruzar a minha frente? Projeta os dois 3 s adiante.
func _player_threat(c: TrafficCar, u: RoadUser, want: float) -> void:
	if absf(sys.player.speed) < 0.6:
		return
	for i in 6:
		var t := 0.5 * (i + 1)
		var pr := c.path.project(u.pos + u.vel * t, c.x, c.x + c.v * 3.2 + 9.0)
		var reach := c.width * 0.5 + u.half_width + 0.5
		if pr.z > reach * reach or absf(pr.y - c.d) > reach:
			continue
		var gap := pr.x - c.x - u.half_len
		if gap < -1.0 or absf((pr.x - c.x) / maxf(c.v, 1.0) - t) > 1.7:
			continue
		var along := maxf(u.vel.dot(c.path.dir(pr.x)), 0.0)
		if along < u.vel.length() * 0.85:    # quem vai junto já é "o da frente"
			_follow(c, u, maxf(gap, 0.1), along, 0.0, 2.0, want)
		return


## Gente fora da faixa de pedestre: olha onde vai estar em 2,5 s.
func _ped_ahead(c: TrafficCar, u: RoadUser, want: float) -> void:
	for i in 4:
		var pr := c.path.project(u.pos + u.vel * (0.8 * i), c.x - 1.0, c.x + c.v * 5.0 + 12.0)
		if pr.z < 16.0 and absf(pr.y - c.d) < c.width * 0.5 + 0.9 and pr.x > c.x - 0.5:
			_follow(c, u, pr.x - c.x - 1.5, 0.0, 0.0, 1.0, want)
			c.stop_reason = &"ped"
			return


func _follow(c: TrafficCar, u: RoadUser, gap: float, vl: float, al: float, jam: float, want: float) -> void:
	var g := maxf(gap, 0.05)
	var s := jam + maxf(c.v * c.headway + c.v * (c.v - vl) / (2.0 * sqrt(c.accel_max * c.brake)), 0.0)
	var acc := c.accel_max * (1.0 - pow(minf(c.v / maxf(want, 0.5), 1.5), 4.0) - pow(s / g, 2.0))
	acc = maxf(acc, -SOFT_BRAKE)
	# Reserva: o que é preciso para não bater, mesmo se o da frente continuar freando.
	var need := 0.0
	var room := maxf(gap - 0.8, 0.05)
	if c.v > vl:
		need = (c.v - vl) * (c.v - vl) / (2.0 * room)
	if al < -1.5 and c.v > 1.0:
		need = maxf(need, c.v * c.v / (2.0 * (room + vl * vl / (-2.0 * al))))
	if need > 1.9:
		acc = minf(acc, -need * 1.12)
	if gap < 0.6 and c.v > vl:
		acc = -HARD_BRAKE
	if gap < lead_gap:
		lead_gap = gap
		lead_v = vl
		c.blocker = u
	if acc < _acc:
		_acc = acc
		if c.v < 1.0:
			c.stop_reason = &"lead"


# --- Demora para sair e seta ------------------------------------------------------

func _react(c: TrafficCar, dt: float) -> void:
	if _acc <= 0.0 or c.v > 0.15:
		c.react_t = c.delay
	elif c.react_t > 0.0:
		c.react_t -= dt
		_acc = 0.0


func _signal(c: TrafficCar, dt: float) -> void:
	var want := 0
	if c.sig_time > 0.0:
		c.sig_time -= dt
		want = c.sig
	elif c.cross and not c.forgetful:
		var gap := c.cross.line_x - c.x
		if c.cross.junction < net.junctions.size() and net.junctions[c.cross.junction].control == &"roundabout":
			# Na rotatória a seta avisa a saída.
			var last := c.cross.lane_x[c.cross.lane_x.size() - 1]
			want = 1 if c.x > last - 9.0 else 0
		elif gap < maxf(c.v * 3.5, 28.0) and c.x < c.cross.exit_x + 1.0:
			want = {&"left": -1, &"uturn": -1, &"right": 1}.get(c.cross.turn, 0)
	c.user.signal_side = want
