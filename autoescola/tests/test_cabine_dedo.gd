extends "res://tests/test_cabine_gestos.gd"
## Cada gesto do dedo em cada veículo do jogo: a peça tem de estar ao alcance do
## toque na vista de dentro e responder.


func _cases() -> Array:
	return ["t_carros_no_dedo", "t_motos_no_dedo", "t_pesados_no_dedo"].filter(func(n: String) -> bool: return has_method(n))


func _open_free(vehicle: String) -> void:
	root.get_node("Settings").set_value("game/keep_cabin", false)   # Cada veículo começa desajustado.
	a = load("res://tests/auto_run.gd").new()
	await a.open(self, {"kind": "livre", "cat": "B", "map": "pista", "vehicle": vehicle, "traffic": 0.0, "peds": 0.0, "climate": "dia", "seed": 7})
	cab = a.session.cabin
	v = a.session.vehicle
	a.session.driver.controls_locked = false
	a.session.camera.set_view(&"first")
	await _frames(5)


func _run_all(kinds: Array) -> bool:
	for d: Dictionary in root.get_node("Catalog").all("vehicles"):
		if d.kind not in kinds:
			continue
		await _open_free(d.id)
		await _prepare_by_hand(d.id)
		await _commands(d.id)
		await a.close()
	return true


func _commands(what: String) -> void:
	a.session.driver.set_physics_process(false)      # Os pés ficam por conta do teste.
	check(await _swipe("setas", Vector2(0, 90)) and v.blinker == -1, what + ": seta com o dedo")
	var light: int = v.headlight
	check(await _tap("setas") and v.headlight == (light + 1) % 3, what + ": farol com o dedo")
	cab.focus("buzina")
	await _frames(45)
	cab.touch_began(_where("buzina"), 0)
	check(v.horn, what + ": buzina com o dedo")
	cab.touch_ended(_where("buzina"), 0)
	v.input.clutch = 1.0
	v.input.brake = 1.0
	if "chave" in cab.ids() and not v.is_moto():
		check(await _swipe("chave", Vector2(200, 0)) and v.engine_on, what + ": chave gira até a partida")
	elif v.is_moto():
		check(await _tap("chave") and await _tap("partida") and v.engine_on, what + ": chave e botão de partida")
	else:
		check(await _tap("partida") and v.engine_on, what + ": botão de partida")
	if v.is_moto():
		check(await _tap("cavalete") and v.stand_down, what + ": cavalete com o dedo")
		return
	check(await _tap("limpador") and v.wiper == 1, what + ": limpador com o dedo")
	check(await _tap("alerta") and v.hazard, what + ": pisca-alerta com o dedo")
	check(await _swipe("vidro", Vector2(0, 230)) and cab.state.window > 0.9, what + ": vidro com o dedo")
	check(await _swipe("quebra_sol", Vector2(0, 150)) and cab.state.visor > 0.9, what + ": quebra-sol com o dedo")
	check(await _swipe("freio_mao", Vector2(0, 260)) and v.handbrake < 0.05, what + ": freio de mão com o dedo")
	if v.has_selector():
		check(await _swipe("cambio", Vector2(0, 90)) and v.selector != &"P", what + ": alavanca sai de P (%s)" % v.selector)
	else:
		await _gear(1, what)
		await _gear(-1, what)
	if v.kind != &"bus":
		check(await _tap("porta") and v.door_open, what + ": porta abre com o dedo")
		check(await _swipe("porta", Vector2(200, 0)) and not v.door_open, what + ": porta fecha com o dedo")


func _gear(want: int, what: String) -> void:
	cab.focus("cambio")
	await _frames(45)
	var p := _where("cambio")
	if not cab.touch_began(p, 0) or cab._touch[0].id != "cambio":
		check(false, what + ": alavanca ao alcance do dedo")
		return
	var goal: Vector2 = cab.gate.seat_of(want)
	for leg: Vector2 in [Vector2(cab.gate.pos.x, 0), Vector2(goal.x, 0), goal * Vector2(1, 1.1)]:
		for i in 12:
			p += ((leg - cab.gate.pos) * 85.0 * cab._px()).limit_length(14.0 * cab._px())
			cab.touch_moved(p, 0)
			await physics_frame
	cab.touch_ended(p, 0)
	await _frames(20)
	check(v.gear == want, "%s: marcha %d pela alavanca (está em %d)" % [what, want, v.gear])


func t_carros_no_dedo() -> bool:
	return await _run_all(["car"])


func t_motos_no_dedo() -> bool:
	return await _run_all(["moto"])


func t_pesados_no_dedo() -> bool:
	return await _run_all(["truck", "bus", "articulated"])
