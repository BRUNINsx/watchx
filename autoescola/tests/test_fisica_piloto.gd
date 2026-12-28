extends TestBaseFisica
## O piloto dirige os 27 veículos só pelos pedais: um "8" com paradas, parada
## precisa, rampa de 12% e ré.

const DT := 1.0 / 60.0


func _pilot() -> RefCounted:
	return load("res://src/vehicles/vehicle_pilot.gd").new()


## Dirige até parar (ou estourar o tempo).
func _until_stopped(v: SimVehicle, p: RefCounted, limit := 40.0) -> void:
	var still := 0
	for i in int(limit * 60.0):
		p.drive(v, DT)
		await physics_frame
		still = still + 1 if i > 60 and v.speed_kmh < 0.3 else 0
		if still > 30 or v.fallen:
			return


## Ponto do "8": círculo à direita e depois à esquerda, partindo da origem para -Z.
func _eight(r: float, s: float) -> Vector3:
	var a := s / r
	if a <= TAU:
		return Vector3(r - r * cos(a), 0, -r * sin(a))
	a -= TAU
	return Vector3(-r + r * cos(a), 0, -r * sin(a))


func t_oito_com_paradas() -> bool:
	track()
	for id in ids():
		var v := spawn(id)
		v.place(Transform3D(Basis.IDENTITY, Vector3(0, 0, -v.params.rear_z)))
		var stalls := [0, 0]
		v.stalled.connect(func() -> void: stalls[0] += 1)
		v.gear_grind.connect(func() -> void: stalls[1] += 1)
		var p := _pilot()
		p.target_speed = 3.6 if v.kind != &"moto" else 5.0
		var r: float = maxf(v.params.turning_radius() * 1.45, 8.0)
		var rear: float = v.params.rear_z
		var s := 0.0
		var worst := 0.0
		var stops := 0
		var held := 0.0
		var t := 0.0
		while s < 2.0 * TAU * r - 1.0 and t < 150.0 and not v.fallen:
			var here := v.global_transform * Vector3(0, 0, rear)
			while (_eight(r, s + 0.1) - here).length() < (_eight(r, s) - here).length():
				s += 0.1
			if t > 1.0:
				worst = maxf(worst, (_eight(r, s) - here).length())
			p.target_point = _eight(r, minf(s + p.look_ahead(v) + 0.5, 2.0 * TAU * r))
			# Duas paradas no caminho, de 1 s cada.
			if stops < 2 and s > TAU * r * (0.4 + stops * 0.9):
				if held == 0.0:
					p.stop_at(5.0)
				if v.speed_kmh < 0.3:
					held += DT
				else:
					held = maxf(held, 0.0001)
				if held > 1.0:
					p.resume()
					stops += 1
					held = 0.0
			p.drive(v, DT)
			await physics_frame
			t += DT
		check(not v.fallen and stalls == [0, 0] and stops == 2 and t < 150.0 and worst < (0.6 if v.kind == &"car" else 0.85),
			"%s completa o 8 (raio %.1f m, erro %.2f m, %.0f s, morreu %d, arranhou %d, caiu %s)" % [id, r, worst, t, stalls[0], stalls[1], v.fallen])
		v.free()
	return true


func t_para_no_ponto() -> bool:
	track()
	for id in ids():
		var v := spawn(id)
		var p := _pilot()
		p.target_speed = 8.0
		for i in 60 * 30:
			p.drive(v, DT)
			await physics_frame
			if v.forward_speed > 7.6:
				break
		p.stop_at(30.0)
		var from := v.global_position
		await _until_stopped(v, p)
		near(along(v, from), 30.0, 0.3, "%s para a 30 m" % id)
		v.free()
	return true


func t_rampa_e_re() -> bool:
	track(0.12)
	for id in ids():
		var v := spawn(id)
		var stalls := [0]
		v.stalled.connect(func() -> void: stalls[0] += 1)
		var p := _pilot()
		var from := v.global_position
		var back := 0.0
		p.target_speed = 4.0
		p.stop_at(25.0)
		for i in 90:
			p.drive(v, DT)
			await physics_frame
			back = minf(back, along(v, from))
		await _until_stopped(v, p)
		var up := along(v, from)
		check(absf(up - 25.0) < 0.3 and back > -0.15 and stalls[0] == 0, "%s sobe 12%% e para (%.2f m, recuo %.2f)" % [id, up, back])
		if not v.is_moto():
			p.reverse = true
			p.target_speed = 1.2
			p.stop_at(6.0)
			from = v.global_position
			await _until_stopped(v, p)
			near(along(v, from), -6.0, 0.3, "%s desce de ré 6 m" % id)
		v.free()
	return true


func t_rasteja_para_estacionar() -> bool:
	track()
	for id in ids():
		var v := spawn(id)
		var p := _pilot()
		var bad := 0.0
		for back: bool in [false, true]:
			if back and v.is_moto():
				continue
			p.reverse = back
			p.target_speed = 0.5
			for i in 60 * 8:
				p.drive(v, DT)
				await physics_frame
				if i > 60 * 5:
					bad = maxf(bad, absf(absf(v.forward_speed) - 0.5))
			p.target_speed = 0.0
			for i in 90:
				p.drive(v, DT)
				await physics_frame
		check(bad < 0.12 and v.engine_on and v.speed_kmh < 0.2, "%s anda a 0,5 m/s (desvio %.2f) e segura parado ligado" % [id, bad])
		v.free()
	return true


## Manobra de vaga: sai torto e deslocado e chega alinhado na reta, na distância certa.
func t_entra_alinhado_na_vaga() -> bool:
	track()
	for id in ids():
		var v := spawn(id)
		for back: bool in [false, true]:
			if back and v.is_moto():
				continue
			var way := 1.0 if back else -1.0
			var body: float = v.params.wheelbase
			var run := 5.0 + body * 4.0 if v.trailer_body == null else 38.0
			v.place(Transform3D(Basis(Vector3.UP, deg_to_rad(8.0)), Vector3(0.8, 0, 0)))
			var p := _pilot()
			p.reverse = back
			p.target_point = Vector3(0, 0, way * run)
			p.line_dir = Vector3(0, 0, way)
			p.target_speed = 1.3
			p.stop_at(run)
			await _until_stopped(v, p, 60.0)
			var end := v.rear_point() if back else v.front_point()
			var tilt := rad_to_deg(absf(angle_difference(0.0, v.global_rotation.y)))
			var loose := 1.0 if v.trailer_body == null else 3.0
			check(absf(end.x) < 0.1 * loose and tilt < 1.5 * loose, "%s %s: %.2f m fora, %.1f graus" % [id, "de ré" if back else "de frente", end.x, tilt])
		v.free()
	return true
