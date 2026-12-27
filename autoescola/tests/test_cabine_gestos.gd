extends TestBase
## Usa a cabine como uma pessoa: dedo na tela, arrastando cada peça na vista de
## primeira pessoa. Nada aqui chama a função que "conclui" o item.

var a: Variant
var cab: Variant
var v: Variant

func _open(vehicle: String, cat: String) -> void:
	a = load("res://tests/auto_run.gd").new()
	await a.open(self, {"kind": "exame", "cat": cat, "map": "cidade", "vehicle": vehicle, "route": cat + ":0", "traffic": 0.0, "peds": 0.0, "climate": "dia", "seed": 11})
	a.dialogs.clear()
	a.session.mode.answer("inicio", "pronto")
	cab = a.session.cabin
	v = a.session.vehicle
	await _frames(5)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _where(id: String) -> Vector2:
	return a.session.camera.cam.unproject_position(v.global_transform * cab.point(id))


## Foca a peça, põe o dedo nela e arrasta `by` px. Devolve false se o dedo não a achou.
func _swipe(id: String, by: Vector2, steps := 20) -> bool:
	cab.focus(id)
	await _frames(45)
	var p := _where(id)
	if not cab.touch_began(p, 0) or cab._touch[0].id != id:
		printerr("   dedo em %s achou '%s'" % [id, cab._touch.get(0, {}).get("id", "")])
		cab.touch_ended(p, 0)
		return false
	print("   px=%.2f at=%s size=%s pull=%s" % [cab._px(), str(p), str(root.get_visible_rect().size), str(cab.belt.pull if cab.belt else 0)])
	for i in steps:
		p += by / steps
		cab.touch_moved(p, 0)
		await process_frame
	cab.touch_ended(p, 0)
	await _frames(2)
	return true


func _tap(id: String) -> bool:
	cab.focus(id)
	await _frames(45)
	var p := _where(id)
	var ok: bool = cab.touch_began(p, 0) and cab._touch[0].id == id
	cab.touch_ended(p, 0)
	await _frames(2)
	return ok


func _prepare_by_hand(what: String) -> void:
	var before: Array = cab.items().filter(func(i: Dictionary) -> bool: return i.done).map(func(i: Dictionary) -> String: return i.id)
	print("   já certo ao entrar: ", before)
	if v.is_moto():
		check(await _swipe("capacete", Vector2(0, -300)) and v.helmet, what + ": capacete vestido arrastando")
		check(await _swipe("viseira", Vector2(0, 260)) and v.visor_closed, what + ": viseira fechada arrastando")
		if v.stand_down:
			check(await _tap("cavalete") and not v.stand_down, what + ": cavalete recolhido")
	else:
		check(not v.seat_adjusted and not v.mirrors_adjusted and not v.belt, what + ": o carro do exame vem desajustado")
		cab.focus("banco")
		for i in 600:
			if cab.state.seat_ok():
				break
			var h: String = cab.hint()
			cab.act("frente" if h.begins_with("Longe") else "tras" if h.begins_with("Perto") else "encosto_sobe", 1.0 / 60.0)
		check(v.seat_adjusted, what + ": banco no lugar seguindo a dica (%s)" % cab.hint())
	for f: String in cab.state.face_ids():
		var id := "espelho_" + f
		for k in 60:
			if cab.is_done(id):
				break
			var h: String = cab._hint_for(id)
			var by := Vector2(-30, 0) if "direita" in h else Vector2(30, 0) if "esquerda" in h else Vector2(0, 30) if "Abaixe" in h else Vector2(0, -30)
			if not await _swipe(id, by, 3):
				break
		check(cab.is_done(id), what + ": " + id + " ajustado com o dedo")
	if not v.is_moto():
		check(await _swipe("cinto", Vector2(260, 260)) and v.belt, what + ": cinto puxado até o fecho")
	cab.unfocus()
	check(cab.items().all(func(i: Dictionary) -> bool: return i.done), what + ": lista completa")


func t_carro_manual() -> bool:
	await _open("hatch_manual", "B")
	await _prepare_by_hand("hatch")
	check(await _tap("cinto") and not v.belt, "tocar no fecho solta o cinto")
	await _swipe("cinto", Vector2(260, 260))
	a.session.driver.controls_locked = false
	check(await _tap("chave") and cab.key_pos > 0.5 and not v.engine_on, "primeiro toque da chave liga só o painel")
	v.input.clutch = 1.0
	check(await _tap("chave") and v.engine_on, "segundo toque dá a partida")
	check(await _swipe("freio_mao", Vector2(0, 260)) and v.handbrake < 0.05, "freio de mão solto arrastando para baixo")
	check(await _swipe("freio_mao", Vector2(0, -260)) and v.handbrake > 0.95, "freio de mão puxado arrastando para cima")
	check(await _swipe("setas", Vector2(0, 90)) and v.blinker == -1, "alavanca para baixo: seta à esquerda")
	var light: int = v.headlight
	check(await _tap("setas") and v.headlight == light + 1, "toque na alavanca: farol")
	check(await _tap("limpador") and v.wiper == 1, "limpador")
	check(await _tap("alerta") and v.hazard, "pisca-alerta")
	check(await _swipe("vidro", Vector2(0, 230)) and cab.state.window > 0.9, "vidro aberto")
	await a.close()
	return true


func t_cambio_com_o_dedo() -> bool:
	await _open("hatch_manual", "B")
	a.session.driver.set_physics_process(false)
	cab.auto()
	v.input.clutch = 1.0
	v.start_engine()
	await _frames(10)
	cab.focus("cambio")
	await _frames(45)
	for want: int in [1, 2, 3, 4, 5, -1]:
		v.input.clutch = 1.0
		var p := _where("cambio")
		cab.touch_began(p, 0)
		var goal: Vector2 = cab.gate.seat_of(want)
		# Volta ao meio, anda para o lado, entra na canaleta.
		for leg: Vector2 in [Vector2(cab.gate.pos.x, 0), Vector2(goal.x, 0), goal * Vector2(1, 1.1)]:
			for i in 12:
				p += ((leg - cab.gate.pos) * 85.0).limit_length(14.0)
				cab.touch_moved(p, 0)
				await physics_frame
		cab.touch_ended(p, 0)
		await _frames(20)
		check(v.gear == want, "marcha %d engatada pela alavanca (está em %d)" % [want, v.gear])
	await a.close()
	return true


func t_moto() -> bool:
	await _open("moto_street", "A")
	await _prepare_by_hand("moto")
	await a.close()
	return true


func t_caminhao_e_automatico() -> bool:
	for x: Array in [["caminhao_toco", "C"], ["sedan_auto", "B"]]:
		await _open(x[0], x[1])
		await _prepare_by_hand(x[0])
		await a.close()
	return true


## Em movimento, banco e cinto não abrem; espelho e setas sim.
func t_andando() -> bool:
	await _open("hatch_manual", "B")
	v.speed_kmh = 30.0
	check(not cab.can_use("banco") and not cab.can_use("cinto") and cab.can_use("setas"), "dirigindo, só comandos de dirigir")
	await a.close()
	return true
