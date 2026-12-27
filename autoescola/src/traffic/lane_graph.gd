class_name LaneGraph
extends RefCounted
## O que os motoristas precisam saber da malha e que não está no arquivo: onde
## os caminhos de um cruzamento se tocam, velocidade segura em cada curva e
## faixas sem saída. Calculado uma vez por mapa.

const TOUCH := 2.7                  ## Eixos mais perto que isto não passam juntos (m).
const STEP := 4.0                   ## Passo da tabela de curvas (m).
const G_LAT := 2.1                  ## Aceleração lateral confortável (m/s²).

var net: RoadNet
var conflicts: Array[Array] = []    ## faixa -> [[outra, meu início, meu fim, início dela, fim dela, junta?]]
var dead := PackedByteArray()       ## 1: leva a uma rua sem saída.
var min_radius := PackedFloat32Array()
var bumps := {}                     ## faixa -> [s de cada lombada]
var bus_stops := {}                 ## faixa -> s do ponto de ônibus
var _curve: Array[PackedFloat32Array] = []


func setup(n: RoadNet) -> void:
	net = n
	conflicts.resize(net.lanes.size())
	_curve.resize(net.lanes.size())
	min_radius.resize(net.lanes.size())
	for l in net.lanes:
		conflicts[l.id] = []
		_curve[l.id] = _curve_speeds(l)
	_find_conflicts()
	_find_dead()
	for s in net.signs:
		if String(s.get("code", "")).begins_with("A-18") and int(s.get("lane", -1)) >= 0:
			bumps.get_or_add(int(s.lane), []).append(float(s.get("s", 0)))
	for z in net.zones:
		if z.kind == &"bus_stop":
			_mark_bus_stop(z.rect)


func _curve_speeds(l: RoadLane) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var worst := 0.0
	var s := 0.0
	while s <= l.length + STEP:
		var k := l.curvature(clampf(s, 0.0, l.length), 3.0)
		worst = maxf(worst, k)
		out.append(sqrt(G_LAT / maxf(k, 0.0004)))
		s += STEP
	min_radius[l.id] = 1.0 / maxf(worst, 0.0001)
	return out


## Velocidade confortável (m/s) na curvatura do ponto `s`.
func curve_speed(lane_id: int, s: float) -> float:
	var t := _curve[lane_id]
	return t[clampi(int(s / STEP + 0.5), 0, t.size() - 1)]


func _find_conflicts() -> void:
	var by_junction := {}
	for l in net.lanes:
		if l.junction >= 0:
			by_junction.get_or_add(l.junction, []).append(l)
	for list: Array in by_junction.values():
		for i in list.size():
			for j in range(i + 1, list.size()):
				_compare(list[i], list[j])


func _compare(a: RoadLane, b: RoadLane) -> void:
	# Em sequência (anel da rotatória) ou saindo da mesma faixa: quem vai atrás segue o da frente.
	if a.next.has(b.id) or b.next.has(a.id):
		return
	for p in a.prev:
		if b.prev.has(p):
			return
	var a0 := INF
	var a1 := -INF
	var b0 := INF
	var b1 := -INF
	var s := 0.0
	while s <= a.length:
		var pr := b.project(a.point(s))
		if pr.z < TOUCH * TOUCH:
			a0 = minf(a0, s)
			a1 = maxf(a1, s)
			b0 = minf(b0, pr.x)
			b1 = maxf(b1, pr.x)
		s += 0.75
	if a1 < a0:
		return
	var merge := false
	for n in a.next:
		merge = merge or b.next.has(n)
	conflicts[a.id].append([b.id, a0, a1, b0, b1, merge])
	conflicts[b.id].append([a.id, b0, b1, a0, a1, merge])


func _find_dead() -> void:
	dead.resize(net.lanes.size())
	var again := true
	while again:
		again = false
		for l in net.lanes:
			if dead[l.id]:
				continue
			var way_out := false
			for n in l.next:
				way_out = way_out or not dead[n]
			if not way_out:
				dead[l.id] = 1
				again = true
	# Malha toda aberta (pista reta de teste): não descarta nada.
	if not dead.has(0):
		dead.fill(0)


func _mark_bus_stop(r: Rect2) -> void:
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var best := -1
	var best_d := 64.0
	var at := 0.0
	for l in net.lanes:
		if l.junction >= 0 or l.kind == &"bike" or l.length < 20.0 or l.right >= 0 and net.lanes[l.right].kind != &"bike":
			continue
		var pr := l.project(Vector3(c.x, l.pts[0].y, c.z))
		if pr.y > -0.5 and pr.z < best_d:
			best_d = pr.z
			best = l.id
			at = pr.x
	if best >= 0:
		bus_stops[best] = at


## Faixas seguintes que um veículo deste comprimento consegue fazer.
func choices(lane_id: int, length: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var l := net.lanes[lane_id]
	var need := 0.0 if length < 6.0 else (6.5 if length < 9.0 else 8.5)
	for n in l.next:
		if not dead[n] and min_radius[n] >= need and net.lanes[n].kind != &"bike":
			out.append(n)
	if out.is_empty():
		for n in l.next:
			if not dead[n]:
				out.append(n)
	return out
