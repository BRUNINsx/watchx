extends TestBaseFisica
## Os 27 veículos: motor, ladeira e números de cada classe.

## Metros de 60 a 0 no seco.
const BRAKE := {&"car": [12.5, 18.0], &"moto": [12.0, 19.5], &"heavy": [19.0, 29.0]}


func _class(v: SimVehicle) -> StringName:
	return v.kind if v.kind in [&"car", &"moto"] else &"heavy"


func t_morre_ao_largar_a_embreagem() -> bool:
	track()
	for id in ids():
		var v := spawn(id)
		var died := [false]
		v.stalled.connect(func() -> void: died[0] = true)
		await ready_to_go(v)
		v.input.brake = 0.0
		v.input.clutch = 0.0
		await sim(1.5)
		if v.has_clutch():
			check(died[0] and not v.engine_on, "%s morre ao largar a embreagem" % id)
		else:
			check(not died[0] and v.engine_on, "%s não tem o que morrer" % id)
		v.free()
	return true


func t_freio_de_mao_na_ladeira() -> bool:
	track(0.12)
	for id in ids():
		var v := spawn(id)
		v.handbrake = 1.0
		await sim(0.6)
		var from := v.global_position
		await sim(4.0)
		check((v.global_position - from).length() < 0.03, "%s fica parado em 12%% (%.3f m)" % [id, (v.global_position - from).length()])
		v.free()
	return true


func t_recua_sem_freio() -> bool:
	track(0.12)
	for id in ids():
		var v := spawn(id)
		v.handbrake = 0.0
		if v.has_selector():
			v.input.brake = 1.0
			await sim(0.2)
			v.start_engine()
			v.set_selector(&"N")
		v.input.clutch = 1.0
		v.input.brake = 0.0
		var from := v.global_position
		await sim(1.5)
		if v.is_moto():
			check(v.foot_down and along(v, from) > -0.1, "%s fica nas pernas do piloto em 12%%" % id)
		else:
			check(along(v, from) < -0.5, "%s desce solto na ladeira (%.2f m)" % [id, along(v, from)])
		v.free()
	return true


func t_freada_seca_e_molhada() -> bool:
	track()
	for id in ids():
		var v := spawn(id)
		await sim(0.3)
		v.handbrake = 0.0
		var dry := await brake_distance(v, 60.0)
		var upright := not v.fallen
		weather(0.7)
		v.place(Transform3D.IDENTITY)
		v.handbrake = 0.0
		await sim(0.3)
		var wet := await brake_distance(v, 60.0)
		var fell_wet := v.fallen
		weather(0.0)
		var lim: Array = BRAKE[_class(v)]
		check(upright and dry > lim[0] and dry < lim[1], "%s de 60 a 0 no seco em %.1f m" % [id, dry])
		check(wet > dry * 1.03 or fell_wet, "%s no molhado %s" % [id, "derruba" if fell_wet else "leva %.1f m" % wet])
		v.free()
	return true


## O motor corta no limitador; a troca é de gente: solta, aperta, engata, volta.
func _sprint(v: SimVehicle, goal: float, limit: float) -> float:
	var cut := 0
	var t := 0.0
	v.input.brake = 0.0
	v.input.clutch = 1.0
	v.input.throttle = 1.0
	while v.has_clutch() and v.rpm < float(v.spec.physics.redline) * 0.5 and t < 3.0:
		await physics_frame
		t += 1.0 / 60.0
	while t < limit and v.speed_kmh < goal and not v.fallen:
		var red: float = v.spec.physics.get("redline", 99999.0)
		if v.has_clutch():
			if cut > 0:
				cut -= 1
				v.input.throttle = 0.0
				v.input.clutch = 1.0
				if cut == 6:
					v.shift_to(v.gear + 1)
			else:
				v.input.throttle = 1.0
				v.input.clutch = move_toward(v.input.clutch, 0.0 if v.rpm > red * 0.4 or v.speed_kmh > 25.0 else 0.55, 0.06)
				if v.rpm > red * 0.93 and v.gear < v.gear_count() and v.power.slipping < 20.0:
					cut = 12
		else:
			v.input.throttle = 1.0
			if v.shifts_by_hand() and v.rpm > red * 0.93:
				v.shift_up()
		await physics_frame
		t += 1.0 / 60.0
	return t if v.speed_kmh >= goal else (-1.0 if v.fallen else INF)


## Arranca e troca de marcha: 0 a 100 nos carros e motos grandes, 0 a 60 no resto.
func t_arrancada_por_veiculo() -> bool:
	track()
	var data := {
		"hatch_manual": [100, 11, 17], "sedan_auto": [100, 9, 14], "compacto": [100, 11, 17], "suv_hibrido": [100, 9.5, 14.5],
		"picape_diesel": [100, 7.5, 12.5], "perua": [100, 9.5, 15], "furgao": [100, 14, 22], "eletrico": [100, 7, 14.5],
		"esportivo": [100, 4.5, 7.5], "moto_street": [100, 14, 25], "scooter": [60, 3.5, 8], "motoneta": [60, 8, 15],
		"moto_naked": [100, 4.5, 8], "moto_trail": [100, 9, 17], "moto_custom": [100, 5.5, 9.5], "moto_sport": [100, 3, 5.5],
		"moto_eletrica": [60, 5, 11], "ciclomotor": [40, 3, 14], "caminhao_leve": [60, 9, 17], "caminhao_toco": [60, 11, 21],
		"caminhao_truck": [60, 14, 26], "micro_onibus": [60, 10, 18], "onibus_urbano": [60, 12, 22], "onibus_eletrico": [60, 9, 17],
		"onibus_rodoviario": [60, 12, 22], "onibus_articulado": [60, 16, 30], "carreta": [60, 15, 30]}
	for id in ids():
		var v := spawn(id, 3000.0)
		await ready_to_go(v)
		var d: Array = data[id]
		var t := await _sprint(v, d[0], 45.0)
		check(t >= d[1] and t <= d[2], "%s de 0 a %d em %.1f s" % [id, d[0], t])
		v.free()
	return true


## Alavanca da cabine: CVT e elétrica de duas rodas não têm marcha nem H.
func t_alavanca_sem_marchas() -> bool:
	var gate: RefCounted = load("res://src/cabin/gear_gate.gd").new()
	gate.setup(0, false)
	gate.push(Vector2(0.4, 0.9))
	check(gate.gear() == 0 and gate.columns.is_empty(), "sem marchas a alavanca fica no neutro")
	gate.setup(5, false)
	check(gate.seat_of(-1).y == 1.0, "com 5 marchas a ré fica embaixo da quinta coluna")
	return true
