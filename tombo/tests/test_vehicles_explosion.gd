extends TestBase
## Explosão de carro: quando acontece, quem voa e quanto, cadeia, conserto.

var rig: Variant


func _rig() -> Variant:
	if rig:
		rig.queue_free()
		await process_frame
	rig = (load("res://tests/vehicle_rig.gd") as GDScript).new()
	root.add_child(rig)
	rig.floor_()
	_allow(true)
	await sim(0.3)
	return rig


func _allow(on: bool) -> void:
	root.get_node("Settings").set_value("game/car_explosions", on)


func _blast(pos: Vector3, energy := 400000.0) -> void:
	load("res://src/world/explosion.gd").blast(rig, pos, energy)


## Distância até parar (ou 6 s).
func _flight(id: String) -> float:
	var v: Variant = rig.car(id)
	await sim(0.4)
	_blast(Vector3(3, 0.5, 0))
	var top := 0.0
	var air := 0.0
	for i in 360:
		await physics_frame
		top = maxf(top, v.global_position.y)
		if air == 0.0 and i > 20 and v.get_contact_count() + v.dynamics.on_ground > 0:
			air = Vector2(v.global_position.x, v.global_position.z).length()
		if i > 60 and v.linear_velocity.length() < 0.5:
			break
	var d := Vector2(v.global_position.x, v.global_position.z).length()
	print("       %s: voo %.1f m, com a rolagem %.1f m, altura %.1f m" % [id, air, d, top])
	v.queue_free()
	return air


func t_blast_throws_by_mass() -> bool:
	await _rig()
	_allow(false)
	var d := {}
	for id: String in ["compacto", "picape", "esportivo", "caminhao"]:
		d[id] = await _flight(id)
	check(d.compacto > 13.0 and d.compacto < 25.0, "compacto a 3 m do centro voa %.1f m" % d.compacto)
	check(d.compacto > d.picape and d.picape > d.caminhao, "mais pesado, mais perto")
	check(d.caminhao < d.compacto * 0.4, "caminhão anda %.1f m" % d.caminhao)
	return true


func t_common_crash_does_not_explode() -> bool:
	await _rig()
	var k := 0
	for id: String in ["compacto", "picape", "esportivo", "caminhao"]:
		for kmh: float in [50.0, 85.0]:
			rig.box(Vector3(6, 4, 1), Vector3(k * 9.0, 2, -14))
			var v: Variant = rig.car(id, Vector3(k * 9.0, 0, -5))
			k += 1
			await sim(0.2)
			rig.launch(v, kmh)
			await sim(5.0)
			check(not v.exploded and v.explosion.fuse < 0.0, "%s a %d km/h não explode (saúde %.2f)" % [id, kmh, v.health])
	return true


func t_violent_crash_and_fuse() -> bool:
	await _rig()
	rig.box(Vector3(6, 4, 1), Vector3(0, 2, -14))
	var v: Variant = rig.car("compacto", Vector3(0, 0, -5))
	await sim(0.2)
	rig.launch(v, 170.0)
	await sim(0.5)
	check(v.exploded, "170 km/h no muro explode na hora")
	var w: Variant = rig.car("compacto", Vector3(60, 0, 0))
	await sim(0.3)
	w.damage._set_health(0.0)
	w.explosion.on_hit(5.0, 5.0)
	check(not w.exploded and w.explosion.fuse > 2.5, "saúde zero: pega fogo antes")
	await sim(2.5)
	check(not w.exploded, "dá tempo de sair")
	await sim(1.0)
	check(w.exploded, "e explode em 3 s")
	return true


func t_thrown_car_explodes_on_landing() -> bool:
	await _rig()
	var v: Variant = rig.car("picape", Vector3(0, 3, 0))
	v.linear_velocity = Vector3(0, 7, -17)
	await sim(0.4)
	check(not v.exploded, "no ar ainda não")
	await sim(2.5)
	check(v.exploded, "carro vazio arremessado explode ao cair")
	return true


func t_wreck_flies_and_ejects() -> bool:
	await _rig()
	var v: Variant = rig.car("compacto")
	await sim(0.3)
	var a: Variant = load("res://src/character/actor.gd").create() if ResourceLoader.exists("res://assets/characters/voluntario.tscn") else load("res://tests/fakes/fake_driver.gd").new()
	rig.add_child(a)
	a.enter_vehicle(v)
	await sim(0.2)
	v.explode()
	var top := 0.0
	var spin := 0.0
	for i in 120:
		await physics_frame
		top = maxf(top, v.global_position.y)
		spin = maxf(spin, v.angular_velocity.length())
	check(top > 2.0 and top < 12.0 and spin > 2.0, "carcaça sobe %.1f m girando" % top)
	check(v.driver == null and a.vehicle == null, "motorista lançado")
	var gone := 0
	for id: Variant in v.damage.parts.states:
		gone += 1 if v.damage.parts.states[id] == 2 else 0
	var wheels := 0
	for w: Variant in v.dynamics.wheels:
		wheels += 1 if not w.attached else 0
	check(gone == v.damage.parts.states.size() and wheels >= 3, "%d peças e %d rodas arrancadas" % [gone, wheels])
	v.throttle = 1.0
	await sim(3.0)
	check(v.dynamics.train.dead, "não dirige")
	v.throttle = 0.0
	# Salvar e restaurar a carcaça.
	var state: Dictionary = JSON.parse_string(JSON.stringify(v.serialize()))
	var c: Variant = rig.car("compacto", Vector3(40, 0, 0))
	c.apply_state(state)
	check(c.exploded and c.dynamics.train.dead, "estado salvo volta como carcaça")
	c.repair()
	v.repair()
	v.teleport(Transform3D(Basis(), Vector3(-40, 0, 100)))
	await sim(0.4)
	v.throttle = 1.0
	await sim(4.0)
	check(not v.exploded and v.health == 1.0 and v.speed_kmh() > 40.0, "conserto desfaz tudo (%.0f km/h)" % v.speed_kmh())
	check(v.visual.body_material.get_shader_parameter(&"burn") == 0.0, "pintura de volta")
	return true


func t_chain_is_limited() -> bool:
	await _rig()
	var cars: Array = []
	for i in 12:
		cars.append(rig.car("compacto", Vector3((i % 4) * 2.6, 0, (i / 4) * 5.0)))
	await sim(0.4)
	var times: Array[int] = []
	for v: Variant in cars:
		v.exploded_now.connect(func() -> void: times.append(Engine.get_physics_frames()))
	cars[5].explode()
	var bad := 0
	for i in 480:
		await physics_frame
		for v: Variant in cars:
			if not v.global_transform.is_finite() or v.linear_velocity.length() > 60.0 or v.global_position.y < -2.0:
				bad += 1
	var most := 0
	for t in times:
		most = maxi(most, times.filter(func(o: int) -> bool: return o >= t and o < t + 60).size())
	check(times.size() >= 4, "cadeia: %d dos 12 carros explodiram" % times.size())
	check(most <= 4, "no máximo %d em um segundo" % most)
	check(bad == 0, "sem NaN, túnel ou velocidade absurda (%d)" % bad)
	return true


func t_setting_turns_it_off() -> bool:
	await _rig()
	_allow(false)
	var v: Variant = rig.car("compacto")
	await sim(0.2)
	v.explode()
	v.ignite()
	await sim(3.5)
	check(not v.exploded and v.explosion.fuse < 0.0, "opção desligada: não explode")
	_allow(true)
	return true
