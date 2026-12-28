class_name DedosRun
extends RefCounted
## Dedos pelo caminho do aparelho: Input -> janela -> interface, vários ao mesmo
## tempo e com soltura fora da peça. Depois de tudo solto, nada pode ficar pisado.

var t: TestBase
var rng := RandomNumberGenerator.new()
var down := {}                     ## índice -> posição


func setup(test: TestBase) -> DedosRun:
	t = test
	return self


func open(vehicle: String, cat: String, more := {}) -> Hud:
	Student.reset()
	Student.create("Teste", "SP", 20, {})
	var c := {"kind": "livre", "cat": cat, "vehicle": vehicle, "map": "pista", "climate": "dia", "traffic": 0.0, "peds": 0.0, "hud": true, "seed": 3}
	c.merge(more, true)
	Game.start_session(c)
	for i in 1500:
		await t.process_frame
		if Game.mode == Game.Mode.SESSION and Game.session and Game.session.running:
			break
	return Game.session.hud


func press(i: int, at: Vector2) -> void:
	down[i] = at
	_touch(i, at, true)


func lift(i: int, canceled := false) -> void:
	_touch(i, down[i], false, canceled)
	down.erase(i)


func move(i: int, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = _px(to)
	e.relative = _px(to) - _px(down[i])
	down[i] = to
	Input.parse_input_event(e)


## Segurar parado: o Android manda outro "encostou" do mesmo dedo, com long_press.
func long_press(i: int) -> void:
	_touch(i, down[i], true, false, true)


func _touch(i: int, at: Vector2, on: bool, canceled := false, long := false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = _px(at)
	e.pressed = on
	e.canceled = canceled
	e.long_press = long
	Input.parse_input_event(e)


## Da área da interface para pixels da janela.
func _px(at: Vector2) -> Vector2:
	return t.root.get_final_transform() * at


func center(d: TouchDeck, id: StringName) -> Vector2:
	var p: TouchPart = d.parts[id]
	return p.get_global_transform_with_canvas() * (p.size * 0.5)


func stuck(d: TouchDeck) -> String:
	var out := ""
	for a in Controls.PEDALS:
		if Controls.pedal(a) > 0.01:
			out += "%s=%.2f " % [a, Controls.pedal(a)]
	for id: StringName in d.parts:
		if (d.parts[id] as TouchPart).held:
			out += "%s preso " % id
	return out


func fuzz(vehicle: String, cat: String, turns: int) -> void:
	var hud: Hud = await open(vehicle, cat)
	var d := hud.deck
	Game.session.driver.prepare_all()
	await t.process_frame
	for id: StringName in Controls.PEDALS.filter(func(a: StringName) -> bool: return d.parts.has(a)):
		press(0, center(d, id))
		for k in 5:
			await t.physics_frame
		long_press(0)
		await t.process_frame
		t.check(Controls.pedal(id) > 0.3, "%s: %s responde ao dedo (%.2f)" % [vehicle, id, Controls.pedal(id)])
		lift(0)
		for k in 60:
			await t.physics_frame
		t.check(Controls.pedal(id) < 0.01, "%s: %s solta (%.2f)" % [vehicle, id, Controls.pedal(id)])
	await hold(d, 0, &"throttle")
	hud.open_pause()
	await t.process_frame
	lift(0)
	await t.process_frame
	hud._pause.resumed.emit()
	await ticks(20)
	t.check(stuck(d) == "" and not t.paused, "%s: pausar com o pé no acelerador não prende nada (%s)" % [vehicle, stuck(d)])
	var view := t.root.get_visible_rect().size
	rng.seed = 7
	var bad := 0
	for n in turns:
		var log: Array[String] = []
		for k in rng.randi_range(2, 14):
			var i := rng.randi_range(0, 4)
			var id: StringName = [&"throttle", &"brake", &"clutch", &"throttle", &"brake", &"wheel", &"front_brake", &"selector", &"gate"][rng.randi_range(0, 8)]
			var at := center(d, id) if d.parts.has(id) and rng.randf() < 0.75 else Vector2(rng.randf() * view.x, view.y * rng.randf_range(0.35, 0.99))
			if not down.has(i):
				press(i, at)
				log.append("+%d %s %s" % [i, id, at.round()])
			elif rng.randf() < 0.25:
				long_press(i)
				log.append("=%d" % i)
			elif rng.randf() < 0.5:
				move(i, down[i] + Vector2(rng.randf_range(-160, 160), rng.randf_range(-160, 160)))
				log.append("~%d" % i)
			else:
				lift(i, rng.randf() < 0.15)
				log.append("-%d" % i)
			if rng.randf() < 0.6:
				await t.process_frame
		for i: int in down.keys():
			lift(i)
		for k in 60:
			await t.physics_frame
		await t.process_frame
		var s := stuck(d)
		if s != "":
			bad += 1
			if bad <= 4:
				print("   PRESO %s | %s" % [s, ", ".join(log)])
			d.release_all()
			Controls.release_all()
		if hud._pause:
			hud._pause.resumed.emit()
	t.check(bad == 0, "%s: %d de %d rodadas com pedal preso" % [vehicle, bad, turns])
	await close()


func ticks(n: int) -> void:
	for i in n:
		await t.physics_frame
	await t.process_frame


func at_height(d: TouchDeck, id: StringName, y: float) -> Vector2:
	var p: TouchPart = d.parts[id]
	return p.get_global_transform_with_canvas() * Vector2(p.size.x * 0.5, p.size.y * y)


## Encosta, espera o toque longo do Android e segue segurando.
func hold(d: TouchDeck, i: int, id: StringName, y := 0.2) -> void:
	press(i, at_height(d, id, y))
	await ticks(26)
	long_press(i)
	await ticks(2)


func tap(d: TouchDeck, id: StringName) -> void:
	press(4, center(d, id))
	await ticks(4)
	lift(4)
	await ticks(4)


func select(d: TouchDeck, to: StringName) -> void:
	var g: PartGears = d.parts[&"selector"]
	await tap(d, &"selector")
	press(4, g.get_global_transform_with_canvas() * g.spot(to))
	await ticks(4)
	lift(4)
	await ticks(4)


## O que aconteceu na cidade: acelerador no meio de P, depois freio e D.
func automatic(vehicle: String, cat: String) -> void:
	var hud: Hud = await open(vehicle, cat)
	var d := hud.deck
	var v := Game.session.vehicle
	Game.session.driver.prepare_all()
	v.handbrake = 0.0
	await hold(d, 0, &"brake")
	if not v.engine_on:
		await tap(d, &"engine")
	t.check(v.engine_on, "%s: liga com o freio" % vehicle)
	await hold(d, 1, &"throttle")
	await select(d, &"D")
	t.check(v.selector != &"D", "%s: com o acelerador pisado não engata D (%s)" % [vehicle, v.selector])
	lift(1)
	await ticks(6)
	await select(d, &"D")
	t.check(v.selector == &"D", "%s: só no freio, engata D" % vehicle)
	await ticks(90)
	t.check(v.speed_kmh < 0.8, "%s: em D e no freio fica parado (%.1f km/h)" % [vehicle, v.speed_kmh])
	await hold(d, 1, &"throttle")
	await ticks(90)
	t.check(v.speed_kmh < 0.8, "%s: os dois pedais juntos, o freio vence (%.1f km/h)" % [vehicle, v.speed_kmh])
	lift(1)
	lift(0)
	await ticks(240)
	t.check(v.speed_kmh < 14.0, "%s: sem pedal nenhum, só rasteja (%.1f km/h)" % [vehicle, v.speed_kmh])
	await hold(d, 1, &"throttle", 0.5)
	await ticks(90)
	var fast := v.speed_kmh
	lift(1)
	await ticks(30)
	t.check(v.input.throttle < 0.01 and fast > 5.0, "%s: acelera segurando (%.0f km/h) e solta ao tirar o dedo" % [vehicle, fast])
	await hold(d, 0, &"brake")
	await ticks(240)
	t.check(v.speed_kmh < 0.8, "%s: freia até parar (%.1f km/h)" % [vehicle, v.speed_kmh])
	lift(0)
	await close()


func close() -> void:
	for i: int in down.keys():
		lift(i)
	Game.goto_menu()
	for i in 60:
		await t.process_frame


## Da partida ao fim da primeira aula, só com dedos nos controles da tela. Os
## ajustes da cabine têm teste de gesto próprio (test_cabine_gestos).
func first_lesson(vehicle: String, cat: String, lesson: String) -> void:
	var hud: Hud = await open(vehicle, cat, {"kind": "aula", "lesson": lesson})
	var d := hud.deck
	var s := Game.session
	var v := s.vehicle
	var mode: LessonMode = s.mode
	var ended := [false, {}]
	Events.session_finished.connect(func(r: Dictionary) -> void:
		ended[0] = true
		ended[1] = r, CONNECT_ONE_SHOT)
	var faults: Array[String] = []
	var note := func(r: Dictionary) -> void: faults.append(r.id)
	Events.infraction.connect(note)
	var said := ""
	var at := 0
	for guard in 60:
		await ticks(6)
		if ended[0]:
			break
		at = mode.index + 1
		if hud._box:
			var st: Dictionary = mode.steps[mode.index]
			hud._box.answer(str(st.right) if mode._waiting == "pergunta" else "ok")
			continue
		if mode.index >= mode.steps.size():
			continue
		var now: Dictionary = mode.steps[mode.index]
		match String(now.do):
			"prep":
				s.driver.prepare_all()
				s.cabin.unfocus()
				await ticks(40)
			"engine":
				await _pedals_to_stop(d, v)
				if v.engine_on != bool(now.on):
					await tap(d, &"engine")
				await ticks(30)
			"handbrake":
				if (v.handbrake > 0.5) != bool(now.on):
					await tap(d, &"handbrake")
				await ticks(30)
			"lights":
				await tap(d, &"lights")
				await ticks(30)
			"stop":
				await _pedals_to_stop(d, v)
				await ticks(150)
			"pull":
				said = await _leave(d, s, mode)
			"speed":
				await _pace(d, v, float(now.min), float(now.max), 420, mode)
	Events.infraction.disconnect(note)
	t.check(said.begins_with("Tudo certo"), "%s com %s: seta e olhar pelos botões contam (%s)" % [lesson, vehicle, said])
	t.check(not faults.any(func(id: String) -> bool: return id in ["169_retrovisor", "196"]), "%s com %s: saiu sem falta de olhar ou de seta" % [lesson, vehicle])
	t.check(ended[0] and ended[1].get("result", "") == "concluida", "%s com %s: aula terminada só com o dedo (passo %d, %s, nota %d)" % [lesson, vehicle, at, ended[1].get("result", "sem fim"), ended[1].get("score", -1)])
	await close()


func _pedals_to_stop(d: TouchDeck, v: SimVehicle) -> void:
	if not down.has(0):
		await hold(d, 0, &"brake")
	if v.has_clutch() and not down.has(2):
		await hold(d, 2, &"clutch")
	if down.has(1):
		lift(1)


func _leave(d: TouchDeck, s: Session, mode: LessonMode) -> String:
	var v := s.vehicle
	await _pedals_to_stop(d, v)
	if v.has_selector():
		await select(d, &"D")
	else:
		var g: PartGears = d.parts.get(&"gate")
		if g:
			await tap(d, &"gate")
			press(4, g.get_global_transform_with_canvas() * g.spot(1))
			await ticks(4)
			lift(4)
		else:
			await tap(d, &"gear_up")
	if v.blinker == 0:
		await tap(d, &"blinker_left")
	for side: StringName in [&"look_left", &"look_right"]:
		if v.has_selector():
			await _swipe_look(d, -1.0 if side == &"look_left" else 1.0)
		else:
			await hold(d, 3, side, 0.5)
			lift(3)
		await ticks(20)
	if v.handbrake > 0.5:
		await tap(d, &"handbrake")
	await ticks(3)
	var said: String = mode.hud_state().detail
	await _pace(d, v, 5.0, 12.0, 700, mode)
	return said


## Vira a cabeça arrastando o cenário, parando no meio como quem segura o dedo.
func _swipe_look(d: TouchDeck, way: float) -> void:
	var view := d.get_viewport_rect().size
	press(3, view * Vector2(0.5, 0.3))
	await ticks(26)
	long_press(3)
	for i in 24:
		move(3, down[3] + Vector2(way * (18.0 if way < 0.0 else 26.0), 0))
		await t.physics_frame
	lift(3)


## Aluno de verdade: alivia a embreagem aos poucos e dosa o acelerador com o dedo.
func _pace(d: TouchDeck, v: SimVehicle, low: float, high: float, limit: int, mode: LessonMode) -> void:
	var step := mode.index
	if down.has(0):
		lift(0)
	if not down.has(1):
		press(1, at_height(d, &"throttle", 0.75))
	var y := 0.2
	for i in limit:
		if mode.index != step or mode.ended:
			return
		await t.physics_frame
		if down.has(2):
			y += 0.0035
			if y > 0.94:
				lift(2)
			else:
				move(2, at_height(d, &"clutch", y))
		var want := 0.7 if v.speed_kmh < low else 0.95 if v.speed_kmh > high - 3.0 else 0.82
		move(1, at_height(d, &"throttle", want))
