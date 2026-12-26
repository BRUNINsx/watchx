class_name WorldRig
extends TestBase
## Ferramentas dos testes de mapa: carrega, confere pontos e percorre de verdade
## com o personagem e os carros do jogo.

const SURFACES := ["asphalt", "concrete", "dirt", "grass", "sand", "wood", "metal", "tile", "snow", "ice", "water"]

var map: Node3D
var space: PhysicsDirectSpaceState3D
var zones: Array[String] = []


func _load(id: String) -> void:
	if map:
		map.free()
	zones.clear()
	var def: Dictionary = root.get_node("Catalog").call("get_def", "maps", id)
	var t := Time.get_ticks_msec()
	map = (load(def.scene) as PackedScene).instantiate()
	root.add_child(map)
	t = Time.get_ticks_msec() - t
	check(t < 1500, "%s monta em %d ms" % [id, t])
	for z: Node in get_nodes_in_group("zones"):
		z.connect("entered", func(zone: StringName, _b: Node3D) -> void:
			if String(zone) not in zones:
				zones.append(String(zone)))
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


## Zonas existem, têm chão embaixo e não estão duplicadas.
func _check_zones(ids: Array, down := 5.0) -> void:
	var found := {}
	for z: Node in get_nodes_in_group("zones"):
		if map.is_ancestor_of(z):
			check(not found.has(String(z.get("zone_id"))), "zona %s única" % z.get("zone_id"))
			found[String(z.get("zone_id"))] = z
	for id: String in ids:
		check(found.has(id), "zona " + id)
		if found.has(id):
			check(not _ground((found[id] as Node3D).global_position, 0.0, down).is_empty(), "zona %s tem chão" % id)


## Chão sob toda a área e paredes invisíveis até 40 m.
func _check_closed(half: Vector2, low: float, eye := 45.0) -> void:
	var holes: Array[Vector2] = []
	for x in range(int(-half.x) + 3, int(half.x) - 2, 7):
		for z in range(int(-half.y) + 3, int(half.y) - 2, 7):
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 90, z), Vector3(x, low, z), 1)).is_empty():
				holes.append(Vector2(x, z))
	check(holes.is_empty(), "chão em todo o mapa %s" % [holes.slice(0, 10)])
	var open: Array[String] = []
	for f in 13:
		var k := lerpf(-0.95, 0.95, f / 12.0)
		for d: Array in [[Vector3(k * half.x, eye, 0), Vector3(0, 0, 1)], [Vector3(k * half.x, eye, 0), Vector3(0, 0, -1)],
				[Vector3(0, eye, k * half.y), Vector3(1, 0, 0)], [Vector3(0, eye, k * half.y), Vector3(-1, 0, 0)]]:
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(d[0], d[0] + d[1] * 400.0, 1)).is_empty():
				open.append(str(d))
	check(open.is_empty(), "limites fechados %s" % [open.slice(0, 4)])
	var bad: Array[String] = []
	for b: Node in map.find_children("*", "StaticBody3D", true, false):
		if String(b.get_meta("surface", "")) not in SURFACES:
			bad.append(b.name)
	check(bad.is_empty(), "superfícies conhecidas %s" % [bad])


## Nada nasce enterrado, no ar ou caindo.
func _check_rest(seconds := 4.0) -> void:
	await sim(seconds)
	var moved: Array[String] = []
	for p: Node3D in map.get_node("Props").get("props"):
		var start: Array = p.get("_initial").pos
		var d := p.global_position.distance_to(Vector3(start[0], start[1], start[2]))
		if d > 0.25 or p.get("is_broken"):
			moved.append("%s %.2f m em %s" % [p.name, d, Vector3(start[0], start[1], start[2])])
	check(moved.is_empty(), "nenhum objeto nasce enterrado ou no ar %s" % [moved.slice(0, 12)])


func _spot(kind: String) -> Transform3D:
	return map.call("get_spawn", StringName(kind))


func _actor(xf: Transform3D) -> Variant:
	var a: Node3D = (load("res://src/character/actor.gd") as GDScript).call("create")
	a.position = xf.origin
	map.add_child(a)
	a.call("teleport", xf)
	await sim(0.2)
	return a


func _car(id: String, xf: Transform3D) -> Variant:
	var v: Variant = (load("res://src/vehicles/vehicle.gd") as GDScript).call("create", id, {})
	map.add_child(v)
	v.teleport(xf)
	await sim(0.5)
	return v


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))


## Corre em linha reta até o ponto, pulando beiradas e subindo paredes, como o
## jogador faria. Devolve false se empacar.
func _run_to(a: Variant, x: float, z: float, limit := 9.0) -> bool:
	var goal := Vector3(x, 0, z)
	for i in int(limit * 60):
		var at: Vector3 = a.global_position
		var to := Vector3(goal.x - at.x, 0, goal.z - at.z)
		if to.length() < 0.7 and a.is_on_floor() and a.mode == 0:
			a.intent.move = Vector3.ZERO
			await sim(0.35)   # para antes da curva, como quem mira o próximo salto
			return true
		var dir := to.normalized()
		a.intent.move = dir
		a.intent.sprint = true
		if a.mode == 0 and a.is_on_floor():
			var ahead: Vector3 = at + dir * 0.45
			var edge := _ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN * 1.0).is_empty()
			var wall := not _ray(at + Vector3.UP * 0.55, at + Vector3.UP * 0.55 + dir * 1.15).is_empty()
			if edge or wall:
				a.intent.jump_held = true
				a.intent.press_jump()
		await physics_frame
	a.intent.move = Vector3.ZERO
	return false


## Sobe todas as escadas de mão do mapa.
func _check_ladders() -> void:
	var done := 0
	var ladders := get_nodes_in_group("ladders").filter(func(l: Node) -> bool: return map.is_ancestor_of(l))
	for l: Node3D in ladders:
		var n: Vector3 = l.call("normal")
		var foot: Vector3 = (l.call("bottom") as Vector3) + n * 0.6
		var a: Variant = await _actor(Transform3D(Basis.looking_at(-n), foot + Vector3.UP * 0.05))
		a.parkour.start_ladder(l)
		var top: Vector3 = l.call("top")
		for i in 60 * 18:
			a.intent.move = -n
			await physics_frame
			if a.mode == 0 and a.is_on_floor() and a.global_position.y > top.y - 0.3:
				done += 1
				break
		if a.global_position.y < top.y - 0.3:
			printerr("  escada em %s parou em %s modo %d" % [foot.snappedf(0.1), (a.global_position as Vector3).snappedf(0.1), a.mode])
		a.free()
	check(done == ladders.size(), "%d de %d escadas levam ao topo" % [done, ladders.size()])


## Piloto automático: segue os pontos [x, z] com o volante, freando nas curvas.
func _drive(v: Variant, path: Array, limit: float, cruise := 22.0) -> bool:
	var i := 0
	var stuck := 0
	for f in int(limit * 60):
		await physics_frame
		var at: Vector3 = v.global_position
		var goal := Vector3(path[i][0], at.y, path[i][1])
		if at.distance_to(goal) < 7.0:
			i += 1
			if i == path.size():
				v.throttle = 0.0
				return true
			continue
		var local: Vector3 = v.global_basis.inverse() * (goal - at)
		var ang := atan2(local.x, -local.z)
		v.steer = clampf(ang * 1.6, -1.0, 1.0)
		var speed: float = v.linear_velocity.length()
		var want := cruise * clampf(1.15 - absf(ang) * 1.3, 0.35, 1.0)
		v.throttle = 1.0 if speed < want else 0.0
		v.brake = clampf((speed - want - 2.0) * 0.12, 0.0, 0.6)
		stuck = stuck + 1 if speed < 0.6 else 0
		if stuck > 240:
			break
	printerr("  carro parou em %s indo a %s" % [(v.global_position as Vector3).snappedf(0.1), path[mini(i, path.size() - 1)]])
	return false
