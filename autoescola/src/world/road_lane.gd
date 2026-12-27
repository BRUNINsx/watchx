class_name RoadLane
extends RefCounted
## Uma faixa de rolamento (ou o caminho de uma conversão dentro do cruzamento).
## `s` é a distância em metros desde o começo, no sentido do trânsito.

var id := -1
var road := ""
var pts := PackedVector3Array()
var cum := PackedFloat32Array()     ## Distância acumulada em cada ponto.
var length := 0.0
var width := 3.3
var limit := 40.0                   ## km/h
var kind := &"drive"                ## drive | bus | bike
var left := -1                      ## Faixa vizinha no mesmo sentido.
var right := -1
var opposite := -1                  ## Faixa vizinha no sentido contrário (-1: via de mão única ou canteiro).
var change_left := false            ## Linha seccionada à esquerda: pode mudar de faixa.
var change_right := false
var next := PackedInt32Array()
var prev := PackedInt32Array()
var junction := -1                  ## >= 0: caminho dentro do cruzamento.
var turn := &"straight"             ## straight | left | right | uturn
var one_way := false
var overtake := false               ## Eixo seccionado: pode ultrapassar pela contramão.


func from_dict(d: Dictionary) -> RoadLane:
	id = int(d.id)
	road = String(d.get("road", ""))
	for p: Array in d.pts:
		pts.append(Vector3(p[0], p[1], p[2]))
	width = float(d.get("width", 3.3))
	limit = float(d.get("limit", 40))
	kind = StringName(d.get("kind", "drive"))
	left = int(d.get("left", -1))
	right = int(d.get("right", -1))
	opposite = int(d.get("opposite", -1))
	change_left = bool(d.get("change_left", false))
	change_right = bool(d.get("change_right", false))
	for n: Variant in d.get("next", []):
		next.append(int(n))
	junction = int(d.get("junction", -1))
	turn = StringName(d.get("turn", "straight"))
	one_way = bool(d.get("one_way", false))
	overtake = bool(d.get("overtake", false))
	cum.resize(pts.size())
	for i in range(1, pts.size()):
		cum[i] = cum[i - 1] + pts[i].distance_to(pts[i - 1])
	length = cum[pts.size() - 1] if pts.size() > 0 else 0.0
	return self


func _seg(s: float) -> int:
	return clampi(cum.bsearch(clampf(s, 0.0, length)) - 1, 0, pts.size() - 2)


func point(s: float) -> Vector3:
	var i := _seg(s)
	var l := cum[i + 1] - cum[i]
	return pts[i].lerp(pts[i + 1], clampf((s - cum[i]) / l, 0.0, 1.0) if l > 0.001 else 0.0)


## Direção do trânsito (unitária).
func dir(s: float) -> Vector3:
	var i := _seg(s)
	return (pts[i + 1] - pts[i]).normalized()


## Ponto deslocado `side` metros para a direita do sentido do trânsito.
func offset_point(s: float, side: float) -> Vector3:
	return point(s) + dir(s).cross(Vector3.UP).normalized() * side


## Curvatura aproximada (1/raio) em volta de `s`: serve para escolher a velocidade.
func curvature(s: float, span := 5.0) -> float:
	var a := dir(maxf(s - span, 0.0))
	var b := dir(minf(s + span, length))
	return a.angle_to(b) / (2.0 * span)


## {s, side, d2}: projeção de `p` no eixo da faixa. `side` > 0 = à direita.
func project(p: Vector3) -> Vector3:
	var best := INF
	var out := Vector3(0, 0, INF)
	for i in pts.size() - 1:
		var a := pts[i]
		var ab := pts[i + 1] - a
		var l2 := ab.x * ab.x + ab.z * ab.z
		if l2 < 0.0001:
			continue
		var t := clampf(((p.x - a.x) * ab.x + (p.z - a.z) * ab.z) / l2, 0.0, 1.0)
		var dx := p.x - a.x - ab.x * t
		var dz := p.z - a.z - ab.z * t
		var dy := (p.y - a.y - ab.y * t) * 0.5
		var d2 := dx * dx + dz * dz + dy * dy
		if d2 < best:
			best = d2
			var side := (dz * ab.x - dx * ab.z) / sqrt(l2)
			out = Vector3(lerpf(cum[i], cum[i + 1], t), side, d2)
	return out
