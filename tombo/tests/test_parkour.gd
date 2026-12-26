extends TestBase
## Parkour: cada movimento é provado pelo lugar onde o corpo termina.

const FWD := Vector3(0, 0, -1)

var gym: Node3D
var stunts: Array = []


func _gym() -> Node3D:
	if gym:
		gym.queue_free()
		await process_frame
	else:
		root.get_node("Events").connect("stunt", func(_a: Node3D, id: StringName, v: float) -> void: stunts.append([id, v]))
	stunts.clear()
	gym = (load("res://tests/gym.gd") as GDScript).new()
	root.add_child(gym)
	await sim(0.1)
	return gym


func _did(id: StringName) -> bool:
	return stunts.any(func(s: Array) -> bool: return s[0] == id)


## Corre para a frente e aperta pulo quando a parede chega a `at` metros.
func _run_jump(a: Variant, wall_z: float, at: float, limit := 3.0) -> void:
	a.intent.move = FWD
	a.intent.sprint = true
	for i in int(limit * 60):
		await physics_frame
		if a.global_position.z - wall_z < at:
			a.intent.jump_held = true
			a.intent.press_jump()
			return


## Espera chegar ao topo de `h` e só então solta o analógico.
func _until_on(a: Variant, h: float, limit: float) -> void:
	for i in int(limit * 60):
		await physics_frame
		if a.mode == 0 and a.is_on_floor() and absf(a.global_position.y - h) < 0.06:
			a.intent.move = Vector3.ZERO
			break
	await sim(0.3)


func t_vault_heights() -> bool:
	for h: float in [0.6, 0.9, 1.2]:
		var g: Variant = await _gym()
		g.block(Vector3(0, h * 0.5, -6), Vector3(4, h, 0.4))
		var a: Variant = g.actor(Vector3(0, 0.05, 0))
		await sim(0.2)
		await _run_jump(a, -5.8, 1.2)
		await sim(1.0)
		check(_did(&"vault"), "salta muro de %.1f m" % h)
		check(a.global_position.z < -6.6 and a.mode == 0, "do outro lado, de pé (z %.2f modo %d)" % [a.global_position.z, a.mode])
		check(a.locomotion.speed() > 3.0, "sem perder o embalo (%.1f)" % a.locomotion.speed())
	return true


func t_climb_heights() -> bool:
	for h: float in [1.0, 1.4, 1.9, 2.3, 2.9, 3.3]:
		var g: Variant = await _gym()
		g.block(Vector3(0, h * 0.5, -8), Vector3(4, h, 4))
		var a: Variant = g.actor(Vector3(0, 0.05, 0))
		await sim(0.2)
		await _run_jump(a, -6.0, 1.2)
		await _until_on(a, h, 2.6)
		near(a.global_position.y, h, 0.06, "sobe na plataforma de %.1f m" % h)
		check(a.mode == 0, "%.1f m: termina no controle (modo %d)" % [h, a.mode])
	return true


func t_wall_too_high() -> bool:
	var g: Variant = await _gym()
	g.block(Vector3(0, 3, -8), Vector3(4, 6, 4))
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.2)
	a.intent.move = FWD
	await sim(1.5)
	a.intent.press_jump()
	await sim(1.5)
	check(a.global_position.y < 0.3 and a.mode != 2, "parede de 6 m não se escala (y %.2f)" % a.global_position.y)
	return true


func t_hang_shimmy_drop() -> bool:
	var g: Variant = await _gym()
	g.block(Vector3(0, 1.1, -3), Vector3(8, 2.2, 2))
	var a: Variant = g.actor(Vector3(0, 0.05, -1.5))
	await sim(0.2)
	a.intent.move = FWD
	a.intent.press_jump()
	await sim(0.1)
	a.intent.move = Vector3.ZERO
	await sim(0.5)
	check(a.mode == 2 and a.parkour.move == 3, "pendurado")
	near(a.global_position.y, 2.2 - 1.98, 0.06, "altura do corpo pendurado")
	a.intent.move = Vector3.RIGHT
	await sim(1.0)
	check(a.global_position.x > 0.8, "anda pela borda (%.2f)" % a.global_position.x)
	await sim(4.0)
	check(a.global_position.x < 4.0 and a.parkour.move == 3, "para no fim da borda (%.2f)" % a.global_position.x)
	a.intent.move = Vector3.ZERO
	a.intent.crouch_pressed = true
	await sim(0.8)
	check(a.mode == 0 and a.is_on_floor(), "solta e cai de pé")
	return true


func t_catch_ledge_midair() -> bool:
	var g: Variant = await _gym()
	g.block(Vector3(0, 1.5, 2), Vector3(4, 3, 4))         # telhado de partida, borda em z = 0
	g.block(Vector3(0, 1.5, -7.6), Vector3(4, 3, 4))      # 5,6 m de vão
	var a: Variant = g.actor(Vector3(0, 3.05, 3.5))
	await sim(0.2)
	await _run_jump(a, 0.0, 0.25)
	await _until_on(a, 3.0, 3.0)
	near(a.global_position.y, 3.0, 0.1, "salta o vão e chega ao outro telhado")
	return true


func t_wallrun_and_walljump() -> bool:
	var g: Variant = await _gym()
	g.block(Vector3(0.95, 3, -10), Vector3(1, 6, 24))      # face em x = 0,45
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.2)
	await _run_jump(a, -5.0, 1.0)
	a.intent.parkour_held = true
	var best := 0.0
	var ran := 0.0
	for i in 60:
		await physics_frame
		best = maxf(best, a.global_position.y)
		if a.parkour.move == 4:
			ran += 1.0 / 60
	check(ran > 0.6, "corre na parede (%.2f s)" % ran)
	a.intent.press_jump()
	await sim(0.4)
	check(a.global_position.x < -0.8, "salta da parede para o lado (%.2f)" % a.global_position.x)
	await sim(1.5)
	check(a.mode == 0, "pousa inteiro (modo %d)" % a.mode)
	return true


func t_vault_moving_body() -> bool:
	var g: Variant = await _gym()
	var car: RigidBody3D = g.crate(Vector3(-2, 0.55, -6), Vector3(4.0, 1.1, 1.6), 1000.0, 0.0)
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.2)
	car.linear_velocity = Vector3(1.5, 0, 0)
	await _run_jump(a, -5.2, 1.2)
	await sim(2.0)
	check(_did(&"vault") or _did(&"climb"), "passa por cima de carro andando")
	check(a.mode == 0, "sem travar no movimento (modo %d)" % a.mode)
	return true


func t_slide_under() -> bool:
	var g: Variant = await _gym()
	g.block(Vector3(0, 1.9, -8), Vector3(4, 2.0, 1.2))     # vão de 0,9 m
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.2)
	a.intent.move = FWD
	a.intent.sprint = true
	await sim(1.0)
	a.intent.crouch_pressed = true
	a.intent.crouch_held = true
	await sim(0.9)
	a.intent.crouch_held = false
	await sim(0.8)
	check(a.global_position.z < -9.0, "desliza por baixo (z %.2f)" % a.global_position.z)
	check(a.mode == 0, "sem bater a cabeça")
	return true


func t_flip_scores_and_fails() -> bool:
	var g: Variant = await _gym()
	g.block(Vector3(0, 0.8, 0), Vector3(3, 1.6, 3))
	var a: Variant = g.actor(Vector3(0, 1.65, 0))
	await sim(0.2)
	a.intent.move = FWD
	await sim(0.25)
	a.intent.press_jump()
	a.intent.jump_held = true
	await sim(0.15)
	a.intent.parkour_pressed = true
	await sim(1.6)
	check(_did(&"flip"), "mortal conta como manobra")
	check(a.mode == 0, "mortal completo pousa de pé (modo %d)" % a.mode)
	var b: Variant = g.actor(Vector3(6, 0.05, 0))
	await sim(0.2)
	b.intent.press_jump()
	await sim(0.3)
	b.intent.parkour_pressed = true
	await sim(0.6)
	check(b.mode == 4, "mortal tarde demais acaba em tombo (modo %d)" % b.mode)
	return true


func t_ladder() -> bool:
	var g: Variant = await _gym()
	g.block(Vector3(0, 2, -3), Vector3(4, 4, 3))           # face em z = -1,5
	var ladder: Node3D = (load("res://tests/fake_ladder.gd") as GDScript).new()
	g.add_child(ladder)
	ladder.global_position = Vector3(0, 0, -1.45)
	var a: Variant = g.actor(Vector3(0, 0.05, -0.8))
	await sim(0.2)
	a.parkour.start_ladder(ladder)
	a.intent.move = FWD
	await sim(1.0)
	check(a.global_position.y > 1.4 and a.mode == 2, "sobe a escada de mão (%.2f)" % a.global_position.y)
	await _until_on(a, 4.0, 3.0)
	near(a.global_position.y, 4.0, 0.06, "sai no topo")
	check(a.mode == 0, "de pé em cima")
	return true
