extends "res://tests/world_rig.gd"
## Sertão: lugares das fases, limites e percursos feitos de verdade.


func t_places() -> bool:
	await _load("sertao")
	for kind: String in ["player", "ferro"]:
		_check_foot(kind)
	for kind: String in ["vehicle", "racha_sertao", "canion", "posto"]:
		_check_car(kind)
	_check_zones(["racha_1", "racha_2", "racha_3", "racha_4", "racha_5", "racha_fim", "canion_pouso",
		"ferro_1", "ferro_2", "ferro_3", "ferro_4", "ferro_fim"])
	check(get_nodes_in_group("alvo_barris").size() >= 4, "barris na chegada do cânion")
	check(get_nodes_in_group("alvo_posto").size() >= 12, "bombas e botijões do posto")
	check(get_nodes_in_group("alvo_ferro").size() >= 10, "alvos do ferro-velho")
	_check_closed(Vector2(185, 135), -18.0)
	await _check_rest()
	return true


func t_ladders() -> bool:
	await _load("sertao")
	await _check_ladders()
	return true


func t_canyon_jump() -> bool:
	for id: String in ["compacto", "picape", "esportivo"]:
		await _load("sertao")
		var v: Variant = await _car(id, _spot("canion"))
		v.throttle = 1.0
		var top := 0.0
		for i in 60 * 12:
			await physics_frame
			top = maxf(top, v.linear_velocity.length() * 3.6)
			if "canion_pouso" in zones or v.global_position.y < -4.0:
				break
		check("canion_pouso" in zones, "%s salta o cânion a %.0f km/h (parou em %s)" % [id, top, (v.global_position as Vector3).snappedf(0.1)])
	return true


func t_race() -> bool:
	await _load("sertao")
	var v: Variant = await _car("compacto", _spot("racha_sertao"))
	var frames := Engine.get_physics_frames()
	var ok := await _drive(v, [[-148, 59], [-130, 68], [-111, 72], [-91, 70], [-71, 66], [-51, 68], [-33, 75], [-14, 82], [4, 90], [23, 97], [42, 103],
		[62, 104], [82, 101], [102, 97], [121, 91], [139, 83], [152, 69], [158, 49], [160, 30], [156, 10], [154, -10], [151, -30], [144, -48], [134, -66],
		[118, -75], [104, -62], [103, -38], [98, -15], [84, -2.5], [66, -2], [20, -2], [-60, -2], [-140, -2]], 90.0)
	check(ok, "racha completo em %.0f s de jogo" % ((Engine.get_physics_frames() - frames) / 60.0))
	for id: String in ["racha_1", "racha_2", "racha_3", "racha_4", "racha_5", "racha_fim"]:
		check(id in zones, "passou por " + id)
	return true


func t_scrapyard_route() -> bool:
	await _load("sertao")
	var a: Variant = await _actor(_spot("ferro"))
	for p: Array in [[-107.8, -52], [-112, -52], [-121.5, -52], [-133, -53], [-133, -66], [-142, -66], [-150, -66]]:
		var ok := await _run_to(a, p[0], p[1])
		check(ok, "ferro-velho: chega a %s (está em %s, modo %d)" % [p, (a.global_position as Vector3).snappedf(0.1), a.mode])
		if not ok:
			break
	for id: String in ["ferro_1", "ferro_2", "ferro_3", "ferro_4", "ferro_fim"]:
		check(id in zones, "passou por " + id)
	return true


func t_station_blows_up() -> bool:
	await _load("sertao")
	var v: Variant = await _car("picape", _spot("posto"))
	await _drive(v, [[-110, 3], [-90, 3], [-79, 11], [-60, 17.5]], 20.0, 20.0)
	await sim(2.0)
	var gone := get_nodes_in_group("alvo_posto").filter(func(p: Node) -> bool: return p.get("is_broken")).size()
	check(gone >= 2, "posto: %d alvos explodem com uma batida" % gone)
	return true


func t_bottom_has_way_out() -> bool:
	await _load("sertao")
	var v: Variant = await _car("compacto", Transform3D(Basis(Vector3.UP, PI), Vector3(60, -12.6, -40)))
	var ok := await _drive(v, [[66, 20], [64, 50], [54, 80], [48, 100]], 40.0, 14.0)
	check(ok, "quem cai no cânion sai dirigindo pelo leito (y %.1f)" % v.global_position.y)
	return true
