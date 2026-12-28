extends TestBase
## A cabine sem tela de toque: tudo aqui é tecla ou botão do controle, do banco à
## partida, em cada veículo do jogo.

var s: Variant
var cab: Variant
var v: Variant


func _open(vehicle: String) -> void:
	var game := root.get_node("Game")
	game.session = null
	game.start_session({"kind": "livre", "cat": "B", "vehicle": vehicle, "map": "pista", "climate": "dia", "traffic": 0.0, "peds": 0.0, "hud": true, "seed": 5})
	for i in 1500:
		await process_frame
		if not game._busy and game.session and game.session.running:
			break
	_take()


func _take() -> void:
	s = root.get_node("Game").session
	cab = s.cabin
	v = s.vehicle


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	await _frames(2)


func _press(code: Key) -> void:
	await _key(code, true)
	await _key(code, false)


func _pad(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)
	await _frames(2)


func _focus() -> String:
	var c := root.gui_get_focus_owner()
	return (c as Button).text if c is Button else ""


## Anda com a seta para a direita até o botão e segura Enter por `time`.
func _use(label: String, time := 0.0) -> bool:
	for i in 16:
		if _focus().begins_with(label):
			await _key(KEY_ENTER, true)
			var left := time
			while left > 0.0:
				await process_frame
				left -= 1.0 / 60.0
			await _key(KEY_ENTER, false)
			return true
		await _press(KEY_RIGHT)
	printerr("   sem botão '%s' em %s" % [label, cab.focused])
	return false


func _go(id: String) -> bool:
	for i in 24:
		if cab.focused == id:
			return true
		await _use("Próxima peça")
	return false


## Segue a dica da peça, como a pessoa faria.
func _adjust(id: String) -> void:
	await _go(id)
	for i in 60:
		if cab.is_done(id):
			return
		var h: String = cab.hint()
		var way := "Para a frente" if h.begins_with("Longe") else "Para trás" if h.begins_with("Perto") else "Encosto reto" if "deitado" in h \
			else "Para a esquerda" if "à direita" in h else "Para a direita" if "à esquerda" in h else "Para baixo" if "Abaixe" in h else "Para cima"
		await _use(way, 0.12)


func _prepare(what: String) -> void:
	await _press(KEY_TAB)
	check(cab.by_keys and cab.focused != "", what + ": Tab abre a cabine em " + cab.focused)
	var before := [v.headlight, v.blinker, v.gear, v.wiper, v.handbrake]
	for i: Dictionary in cab.items():
		match String(i.id):
			"cinto":
				await _go("cinto")
				await _use("Puxar", 0.3)
				check(not v.belt, what + ": cinto largado no meio recolhe")
				await _use("Puxar", 1.2)
			"capacete":
				await _go("capacete")
				await _use("Levar", 1.3)
			"viseira":
				await _go("viseira")
				await _use("Baixar", 1.3)
			"cavalete":
				await _go("cavalete")
				if v.stand_down:
					await _use("Recolher")
			"porta":
				if v.door_open:
					await _go("porta")
					await _use("Fechar" if v.kind == &"bus" else "Puxar", 1.0)
			_:
				await _adjust(i.id)
	var missing: Array = cab.items().filter(func(i: Dictionary) -> bool: return not i.done).map(func(i: Dictionary) -> String: return i.id)
	check(missing.is_empty(), "%s: preparado só com teclas. Falta: %s" % [what, missing])
	check(before == [v.headlight, v.blinker, v.gear, v.wiper, v.handbrake], what + ": andar pelos botões não mexe em farol, seta nem marcha")


func _commands(what: String) -> void:
	await _go("setas")
	await _use("Seta à esquerda")
	var left: bool = v.blinker == -1
	await _use("Seta à esquerda")
	await _use("Seta à direita")
	check(left and v.blinker == 1, what + ": setas")
	var light: int = v.headlight
	await _use("Farol")
	check(v.headlight == (light + 1) % 3, what + ": farol")
	await _go("buzina")
	for i in 16:
		if _focus() == "Buzinar":
			break
		await _press(KEY_RIGHT)
	await _key(KEY_ENTER, true)
	await sim(0.3)
	var loud: bool = v.horn
	await _key(KEY_ENTER, false)
	await sim(0.1)
	check(loud and not v.horn, what + ": buzina toca enquanto aperta")
	if not v.is_moto():
		await _go("limpador")
		await _use("Limpador")
		await _go("alerta")
		await _use("Ligar")
		check(v.wiper == 1 and v.hazard, what + ": limpador e pisca-alerta")
		await _use("Desligar")
		await _go("vidro")
		await _use("Abrir", 1.6)
		await _go("quebra_sol")
		await _use("Baixar", 1.4)
		check(cab.state.window > 0.9 and cab.state.visor > 0.9, what + ": vidro e quebra-sol")
		await _go("porta")
		await _use("Abrir")
		var opened: bool = v.door_open
		await _use("Fechar" if v.kind == &"bus" else "Puxar", 1.0)
		check(opened and not v.door_open, what + ": porta abre e fecha")
	await _start(what)


## Embreagem (Shift) ou freio (S) no pé enquanto a mão liga e engata.
func _start(what: String) -> void:
	var foot := KEY_SHIFT if v.has_clutch() else KEY_S
	await _go("chave" if "chave" in cab.ids() else "partida")
	await _key(foot, true)
	await sim(0.6)
	if "chave" in cab.ids():
		await _use("Girar", 2.0)
	else:
		await _use("Apertar")
	check(v.engine_on, what + ": motor ligado")
	if "cambio" in cab.ids() and CabinHas.lever(v):
		await _go("cambio")
		await sim(1.0)
		if v.has_selector():
			await _use("D")
			check(v.selector == &"D", what + ": alavanca em D")
		elif v.gear_count() > 7:
			await _use("Marcha acima")
			await sim(0.5)
			check(v.gear == 1, what + ": primeira engatada")
			await _use("Ré")
			await sim(0.5)
			check(v.gear == -1, what + ": ré engatada")
		else:
			await _use("1ª")
			await sim(0.5)
			var one: bool = v.gear == 1
			await _use("Ré")
			await sim(0.5)
			check(one and v.gear == -1, what + ": primeira e ré engatadas")
	if "freio_mao" in cab.ids():
		await _go("freio_mao")
		await _use("Soltar", 1.0)
		var free: bool = v.handbrake < 0.05
		await _use("Puxar", 1.0)
		check(free and v.handbrake > 0.95, what + ": freio de mão")
	await _key(foot, false)


class CabinHas:
	static func lever(x: Variant) -> bool:
		return x.has_selector() or x.shifts_by_hand()


func _all(kind_ok: Callable) -> bool:
	var list: Array = root.get_node("Catalog").all("vehicles").filter(kind_ok)
	for d: Dictionary in list:
		await _open(d.id)
		await _prepare(d.id)
		await _commands(d.id)
		await _press(KEY_ESCAPE)
		check(not cab.by_keys and cab.focused == "" and not paused, d.id + ": Esc fecha a cabine sem pausar")
	return true


func t_carros() -> bool:
	return await _all(func(d: Dictionary) -> bool: return d.kind == "car")


func t_motos() -> bool:
	return await _all(func(d: Dictionary) -> bool: return d.kind == "moto")


func t_pesados() -> bool:
	return await _all(func(d: Dictionary) -> bool: return d.kind in ["truck", "bus", "articulated"])


## O mesmo caminho com o controle, saindo da câmera externa.
func t_controle() -> bool:
	await _open("hatch_manual")
	s.camera.set_view(&"third")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _pad(JOY_BUTTON_RIGHT_SHOULDER, false)
	check(cab.by_keys and s.camera.view == &"first", "RB abre a cabine e leva a câmera para dentro")
	for i in 40:
		if cab.focused == "cinto":
			break
		if not _focus().begins_with("Próxima"):
			await _pad(JOY_BUTTON_DPAD_RIGHT, true)
			await _pad(JOY_BUTTON_DPAD_RIGHT, false)
			continue
		await _pad(JOY_BUTTON_A, true)
		await _pad(JOY_BUTTON_A, false)
	check(v.blinker == 0 and v.gear == 0, "direcional e A não ligam seta nem trocam marcha (%d, %d)" % [v.blinker, v.gear])
	for i in 12:
		if _focus().begins_with("Puxar"):
			break
		await _pad(JOY_BUTTON_DPAD_RIGHT, true)
		await _pad(JOY_BUTTON_DPAD_RIGHT, false)
	await _pad(JOY_BUTTON_A, true)
	await sim(1.3)
	await _pad(JOY_BUTTON_A, false)
	check(v.belt, "cinto preso segurando A")
	await _pad(JOY_BUTTON_B, true)
	await _pad(JOY_BUTTON_B, false)
	check(not cab.by_keys and s.camera.view == &"third", "B fecha e devolve a câmera de fora")
	v.handbrake = 0.0
	v.linear_velocity = -v.global_basis.z * 6.0
	await sim(0.2)
	await _press(KEY_TAB)
	check(not cab.by_keys, "andando, a cabine não abre pelas teclas")
	return true
