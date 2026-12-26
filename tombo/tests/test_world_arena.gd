extends "res://tests/world_rig.gd"
## Arena: lugares das fases, aro de fogo, loop, parkour e piscina de espuma.


func t_places() -> bool:
	await _load("arena")
	for kind: String in ["player", "parkour"]:
		_check_foot(kind)
	for kind: String in ["vehicle", "arena", "arena_salto", "transito", "loop"]:
		_check_car(kind)
	check(_markers("transito").size() >= 6, "6+ carros parados")
	_check_zones(["aro_1", "arena_pouso", "loop_fim", "loop_topo", "park_1", "park_2", "park_3", "park_4", "park_fim"], 13.0)
	check(get_nodes_in_group("alvo_arena").size() >= 12, "alvos da arena")
	_check_closed(Vector2(92, 62), -3.0, 40.0)
	await _check_rest()
	return true


func t_ladders() -> bool:
	await _load("arena")
	await _check_ladders()
	return true


func t_fire_ring() -> bool:
	for id: String in ["compacto", "picape", "esportivo"]:
		await _load("arena")
		var v: Variant = await _car(id, _spot("arena_salto"))
		v.throttle = 1.0
		var top := 0.0
		var peak := 0.0
		var land := 0.0
		for i in 60 * 10:
			await physics_frame
			top = maxf(top, v.linear_velocity.length() * 3.6)
			peak = maxf(peak, v.global_position.y)
			if land == 0.0 and v.global_position.x > -10.0 and v.dynamics.on_ground > 0:
				land = v.global_position.x
				v.throttle = 0.0
			if "arena_pouso" in zones and land != 0.0:
				break
		check("aro_1" in zones, "%s passa no aro (%.0f km/h, altura %.1f)" % [id, top, peak])
		check("arena_pouso" in zones, "%s chega ao pouso (tocou em x %.1f, está em %s)" % [id, land, (v.global_position as Vector3).snappedf(0.1)])
	return true


func t_loop() -> bool:
	for id: String in ["compacto", "picape", "esportivo"]:
		await _load("arena")
		var v: Variant = await _car(id, _spot("loop"))
		v.throttle = 1.0
		var top := 0.0
		for i in 60 * 14:
			await physics_frame
			top = maxf(top, v.linear_velocity.length() * 3.6)
			if "loop_fim" in zones:
				break
		check("loop_topo" in zones, "%s sobe ao topo do loop (%.0f km/h)" % [id, top])
		check("loop_fim" in zones, "%s completa o loop (em %s)" % [id, (v.global_position as Vector3).snappedf(0.1)])
	return true


func t_parkour_route() -> bool:
	await _load("arena")
	var a: Variant = await _actor(_spot("parkour"))
	for p: Array in [[-46, 33], [-41, 33], [-35, 33], [-25, 33], [-19.6, 32], [-16.2, 34], [-12.8, 32], [-6.8, 32.4], [1.6, 33], [7.6, 33], [13.6, 33], [24, 33]]:
		var ok := await _run_to(a, p[0], p[1])
		check(ok, "parkour: chega a %s (está em %s, modo %d)" % [p, (a.global_position as Vector3).snappedf(0.1), a.mode])
		if not ok:
			break
	check("park_fim" in zones, "percurso inteiro")
	return true


func t_foam_pool_softens() -> bool:
	await _load("arena")
	var a: Variant = await _actor(Transform3D(Basis(), Vector3(52, 9.5, 26)))
	await sim(3.0)
	check(a.focus_point().y < 3.0, "cai na espuma (y %.1f, modo %d)" % [a.focus_point().y, a.mode])
	return true
