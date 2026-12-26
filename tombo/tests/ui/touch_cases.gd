extends UiCases
## Controles de toque: dedos simulados por InputEventScreenTouch, do jeito que o
## Android entrega, contra o HUD de verdade numa partida.

var hud: Hud
var game_node: Gameplay


func _start() -> void:
	Settings.set_value("controls/layout", {})
	if game_node == null or not is_instance_valid(game_node):
		await Game.start_free("vila_tombo", "compacto")
		game_node = Game.gameplay
		hud = game_node.hud as Hud
	for i in 3:
		await tree.process_frame


func _at(id: String) -> Vector2:
	return (hud.pads.controls[id] as Control).get_global_rect().get_center()


func t_two_fingers_hold_and_release() -> bool:
	await _start()
	check(hud.pads.group == "actor", "começa com os controles a pé")
	var stick: TouchStick = hud.pads.controls.stick
	var base := Vector2(180, 560)
	await touch(0, base, true)
	await drag(0, base, base + Vector2(0, -100))
	check(Input.is_action_pressed("move_forward"), "joystick para cima anda")
	check(Controls.move_vector().y < -0.8, "força perto do máximo na borda do anel")
	await touch(1, _at("jump"), true)
	check(Input.is_action_pressed("jump") and Input.is_action_pressed("move_forward"), "segundo dedo pula sem soltar o joystick")
	await touch(1, _at("jump"), false)
	check(not Input.is_action_pressed("jump") and Input.is_action_pressed("move_forward"), "soltar o pulo mantém o andar")
	Settings.set_value("controls/sprint_toggle", false)
	await drag(0, base, base + Vector2(0, -165))
	check(stick.sprint_lock and Input.is_action_pressed("sprint"), "passar do anel trava a corrida")
	await drag(0, base, base + Vector2(0, -60))
	check(Input.is_action_pressed("sprint"), "corrida continua travada dentro do anel")
	await drag(0, base, base + Vector2(0, -4))
	check(not Input.is_action_pressed("sprint"), "voltar ao centro destrava")
	await touch(0, base, false)
	check(not Input.is_action_pressed("move_forward"), "soltar o dedo para")
	Settings.set_value("controls/sprint_toggle", true)
	return true


## Pedido do dono do jogo: correr liga e desliga com um toque, sem segurar.
func t_sprint_is_a_toggle() -> bool:
	await _start()
	var button: TouchButton = hud.pads.controls.sprint
	var a: Actor = game_node.player
	Controls.sprinting = false
	var base := Vector2(180, 560)
	await touch(0, base, true)
	await drag(0, base, base + Vector2(0, -165))
	await _physics(20)
	check(not Controls.sprinting, "esticar o analógico não liga a corrida")
	await touch(1, _at("sprint"), true)
	await _physics(2)
	await touch(1, _at("sprint"), false)
	await _physics(30)
	check(Controls.sprinting and a.intent.sprint and button.lit, "um toque liga, sem segurar, e o botão acende")
	await touch(0, base, false)
	await _physics(20)
	check(Controls.sprinting, "parar de andar não desliga")
	await touch(1, _at("crouch"), true)
	await _physics(2)
	await touch(1, _at("crouch"), false)
	await _physics(5)
	check(not Controls.sprinting and a.locomotion.stance == Locomotion.Stance.CROUCH, "agachar desliga")
	await touch(1, _at("sprint"), true)
	await _physics(2)
	await touch(1, _at("sprint"), false)
	await _physics(2)
	await touch(1, _at("sprint"), true)
	await _physics(2)
	await touch(1, _at("sprint"), false)
	await _physics(2)
	check(not Controls.sprinting and not button.lit, "segundo toque desliga")
	return true


func _physics(n: int) -> void:
	for i in n:
		await tree.physics_frame


func t_small_push_walks_slow() -> bool:
	await _start()
	var base := Vector2(180, 560)
	await touch(0, base, true)
	await drag(0, base, base + Vector2(40, 0))
	var v := Controls.move_vector()
	check(v.x > 0.1 and v.x < 0.6, "empurrão curto anda devagar (%.2f)" % v.x)
	await touch(0, base, false)
	return true


func t_look_with_other_finger() -> bool:
	await _start()
	Controls.consume_look()
	await touch(0, Vector2(180, 560), true)
	var got := Vector2.ZERO
	var e := InputEventScreenTouch.new()
	e.index = 1
	e.position = Vector2(760, 330)
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	var d := InputEventScreenDrag.new()
	d.index = 1
	d.position = Vector2(820, 330)
	d.relative = Vector2(60, 0)
	d.screen_relative = Vector2(60, 0)
	Input.parse_input_event(d)
	Input.flush_buffered_events()
	got = Controls.consume_look()
	check(got.x > 0.1, "arrastar fora dos botões gira a câmera (%.2f rad)" % got.x)
	await touch(1, Vector2(820, 330), false)
	await touch(0, Vector2(180, 560), false)
	return true


func t_every_button_presses_its_action() -> bool:
	await _start()
	for group: String in ["actor", "car", "fly"]:
		hud.pads.use(group)
		if group == "actor":
			hud.pads.set_prompt("Entrar")
		await tree.process_frame
		for id: String in TouchLayout.names(group):
			var c: Control = hud.pads.controls[id]
			if not c.visible or not c is TouchButton:
				continue
			var action: String = (c as TouchButton).action
			check(InputMap.has_action(action), "%s aponta para ação que existe" % id)
			var at := _at(id)
			# emote_wheel abre a roda e esconde os controles: testado à parte.
			if action == "emote_wheel":
				continue
			await touch(3, at, true)
			var pressed := Input.is_action_pressed(action)
			await touch(3, at, false)
			check(pressed and not Input.is_action_pressed(action), "%s aperta e solta %s" % [id, action])
	hud.pads.set_prompt("")
	hud.pads.use("actor")
	return true


func t_switch_target_releases_all() -> bool:
	await _start()
	Game.gameplay.set_control_target(Game.gameplay.vehicle)
	await tree.process_frame
	check(hud.pads.group == "car", "no veículo aparecem os pedais")
	await touch(0, _at("accel"), true)
	await touch(1, _at("steer_left"), true)
	check(Input.is_action_pressed("veh_accel") and Input.is_action_pressed("move_left"), "acelera e vira com dois dedos")
	Game.gameplay.set_control_target(Game.gameplay.player)
	await tree.process_frame
	check(not Input.is_action_pressed("veh_accel") and not Input.is_action_pressed("move_left"), "trocar de alvo solta tudo")
	await touch(0, _at("jump"), false)
	await touch(1, _at("jump"), false)
	return true


func t_pause_and_cancel_release() -> bool:
	await _start()
	await touch(0, _at("jump"), true)
	check(Input.is_action_pressed("jump"), "pulo apertado")
	Game.set_paused(true)
	await tree.process_frame
	check(not Input.is_action_pressed("jump"), "pausar solta")
	await touch(0, _at("jump"), false)
	Game.set_paused(false)
	await tree.process_frame
	await touch(0, _at("crouch"), true)
	await touch(0, _at("crouch"), false, true)
	check(not Input.is_action_pressed("crouch"), "toque cancelado pelo sistema solta")
	return true


func t_prompt_shows_interact() -> bool:
	await _start()
	Game.gameplay.player.teleport(Transform3D(Basis(), Vector3(0, 0.1, 60)))
	hud.pads.set_down(false)
	var b: Control = hud.pads.controls.interact
	Events.interact_prompt.emit("")
	check(not b.visible, "sem texto, sem botão")
	Events.interact_prompt.emit("Entrar")
	check(b.is_visible_in_tree(), "com texto, o botão aparece")
	Events.interact_prompt.emit("")
	return true


func t_steer_modes() -> bool:
	await _start()
	hud.pads.use("car")
	Settings.set_value("controls/steer_mode", "stick")
	await tree.process_frame
	check(hud.pads.controls.steer_stick.visible and not hud.pads.controls.steer_left.visible, "modo analógico troca os botões")
	var base := Vector2(180, 580)
	await touch(0, base, true)
	await drag(0, base, base + Vector2(70, 40))
	check(Controls.steer() > 0.3 and not Input.is_action_pressed("move_back"), "volante analógico só vira (%.2f)" % Controls.steer())
	await touch(0, base, false)
	Settings.set_value("controls/steer_mode", "tilt")
	await tree.process_frame
	check(not hud.pads.controls.steer_stick.visible and not hud.pads.controls.steer_left.visible, "inclinação não ocupa a tela")
	Settings.set_value("controls/steer_mode", "buttons")
	hud.pads.use("actor")
	return true


func t_gamepad_hides_pads() -> bool:
	await _start()
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_DPAD_LEFT
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await tree.process_frame
	check(Controls.using_gamepad and not hud.pads.visible, "controle físico esconde os botões")
	await touch(0, Vector2(700, 300), true)
	await touch(0, Vector2(700, 300), false)
	check(hud.pads.visible, "tocar na tela traz de volta")
	return true


func t_layout_editor_persists() -> bool:
	await _start()
	var before := TouchLayout.rect("jump", hud.pads.size).get_center()
	var editor := LayoutEditor.open(hud.pause_menu)
	hud.pause_menu.visible = true
	await tree.process_frame
	await tree.process_frame
	var from := before + hud.pads.global_position
	await touch(0, from, true)
	check(editor.selected == "jump", "tocar escolhe o botão")
	await drag(0, from, from + Vector2(-400, -40))
	await touch(0, from + Vector2(-400, -40), false)
	editor._size.value = 1.4
	editor._alpha.value = 0.5
	editor.close()
	hud.pause_menu.visible = false
	await tree.process_frame
	await tree.process_frame
	var after := TouchLayout.rect("jump", hud.pads.size)
	check(after.get_center().distance_to(before + Vector2(-400, -40)) < 3.0, "arrastar move o botão")
	near(after.size.x, 132.0 * 1.4, 1.0, "aumentar muda o tamanho")
	near((hud.pads.controls.jump as Control).modulate.a, 0.75 * 0.5, 0.01, "transparência do botão")
	var saved := Save.read_json("settings.json")
	var t: Dictionary = (saved.get("controls/layout", {}) as Dictionary).get("jump", {})
	check(is_equal_approx(float(t.get("dx", 0)), -400.0) and is_equal_approx(float(t.get("s", 0)), 1.4), "gravado em arquivo")
	# O botão responde no lugar novo.
	await touch(0, _at("jump"), true)
	check(Input.is_action_pressed("jump"), "aperta no lugar novo")
	await touch(0, _at("jump"), false)
	Settings.set_value("controls/layout", {})
	await tree.process_frame
	check(TouchLayout.rect("jump", hud.pads.size).get_center().distance_to(before) < 1.0, "restaurar volta ao padrão")
	return true


func t_layout_fits_every_screen() -> bool:
	await _start()
	for area: Vector2 in [Vector2(1280, 720), Vector2(1600, 720), Vector2(1680, 720)]:
		for group: String in ["actor", "car", "fly"]:
			var rects: Dictionary = {}
			for id: String in TouchLayout.names(group):
				if id == "steer_stick":
					continue
				rects[id] = TouchLayout.rect(id, area)
			var bad := ""
			for a: String in rects:
				if not Rect2(Vector2.ZERO, area).encloses(rects[a]) or minf(rects[a].size.x, rects[a].size.y) < 64.0:
					bad += " fora/pequeno:" + a
				for b: String in rects:
					# Botões redondos: compara os círculos, não as caixas.
					if a < b and _overlap(a, rects[a], b, rects[b]):
						bad += " %s+%s" % [a, b]
			check(bad.is_empty(), "%s cabe em %dx%d sem sobrepor%s" % [group, area.x, area.y, bad])
	return true


func _overlap(a: String, ra: Rect2, b: String, rb: Rect2) -> bool:
	var round_a: bool = TouchLayout.DEFS[a][7] in ["round", "danger", "stick"]
	var round_b: bool = TouchLayout.DEFS[b][7] in ["round", "danger", "stick"]
	if round_a and round_b:
		return ra.get_center().distance_to(rb.get_center()) < (ra.size.x + rb.size.x) * 0.5
	return ra.intersects(rb)
