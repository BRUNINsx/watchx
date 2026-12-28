class_name RoadNet
extends RefCounted
## Malha viária: faixas, cruzamentos, semáforos, faixas de pedestre, calçadas,
## vagas, zonas e placas. É a única fonte de verdade para o trânsito, a
## fiscalização, o examinador e o GPS. Vem de data/maps/<id>.json (formato em
## docs/ARQUITETURA.md).

signal light_changed(group: StringName, state: StringName)

const CELL := 20.0
const ZONE_CELL := 48.0

var lanes: Array[RoadLane] = []
## {lane, s, control: stop|yield|light|none, group, junction}
var stops: Array[Dictionary] = []
## {id, center: Vector3, radius, control: light|stop|yield|none|roundabout}
var junctions: Array[Dictionary] = []
## {junction, offset, phases: [{groups, green, yellow, all_red}]}
var lights: Array[Dictionary] = []
## {id, a, b: Vector3 (de calçada a calçada), width, lanes: [[lane, s]], group, school}
var crosswalks: Array[Dictionary] = []
## Calçadas: nós e ligações {a, b, kind: side|cross, crosswalk}.
var walk_nodes := PackedVector3Array()
var walk_edges: Array[Dictionary] = []
var walk_links: Array[PackedInt32Array] = []   ## nó -> índices de walk_edges
## {id, pos, yaw, len, width, kind: parallel|perp|angle, reserved: ""|pcd|idoso, lane, side}
var parking: Array[Dictionary] = []
## {kind: school|hospital|no_horn|yard, rect: Rect2 (x, z), limit}
var zones: Array[Dictionary] = []
## {code, pos, yaw, lane, s}
var signs: Array[Dictionary] = []
## nome -> Transform3D
var spots: Dictionary = {}
## {id, name, cats: [..], start, via: [faixas], park: id da vaga, km}
var routes: Array[Dictionary] = []
## {lane, s, limit}: radares fixos.
var cameras: Array[Dictionary] = []
## id -> {kind, start: Transform3D, gates: [{pos, yaw, width}], cones: [Vector3], stop: {pos, yaw, len, width} ou {}}
var courses: Dictionary = {}

var _light: Dictionary = {}         ## grupo -> &"green" | &"yellow" | &"red" | &"off"
var _grid: Dictionary = {}          ## Vector2i -> PackedInt32Array de faixas
var _zone_grid: Dictionary = {}    ## Vector2i -> Array de zonas que tocam a célula, na ordem do mapa
var _stops_by_lane: Dictionary = {}
var _cross_by_lane: Dictionary = {} ## faixa -> [[s, índice em crosswalks]]
var _parking_by_id: Dictionary = {}


static func load_map(map_id: String) -> RoadNet:
	var path := "res://data/maps/%s.json" % map_id
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is not Dictionary:
		push_error("RoadNet: %s ilegível" % path)
		return null
	return RoadNet.new().from_dict(parsed)


func from_dict(d: Dictionary) -> RoadNet:
	for l: Dictionary in d.get("lanes", []):
		var lane := RoadLane.new().from_dict(l)
		assert(lane.id == lanes.size(), "faixas fora de ordem")
		lanes.append(lane)
	for lane in lanes:
		for n in lane.next:
			lanes[n].prev.append(lane.id)
	for s: Dictionary in d.get("stops", []):
		var e := {"lane": int(s.lane), "s": float(s.s), "control": StringName(s.get("control", "none")),
			"group": StringName(s.get("group", "")), "junction": int(s.get("junction", -1))}
		stops.append(e)
		_stops_by_lane.get_or_add(e.lane, []).append(e)
	for j: Dictionary in d.get("junctions", []):
		junctions.append({"id": int(j.id), "center": v3(j.center), "radius": float(j.get("radius", 10)),
			"control": StringName(j.get("control", "none"))})
	for l: Dictionary in d.get("lights", []):
		lights.append(l)
		for p: Dictionary in l.phases:
			for g: String in p.groups:
				_light[StringName(g)] = &"red"
	for c: Dictionary in d.get("crosswalks", []):
		var e := {"id": crosswalks.size(), "a": v3(c.a), "b": v3(c.b), "width": float(c.get("width", 4)),
			"lanes": c.get("lanes", []), "group": StringName(c.get("group", "")), "school": bool(c.get("school", false))}
		for ls: Array in e.lanes:
			_cross_by_lane.get_or_add(int(ls[0]), []).append([float(ls[1]), e.id])
		crosswalks.append(e)
	var w: Dictionary = d.get("walk", {})
	for n: Array in w.get("nodes", []):
		walk_nodes.append(v3(n))
		walk_links.append(PackedInt32Array())
	for x: Array in w.get("edges", []):
		var i := walk_edges.size()
		walk_edges.append({"a": int(x[0]), "b": int(x[1]), "kind": StringName(x[2]), "crosswalk": int(x[3]) if x.size() > 3 else -1})
		walk_links[int(x[0])].append(i)
		walk_links[int(x[1])].append(i)
	for p: Dictionary in d.get("parking", []):
		var e := p.duplicate()
		e.pos = v3(p.pos)
		parking.append(e)
		_parking_by_id[String(e.id)] = e
	for z: Dictionary in d.get("zones", []):
		var r: Array = z.rect
		zones.append({"kind": StringName(z.kind), "rect": Rect2(r[0], r[1], r[2], r[3]), "limit": float(z.get("limit", 0))})
		_index_zone(zones[-1])
	for s: Dictionary in d.get("signs", []):
		var e := s.duplicate()
		e.pos = v3(s.pos)
		signs.append(e)
	for k: String in d.get("spots", {}):
		spots[k] = _xf(d.spots[k])
	for r: Dictionary in d.get("routes", []):
		routes.append(r)
	for c: Dictionary in d.get("cameras", []):
		cameras.append({"lane": int(c.lane), "s": float(c.s), "limit": float(c.limit)})
	for c: Dictionary in d.get("courses", []):
		courses[String(c.id)] = {"kind": StringName(c.get("kind", c.id)), "start": _xf(c.start),
			"gates": (c.get("gates", []) as Array).map(_with_pos), "cones": (c.get("cones", []) as Array).map(v3),
			"stop": _with_pos(c.stop) if c.get("stop") is Dictionary else {}}
	_build_grid()
	return self


static func _with_pos(d: Dictionary) -> Dictionary:
	var e := d.duplicate()
	e.pos = v3(d.pos)
	return e


static func _xf(d: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(d.get("yaw", 0))), v3(d.pos))


static func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _build_grid() -> void:
	for lane in lanes:
		var seen := {}
		var s := 0.0
		while s <= lane.length:
			var p := lane.point(s)
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					var c := Vector2i(floori(p.x / CELL) + dx, floori(p.z / CELL) + dz)
					if not seen.has(c):
						seen[c] = true
						var list: PackedInt32Array = _grid.get(c, PackedInt32Array())
						list.append(lane.id)
						_grid[c] = list
			s += CELL * 0.5


## São centenas de zonas (guias, pontos, hospitais) e a consulta é a cada quadro.
func _index_zone(z: Dictionary) -> void:
	var r: Rect2 = z.rect
	for x in range(floori(r.position.x / ZONE_CELL), floori(r.end.x / ZONE_CELL) + 1):
		for y in range(floori(r.position.y / ZONE_CELL), floori(r.end.y / ZONE_CELL) + 1):
			(_zone_grid.get_or_add(Vector2i(x, y), []) as Array).append(z)


func _zones_near(pos: Vector3) -> Array:
	return _zone_grid.get(Vector2i(floori(pos.x / ZONE_CELL), floori(pos.z / ZONE_CELL)), [])


# --- Consultas ------------------------------------------------------------------

## Faixa em que `pos` está. `forward` escolhe entre as que se cruzam ou têm mão
## contrária: ganha a mais alinhada. `hint` (faixa anterior) evita pular de uma
## conversão para outra. Devolve {} fora da pista, ou
## {lane: RoadLane, s, side (m à direita do eixo), aligned (-1..1), inside: bool}.
func locate(pos: Vector3, forward: Vector3, hint := -1) -> Dictionary:
	var best := {}
	var best_score := INF
	for id: int in _grid.get(Vector2i(floori(pos.x / CELL), floori(pos.z / CELL)), PackedInt32Array()):
		var lane := lanes[id]
		var pr := lane.project(pos)
		if pr.z > 64.0:
			continue
		var align := lane.dir(pr.x).dot(forward)
		var out := maxf(sqrt(pr.z) - lane.width * 0.5, 0.0)
		var score := out * 4.0 + absf(pr.y) * 0.3 + (1.0 - align) * 1.2
		if id == hint or (hint >= 0 and lanes[hint].next.has(id)):
			score -= 0.8
		if lane.junction >= 0:
			score += 0.3
		if score < best_score:
			best_score = score
			best = {"lane": lane, "s": pr.x, "side": pr.y, "aligned": align, "inside": out < 0.3}
	return best


## Faixa cujo eixo está mais perto, sem olhar o sentido (contramão, por exemplo).
func nearest(pos: Vector3) -> Dictionary:
	var best := {}
	var d := 64.0
	for id: int in _grid.get(Vector2i(floori(pos.x / CELL), floori(pos.z / CELL)), PackedInt32Array()):
		var pr := lanes[id].project(pos)
		if pr.z < d:
			d = pr.z
			best = {"lane": lanes[id], "s": pr.x, "side": pr.y, "inside": sqrt(pr.z) < lanes[id].width * 0.5 + 0.3}
	return best


## Próxima linha de retenção à frente na faixa. {} se não houver.
func stop_ahead(lane_id: int, s: float) -> Dictionary:
	var best := {}
	for e: Dictionary in _stops_by_lane.get(lane_id, []):
		if e.s >= s and (best.is_empty() or e.s < best.s):
			best = e
	return best


func stops_of(lane_id: int) -> Array:
	return _stops_by_lane.get(lane_id, [])


## [[s, índice da faixa de pedestres], ...] que cruzam esta faixa.
func crosswalks_of(lane_id: int) -> Array:
	return _cross_by_lane.get(lane_id, [])


func light(group: StringName) -> StringName:
	return _light.get(group, &"off")


## Só o controlador de semáforos chama.
func set_light(group: StringName, state: StringName) -> void:
	if _light.get(group, &"off") != state:
		_light[group] = state
		light_changed.emit(group, state)


func parking_by_id(id: String) -> Dictionary:
	return _parking_by_id.get(id, {})


func zone_at(pos: Vector3, kind: StringName) -> Dictionary:
	for z: Dictionary in _zones_near(pos):
		if z.kind == kind and (z.rect as Rect2).has_point(Vector2(pos.x, pos.z)):
			return z
	return {}


## Limite em km/h no ponto: o da faixa, ou o da zona se for menor.
func limit_at(lane: RoadLane, pos: Vector3) -> float:
	var out := lane.limit
	for z: Dictionary in _zones_near(pos):
		if z.limit > 0.0 and z.limit < out and (z.rect as Rect2).has_point(Vector2(pos.x, pos.z)):
			out = z.limit
	return out


## Caminho mais curto entre duas faixas, contando mudança de faixa permitida.
## Lista de ids começando em `from`; vazia se não houver caminho.
func path(from: int, to: int) -> PackedInt32Array:
	var dist := {from: 0.0}
	var came := {}
	var open: Array = [[0.0, from]]
	var done := {}
	while not open.is_empty():
		var bi := 0
		for i in range(1, open.size()):
			if open[i][0] < open[bi][0]:
				bi = i
		var cur: int = open[bi][1]
		open.remove_at(bi)
		if done.has(cur):
			continue
		done[cur] = true
		if cur == to:
			break
		var lane := lanes[cur]
		var hops: Array = []
		for n in lane.next:
			hops.append([n, lane.length])
		if lane.change_left and lane.left >= 0:
			hops.append([lane.left, 25.0])
		if lane.change_right and lane.right >= 0:
			hops.append([lane.right, 25.0])
		for h: Array in hops:
			var nd: float = dist[cur] + h[1]
			if nd < dist.get(h[0], INF):
				dist[h[0]] = nd
				came[h[0]] = cur
				open.append([nd, h[0]])
	var out := PackedInt32Array()
	if not done.has(to):
		return out
	var c := to
	while c != from:
		out.append(c)
		c = came[c]
	out.append(from)
	out.reverse()
	return out


## Caminho que passa por todas as faixas de `via`, na ordem.
func path_via(via: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in via.size() - 1:
		var part := path(int(via[i]), int(via[i + 1]))
		if part.is_empty():
			push_error("RoadNet: sem caminho de %s para %s" % [via[i], via[i + 1]])
			return PackedInt32Array()
		if i > 0:
			part.remove_at(0)
		out.append_array(part)
	return out
