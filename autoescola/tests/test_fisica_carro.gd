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
