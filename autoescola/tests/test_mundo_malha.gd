extends TestBase
## Malha de cada mapa: ids, continuidade, vizinhas, retenções, travessias,
## percursos e lugares obrigatórios.

const SPOTS := {"pista": ["start", "start_moto", "start_pesado", "recepcao"],
	"cidade": ["start", "exame_1", "exame_2", "exame_3", "exame_pesado", "exame_moto"], "serra": ["start"]}
const VAGAS := ["baliza_carro", "perp_carro", "perp_re", "obliqua_carro", "garagem", "baliza_pesado", "doca", "vaga_moto"]
const CURSOS := ["slalom", "curvas", "oito", "prancha", "corredor", "desvio", "frenagem", "slalom_carro", "ladeira", "re_reta", "estreita", "curva_pesado"]
## Tamanho mínimo da vaga final: veículo + 50% (comprimento x largura).
const VAGA_FINAL := {"B": [6.0, 2.6], "C": [15.0, 3.75], "D": [18.0, 3.75], "E": [25.5, 3.75]}


func _maps() -> Array:
	return ["pista", "cidade", "serra"].filter(func(m: String) -> bool: return FileAccess.file_exists("res://data/maps/%s.json" % m))


func t_faixas() -> bool:
	for m: String in _maps():
		var net := RoadNet.load_map(m)
		var gap := 0.0
		var turn := 1.0
		var dead := 0
		var bad := 0
		var step := 0.0
		for l in net.lanes:
			dead += int(l.next.is_empty())
			for n in l.next:
				gap = maxf(gap, l.pts[-1].distance_to(net.lanes[n].pts[0]))
				turn = minf(turn, l.dir(l.length).dot(net.lanes[n].dir(0.0)))
			for i in range(1, l.pts.size()):
				step = maxf(step, l.pts[i].distance_to(l.pts[i - 1]))
			for o: int in [l.left, l.right]:
				if o < 0:
					continue
				var other := net.lanes[o]
				var pr := other.project(l.point(l.length * 0.5))
				var want := (l.width + other.width) * 0.5
				if absf(absf(pr.y) - want) > 0.15 or other.dir(pr.x).dot(l.dir(l.length * 0.5)) < 0.99 or (pr.y > 0.0) != (o == l.left):
					bad += 1
			if l.opposite >= 0:
				var other := net.lanes[l.opposite]
				if other.dir(other.project(l.point(l.length * 0.5)).x).dot(l.dir(l.length * 0.5)) > -0.99 or other.opposite != l.id or (other.overtake != l.overtake and m != "serra"):
					bad += 1
		check(gap <= 0.3, "%s: faixas emendam (vão máximo %.2f m)" % [m, gap])
		check(turn > 0.95, "%s: sem quina entre faixas (%.3f)" % [m, turn])
		check(dead == 0, "%s: toda faixa tem saída" % m)
		check(bad == 0, "%s: vizinhas paralelas e do lado certo (%d erradas)" % [m, bad])
		check(step <= 6.3, "%s: passo entre pontos %.1f m" % [m, step])
	return true


func t_retencoes_e_travessias() -> bool:
	for m: String in _maps():
		var net := RoadNet.load_map(m)
		var bad := 0
		for s in net.stops:
			var l := net.lanes[s.lane]
			if l.junction >= 0 or s.s < 0.0 or s.s > l.length:
				bad += 1
			if s.control == &"light" and net.light(s.group) == &"off":
				bad += 1
		check(bad == 0, "%s: retenções antes do cruzamento (%d erradas)" % [m, bad])
		bad = 0
		for c in net.crosswalks:
			if (c.lanes as Array).is_empty():
				bad += 1
			for ls: Array in c.lanes:
				var p := net.lanes[int(ls[0])].point(ls[1])
				var q := Geometry3D.get_closest_point_to_segment(p, c.a, c.b)
				if Vector2(p.x - q.x, p.z - q.z).length() > 0.4:
					bad += 1
		check(bad == 0, "%s: travessias em cima das faixas (%d erradas)" % [m, bad])
		bad = 0
		for w in net.walk_edges:
			if w.kind == &"cross" and (w.crosswalk < 0 or w.crosswalk >= net.crosswalks.size()):
				bad += 1
		check(bad == 0 and not net.walk_edges.is_empty(), "%s: calçadas ligadas" % m)
		bad = 0
		for l in net.lights:
			for h: Dictionary in l.heads:
				bad += int(net.light(StringName(h.group)) == &"off")
			bad += int((l.heads as Array).is_empty())
		check(bad == 0, "%s: todo foco tem grupo" % m)
	return true


func t_placas() -> bool:
	for m: String in _maps():
		var net := RoadNet.load_map(m)
		var bad := 0
		for s in net.stops:
			if s.control not in [&"stop", &"yield"]:
				continue
			var code := "R-1" if s.control == &"stop" else "R-2"
			var p := net.lanes[s.lane].point(s.s)
			bad += int(not net.signs.any(func(g: Dictionary) -> bool: return g.code == code and p.distance_to(g.pos) < 9.0))
		check(bad == 0, "%s: placa em toda retenção de Pare e Dê a preferência (%d sem)" % [m, bad])
		bad = 0
		for g in net.signs:
			if g.code == "R-19" and int(g.value) != int(net.lanes[int(g.lane)].limit):
				bad += 1
			if int(g.lane) >= 0 and g.code in ["R-1", "R-2", "R-19", "A-18"]:
				var d := net.lanes[int(g.lane)].dir(float(g.s))
				if d.dot(Vector3(-sin(g.yaw), 0, -cos(g.yaw))) > -0.9:
					bad += 1
		check(bad == 0, "%s: velocidade da placa é a da faixa e a face olha para quem chega (%d erradas)" % [m, bad])
	return true


func t_lugares() -> bool:
	for m: String in _maps():
		var net := RoadNet.load_map(m)
		for s: String in SPOTS[m]:
			check(net.spots.has(s), "%s: ponto %s" % [m, s])
	var pista := RoadNet.load_map("pista")
	for v: String in VAGAS:
		check(not pista.parking_by_id(v).is_empty() and pista.parking_by_id(v).free, "pista: vaga " + v)
	for c: String in CURSOS:
		check(pista.courses.has(c) and not pista.courses[c].gates.is_empty(), "pista: exercício " + c)
	near(pista.courses.frenagem.start.origin.distance_to(pista.courses.frenagem.stop.pos), 67.0, 0.6, "pista: 60 m até a caixa de frenagem")
	check(pista.zone_at(Vector3(-60, 0, 0), &"yard") != {}, "pista: pátio marcado")
	check(pista.zone_at(Vector3(78, 0, 24), &"yard") == {}, "pista: circuito fora do pátio")
	return true


func t_percursos() -> bool:
	var want := {"B": 3, "A": 2, "ACC": 1, "C": 2, "D": 2, "E": 1}
	var net := RoadNet.load_map("cidade")
	for cat: String in want:
		var n := net.routes.filter(func(r: Dictionary) -> bool: return cat in r.cats).size()
		check(n >= want[cat], "cidade: %d percursos de %s" % [n, cat])
	var pista := RoadNet.load_map("pista")
	_check_route(pista, pista.routes[0], true)
	for r in net.routes:
		_check_route(net, r, false)
	var d1: Dictionary = net.routes.filter(func(r: Dictionary) -> bool: return "D" in r.cats)[0]
	var bus := false
	for id in net.path_via(d1.via):
		var l := net.lanes[id]
		var p := l.point(l.length * 0.5)
		if l.right < 0 and net.zone_at(p, &"bus_stop") != {}:
			bus = true
	check(bus, "cidade: 1º percurso de D passa por ponto de ônibus")
	return true


func _check_route(net: RoadNet, r: Dictionary, circuit: bool) -> void:
	var ids := net.path_via(r.via)
	check(not ids.is_empty(), "%s: caminho válido" % r.id)
	var stops := 0
	var cross := {}
	var left := 0
	var right := 0
	var light := false
	var ring := false
	for id in ids:
		var l := net.lanes[id]
		for s: Dictionary in net.stops_of(id):
			stops += int(s.control == &"stop")
			light = light or s.control == &"light"
		for c: Array in net.crosswalks_of(id):
			cross[c[1]] = true
		if l.junction >= 0:
			left += int(l.turn == &"left")
			right += int(l.turn == &"right")
			ring = ring or net.junctions[l.junction].control == &"roundabout"
	check(stops >= 1 and cross.size() >= 1 and left >= 1 and right >= 1, "%s: Pare %d, travessias %d, esq %d, dir %d" % [r.id, stops, cross.size(), left, right])
	check(net.spots.has(r.start), "%s: partida" % r.id)
	if circuit:
		check(light and ring, "circuito passa por semáforo e rotatória")
		return
	check(float(r.km) >= 1.0 and float(r.km) <= 2.0, "%s: %.2f km" % [r.id, r.km])
	var v := net.parking_by_id(r.park)
	check(not v.is_empty() and v.free, "%s: vaga final livre" % r.id)
	for cat: String in r.cats:
		var t: Array = VAGA_FINAL.get(cat, [3.2, 1.3])
		check(v.len >= t[0] and v.width >= t[1], "%s: vaga serve para %s (%.1f x %.1f)" % [r.id, cat, v.len, v.width])
