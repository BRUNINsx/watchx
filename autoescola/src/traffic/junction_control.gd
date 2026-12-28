class_name JunctionControl
extends RefCounted
## Dá a vez nos cruzamentos. Um carro só entra quando nenhum caminho que cruza o
## dele está ocupado, a saída tem espaço e quem tem preferência está longe.
## Como a vez é exclusiva, dois NPCs nunca se encontram lá dentro.

const PATIENCE := 45.0
const COURTESY := 20.0              ## Depois disto alguém cede a vez a quem espera (s).

var net: RoadNet
var graph: LaneGraph
var lights: TrafficLights
var cars: Array[TrafficCar]
var player: PlayerWatch
var people: Array[Array]            ## Faixa de pedestre -> RoadUsers nela.
var agents := {}                    ## cruzamento -> TrafficAgent, que manda mais que o semáforo.
var holders := {}                   ## cruzamento -> Array[Crossing] com a vez.


## Controle da entrada pelo lado de `from` e a categoria de preferência.
static func fill_control(n: RoadNet, c: Crossing, from: int) -> void:
	var st: Dictionary = {}
	if from >= 0:
		for e: Dictionary in n.stops_of(from):
			if st.is_empty() or e.s > st.s:
				st = e
	c.from = from
	c.control = st.get("control", &"")
	c.group = st.get("group", &"")
	match c.control:
		&"stop", &"yield":
			c.rank = Crossing.Rank.MINOR
		&"light":
			c.rank = Crossing.Rank.LIGHT
		_:
			var kind: StringName = n.junctions[c.junction].control if c.junction < n.junctions.size() else &"none"
			c.rank = Crossing.Rank.EQUAL if kind == &"none" else Crossing.Rank.MAJOR


## Próxima passagem na rota a partir de `from_x`; null se não houver cruzamento perto.
func plan(car: TrafficCar, from_x: float) -> Crossing:
	var p := car.path
	for i in p.ids.size():
		var l := net.lanes[p.ids[i]]
		if l.junction < 0 or p.starts[i] + l.length <= from_x or (i > 0 and net.lanes[p.ids[i - 1]].junction == l.junction):
			continue
		var c := Crossing.new()
		c.car = car
		c.junction = l.junction
		c.dir_in = l.dir(0.0)
		c.turn = l.turn
		var k := i
		while k < p.ids.size() and net.lanes[p.ids[k]].junction == l.junction:
			c.lanes.append(p.ids[k])
			c.lane_x.append(p.starts[k])
			if c.turn == &"straight" and net.lanes[p.ids[k]].turn != &"straight":
				c.turn = net.lanes[p.ids[k]].turn
			c.exit_x = p.starts[k] + net.lanes[p.ids[k]].length
			k += 1
		c.exit_lane = p.ids[k] if k < p.ids.size() else -1
		var from := p.ids[i - 1] if i > 0 else -1
		fill_control(net, c, from)
		c.line_x = p.starts[i] - 0.6
		if from >= 0:
			for e: Dictionary in net.stops_of(from):
				c.line_x = minf(c.line_x, p.starts[i - 1] + float(e.s))
		return c
	return null


func grant(c: Crossing) -> void:
	if not c.granted:
		c.granted = true
		holders.get_or_add(c.junction, []).append(c)


func release(c: Crossing) -> void:
	c.granted = false
	if holders.has(c.junction):
		(holders[c.junction] as Array).erase(c)


## Semáforo ou agente mandam esperar?
func closed(c: Crossing) -> bool:
	if agents.has(c.junction):
		return (agents[c.junction] as TrafficAgent).holds(c.dir_in)
	return c.control == &"light" and net.light(c.group) in [&"red", &"yellow"]


## Pode entrar agora? Quem chama já está perto o bastante para precisar da resposta.
func can_enter(c: Crossing) -> bool:
	if closed(c):
		return false
	var car := c.car
	if not _exit_free(c) or people_block(c):
		return false
	for h: Crossing in holders.get(c.junction, []):
		if h.car != car and touches(c, h, true):
			return false
	for o_car in cars:
		var o := o_car.cross
		if o == null or o == c or o.junction != c.junction or o.granted or closed(o):
			continue
		# Na mesma faixa, a vez é primeiro de quem está na frente.
		if o.from == c.from and o.line_x - o_car.x < c.line_x - car.x - 0.3:
			return false
		if c.yields_to(o) and not _far(c, o, o_car.x, o_car.v, car.margin) and not _gives_way(c, o, o_car):
			return false
		# Quem perdeu dois sinais esperando passa: ninguém novo entra na frente dele.
		if o.wait > PATIENCE and o.wait > c.wait and touches(c, o, false) and _exit_free(o) and not people_block(o):
			return false
	return not player_blocks(c)


## Os caminhos dos dois se tocam num trecho que o outro ainda não liberou?
func touches(c: Crossing, h: Crossing, held: bool) -> bool:
	# Lado a lado na mesma faixa (bicicleta) e indo para lados diferentes: um de cada vez.
	if held and h.car.x > c.car.rear_x() and c.from == h.from and c.lanes[0] != h.lanes[0] and absf(c.car.d - h.car.d) > 0.45 and h.car.rear_x() < h.lane_x[0] + 9.0:
		return true
	for i in c.lanes.size():
		for k: Array in graph.conflicts[c.lanes[i]]:
			var hx := h.x_of(k[0])
			if is_nan(hx) or c.car.x - c.car.length > c.lane_x[i] + k[2]:
				continue
			if not held or h.car.x - h.car.length < hx + float(k[4]) + 0.5:
				return true
	return false


## O outro só chega ao ponto de encontro bem depois de este ter saído de lá?
func _far(c: Crossing, o: Crossing, ox: float, ov: float, margin: float) -> bool:
	for i in c.lanes.size():
		for k: Array in graph.conflicts[c.lanes[i]]:
			var hx := o.x_of(k[0])
			if is_nan(hx):
				continue
			var there := maxf(hx + float(k[3]) - ox, 0.0) / maxf(ov, 2.5)
			if there < _clear_time(c, c.lane_x[i] + float(k[2])) + margin + (1.0 if k[5] else 0.0):
				return false
	return true


## Tempo até a traseira passar de `to_x`, saindo da velocidade atual.
func _clear_time(c: Crossing, to_x: float) -> float:
	var car := c.car
	var dist := maxf(to_x + car.length - car.x, 0.0)
	var top := maxf(6.5, car.v)
	var t_up := (top - car.v) / car.accel_max
	var d_up := (top + car.v) * 0.5 * t_up
	if d_up >= dist:
		return (sqrt(car.v * car.v + 2.0 * car.accel_max * dist) - car.v) / car.accel_max
	return t_up + (dist - d_up) / top


## Impasse ou espera longa: o outro está parado esperando também, ou consegue frear com calma.
func _gives_way(c: Crossing, o: Crossing, o_car: TrafficCar) -> bool:
	if c.wait > 3.0 and o_car.v < 0.2 and (o.wait > 3.0 or o_car.x < o.line_x - 12.0) and c.arrived <= o.arrived + 0.01:
		return true
	if c.wait > 7.0 and o_car.v < 0.2:
		return true
	var room := o.line_x - o_car.x - 3.0
	return c.wait > COURTESY and room > o_car.v * o_car.v / 3.4


func _exit_free(c: Crossing) -> bool:
	if c.exit_lane < 0:
		return true
	var need := c.car.length + 2.5
	var room := net.lanes[c.exit_lane].length + 20.0
	for o in cars:
		if o == c.car or o.path == null:
			continue
		if o.lane_id == c.exit_lane and o.v < 4.0:
			room = minf(room, o.lane_s - o.length + o.v * 1.2)
	for h: Crossing in holders.get(c.junction, []):
		if h.exit_lane == c.exit_lane and h.car != c.car and h.car.x < h.exit_x:
			need += h.car.length + 2.5
	if player.lane == c.exit_lane and player.speed < 4.0:
		room = minf(room, player.s - player.tail.length + maxf(player.speed, 0.0) * 1.2)
	return room >= need


## Pedestre atravessando (ou com a vez) nas faixas logo na saída da conversão.
func people_block(c: Crossing) -> bool:
	for i in c.lanes.size():
		if _lane_people(c, c.lanes[i], INF):
			return true
	return c.exit_lane >= 0 and _lane_people(c, c.exit_lane, c.car.length + 3.0)


func _lane_people(c: Crossing, lane_id: int, until: float) -> bool:
	for cw: Array in net.crosswalks_of(lane_id):
		if cw[0] > until:
			continue
		for u: RoadUser in people[cw[1]]:
			if u.crossing or u.waiting and (c.turn != &"straight" or net.crosswalks[cw[1]].group == &""):
				return c.wait < 25.0 or u.crossing
	return false


func player_blocks(c: Crossing) -> bool:
	var u := player.user
	if u == null or u.pos.distance_squared_to(net.junctions[c.junction].center) > 80.0 * 80.0:
		return false
	# Parado em cima do caminho, não importa em que faixa.
	for i in c.lanes.size():
		var pr := net.lanes[c.lanes[i]].project(u.pos)
		var reach := absf(u.half_len * 0.6) + c.car.width * 0.5 + 0.8
		if pr.z < reach * reach and pr.x > 0.1 and pr.x + c.lane_x[i] > c.car.x:
			return true
		for t in player.tail.parts:
			pr = net.lanes[c.lanes[i]].project(t.pos)
			reach = t.half_width + c.car.width * 0.5 + 0.8
			if pr.z < reach * reach and pr.x > 0.1 and pr.x + c.lane_x[i] > c.car.x:
				return true
	for o in player.options:
		if o.junction != c.junction or not touches(c, o, false):
			continue
		if player.inside:
			if not _player_passed(c, o):
				return true
			continue
		var v := maxf(player.speed, 0.0)
		var must_stop := closed(o) or not c.yields_to(o)
		if must_stop:
			# Confia na regra só enquanto o jogador ainda consegue obedecer com folga.
			if v * v > 2.0 * 3.0 * maxf(player.line_gap, 0.05) and v > 1.0:
				return true
		elif player.still > 4.0 and player.line_gap < 8.0:
			continue        # aprendiz hesitando: segue com cuidado
		elif not _far(c, o, player.s, v, c.car.margin + 1.2):
			return true
	return false


func _player_passed(c: Crossing, o: Crossing) -> bool:
	for i in c.lanes.size():
		for k: Array in graph.conflicts[c.lanes[i]]:
			var hx := o.x_of(k[0])
			if not is_nan(hx) and player.s - player.tail.length < hx + float(k[4]) + 0.5:
				return false
	return true
