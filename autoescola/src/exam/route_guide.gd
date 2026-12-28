class_name RouteGuide
extends RefCounted
## Transforma um percurso em orientações dadas com antecedência ("na próxima, vire
## à direita") e refaz o caminho se o candidato errar uma rua: errar o trajeto não
## é infração, só as infrações cometidas contam.

signal instruction(text: String)

const LEAD_TIME := 9.0             ## Segundos de antecedência na velocidade atual.
const LEAD_MIN := 45.0

var net: RoadNet
var path := PackedInt32Array()
var goals: Array = []              ## Faixas de passagem que ainda faltam.
var index := 0
var next_turn := {}                ## {at: índice no path, kind, dist}
var remaining := 0.0
var done := false
var total := 0.0
var rerouted := 0
var _said := -1
var _lost := 0.0


func setup(n: RoadNet, via: Array) -> bool:
	net = n
	goals = via.duplicate()
	path = _early(net.path_via(via))
	index = 0
	total = _length_from(0, 0.0)
	remaining = total
	return not path.is_empty()


## Adianta as mudanças de faixa em até uns 90 m: quem muda na última hora não encontra espaço.
func _early(p: PackedInt32Array) -> PackedInt32Array:
	for i in range(p.size() - 2, 0, -1):
		if net.lanes[p[i]].next.has(p[i + 1]) or not net.lanes[p[i]].next.is_empty() and net.lanes[p[i]].length > 90.0:
			continue
		var side := -1 if net.lanes[p[i]].left == p[i + 1] else 1
		var k := i
		var gone := 0.0
		while k > 0 and gone < 90.0:
			var before := net.lanes[p[k - 1]]
			var beside := before.left if side < 0 else before.right
			var may := before.change_left if side < 0 else before.change_right
			if not before.next.has(p[k]) or not may or beside < 0 or not net.lanes[beside].next.has(p[k + 1]) or goals.has(p[k]) or goals.has(float(p[k])):
				break
			p[k] = beside
			gone += before.length
			k -= 1
	return p


func _length_from(i: int, s: float) -> float:
	var sum := 0.0
	var cur := s
	for k in range(i, path.size()):
		var l := net.lanes[path[k]]
		if k + 1 < path.size() and l.next.has(path[k + 1]):
			sum += maxf(l.length - cur, 0.0)
			cur = 0.0
		elif k + 1 == path.size():
			sum += maxf(l.length - cur, 0.0)
	return sum


func progress() -> float:
	return clampf(1.0 - remaining / maxf(total, 1.0), 0.0, 1.0)


func update(lane: RoadLane, s: float, speed: float, dt: float) -> void:
	if done or lane == null:
		return
	var found := -1
	for k in range(maxi(index - 1, 0), mini(index + 7, path.size())):
		if path[k] == lane.id:
			found = k
			break
	if found < 0:
		# Faixa vizinha do trajeto ainda serve; fora dele, recalcula.
		var side_ok := index < path.size() and (net.lanes[path[index]].left == lane.id or net.lanes[path[index]].right == lane.id)
		# Na vizinha por engano, o trajeto passa a sair dela, com a mudança de faixa sinalizada.
		if side_ok and lane.junction < 0 and s > 3.0 and lane.length - s > 25.0:
			path = PackedInt32Array([lane.id]) + path.slice(index)
			index = 0
			return
		_lost = 0.0 if side_ok or lane.junction >= 0 else _lost + dt
		if _lost > 1.0:
			_reroute(lane)
		return
	_lost = 0.0
	index = found
	while goals.size() > 1 and path.find(int(goals[0])) <= index and path.find(int(goals[0])) >= 0:
		goals.pop_front()
	remaining = _length_from(index, s)
	if index == path.size() - 1 and s > lane.length * 0.35:
		done = true
	_look_ahead(s, speed)


func _reroute(lane: RoadLane) -> void:
	_lost = 0.0
	var p := net.path_via([lane.id] + goals)
	if p.is_empty():
		return
	rerouted += 1
	path = _early(p)
	index = 0
	_said = -1
	total = maxf(total, _length_from(0, 0.0))
	instruction.emit("Tudo bem, seguimos por outro caminho.")


func _look_ahead(s: float, speed: float) -> void:
	var dist := net.lanes[path[index]].length - s
	next_turn = {}
	for k in range(index + 1, path.size()):
		var l := net.lanes[path[k]]
		if l.junction >= 0:
			if not next_turn.has("dist"):
				var kind := _kind(k)
				if kind != &"straight":
					next_turn = {"at": k, "kind": kind, "dist": dist}
					break
			dist += l.length
		elif net.lanes[path[k - 1]].next.has(l.id):
			dist += l.length
		if dist > 260.0:
			break
	if next_turn.is_empty() or _said == int(next_turn.at) or next_turn.dist > maxf(speed / 3.6 * LEAD_TIME, LEAD_MIN):
		return
	_said = next_turn.at
	instruction.emit(_text(next_turn))


## Rotatória aparece como várias faixas com junction do mesmo cruzamento.
func _kind(k: int) -> StringName:
	var l := net.lanes[path[k]]
	var j: Dictionary = net.junctions[l.junction] if l.junction < net.junctions.size() else {}
	if j.get("control", &"none") == &"roundabout":
		return &"roundabout"
	return l.turn


func _text(t: Dictionary) -> String:
	match t.kind:
		&"left":
			return "Na próxima, vire à esquerda."
		&"right":
			return "Na próxima, vire à direita."
		&"uturn":
			return "Faça o retorno no próximo local permitido."
		&"roundabout":
			return "Na rotatória, " + _roundabout_exit(int(t.at)) + "."
	return "Siga em frente."


func _roundabout_exit(k: int) -> String:
	var from := net.lanes[path[k - 1]]
	var e := k
	while e < path.size() and net.lanes[path[e]].junction == net.lanes[path[k]].junction:
		e += 1
	if e >= path.size():
		return "siga as placas"
	var a := from.dir(from.length)
	var angle := rad_to_deg(a.signed_angle_to(net.lanes[path[e]].dir(0.0), Vector3.UP))
	if absf(angle) < 45.0:
		return "siga em frente"
	if absf(angle) > 140.0:
		return "dê a volta e retorne"
	return "saia à esquerda" if angle > 0.0 else "saia à direita"


## Pontos do trajeto à frente, para o GPS do minimapa e a seta no mundo.
func points_ahead(s: float, meters := 160.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	var left := meters
	var cur := s
	for k in range(index, path.size()):
		var l := net.lanes[path[k]]
		while cur < l.length and left > 0.0:
			out.append(l.point(cur))
			cur += 6.0
			left -= 6.0
		if left <= 0.0:
			break
		cur = 0.0
	return out
