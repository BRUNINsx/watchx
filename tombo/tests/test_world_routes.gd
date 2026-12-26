extends TestBase
## Percursos de verdade: um ator e carros reais percorrem os lugares das fases.

const LAYER_WORLD := 3      # cenário e objetos

var map: Node3D
var zones: Array[String] = []


func _load() -> void:
	if map:
		map.free()
	zones.clear()
	map = (load("res://src/world/maps/vila_tombo.tscn") as PackedScene).instantiate()
	root.add_child(map)
	for z: Node in get_nodes_in_group("zones"):
		z.connect("entered", func(id: StringName, _b: Node3D) -> void:
			if String(id) not in zones:
				zones.append(String(id)))
	await sim(0.1)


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
	return map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, LAYER_WORLD))


## Corre em linha reta até o ponto, pulando beiradas e subindo paredes, como o
## jogador faria. Devolve false se empacar.
func _run_to(a: Variant, x: float, z: float, limit := 9.0) -> bool:
	var goal := Vector3(x, 0, z)
	var slow := 0
	for i in int(limit * 60):
		var at: Vector3 = a.global_position
		var to := Vector3(goal.x - at.x, 0, goal.z - at.z)
		if to.length() < 0.7 and a.is_on_floor() and a.mode == 0:
			a.intent.move = Vector3.ZERO
			return true
		var dir := to.normalized()
		a.intent.move = dir
		a.intent.sprint = true
		if a.mode == 0 and a.is_on_floor():
			var ahead: Vector3 = at + dir * 0.45
			var edge := _ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN * 1.0).is_empty()
			var wall := not _ray(at + Vector3.UP * 0.55, at + Vector3.UP * 0.55 + dir * 1.15).is_empty()
			# Ombro enganchado numa quina que o raio do centro não vê: pula, como uma pessoa.
			slow = slow + 1 if a.locomotion.speed() < 0.6 else 0
			if edge or wall or slow > 20:
				slow = 0
				a.intent.jump_held = true
				a.intent.press_jump()
		await physics_frame
	a.intent.move = Vector3.ZERO
	return false


func t_rooftop_route() -> bool:
	await _load()
	var a: Variant = await _actor(_spot("telhados"))
	var path := [[-5, 48.5], [5.5, 48.5], [11, 48.5], [22, 48.5], [34, 48.5], [48.2, 48.5], [59.5, 50], [58.5, 55], [58.5, 66],
		[54, 70.5], [42.5, 70.5], [29, 70.5], [14.5, 70.5], [-8.5, 70.5]]
	for p: Array in path:
		var ok := await _run_to(a, p[0], p[1])
		check(ok, "telhados: chega a %s (está em %s, modo %d)" % [p, (a.global_position as Vector3).snappedf(0.1), a.mode])
		if not ok:
			break
	for id: String in ["telhados_1", "telhados_2", "telhados_3", "telhados_4", "telhados_5", "telhados_6", "telhados_fim"]:
		check(id in zones, "passou por " + id)
	return true


func t_ladder_to_roof() -> bool:
	await _load()
	var done := 0
	var ladders := get_nodes_in_group("ladders").filter(func(l: Node) -> bool: return map.is_ancestor_of(l))
	for l: Node3D in ladders:
		var n: Vector3 = l.call("normal")
		var foot: Vector3 = (l.call("bottom") as Vector3) + n * 0.6
		var a: Variant = await _actor(Transform3D(Basis.looking_at(-n), foot + Vector3.UP * 0.05))
		a.parkour.start_ladder(l)
		var top: Vector3 = l.call("top")
		for i in 60 * 14:
			a.intent.move = -n
			await physics_frame
			if a.mode == 0 and a.is_on_floor() and a.global_position.y > top.y - 0.3:
				done += 1
				break
		if a.global_position.y < top.y - 0.3:
			printerr("  escada em %s parou em %s modo %d" % [foot.snappedf(0.1), (a.global_position as Vector3).snappedf(0.1), a.mode])
		a.free()
	check(done == ladders.size(), "%d de %d escadas levam ao topo" % [done, ladders.size()])
	return true


func t_staircase_down() -> bool:
	await _load()
	var a: Variant = await _actor(_spot("escadaria_topo"))
	a.intent.sprint = true
	for i in 60 * 14:
		a.intent.move = Vector3(0, 0, 1)
		await physics_frame
		if "escadaria_fim" in zones:
			break
	check("escadaria_fim" in zones, "desce a escadaria até a zona (z %.1f, modo %d)" % [a.global_position.z, a.mode])
	return true


func t_mega_ramp_jump() -> bool:
	await _load()
	for id: String in ["compacto"]:
		var v: Variant = await _car(id, _spot("mega_rampa"))
		v.throttle = 1.0
		var from := Vector3.ZERO
		var flight := 0.0
		var top := 0.0
		for i in 60 * 14:
			await physics_frame
			top = maxf(top, v.linear_velocity.length() * 3.6)
			if v.global_position.x > -78.5 and from == Vector3.ZERO:
				from = v.global_position
			if from != Vector3.ZERO and flight == 0.0 and i > 60 and v.dynamics.on_ground > 0 and v.global_position.x > -74.0:
				flight = v.global_position.x - from.x
			if v.global_position.x > -20.0:
				break
		check(flight >= 25.0, "%s salta %.1f m (%.0f km/h)" % [id, flight, top])
		check("salto_pouso" in zones, "chega à zona de pouso (x %.1f)" % v.global_position.x)
	return true


func t_street_runs() -> bool:
	await _load()
	var v: Variant = await _car("compacto", _spot("ladeira_topo"))
	var home := {}
	for p: Node3D in get_nodes_in_group("pilha_ladeira"):
		home[p] = p.global_position
	v.throttle = 1.0
	for i in 60 * 16:
		await physics_frame
		v.steer = clampf((v.global_position.x + 80.0) * -0.2, -0.4, 0.4) * -1.0
		if v.global_position.z > 46.0:
			break
	await sim(1.5)
	var moved := 0
	for p: Node3D in home:
		moved += int(p.get("is_broken") or p.global_position.distance_to(home[p]) > 0.5)
	check(moved >= 6, "ladeira: o carro espalha %d caixas (z %.1f)" % [moved, v.global_position.z])
	v.free()
	v = await _car("compacto", _spot("boliche"))
	v.throttle = 1.0
	await sim(9.0)
	var down := 0
	for p: Node in get_nodes_in_group("alvo_boliche"):
		down += int(p.call("is_toppled"))
	check(down >= 4, "boliche: %d pinos no chão (x %.1f)" % [down, v.global_position.x])
	v.free()
	v = await _car("compacto", _spot("demolicao"))
	v.throttle = 1.0
	await sim(7.0)
	var broke := 0
	for p: Node in get_nodes_in_group("alvo_demolicao"):
		broke += int(p.get("is_broken"))
	check(broke >= 3, "demolição: %d alvos quebrados em 7 s (x %.1f)" % [broke, v.global_position.x])
	return true
