extends TestBaseFisica
## Equilíbrio, curva e queda das motos.

## Anda a `kmh` com o guidão pedido por 3 s; devolve quanto a proa girou (graus).
func _ride(v: SimVehicle, kmh: float, steer: float) -> float:
	v.handbrake = 0.0
	v.input.clutch = 1.0
	await sim(0.2)
	push_to(v, kmh)
	v.input.steer = steer
	var turned := 0.0
	for i in 180:
		var last := v.global_rotation.y
		await physics_frame
		turned += rad_to_deg(angle_difference(last, v.global_rotation.y))
	return turned


func t_reta_e_curva() -> bool:
	track()
	for id in ids():
		var v := spawn(id)
		if v.is_moto():
			var straight := await _ride(v, 45.0, 0.0)
			check(not v.fallen and absf(straight) < 2.0, "%s segue reta sozinha (%.1f graus)" % [id, straight])
			v.place(Transform3D.IDENTITY)
			var right := await _ride(v, 45.0, 0.6)
			check(not v.fallen and right < -30.0 and rad_to_deg(absf(v.lean)) > 8.0, "%s faz a curva deitada (%.0f graus, inclinação %.0f)" % [id, right, rad_to_deg(absf(v.lean))])
		v.free()
	return true


func t_cai_se_frear_na_curva_molhada() -> bool:
	track()
	for id: String in ["moto_street", "motoneta", "moto_trail"]:
		for hard: bool in [true, false]:
			weather(0.7)
			var v := spawn(id)
			var fell := [false]
			v.fell.connect(func() -> void: fell[0] = true)
			await _ride(v, 45.0, 0.45)
			var up := not v.fallen
			v.input.front_brake = 1.0 if hard else 0.12
			v.input.brake = 1.0 if hard else 0.12
			await sim(2.0)
			weather(0.0)
			if hard:
				check(up and fell[0] and v.fallen, "%s cai se frear forte na curva molhada" % id)
				v.place(Transform3D.IDENTITY)
				await sim(0.5)
				check(not v.fallen and v.global_basis.y.y > 0.98, "%s é levantada por place" % id)
			else:
				check(up and not v.fallen, "%s freando de leve na mesma curva não cai" % id)
			v.free()
	return true
