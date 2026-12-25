extends TestBase
## Mapas: tudo que as fases procuram existe, está apoiado no chão e livre.

const FOOT := ["player", "escadaria_topo", "telhados", "martelos"]
const CAR := ["vehicle", "ladeira_topo", "boliche", "mega_rampa", "demolicao", "avenida", "transito"]
const ZONES := ["escadaria_fim", "telhados_1", "telhados_2", "telhados_3", "telhados_4", "telhados_5", "telhados_6",
	"telhados_fim", "salto_pouso", "martelos_fim"]
const SURFACES := ["asphalt", "concrete", "dirt", "grass", "sand", "wood", "metal", "tile"]

var map: Node3D
var space: PhysicsDirectSpaceState3D


func _load(id: String) -> void:
	if map:
		map.free()
	var def: Dictionary = root.get_node("Catalog").call("get_def", "maps", id)
	var t := Time.get_ticks_msec()
	map = (load(def.scene) as PackedScene).instantiate()
	root.add_child(map)
	t = Time.get_ticks_msec() - t
	check(t < 1500, "%s monta em %d ms" % [id, t])
	await sim(0.1)
	space = map.get_world_3d().direct_space_state


func _markers(kind: String) -> Array:
	return map.call("get_markers", StringName("spawn_" + kind))


func _ground(p: Vector3, up := 0.5, down := 1.2) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * up, p + Vector3.DOWN * down, 1))


func _blocked(shape: Shape3D, xf: Transform3D) -> Array:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = xf
	q.collision_mask = 1 | 2
	var out: Array = []
	for hit: Dictionary in space.intersect_shape(q, 8):
		out.append((hit.collider as Node).name)
	return out


func _check_foot(kind: String) -> void:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	var list := _markers(kind)
	check(not list.is_empty(), "existe spawn_" + kind)
	for m: Marker3D in list:
		var hit := _ground(m.global_position)
		check(not hit.is_empty() and absf(hit.position.y - m.global_position.y) < 0.3, "spawn_%s apoiado" % kind)
		var hits := _blocked(cap, Transform3D(Basis(), m.global_position + Vector3.UP * 0.95))
		check(hits.is_empty(), "spawn_%s livre %s" % [kind, hits])


func _check_car(kind: String) -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(2, 1.5, 4.5)
	var list := _markers(kind)
	check(not list.is_empty(), "existe spawn_" + kind)
	for m: Marker3D in list:
		var hit := _ground(m.global_position)
		check(not hit.is_empty() and absf(hit.position.y - m.global_position.y) < 0.3, "%s apoiado" % m.name)
		var hits := _blocked(box, Transform3D(m.global_basis, m.global_position + Vector3.UP * 0.9))
		check(hits.is_empty(), "%s livre %s" % [m.name, hits])


func t_vila_spawns_and_zones() -> bool:
	await _load("vila_tombo")
	for kind: String in FOOT:
		_check_foot(kind)
	for kind: String in CAR:
		_check_car(kind)
	check(_markers("transito").size() >= 6, "6+ carros no trânsito")
	var found := {}
	for z: Node in get_nodes_in_group("zones"):
		if map.is_ancestor_of(z):
			found[String(z.get("zone_id"))] = z
	for id: String in ZONES:
		check(found.has(id), "zona " + id)
		if found.has(id):
			var z := found[id] as Node3D
			check(not _ground(z.global_position, 0.0, 5.0).is_empty(), "zona %s tem chão" % id)
	return true


func t_vila_targets() -> bool:
	await _load("vila_tombo")
	check(get_nodes_in_group("alvo_boliche").size() == 10, "10 pinos")
	var n := get_nodes_in_group("alvo_demolicao")
	check(n.size() >= 20, "%d alvos de demolição" % n.size())
	var solid: Array = n.filter(func(p: Node) -> bool: return float(p.get("def").health) <= 0.0)
	check(solid.is_empty(), "todo alvo de demolição quebra")
	check(get_nodes_in_group("pilha_ladeira").size() >= 20, "pilha no fim da ladeira")
	await sim(4.0)
	var fallen := 0
	for p: Node in get_nodes_in_group("alvo_boliche"):
		fallen += int(p.call("is_toppled"))
	check(fallen == 0, "pinos ficam de pé sozinhos")
	var moved: Array[String] = []
	for p: Node3D in map.get_node("Props").get("props"):
		var start: Array = p.get("_initial").pos
		var d := p.global_position.distance_to(Vector3(start[0], start[1], start[2]))
		if d > 0.25 or p.get("is_broken"):
			moved.append("%s %.2f m em %s" % [p.name, d, p.global_position.snappedf(0.1)])
	check(moved.is_empty(), "nenhum objeto nasce enterrado ou no ar %s" % [moved.slice(0, 12)])
	return true


func t_vila_surfaces() -> bool:
	await _load("vila_tombo")
	var bad: Array[String] = []
	for b: Node in map.find_children("*", "StaticBody3D", true, false):
		if String(b.get_meta("surface", "")) not in SURFACES:
			bad.append(b.name)
	check(bad.is_empty(), "colisores com superfície conhecida %s" % [bad])
	for spot: Array in [[Vector3(0, 0.2, 32), "asphalt"], [Vector3(60, 0.1, 118), "sand"], [Vector3(100, 0.3, -40), "dirt"],
			[Vector3(30, 0.3, -86), "wood"], [Vector3(12, 0.4, 1), "tile"]]:
		var hit := _ground(spot[0], 1.0, 2.0)
		var s := "nada" if hit.is_empty() else String((hit.collider as Node).get_meta("surface", ""))
		check(s == spot[1], "%s em %s (%s)" % [spot[1], spot[0], s])
	return true


func t_vila_has_no_holes() -> bool:
	await _load("vila_tombo")
	var holes: Array[Vector2] = []
	for x in range(-146, 147, 7):
		for z in range(-146, 157, 7):
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 90, z), Vector3(x, -6, z), 1)).is_empty():
				holes.append(Vector2(x, z))
	check(holes.is_empty(), "chão em todo o mapa %s" % [holes.slice(0, 10)])
	var open: Array[String] = []
	for i in range(-140, 141, 10):
		for d: Array in [[Vector3(i, 60, 0), Vector3(0, 0, 1)], [Vector3(i, 60, 0), Vector3(0, 0, -1)], [Vector3(0, 60, i), Vector3(1, 0, 0)], [Vector3(0, 60, i), Vector3(-1, 0, 0)]]:
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(d[0], d[0] + d[1] * 200.0, 1)).is_empty():
				open.append(str(d))
	check(open.is_empty(), "limites fechados até 60 m %s" % [open.slice(0, 4)])
	return true


func t_vila_stairs_and_ladders() -> bool:
	await _load("vila_tombo")
	var worst := 0.0
	var last := 0.0
	var z := -13.0
	while z > -49.0:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-39.5, 30, z), Vector3(-39.5, -2, z), 1))
		if z < -13.0:
			worst = maxf(worst, absf(hit.position.y - last))
		last = hit.position.y
		z -= 0.1
	check(worst < 0.35, "degraus da escadaria até %.2f m" % worst)
	near(last, 16.0, 0.05, "escadaria chega ao mirante")
	var bad: Array[String] = []
	var ladders := get_nodes_in_group("ladders").filter(func(l: Node) -> bool: return map.is_ancestor_of(l))
	for l: Node3D in ladders:
		var top: Vector3 = l.call("top")
		var n: Vector3 = l.call("normal")
		var over := top - n * 0.55
		var floor_hit := _ground(over, 0.6, 0.6)
		var foot := _ground((l.call("bottom") as Vector3) + n * 0.45, 0.5, 0.8)
		if floor_hit.is_empty() or foot.is_empty():
			bad.append("%s topo=%s pé=%s" % [top.snappedf(0.1), not floor_hit.is_empty(), not foot.is_empty()])
	check(ladders.size() >= 6, "%d escadas de mão" % ladders.size())
	check(bad.is_empty(), "escadas com chão no pé e laje no topo %s" % [bad])
	return true


func t_vila_reset() -> bool:
	await _load("vila_tombo")
	var props: Array = map.get_node("Props").get("props")
	var some: Array = get_nodes_in_group("alvo_demolicao").slice(0, 5)
	for p: Node in some:
		p.call("break_apart", (p as Node3D).global_position, Vector3.UP, 500.0)
	var box: RigidBody3D = get_nodes_in_group("pilha_ladeira")[0]
	var home := box.global_position
	box.call("teleport", Transform3D(Basis(), Vector3(0, 3, 32)))
	await sim(0.5)
	check(some[0].get("is_broken"), "alvo quebrou")
	map.call("reset")
	await sim(0.2)
	var left := props.filter(func(p: Node) -> bool: return p.get("is_broken"))
	check(left.is_empty(), "reset traz tudo de volta")
	check(box.global_position.distance_to(home) < 0.05, "caixa volta ao lugar")
	return true


func t_out_of_bounds_returns() -> bool:
	await _load("vila_tombo")
	var box: RigidBody3D = get_nodes_in_group("pilha_ladeira")[0]
	var home := box.global_position
	box.call("teleport", Transform3D(Basis(), Vector3(0, -30, 400)))
	await sim(0.6)
	check(box.global_position.distance_to(home) < 0.2, "quem sai do mapa volta")
	return true


func t_door() -> bool:
	await _load("vila_tombo")
	var door: Node3D = map.find_children("*", "Door", true, false)[0]
	var leaf: RigidBody3D = door.get("leaf")
	await sim(0.5)
	near(door.call("angle"), 0.0, 0.05, "porta nasce fechada")
	door.call("toggle")
	await sim(1.5)
	check(absf(door.call("angle")) > 1.0, "abre (%.2f rad)" % door.call("angle"))
	door.call("toggle")
	await sim(1.5)
	near(door.call("angle"), 0.0, 0.12, "fecha")
	leaf.call("take_hit", 500.0, leaf.global_position + Vector3.UP, Vector3.FORWARD)
	check(door.get("is_open"), "pancada arromba")
	map.call("reset")
	await sim(0.3)
	near(door.call("angle"), 0.0, 0.05, "reset fecha a porta")
	return true


func t_campo_aberto() -> bool:
	await _load("campo_aberto")
	_check_foot("player")
	_check_car("vehicle")
	return true
