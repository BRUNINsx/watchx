extends TestBase
## Bater: dano proporcional, amassado, peças, vidro, arremesso, conserto,
## dirigibilidade avariada, salvar/restaurar e custo.

var rig: Variant
var impacts: Array = []


func _rig() -> Variant:
	if rig:
		rig.queue_free()
		await process_frame
	rig = (load("res://tests/vehicle_rig.gd") as GDScript).new()
	root.add_child(rig)
	rig.floor_()
	var events: Variant = root.get_node("Events")
	if not events.impact.is_connected(_on_impact):
		events.impact.connect(_on_impact)
	impacts.clear()
	return rig


func _on_impact(info: Variant) -> void:
	impacts.append(info)


func _belt(on: bool) -> void:
	root.get_node("Settings").set_value("game/seat_belt", on)


## Lança o carro contra um muro de frente e espera `after` segundos.
func _crash(id: String, kmh: float, x := 0.0, setup := {}, with_driver := false, after := 0.8) -> Dictionary:
	rig.box(Vector3(9, 4, 1), Vector3(x, 2, -12.0))
	var v: Variant = rig.car(id, Vector3(x, 0, -12.0 + 0.5 + float(Array(v_size(id))[2]) * 0.5 + kmh * 0.03), setup)
	var actor: Variant = null
	if with_driver:
		actor = _driver()
		rig.add_child(actor)
		actor.global_position = v.exit_transform(0).origin
		await sim(0.2)
		actor.enter_vehicle(v)
	await sim(0.4)
	rig.launch(v, kmh)
	await sim(after)
	return {"car": v, "actor": actor}


## O personagem de verdade quando o modelo dele existe; senão, o falso.
func _driver() -> Variant:
	if ResourceLoader.exists("res://assets/characters/voluntario.tscn"):
		return load("res://src/character/actor.gd").create()
	return load("res://tests/fakes/fake_driver.gd").new()


func v_size(id: String) -> Array:
	return root.get_node("Catalog").get_def("vehicles", id).physics.size


func _crush(v: Variant) -> float:
	var most := 0.0
	for x in [-0.5, -0.25, 0.0, 0.25, 0.5]:
		for y in [0.3, 0.5, 0.7]:
			var p := Vector3(x, y, -v.spec.size.z * 0.5)
			most = maxf(most, v.damage.dents.displace(p).distance_to(p))
	return most


func t_damage_grows_with_speed() -> bool:
	await _rig()
	var health: Array[float] = []
	var crush: Array[float] = []
	var k := 0
	for kmh in [12.0, 35.0, 60.0, 100.0]:
		var v: Variant = (await _crash("compacto", kmh, k * 14.0)).car
		k += 1
		health.append(v.health)
		crush.append(_crush(v))
	check(health[0] > 0.9 and health[0] > health[1] and health[1] > health[2] and health[2] > health[3], "saúde a 12/35/60/100 km/h: %s" % [health])
	check(health[2] < 0.65 and health[3] < 0.2, "60 machuca, 100 destrói")
	check(crush[0] < 0.08 and crush[2] > 0.15 and crush[3] >= crush[2] and crush[2] > crush[1], "amassado (m): %s" % [crush])
	var truck: Variant = (await _crash("caminhao", 60.0, 90.0)).car
	check(truck.health > health[2] + 0.2, "o caminhão aguenta mais (%.2f)" % truck.health)
	return true


func t_wall_at_60_ejects_and_breaks() -> bool:
	await _rig()
	_belt(false)
	var r: Dictionary = await _crash("compacto", 60.0, 0.0, {}, true, 0.35)
	var v: Variant = r.car
	var a: Variant = r.actor
	check(v.driver == null and a.vehicle == null, "motorista saiu do carro")
	check(a.mode == 4, "saiu como ragdoll (modo %d)" % a.mode)
	check(v.damage.glass.states[&"glass_front"] == 2, "para-brisa estourou")
	var gone := 0
	for id: Variant in v.damage.parts.states:
		gone += 1 if v.damage.parts.states[id] == 2 else 0
	check(gone >= 1, "soltou %d peça(s)" % gone)
	check(v.damage.lamps[0] == 1 and v.damage.lamps[1] == 1 and v.damage.lamps[2] == 0, "faróis quebrados, lanternas inteiras")
	var kinds := {}
	for info: Variant in impacts:
		if info.source == v:
			kinds[info.kind] = kinds.get(info.kind, 0) + 1
	check(kinds.get(0, 0) >= 1 and kinds.get(0, 0) <= 3, "Events.impact do carro sem repetição: %s" % kinds)
	check(kinds.get(5, 0) == gone, "peça perdida anunciada")
	if "launched" in a:
		check(a.launched.z < -13.0 and a.launched.y > 1.5, "arremesso para a frente e para cima: %s" % a.launched)
	else:
		var z: float = a.ragdoll.center().z if a.ragdoll.has_method("center") else a.global_position.z
		check(z < v.global_position.z - 0.8, "voou para a frente do carro (%.1f contra %.1f)" % [z, v.global_position.z])
	return true


func t_ejection_threshold_and_belt() -> bool:
	await _rig()
	_belt(false)
	var slow: Dictionary = await _crash("compacto", 25.0, 0.0, {}, true)
	check(slow.car.driver == slow.actor, "a 25 km/h continua sentado")
	var mid: Dictionary = await _crash("compacto", 45.0, 14.0, {}, true)
	check(mid.car.driver == null, "a 45 km/h sai pelo para-brisa")
	_belt(true)
	var belt: Dictionary = await _crash("compacto", 60.0, 28.0, {}, true)
	check(belt.car.driver == belt.actor, "com cinto, a 60 fica no banco")
	var hard: Dictionary = await _crash("compacto", 120.0, 42.0, {}, true)
	check(hard.car.driver == null, "com cinto, a 120 nem o cinto segura")
	_belt(false)
	return true


## Altura do personagem vai de 0,9 a 1,1: a cabeça tem que caber sob o teto.
func t_occupants_fit_under_roof() -> bool:
	await _rig()
	var k := 0
	for id: String in ["compacto", "picape", "esportivo", "caminhao"]:
		for tall: float in [0.9, 1.0, 1.1]:
			var v: Variant = rig.car(id, Vector3(k * 6.0, 0, 0))
			k += 1
			for seat in 2:
				var a: Variant = _driver()
				rig.add_child(a)
				a.look = {"height": tall}
				a.enter_vehicle(v, seat)
				var p: Dictionary = v.def.physics
				var node: Node3D = v.seat_node(seat)
				# 0,95 m do quadril ao cabelo; o quadril sobe com a altura (0,54 m).
				var over := node.transform * Vector3(0, 1.49 * tall - 0.54, 0.05)
				var roof := _roof_over(v, over)
				check(over.y < roof - 0.07, "%s altura %.1f banco %d: cabelo %.2f, teto %.2f" % [id, tall, seat, over.y, roof])
				check(p.seats.size() == 2, "%s tem carona" % id)
	return true


func _roof_over(v: Variant, at: Vector3) -> float:
	var mi: MeshInstance3D = v.visual._nodes[&"body"]
	var f := mi.mesh.get_faces()
	var from := Vector3(at.x, 0.3 + v.seat_node(0).position.y, at.z) - mi.position
	var low := 9.0
	for i in range(0, f.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.UP, f[i], f[i + 1], f[i + 2])
		if hit != null and hit.y + mi.position.y > at.y - 0.25:
			low = minf(low, hit.y + mi.position.y)
	return low


func t_damage_changes_driving_and_repair_restores() -> bool:
	await _rig()
	var v: Variant = rig.car("compacto", Vector3(0, 0, 500))
	await sim(0.4)
	v.damage.hurt_wheel(0, 0.6)
	v.damage.engine = 0.7
	v.damage.reapply()
	v.throttle = 1.0
	await sim(6.0)
	var bent: float = v.speed_kmh()
	var drift: float = absf(v.global_basis.z.x)
	check(drift > 0.05, "roda torta puxa a direção (%.2f)" % drift)
	v.damage.hurt_wheel(1, 1.0)
	await sim(0.3)
	check(not v.dynamics.wheels[1].attached, "roda arrancada")
	v.throttle = 0.0
	v.repair()
	check(v.dynamics.wheels[1].attached and is_equal_approx(v.health, 1.0) and v.damage.engine == 0.0, "conserto devolve roda, motor e saúde")
	v.teleport(Transform3D(Basis(), Vector3(30, 0, 500)))
	await sim(0.4)
	v.throttle = 1.0
	await sim(6.0)
	check(v.speed_kmh() > bent * 1.25, "motor avariado anda menos (%.0f contra %.0f km/h)" % [bent, v.speed_kmh()])
	check(absf(v.global_basis.z.x) < 0.02, "consertado anda reto")
	return true


func t_repair_after_crash() -> bool:
	await _rig()
	var v: Variant = (await _crash("esportivo", 90.0)).car
	check(v.health < 0.6 and _crush(v) > 0.1, "esportivo destruído (%.2f)" % v.health)
	v.repair()
	await sim(0.1)
	check(_crush(v) < 0.001, "lataria lisa")
	var clean := true
	for id: Variant in v.damage.parts.states:
		clean = clean and v.damage.parts.states[id] == 0
	for id: Variant in v.damage.glass.states:
		clean = clean and v.damage.glass.states[id] == 0
	check(clean and v.damage.lamps[0] == 0, "peças, vidros e faróis de volta")
	return true


func t_props_take_hits() -> bool:
	await _rig()
	var prop: Variant = load("res://src/world/prop.gd").new()
	prop.setup("caixote")
	rig.add_child(prop)
	prop.global_position = Vector3(0, 0.02, -8)
	var broke := [false]
	prop.broken.connect(func(_p: Variant) -> void: broke[0] = true)
	var v: Variant = rig.car("picape")
	await sim(0.4)
	rig.launch(v, 60.0)
	await sim(0.8)
	check(broke[0], "caixote quebra a 60 km/h")
	check(v.health > 0.85 and v.speed_kmh() > 40.0, "e a picape segue (%.2f, %.0f km/h)" % [v.health, v.speed_kmh()])
	return true


func t_serialize_round_trip() -> bool:
	await _rig()
	var v: Variant = (await _crash("picape", 70.0, 0.0, {"upgrades": {"motor": 2}, "paint": {"body": "#aa3355", "rim": "#222222"}})).car
	await sim(1.0)
	var text := JSON.stringify(v.serialize())
	var state: Dictionary = JSON.parse_string(text)
	var w: Variant = rig.car(state.id, Vector3(40, 0, 0))
	w.apply_state(state)
	near(w.global_position.distance_to(v.global_position), 0.0, 0.05, "posição")
	near(w.health, v.health, 0.001, "saúde")
	near(_crush(w), _crush(v), 0.01, "amassado")
	check(w.damage.parts.states == v.damage.parts.states, "peças")
	check(w.damage.glass.states == v.damage.glass.states, "vidros")
	check(is_equal_approx(w.spec.torque, v.spec.torque) and w.setup_data.paint.body == "#aa3355", "melhorias e pintura")
	return true


func t_debris_is_bounded() -> bool:
	await _rig()
	var limit: int = root.get_node("Quality").debris_limit()
	for k in 12:
		var v: Variant = rig.car("compacto", Vector3(k * 6.0, 0, 0))
		for id: Variant in v.damage.parts.states.keys():
			v.damage.parts.detach(id)
	await sim(0.3)
	var loose := 0
	for n: Node in root.find_children("*", "RigidBody3D", true, false):
		if n.get_script() == load("res://src/vehicles/loose_part.gd") and n.visible:
			loose += 1
	check(loose > 0 and loose <= limit, "peças soltas %d, limite %d" % [loose, limit])
	return true


func t_script_cost() -> bool:
	await _rig()
	var n := 8
	for k in n:
		var v: Variant = rig.car(["compacto", "picape", "esportivo", "caminhao"][k % 4], Vector3(k * 8.0, 0, 800))
		v.throttle = 0.7
	await sim(1.0)
	var t := Time.get_ticks_usec()
	await sim(3.0)
	var ms := (Time.get_ticks_usec() - t) / 1000.0 / (3.0 * Engine.physics_ticks_per_second) / n
	check(ms < 0.8, "custo total por carro por passo: %.3f ms" % ms)
	return true
