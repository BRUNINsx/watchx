class_name CarPath
extends RefCounted
## Sequência de faixas que o motorista vai seguir. `x` é a distância contínua ao
## longo dela: não zera quando a faixa muda.

var net: RoadNet
var ids := PackedInt32Array()
var starts := PackedFloat32Array()
var end := 0.0
var _hint := 0


func begin(n: RoadNet, lane_id: int) -> void:
	net = n
	ids = PackedInt32Array([lane_id])
	starts = PackedFloat32Array([0.0])
	end = net.lanes[lane_id].length
	_hint = 0


func append(lane_id: int) -> void:
	ids.append(lane_id)
	starts.append(end)
	end += net.lanes[lane_id].length


func prepend(lane_id: int) -> void:
	var l := net.lanes[lane_id].length
	ids.insert(0, lane_id)
	starts.insert(0, starts[0] - l)
	_hint += 1


## Esquece o que ficou para trás de `x`.
func trim(x: float) -> void:
	while ids.size() > 1 and starts[1] < x:
		ids.remove_at(0)
		starts.remove_at(0)
		_hint = maxi(_hint - 1, 0)


func index_at(x: float) -> int:
	var i := clampi(_hint, 0, ids.size() - 1)
	while i < ids.size() - 1 and x >= starts[i + 1]:
		i += 1
	while i > 0 and x < starts[i]:
		i -= 1
	_hint = i
	return i


func lane_at(x: float) -> RoadLane:
	return net.lanes[ids[index_at(x)]]


func point(x: float, side := 0.0) -> Vector3:
	var i := index_at(x)
	var l := net.lanes[ids[i]]
	var s := x - starts[i]
	var p := l.point(s)
	if s < 0.0:                      # começo do mapa: prolonga reto
		p += l.dir(0.0) * s
	if side != 0.0:
		var d := l.dir(s)
		p += Vector3(-d.z, 0, d.x).normalized() * side
	return p


func dir(x: float) -> Vector3:
	var i := index_at(x)
	return net.lanes[ids[i]].dir(x - starts[i])


## Posição na rota de quem está na faixa `lane_id` em `s`; NAN se a rota não passa lá.
func x_of(lane_id: int, s: float, from: float) -> float:
	for i in ids.size():
		if ids[i] == lane_id and starts[i] + net.lanes[lane_id].length > from:
			return starts[i] + s
	return NAN


## (x, lado, distância²) do ponto projetado na rota entre `from` e `to`.
func project(p: Vector3, from: float, to: float) -> Vector3:
	var best := Vector3(0, 0, INF)
	for i in ids.size():
		var l := net.lanes[ids[i]]
		if starts[i] > to or starts[i] + l.length < from:
			continue
		var pr := l.project(p)
		if pr.z < best.z:
			best = Vector3(pr.x + starts[i], pr.y, pr.z)
	return best
