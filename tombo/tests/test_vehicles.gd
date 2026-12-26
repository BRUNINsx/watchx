extends TestBase
## Dirigir: repouso, arrancada, freio, curva, freio de mão, capotagem, piso,
## melhorias e estabilidade numérica.

const CARS := ["compacto", "picape", "esportivo", "caminhao"]

var rig: Variant


func _rig(surface := &"asphalt") -> Variant:
	if rig:
		rig.queue_free()
		await process_frame
	rig = (load("res://tests/vehicle_rig.gd") as GDScript).new()
	root.add_child(rig)
	rig.floor_(surface)
	return rig



## Segundos de 0 a `kmh`; INF se não chegar em `limit`.
func _time_to(v: Variant, kmh: float, limit := 30.0) -> float:
	v.throttle = 1.0
	var t := 0.0
	while t < limit:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		if v.speed_kmh() >= kmh:
			return t
	return INF


func _brake_distance(v: Variant, kmh: float) -> float:
	rig.launch(v, kmh)
	await sim(0.1)
	var from: Vector3 = v.global_position
	v.throttle = 0.0
	v.brake = 1.0
	for i in 1200:
		await physics_frame
		if v.speed_kmh() < 1.5:
			break
	v.brake = 0.0
	return from.distance_to(v.global_position)


func t_models_are_real() -> bool:
	await _rig()
	for id: String in CARS:
		var v: Variant = rig.car(id)
		var names: Array = v.visual.parts.keys()
		check(ResourceLoader.exists(v.def.model), "%s: tem modelo" % id)
		check(names.size() >= 6 and &"hood" in names and &"door_l" in names and &"bumper_f" in names, "%s: peças soltáveis %s" % [id, names])
		check(v.damage.glass.states.size() >= 3 and not &"volante" in names, "%s: vidros separados" % id)
		v.queue_free()
	return true


## Caminhão com a barriga em cima de um compacto sai insistindo no acelerador ou na ré.
func t_beached_gets_free() -> bool:
	for gas: bool in [true, false]:
		await _rig()
		var low: Variant = rig.car("compacto", Vector3(0, 0.3, 0))
		await sim(0.5)
		var v: Variant = rig.car("caminhao", Vector3(0, 1.7, 0.6))
		await sim(1.2)
		var stuck: bool = v.dynamics.on_ground <= 1
		v.throttle = 1.0 if gas else 0.0
		v.brake = 0.0 if gas else 1.0
		var t := 0.0
		while t < 12.0 and absf(v.global_position.z - low.global_position.z) < 6.0:
			await physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
		check(stuck, "começa encalhado (%d rodas no chão)" % v.dynamics.on_ground)
		check(t < 12.0, "%s: sai em %.1f s" % ["acelerando" if gas else "de ré", t])
	return true


func t_idle_settles() -> bool:
	await _rig()
	var cars: Array = []
	for i in CARS.size():
		cars.append(rig.car(CARS[i], Vector3(i * 8.0, 0.35, 0)))
	await sim(2.5)
	for v: Variant in cars:
		var y: float = v.global_position.y
		near(y, 0.0, 0.03, "%s: altura de repouso" % v.vehicle_id)
		check(v.sleeping, "%s: dorme parado" % v.vehicle_id)
		check(is_equal_approx(v.health, 1.0), "%s: pousar de 35 cm não estraga" % v.vehicle_id)
	var before: Array = cars.map(func(v: Variant) -> Vector3: return v.global_position)
	await sim(1.0)
	for i in cars.size():
		check(before[i].distance_to(cars[i].global_position) < 0.002, "%s: não treme" % CARS[i])
	return true


func t_acceleration() -> bool:
	await _rig()
	var expected := {"compacto": [8.0, 14.0], "picape": [7.0, 12.0], "esportivo": [2.8, 5.0], "caminhao": [12.0, 22.0]}
	var i := 0
	for id: String in expected:
		var v: Variant = rig.car(id, Vector3(i * 12.0, 0, 1000))
		i += 1
		await sim(0.4)
		var t: float = await _time_to(v, 100.0)
		check(t >= expected[id][0] and t <= expected[id][1], "%s: 0-100 em %.1f s" % [id, t])
		check(absf(v.global_basis.z.x) < 0.02, "%s: arranca reto" % id)
		v.queue_free()
	return true


func t_braking_then_reverse() -> bool:
	await _rig()
	var limits := {"compacto": 52.0, "picape": 54.0, "esportivo": 38.0, "caminhao": 60.0}
	var i := 0
	for id: String in limits:
		var v: Variant = rig.car(id, Vector3(i * 12.0, 0, 200))
		i += 1
		await sim(0.4)
		var d: float = await _brake_distance(v, 100.0)
		check(d > 22.0 and d < limits[id], "%s: 100-0 em %.1f m" % [id, d])
		if id == "compacto":
			v.brake = 1.0
			await sim(2.0)
			check(v.dynamics.forward_speed < -2.0, "freio parado engata a ré (%.1f m/s)" % v.dynamics.forward_speed)
			check(v.gear() == -1 or v.driver == null, "marcha de ré")
		v.queue_free()
	return true


func t_cornering() -> bool:
	await _rig()
	var i := 0
	for id: String in CARS:
		var v: Variant = rig.car(id, Vector3(0, 0, i * 200.0))
		i += 1
		await sim(0.3)
		rig.launch(v, 50.0)
		v.steer = 1.0
		v.throttle = 0.35
		await sim(0.8)
		var yaw := 0.0
		for k in 60:
			await physics_frame
			yaw += v.angular_velocity.y / 60.0
		var lateral: float = absf(yaw) * v.linear_velocity.length()
		check(yaw < -0.3, "%s: volante à direita vira à direita (%.2f rad/s)" % [id, yaw])
		check(lateral > 4.0 and lateral < 16.0, "%s: aceleração lateral %.1f m/s²" % [id, lateral])
		check(v.global_basis.y.y > 0.93, "%s: não capota no plano" % id)
		v.queue_free()
	return true


func t_straight_is_stable() -> bool:
	await _rig()
	var v: Variant = rig.car("esportivo", Vector3(0, 0, 1200))
	await sim(0.3)
	rig.launch(v, 150.0)
	v.throttle = 0.6
	v.steer = 0.4
	await sim(0.25)
	v.steer = 0.0
	await sim(2.0)
	check(absf(v.angular_velocity.y) < 0.05, "toque no volante a 150 não vira rodada (%.3f)" % v.angular_velocity.y)
	return true


func t_handbrake_slides() -> bool:
	await _rig()
	var turned: Array[float] = []
	for hand in [0.0, 1.0]:
		var v: Variant = rig.car("compacto", Vector3(0, 0, hand * 300.0))
		await sim(0.3)
		rig.launch(v, 60.0)
		v.steer = 1.0
		await sim(0.35)
		v.handbrake = hand
		var slide := 0.0
		for k in 60:
			await physics_frame
			slide = maxf(slide, absf(v.dynamics.side_angle))
		turned.append(slide)
		v.queue_free()
	check(turned[1] > 0.35 and turned[1] > turned[0] * 2.0, "freio de mão solta a traseira (deriva %.2f contra %.2f rad)" % [turned[1], turned[0]])
	return true


func t_rollover() -> bool:
	await _rig()
	# Rampa só de um lado, como subir num carro parado com meia bitola.
	rig.box(Vector3(1.6, 0.4, 7.0), Vector3(-1.1, 0.75, -20.0), Basis(Vector3.RIGHT, deg_to_rad(20.0)))
	var v: Variant = rig.car("picape", Vector3(0, 0, 0))
	await sim(0.3)
	rig.launch(v, 75.0)
	var lowest := 1.0
	for k in 240:
		await physics_frame
		lowest = minf(lowest, v.global_basis.y.y)
	check(lowest < 0.0, "picape capota na rampa de um lado só (menor inclinação %.2f)" % lowest)
	v.flip_upright()
	await sim(1.5)
	check(v.global_basis.y.y > 0.97, "desvirar põe de pé")
	return true


func t_surfaces() -> bool:
	var d: Array[float] = []
	for s in [&"asphalt", &"grass", &"ice"]:
		await _rig(s)
		var v: Variant = rig.car("compacto")
		await sim(0.3)
		d.append(await _brake_distance(v, 60.0))
	check(d[1] > d[0] * 1.2 and d[2] > d[1] * 1.7, "60-0: asfalto %.0f m, grama %.0f m, gelo %.0f m" % [d[0], d[1], d[2]])
	return true


func t_air_assist() -> bool:
	await _rig()
	var actor: Variant = load("res://src/character/actor.gd").create()
	var pitch: Array[float] = []
	for gas in [0.0, 1.0]:
		var v: Variant = rig.car("compacto", Vector3(gas * 10.0, 12.0, 0))
		v.driver = actor
		v.throttle = gas
		await sim(0.8)
		pitch.append((-v.global_basis.z).y)
		v.driver = null
		v.queue_free()
	actor.free()
	check(pitch[1] - pitch[0] > 0.1 and pitch[1] - pitch[0] < 0.6, "acelerador no ar levanta o bico de leve (%.2f)" % (pitch[1] - pitch[0]))
	return true


func t_upgrades_change_physics() -> bool:
	await _rig()
	var catalog: Variant = root.get_node("Catalog")
	var top := {}
	for u: Dictionary in catalog.all("upgrades"):
		top[u.id] = (u.tiers as Array).size()
	check(top.has("motor") and top.has("freios"), "tabela de melhorias preenchida")
	var plain: Variant = rig.car("compacto", Vector3(0, 0, 900))
	var tuned: Variant = rig.car("compacto", Vector3(10, 0, 900), {"upgrades": {"motor": top.motor}})
	await sim(0.4)
	var a: float = await _time_to(plain, 80.0)
	var b: float = await _time_to(tuned, 80.0)
	check(b < a * 0.85, "motor: 0-80 cai de %.1f para %.1f s" % [a, b])
	plain.teleport(Transform3D(Basis(), Vector3(0, 0, 400)))
	tuned.apply_setup({"upgrades": {"freios": top.freios, "pneus": top.pneus}})
	tuned.teleport(Transform3D(Basis(), Vector3(10, 0, 400)))
	tuned.throttle = 0.0
	plain.throttle = 0.0
	await sim(0.3)
	a = await _brake_distance(plain, 100.0)
	b = await _brake_distance(tuned, 100.0)
	check(b < a * 0.85, "pneus e freios: 100-0 cai de %.0f para %.0f m" % [a, b])
	var heavy: Variant = rig.car("compacto", Vector3(20, 0, 0), {"upgrades": top})
	check(heavy.spec.armor > plain.spec.armor and heavy.mass != plain.mass, "blindagem muda armadura e massa")
	return true


func t_random_driving_stays_finite() -> bool:
	await _rig()
	seed(7)
	for k in 14:
		rig.box(Vector3(3, 1.5, 3), Vector3(randf_range(-60, 60), 0.3, randf_range(-60, 60)), Basis(Vector3(1, 0, 0.3).normalized(), 0.5))
	var cars: Array = []
	for i in CARS.size():
		cars.append(rig.car(CARS[i], Vector3(i * 9.0 - 14.0, 0.2, 0)))
	var bad := 0
	for step in 1800:
		if step % 25 == 0:
			for v: Variant in cars:
				v.throttle = randf()
				v.brake = 1.0 if randf() < 0.15 else 0.0
				v.handbrake = 1.0 if randf() < 0.15 else 0.0
				v.steer = randf_range(-1, 1)
				if v.global_basis.y.y < 0.2 and v.linear_velocity.length() < 1.0:
					v.flip_upright()
		await physics_frame
		for v: Variant in cars:
			if not v.global_transform.is_finite() or v.linear_velocity.length() > 120.0 or v.global_position.y < -3.0:
				bad += 1
	check(bad == 0, "30 s de volante aleatório com os quatro carros: %d passos ruins" % bad)
	return true
