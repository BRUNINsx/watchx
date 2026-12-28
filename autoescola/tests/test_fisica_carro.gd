extends TestBaseFisica
## Embreagem, câmbio e freio de carro.

func t_embreagem_no_plano() -> bool:
	track()
	var v := spawn("hatch_manual")
	await ready_to_go(v)
	check(v.engine_on and v.gear == 1, "liga e engata a 1ª")
	v.input.brake = 0.0
	# Solta devagar, sem tocar no acelerador.
	for i in 60 * 5:
		v.input.clutch = maxf(0.0, 0.75 - i / 400.0)
		await physics_frame
	check(v.engine_on and v.speed_kmh > 3.0, "sai em 1ª só na embreagem, com paciência (%.1f km/h)" % v.speed_kmh)
	v.free()
	return true


func t_morre_ao_soltar_rapido() -> bool:
	track()
	var v := spawn("hatch_manual")
	var died := [false]
	v.stalled.connect(func() -> void: died[0] = true)
	await ready_to_go(v)
	v.input.brake = 0.0
	v.input.clutch = 0.0
	await sim(1.0)
	check(died[0] and not v.engine_on, "morre ao soltar a embreagem de uma vez sem acelerar")
	v.input.clutch = 1.0
	check(v.start_engine() and v.engine_on, "liga de novo")
	v.free()
	return true


func t_arranha_sem_embreagem() -> bool:
	track()
	var v := spawn("hatch_manual")
	var grinds := [0]
	v.gear_grind.connect(func() -> void: grinds[0] += 1)
	await ready_to_go(v, 0)
	v.input.clutch = 0.0
	await sim(0.1)
	check(not v.shift_to(1) and grinds[0] == 1 and v.gear == 0, "marcha arranha sem embreagem")
	v.free()
	return true


func t_segura_na_ladeira_pela_embreagem() -> bool:
	track(0.12)
	for id: String in ["hatch_manual", "furgao", "caminhao_toco"]:
		var v := spawn(id)
		await ready_to_go(v)
		# Ponto de contato com um pouco de gás; o pé acerta o curso pelo movimento.
		v.input.throttle = 0.5
		for i in 60:
			v.input.clutch = maxf(0.0, v.input.clutch - 0.008)
			if v.power.clutch_torque > 0.0 and i > 40:
				break
			await physics_frame
		v.input.brake = 0.0
		var from := v.global_position
		var pedal := v.input.clutch
		for i in 60 * 5:
			pedal = clampf(pedal + (v.forward_speed * 0.05), 0.2, 0.8)
			v.input.clutch = clampf(pedal + v.forward_speed * 0.3, 0.2, 0.8)
			await physics_frame
		check(v.engine_on and absf(along(v, from)) < 0.6 and v.speed_kmh < 0.5, "%s segura em 12%% na embreagem (%.2f m, %.2f km/h, %.0f rpm)" % [id, along(v, from), v.speed_kmh, v.rpm])
		v.free()
	return true


func t_automatico() -> bool:
	track()
	var v := spawn("sedan_auto")
	v.input.brake = 0.0
	v.start_engine()
	await sim(0.3)
	v.set_selector(&"D")
	check(v.selector == &"P", "não sai de P sem o pé no freio")
	v.input.brake = 1.0
	await sim(0.1)
	v.set_selector(&"D")
	await sim(0.3)
	check(v.selector == &"D" and v.speed_kmh < 0.3, "engata D com o freio e fica parado")
	v.input.brake = 0.0
	v.handbrake = 0.0
	await sim(5.0)
	check(v.speed_kmh > 3.0 and v.speed_kmh < 12.0, "rasteja em D sem acelerar (%.1f km/h)" % v.speed_kmh)
	v.free()
	return true


## Regeneração segura o elétrico ao tirar o pé e devolve carga.
func t_eletrico_regenera() -> bool:
	track()
	var slow: Array[float] = []
	for id: String in ["eletrico", "sedan_auto"]:
		var v := spawn(id)
		await ready_to_go(v)
		v.input.brake = 0.0
		push_to(v, 60.0)
		var before: float = v.power.battery
		await sim(3.0)
		slow.append(60.0 - v.speed_kmh)
		if id == "eletrico":
			check(v.power.battery >= before, "a bateria não cai na descida de velocidade")
		v.free()
	check(slow[0] > slow[1] + 5.0, "elétrico freia mais ao tirar o pé (%.0f contra %.0f km/h em 3 s)" % slow)
	return true


## Marcha alta a baixa velocidade não puxa; a 1ª lança na estrada segura no freio-motor.
func t_freio_motor() -> bool:
	track()
	var lost: Array[float] = []
	for g: int in [2, 5]:
		var v := spawn("hatch_manual")
		await ready_to_go(v, g)
		v.input.brake = 0.0
		push_to(v, 50.0)
		v.input.clutch = 0.0
		await sim(3.0)
		lost.append(50.0 - v.speed_kmh)
		v.free()
	check(lost[0] > lost[1] + 4.0, "2ª segura mais que a 5ª (%.0f contra %.0f km/h em 3 s)" % lost)
	return true


func t_capota() -> bool:
	track()
	var v := spawn("furgao")
	var fell := [false]
	v.fell.connect(func() -> void: fell[0] = true)
	await sim(0.3)
	v.angular_velocity = Vector3(0, 0, 5.0)
	v.linear_velocity = Vector3(6, 3.5, -8)
	await sim(4.0)
	check(fell[0] and v.fallen, "capotar avisa por fell")
	v.place(Transform3D.IDENTITY)
	await sim(0.5)
	check(not v.fallen and v.global_basis.y.y > 0.99, "place põe de pé")
	v.free()
	return true
