class_name PlayerWatch
extends RefCounted
## O que os outros motoristas percebem do jogador: em que faixa está, para onde
## pode ir e se está freando. Na dúvida, supõem o pior.

const PROBE := 60.0

var net: RoadNet
var user: RoadUser
var tail := PlayerTail.new()
var lane := -1
var s := 0.0                        ## Para-choque dianteiro na faixa.
var side := 0.0
var aligned := 1.0
var speed := 0.0                    ## Com sinal: negativo em ré.
var accel := 0.0
var still := 0.0                    ## Segundos parado.
## Passagens possíveis pelo próximo cruzamento (uma por conversão), ou onde está agora.
var options: Array[Crossing] = []
var inside := false
var line_gap := INF                 ## Até a linha de retenção (m).


func update(n: RoadNet, u: RoadUser, dt: float) -> void:
	net = n
	user = u
	tail.update(u)
	options.clear()
	inside = false
	line_gap = INF
	if u == null or u.parked:
		lane = -1
		speed = 0.0
		still += dt
		return
	var v := u.vel.dot(u.forward)
	accel = lerpf(accel, (v - speed) / maxf(dt, 0.001), 0.6)
	speed = v
	still = still + dt if absf(v) < 0.3 else 0.0
	var at := net.locate(u.pos, u.forward, lane)
	if at.is_empty() or not at.inside:
		lane = -1
		return
	var l: RoadLane = at.lane
	lane = l.id
	aligned = at.aligned
	s = at.s + u.half_len
	side = at.side
	if l.junction >= 0:
		inside = true
		options.append(_crossing(l, 0.0))
		return
	var gap := l.length - s
	if aligned < 0.3 or gap > PROBE:
		return
	for id in l.next:
		var c := net.lanes[id]
		if c.junction < 0:
			continue
		if u.signal_side != 0 and l.next.size() > 1:
			var want := &"left" if u.signal_side < 0 else &"right"
			if c.turn != want and _has_turn(l, want):
				continue
		options.append(_crossing(c, l.length))
	if not options.is_empty():
		var st := net.stop_ahead(l.id, 0.0)
		line_gap = (float(st.s) if not st.is_empty() else l.length) - s


func _has_turn(l: RoadLane, want: StringName) -> bool:
	for id in l.next:
		if net.lanes[id].turn == want:
			return true
	return false


## Passagem do jogador na mesma forma das dos outros. Aqui `lane_x` usa a origem da
## faixa atual, então a distância até um ponto é lane_x + ponto - s.
func _crossing(c: RoadLane, x: float) -> Crossing:
	var o := Crossing.new()
	o.junction = c.junction
	o.lanes = PackedInt32Array([c.id])
	o.lane_x = PackedFloat32Array([x])
	var id := c.id
	var at := x + c.length
	while net.lanes[id].next.size() > 0 and o.lanes.size() < 6:
		id = net.lanes[id].next[0]
		if net.lanes[id].junction != c.junction:
			break
		o.lanes.append(id)
		o.lane_x.append(at)
		at += net.lanes[id].length
	o.turn = c.turn
	o.dir_in = c.dir(0.0)
	JunctionControl.fill_control(net, o, lane if x > 0.0 else (int(c.prev[0]) if c.prev.size() > 0 else -1))
	return o
