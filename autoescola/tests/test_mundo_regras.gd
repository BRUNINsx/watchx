extends SceneTree
## Regras de rua do mapa: vaga longe de travessia (CTB, art. 181), retenção recuada onde o
## pesado vira e radar com a placa de velocidade antes.
var ok := 0
var bad := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		ok += 1
	else:
		bad += 1
		printerr("FAIL ", msg)


func _initialize() -> void:
	for id: String in ["pista", "cidade", "serra"]:
		if FileAccess.file_exists("res://data/maps/%s.json" % id):
			var net := RoadNet.load_map(id)
			_vagas(id, net)
			_retencoes(id, net)
			_radares(id, net)
	print("Results: %d passed, %d failed" % [ok, bad])
	quit(1 if bad else 0)


func _vagas(id: String, net: RoadNet) -> void:
	var perto := []
	for v: Dictionary in net.parking:
		var inv := Transform3D(Basis(Vector3.UP, v.yaw), Vector3(v.pos[0], 0, v.pos[2])).affine_inverse()
		for c in net.crosswalks:
			var a := inv * Vector3(c.a.x, 0, c.a.z)
			var b := inv * Vector3(c.b.x, 0, c.b.z)
			var d := INF
			for i in 61:
				var p := a.lerp(b, i / 60.0)
				d = minf(d, Vector2(maxf(absf(p.x) - v.width * 0.5, 0), maxf(absf(p.z) - v.len * 0.5, 0)).length())
			if d - c.width * 0.5 < 5.0:
				perto.append("%s a %.1f m" % [v.id, d - c.width * 0.5])
	check(perto.is_empty(), "%s: vagas a menos de 5 m de travessia: %s" % [id, perto.slice(0, 8)])


## Quem espera no sentido oposto da rua de destino fica depois do fim da curva.
func _retencoes(id: String, net: RoadNet) -> void:
	var curtas := []
	for r: Dictionary in net.routes:
		if "B" in r.cats:
			continue
		for l_id: int in net.path_via(PackedInt32Array(r.via)):
			var l := net.lanes[l_id]
			if l.junction < 0 or l.turn == &"straight" or net.junctions[l.junction].control == &"roundabout":
				continue
			var sai := net.lanes[l.next[0]]
			var dir := sai.dir(0.0)
			var s := l.length
			while s > 0.0 and l.dir(s).dot(dir) > 0.996:
				s -= 0.25
			var fim := l.point(s)
			for st in net.stops:
				var o := net.lanes[st.lane]
				if st.junction != l.junction or o.kind != &"drive" or o.dir(o.length).dot(dir) > -0.9:
					continue
				var w := o.point(st.s) - fim
				if absf(w.dot(dir.cross(Vector3.UP))) < 9.0 and w.dot(dir) > 0.0 and w.dot(dir) < 5.5:
					curtas.append("%s: faixa %d a %.1f m do fim da curva %d" % [r.id, o.id, w.dot(dir), l_id])
	check(curtas.is_empty(), "%s: retenção perto da conversão dos pesados: %s" % [id, curtas.slice(0, 6)])


## Res. CONTRAN 798/2020. Anexo IV: intervalo entre a R-19 e o medidor, [até 79 km/h, 80 ou mais].
const URBANA := [[100.0, 300.0], [400.0, 500.0]]
const RURAL := [[300.0, 1000.0], [1000.0, 2000.0]]
const JUNTO := 10.0


func _radares(id: String, net: RoadNet) -> void:
	if id != "pista":
		check(not net.cameras.is_empty(), "%s: tem radar" % id)
	for c in net.cameras:
		var l := net.lanes[c.lane]
		var p := l.point(c.s)
		var nome := "%s: radar de %d em (%.0f, %.0f)" % [id, c.limit, p.x, p.z]
		check(is_equal_approx(l.limit, c.limit), nome + " tem o limite da faixa")
		var par: Array = (RURAL if id == "serra" else URBANA)[1 if c.limit >= 80 else 0]
		var duplo := _tem_vizinha(net, l)
		# [metros até o medidor, está à direita, faixa]
		var placas: Array = []
		var junto := {}
		for s in net.signs:
			if s.code != "R-19" or s.lane < 0 or float(s.value) != c.limit:
				continue
			var q := Vector3(s.pos[0], s.pos[1], s.pos[2])
			var ls := net.lanes[s.lane]
			if ls.dir(s.s).dot(-Basis(Vector3.UP, s.yaw).z) > -0.7:
				continue                                   # não olha para quem chega
			var direita := (q - ls.point(s.s)).dot(ls.dir(s.s).cross(Vector3.UP)) > 0.0
			if q.distance_to(p) < JUNTO + 8.0 and absf((q - p).dot(l.dir(c.s))) < JUNTO and ls.road == l.road:
				junto[direita] = true
			var d := _ate(net, s.lane, s.s, c.lane, c.s)
			if ls.road == l.road and d < 2500.0:
				placas.append([d, direita, s.lane])
		check(_lados(junto, duplo), nome + " sem R-19 junto do medidor (art. 10, § 2º) %s" % junto)
		var antes := {}
		var de := -1
		for q: Array in placas:
			if q[0] >= par[0] and q[0] <= par[1]:
				antes[q[1]] = true
				de = q[2]
		check(_lados(antes, duplo), nome + " sem R-19 entre %d e %d m antes (anexo IV): %s" % [par[0], par[1], placas.map(func(q: Array) -> int: return roundi(q[0]))])
		if de < 0:
			continue
		# Último acesso de outra via entre a placa e o medidor: tem de haver R-19 depois dele.
		var via := net.path(de, c.lane)
		var acesso := -1.0
		for i in via.size():
			var v := net.lanes[via[i]]
			if v.junction >= 0:
				acesso = _ate(net, via[i], v.length, c.lane, c.s)
		if acesso < 0.0:
			continue
		var depois := {}
		for q: Array in placas:
			if q[0] < acesso and q[0] > JUNTO:
				depois[q[1]] = true
		check(_lados(depois, duplo), nome + " sem R-19 depois do acesso a %d m (art. 11, § 2º)" % acesso)


func _tem_vizinha(net: RoadNet, l: RoadLane) -> bool:
	for v: int in [l.left, l.right]:
		if v >= 0 and net.lanes[v].kind == &"drive":
			return true
	return false


## Com 2 ou mais faixas no sentido, a placa vai dos dois lados da pista (art. 11, § 1º).
func _lados(tem: Dictionary, duplo: bool) -> bool:
	return tem.has(true) and (not duplo or tem.has(false))


## Metros rodando da placa até o laço do radar (INF se a placa está depois).
func _ate(net: RoadNet, de: int, s0: float, ate: int, s1: float) -> float:
	if de == ate:
		return s1 - s0 if s1 > s0 else INF
	var via := net.path(de, ate)
	if via.is_empty():
		return INF
	var d := s1 - s0
	for i in via.size() - 1:
		var l := net.lanes[via[i]]
		if l.next.has(via[i + 1]):                     # troca de faixa não anda para a frente
			d += l.length
	return d
