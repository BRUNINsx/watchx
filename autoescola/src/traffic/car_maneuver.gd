class_name CarManeuver
extends RefCounted
## Movimento lateral por decisão própria: mudar de faixa, ultrapassar, contornar
## quem está parado, dar passagem à ambulância e recuar para ter espaço.

const BIKE_GAP := 1.5               ## Distância lateral do ciclista (CTB, art. 201).
const CAR_GAP := 0.65

var sys: TrafficSystem
var net: RoadNet
var mind: CarMind


func setup(s: TrafficSystem, m: CarMind) -> void:
	sys = s
	net = s.net
	mind = m


## Ajusta `d_goal` e devolve o limite de aceleração que a manobra pede.
func step(c: TrafficCar, want: float, dt: float) -> float:
	c.back = false
	var home := _home(c)
	if c.kind != &"bike" and not c.emergency:
		var y := _yield_emergency(c)
		if y < INF:
			return y
	if c.pass_user:
		return _keep_passing(c, home)
	if _give_room(c, dt):
		return 0.5 if c.v < 0.9 else -0.5
	c.d_goal = home
	_horn(c)
	var b := c.blocker
	if b == null or net.lanes[c.lane_id].junction >= 0:
		return INF
	var gap := mind.lead_gap
	var bv := mind.lead_v
	if gap > 6.0 + c.v * 3.0 or bv > want * 0.65:
		c.blocked = maxf(c.blocked - dt, 0.0)
		return INF
	c.blocked += dt
	var still := bv < 0.3
	var patience := 0.6 if c.emergency else (1.5 if b.kind == &"bike" or b.parked else c.patience)
	if c.blocked < patience or still and not _abandoned(c, b):
		return INF
	return _try_pass(c, b, gap, bv, want, still)


## Lugar na faixa: bicicleta na borda direita, moto levemente fora do centro.
func _home(c: TrafficCar) -> float:
	var half := net.lanes[c.lane_id].width * 0.5
	if c.kind == &"bike":
		return maxf(half - 0.7, 0.0) if net.lanes[c.lane_id].kind != &"bike" else 0.0
	var u := sys.player.user
	if u and sys.player.tail.length > 8.0 and u.forward.dot(c.user.forward) < 0.3 and u.pos.distance_squared_to(c.user.pos) < 3600.0 and net.lanes[c.lane_id].junction < 0:
		return clampf(half - c.width * 0.5 - 0.12, 0.0, 0.5)      # veículo longo vindo: chega para a direita
	var sway := c.drift * sin(sys.clock * 0.35 + c.phase) if c.v > 3.0 and net.lanes[c.lane_id].junction < 0 else 0.0
	return sway - (0.3 if c.kind == &"moto" else 0.0)


# --- Dar espaço ------------------------------------------------------------------

## O jogador ficou preso de frente para mim, ou o da minha frente precisa recuar
## por causa dele: dou ré uns metros, se houver lugar.
func _give_room(c: TrafficCar, dt: float) -> bool:
	if c.v > 2.0 and not c.back:
		c.retreated = 0.0
	if c.retreat <= 0.0:
		if c.v > 0.1 or c.kind == &"bike" or c.cross and c.cross.granted or c.retreated > 12.0 or not _asked_room(c):
			return false
		c.retreat = 4.5
		c.retreat_t = 14.0
	c.retreat_t -= dt
	if c.retreat_t <= 0.0:
		c.retreat = 0.0
		return false
	if c.v < 0.1 and not clear_behind(c, 1.0):
		return false                 # espera o de trás recuar também
	if not clear_behind(c, 0.4):
		c.retreat = 0.0
		return false
	c.back = true
	c.hold_x = INF
	c.retreat -= c.v * dt
	c.retreated += c.v * dt
	if c.cross and c.cross.line_x > c.x:
		c.cross.shy = clampf(c.cross.line_x - c.x - 0.4, c.cross.shy, 16.0)
	return true


func _asked_room(c: TrafficCar) -> bool:
	var u := sys.player.user
	if u and not u.parked and sys.player.still > 6.0:
		var to := u.pos - c.user.pos
		var near := u.half_len + c.length * 0.5 + (9.0 if sys.player.tail.length > 8.0 else 4.0)
		if to.length_squared() < near * near and to.dot(c.user.forward) > 0.0 and u.forward.dot(c.user.forward) < 0.5 and to.dot(u.forward) < 0.0:
			return true
	if c.blocker and mind.lead_gap < 4.0:
		for o in sys.cars:
			if o.user == c.blocker:
				return o.retreat > 0.0 and o.user.forward.dot(c.user.forward) > 0.7
	return false


# --- Ambulância ------------------------------------------------------------------

func _yield_emergency(c: TrafficCar) -> float:
	var e := sys.emergency_car
	if e == null or e == c or e.path == null or net.lanes[c.lane_id].junction >= 0:
		return INF
	var ahead := c.user.pos - e.user.pos
	if ahead.length_squared() > 55.0 * 55.0 or c.user.forward.dot(e.user.forward) < 0.5 or ahead.dot(e.user.forward) < -2.0:
		return INF
	var at := e.path.x_of(c.lane_id, c.lane_s, e.x - 5.0)
	if is_nan(at):
		return INF
	# Encosta à direita e quase para (CTB, art. 29, VII).
	c.pass_user = null
	c.d_goal = maxf(net.lanes[c.lane_id].width * 0.5 - c.width * 0.5 + 0.25, 0.0)
	c.sig = 1
	c.sig_time = 0.6
	c.stop_reason = &"siren"
	return minf(-1.3, (1.2 - c.v)) if c.v > 1.6 else (0.5 if absf(c.d_goal - c.d) > 0.25 else -1.0)


# --- Ultrapassar e contornar --------------------------------------------------------

## Quem está parado à frente está atrapalhando (e não numa fila ou esperando a vez)?
func _abandoned(c: TrafficCar, b: RoadUser) -> bool:
	if b.parked:
		return true
	if b.is_player:
		var pw := sys.player
		if pw.still < maxf(c.patience, 4.0) or pw.inside or pw.line_gap < 14.0:
			return false
		return not _someone_ahead_of(b)
	for o in sys.cars:
		if o.user == b:
			return o.mode in [TrafficCar.Mode.PARKED, TrafficCar.Mode.KNOCKED] or o.bus_wait > 3.0 or c.emergency
	return false


## Fila ou pedestre na frente do jogador explica a parada dele.
func _someone_ahead_of(b: RoadUser) -> bool:
	if b.is_player:
		b = sys.player.user
	for u in sys.road:
		if u == b or u.parked or u.is_player:
			continue
		var to := u.pos - b.pos
		var along := to.dot(b.forward)
		if along > 0.5 and along < b.half_len + u.half_len + 7.0 and absf(to.dot(b.forward.cross(Vector3.UP))) < 2.2:
			return true
	return false


func _try_pass(c: TrafficCar, b: RoadUser, gap: float, bv: float, want: float, still: bool) -> float:
	var l := net.lanes[c.lane_id]
	var pr := c.path.project(b.pos, c.x, c.x + 60.0)
	var run := gap + b.half_len * 2.0 + c.length + 5.0
	var space := BIKE_GAP if b.kind in [&"bike", &"moto", &"ped"] else CAR_GAP
	var goal := pr.y - (b.half_width + space + c.width * 0.5)
	if b.is_player and not sys.player.tail.parts.is_empty():
		b = sys.player.user           # contorna o conjunto inteiro, do reboque ao cavalo
		for t: RoadUser in sys.player.tail.parts + [b]:
			pr = c.path.project(t.pos, c.x, c.x + 60.0)
			goal = minf(goal, pr.y - (t.half_width + space + c.width * 0.5))
			run = maxf(run, pr.x + t.half_len - c.x + c.length + 5.0)
	var inside := goal - c.width * 0.5 >= -l.width * 0.5 - 0.1
	var to_line := (c.cross.line_x if c.cross else c.path.end) - c.x
	var vp := maxf(want, 3.0) if still else maxf(want, bv + 1.5)
	if not inside:
		if l.change_left and l.left >= 0:
			return _change_lane(c, l.left, -1)
		if not (l.overtake or still or c.emergency) or l.opposite < 0 and not l.one_way:
			return INF
		var t := run / maxf(minf(vp, 7.0 if still else 99.0) - bv, 1.0)
		var length := run if still else vp * t
		if to_line < length + 12.0 or c.path.dir(c.x).dot(c.path.dir(c.x + length)) < 0.93:
			return INF
		if not _way_clear(c, goal, length, t, b):
			return INF
		c.pass_until = c.x + length
	else:
		c.pass_until = c.x + run
	# Perto demais para virar o volante: recua um pouco, se der.
	var need := absf(goal - c.d) / 0.35 + 0.8
	if still and gap < need:
		if not clear_behind(c, need - gap + 1.0):
			return INF
		c.back = true
		c.hold_x = INF
		return 0.5 if c.v < 0.9 else -0.5
	c.pass_user = b
	c.d_goal = goal
	c.sig = -1
	c.sig_time = 2.0
	return INF


## Ninguém vem de frente nem está parado no trecho da contramão que vou usar?
func _way_clear(c: TrafficCar, goal: float, length: float, t: float, skip: RoadUser) -> bool:
	for u in sys.road:
		if u == skip or u.is_player and skip.is_player or u == c.user or u.kind == &"ped" and not u.crossing:
			continue
		var pr := c.path.project(u.pos, c.x - 25.0, c.x + length + 90.0)
		if pr.z > 49.0 or pr.y > c.width * 0.5 + 0.6:
			continue
		var along := u.vel.dot(c.path.dir(pr.x))
		if pr.x > c.x - 1.0:
			var closes := maxf(-along, 0.0) * (t + 2.0)
			var wide := absf(pr.y - goal) < c.width * 0.5 + u.half_width + 0.4
			if along < -0.5 and pr.x - c.x < length + closes + 12.0 or wide and pr.x - c.x < length + 6.0:
				return false
		elif along > c.v + 0.5 and pr.y < -c.width * 0.5 and pr.x > c.x - 25.0:
			return false            # alguém já me ultrapassa
	return true


func clear_behind(c: TrafficCar, dist: float) -> bool:
	for u in sys.road:
		if u == c.user:
			continue
		var to := u.pos - c.user.pos
		var along := -to.dot(c.user.forward) - c.length * 0.5 - u.half_len
		if along > -c.length and along < dist + 1.5 + maxf(u.vel.dot(c.user.forward), 0.0) * 2.0 \
				and absf(to.dot(c.user.forward.cross(Vector3.UP))) < c.width * 0.5 + u.half_width + 0.3 and to.dot(c.user.forward) < 0.0:
			return false
	return true


func _keep_passing(c: TrafficCar, home: float) -> float:
	var pr := c.path.project(c.pass_user.pos, c.x - 40.0, c.x + 60.0)
	var gave_up := c.stall > 5.0     # não coube: volta e tenta de outro jeito
	if gave_up or c.rear_x() > pr.x + c.pass_user.half_len + 1.2 or pr.z > 60.0 or c.x > c.pass_until + 25.0:
		c.pass_user = null
		c.d_goal = home
		c.sig = 1
		c.sig_time = 1.8
		c.stall = 0.0 if gave_up else c.stall
		return INF
	c.sig = -1 if c.d > c.d_goal + 0.4 else 0
	c.sig_time = 0.3
	# Passa devagar perto de quem está parado.
	if c.pass_user.vel.length_squared() < 0.1:
		var top := 3.3 if absf(c.d - c.d_goal) > 0.4 else 5.5
		return (top - c.v) * 1.2
	return INF


# --- Mudança de faixa ---------------------------------------------------------------

func _change_lane(c: TrafficCar, target: int, side: int) -> float:
	if c.cross and (c.cross.granted or c.cross.line_x - c.x < 25.0) or not c.tail.is_empty() or c.v < 0.5 and mind.lead_gap < 5.0:
		return INF
	var t := net.lanes[target]
	if t.kind == &"bus" and c.kind != &"bus" or t.kind == &"bike":
		return INF
	c.sig = side
	c.sig_time = maxf(c.sig_time, 0.4)
	if sys.clock - c.ask_last > 0.6:
		c.ask_from = sys.clock
	c.ask_last = sys.clock
	if sys.clock - c.ask_from < 1.6 or not gap_in(c, t):
		return INF            # seta ligada antes, sempre
	var pr := t.project(c.path.point(c.x - c.overhang, c.d))
	var rear := t.project(c.path.point(c.x - c.overhang - c.wheelbase, c.dr))
	if pr.x < c.length + 1.0 or t.length - pr.x < (25.0 if t.next.is_empty() or net.lanes[t.next[0]].junction >= 0 else 12.0):
		return INF
	var p := CarPath.new()
	p.begin(net, target)
	c.path = p
	c.x = pr.x + c.overhang
	c.d = pr.y
	c.dr = rear.y
	c.d_goal = 0.0
	c.cross = null
	c.blocked = 0.0
	c.sig_time = 2.6
	mind.extend(c)
	mind.rules.track(c)
	c.place()
	return INF


func gap_in(c: TrafficCar, t: RoadLane) -> bool:
	var me := t.project(c.path.point(c.x)).x
	for u in sys.road:
		if u == c.user or u.kind == &"ped" or u.pos.distance_squared_to(c.user.pos) > 3600.0:
			continue
		var pr := t.project(u.pos)
		if absf(pr.y) > t.width * 0.5 + u.half_width - 0.2 or pr.z > 9.0:
			continue
		var uv := u.vel.dot(t.dir(pr.x))
		if pr.x > me - c.length * 0.5:
			if pr.x - u.half_len - me < 3.0 + maxf(c.v - uv, 0.0) * 2.5 + c.v * 0.6:
				return false
		elif me - c.length - (pr.x + u.half_len) < 4.0 + uv * 0.7 + maxf(uv - c.v, 0.0) * 3.5:
			return false
	return true


# --- Buzina -------------------------------------------------------------------------

## Uma buzinada curta, de vez em quando, só para quem dorme com a pista livre.
func _horn(c: TrafficCar) -> void:
	if c.v > 0.3 or c.blocker == null or c.kind == &"bike" or not c.blocker.is_player or mind.lead_gap > 9.0:
		return
	var pw := sys.player
	if pw.still < 5.0 + c.patience or sys.clock - sys.last_honk < 14.0 or _someone_ahead_of(pw.user):
		return
	for o in pw.options:
		if sys.junctions.closed(o):
			return
	sys.last_honk = sys.clock
	sys.horn.sound(c)
