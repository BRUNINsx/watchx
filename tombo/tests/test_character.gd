extends TestBase
## Movimento no chão, pulo, posturas, ragdoll e recuperação.

const FWD := Vector3(0, 0, -1)

var gym: Node3D


func _gym() -> Node3D:
	if gym:
		gym.queue_free()
		await process_frame
	gym = (load("res://tests/gym.gd") as GDScript).new()
	root.add_child(gym)
	await sim(0.1)
	return gym


## Cair correndo de um telhado para outro vira rolamento, e o rolamento freia na beirada.
func t_running_drop_rolls_and_stops_at_ledge() -> bool:
	var g: Variant = await _gym()
	g.block(Vector3(0, 10, 4), Vector3(6, 0.5, 12))
	g.block(Vector3(0, 7.4, -9), Vector3(6, 0.5, 9))
	var a: Variant = g.actor(Vector3(0, 10.35, 8))
	await sim(0.3)
	a.intent.sprint = true
	a.intent.jump_held = true
	var rolled := false
	for i in 240:
		a.intent.move = FWD if a.global_position.y > 8.5 or a.mode != 0 or not rolled else Vector3.ZERO
		if a.is_on_floor() and a.global_position.z < -1.6 and a.global_position.y > 9.0:
			a.intent.press_jump()
		await physics_frame
		rolled = rolled or a.locomotion.stance == 4
		if a.mode == 4:
			break
	check(rolled, "rola ao cair correndo")
	check(a.mode == 0 and a.global_position.y > 7.0, "fica em pé no telhado de baixo (%s, modo %d)" % [a.global_position, a.mode])
	return true


## O pé apoiado fica parado no chão enquanto o corpo passa por cima (sem patinar).
func t_feet_do_not_skate() -> bool:
	for sprint: bool in [false, true]:
		var g: Variant = await _gym()
		var a: Variant = g.actor(Vector3(0, 0.05, 0))
		await sim(0.3)
		a.intent.move = FWD
		a.intent.sprint = sprint
		await sim(1.6)
		var bones: Array = [a.skeleton.find_bone("ball_l"), a.skeleton.find_bone("ball_r")]
		var low := [9.0, 9.0]
		var track: Array = [[], []]
		for i in 90:
			await physics_frame
			await process_frame
			for k in 2:
				var p: Vector3 = a.skeleton.global_transform * a.skeleton.get_bone_global_pose(bones[k]).origin
				low[k] = minf(low[k], p.y)
				track[k].append(p)
		var slip := 0.0
		var n := 0
		for k in 2:
			for i in range(1, 90):
				if track[k][i].y < low[k] + 0.015 and track[k][i - 1].y < low[k] + 0.015:
					slip += Vector2(track[k][i].x - track[k][i - 1].x, track[k][i].z - track[k][i - 1].z).length() * 60.0
					n += 1
		slip /= maxi(n, 1)
		var v: float = a.locomotion.speed()
		check(n > 8 and slip < v * 0.22, "pé apoiado a %.1f m/s escorrega %.2f m/s (%d quadros)" % [v, slip, n])
		print("  apoio a %.1f m/s: %.2f m/s em %d quadros" % [v, slip, n])
		g.queue_free()
	return true


## Meia-volta correndo: o corpo gira uma vez só, sem hesitar no meio.
func t_turn_back_is_one_motion() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.3)
	a.intent.sprint = true
	a.intent.move = FWD
	await sim(1.6)
	a.intent.move = -FWD
	var worst := 0.0
	var best := 0.0
	for i in 50:
		await physics_frame
		var turned: float = absf(wrapf(a.rotation.y, -PI, PI))
		best = maxf(best, turned)
		worst = maxf(worst, best - turned)
	check(best > 2.9 and worst < 0.15, "vira %.0f graus e volta atrás %.0f" % [rad_to_deg(best), rad_to_deg(worst)])
	return true


func t_run_stop_and_face() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.4)
	check(a.is_on_floor(), "assenta no chão")
	a.intent.move = FWD
	await sim(1.0)
	near(a.locomotion.speed(), 5.4, 0.2, "corre na velocidade certa")
	a.intent.sprint = true
	await sim(1.4)
	near(a.locomotion.speed(), 9.0, 0.3, "dispara")
	a.intent.sprint = false
	a.intent.move = Vector3.RIGHT
	await sim(1.0)
	near(wrapf(a.rotation.y, -PI, PI), -PI / 2, 0.1, "vira para onde anda")
	a.intent.move = Vector3.ZERO
	var x: float = a.global_position.x
	await sim(0.8)
	check(a.locomotion.speed() < 0.05, "para")
	check(a.global_position.x - x < 1.0, "freia em menos de 1 m")
	return true


func t_jump_height() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.4)
	a.intent.jump_held = true
	a.intent.press_jump()
	var top := 0.0
	for i in 60:
		await physics_frame
		top = maxf(top, a.global_position.y)
	near(top, 1.2, 0.12, "altura do pulo")
	check(a.is_on_floor() and a.mode == 0, "pousa de pé")
	return true


func t_step_and_slope() -> bool:
	var g: Variant = await _gym()
	for i in 6:
		g.block(Vector3(0, 0.1 + i * 0.2, -3.0 - i * 0.35), Vector3(3, 0.2, 0.35))
	g.block(Vector3(0, 0.6, -6.5), Vector3(3, 1.2, 3.6))
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.3)
	a.intent.move = FWD
	await sim(1.4)
	near(a.global_position.y, 1.2, 0.05, "sobe a escada andando")
	check(a.mode == 0, "sem tropeçar")
	return true


func t_stances() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.4)
	a.intent.crouch_pressed = true
	await sim(0.1)
	near(a.capsule_height(), 1.15, 0.01, "agacha")
	a.intent.prone_pressed = true
	await sim(0.4)
	near(a.capsule_height(), 0.75, 0.01, "deita")
	a.intent.move = FWD
	await sim(1.0)
	near(a.locomotion.speed(), 0.8, 0.15, "rasteja")
	a.intent.move = Vector3.ZERO
	a.intent.crouch_pressed = true
	await sim(0.2)
	near(a.capsule_height(), 1.8, 0.01, "levanta")
	a.intent.move = FWD
	a.intent.sprint = true
	await sim(1.0)
	a.intent.crouch_held = true
	a.intent.crouch_pressed = true
	await sim(0.2)
	check(a.locomotion.stance == 3, "desliza")
	a.intent.crouch_held = false
	a.intent.move = Vector3.ZERO
	await sim(1.5)
	near(a.capsule_height(), 1.8, 0.01, "sai do deslize de pé")
	return true


func t_low_ceiling_keeps_crouch() -> bool:
	var g: Variant = await _gym()
	g.block(Vector3(0, 1.8, -4), Vector3(4, 1.0, 3))     # vão de 1,3 m
	var a: Variant = g.actor(Vector3(0, 0.05, -4))
	a.locomotion.force_crouch()
	await sim(0.3)
	a.intent.crouch_pressed = true
	await sim(0.2)
	near(a.capsule_height(), 1.15, 0.01, "não levanta embaixo de laje baixa")
	return true


func t_ragdoll_falls_and_gets_up() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.5)
	a.go_ragdoll(Vector3(3, 2, 0))
	check(a.mode == 4, "vira ragdoll")
	await sim(0.1)
	var worst := 0.0
	var top := 0.0
	for i in 150:
		await physics_frame
		for b: Variant in a.ragdoll.bones:
			worst = maxf(worst, b.linear_velocity.length())
			top = maxf(top, b.global_position.y)
	check(worst < 14.0, "sem explosão de física (pico %.1f m/s)" % worst)
	check(top < 2.6, "altura plausível (%.2f)" % top)
	var c: Vector3 = a.ragdoll.center()
	check(c.y > 0.03 and c.y < 0.45, "quadril no chão (%.2f)" % c.y)
	check(a.ragdoll.can_recover(), "pode levantar")
	a.recover()
	await sim(0.1)
	check(a.mode == 5, "levantando")
	await sim(2.0)
	check(a.mode == 0, "voltou ao controle")
	near(a.global_position.y, 0.0, 0.05, "em pé no chão")
	check(Vector2(a.global_position.x - c.x, a.global_position.z - c.z).length() < 0.6, "levantou onde caiu")
	return true


## Mede os ângulos reais das juntas durante uma queda feia: nada pode dobrar ao contrário.
func t_joint_limits_hold() -> bool:
	var g: Variant = await _gym()
	for i in 10:
		g.block(Vector3(0, 2.7 - i * 0.3, -1.0 - i * 0.4), Vector3(3, 0.3, 0.4))
	var a: Variant = g.actor(Vector3(0, 3.0, 0))
	g.block(Vector3(0, 1.45, 0.5), Vector3(3, 2.9, 2.6))
	await sim(0.3)
	a.go_ragdoll(Vector3(0, 1, -5))
	var knee := [0.0, 0.0]
	var elbow := [0.0, 0.0]
	var hip := [0.0, 0.0]
	for i in 200:
		await physics_frame
		for s: String in ["l", "r"]:
			_range(knee, _bend(a, "thigh_" + s, "calf_" + s, Vector3.RIGHT))
			_range(hip, _bend(a, "pelvis", "thigh_" + s, Vector3.RIGHT))
			_range(elbow, _bend(a, "upperarm_" + s, "lowerarm_" + s, Vector3.DOWN if s == "l" else Vector3.UP))
	print("  joelho %s cotovelo %s quadril %s" % [knee, elbow, hip])
	check(knee[0] > -15.0 and knee[1] < 155.0, "joelho só dobra para trás")
	check(elbow[0] > -16.0 and elbow[1] < 160.0, "cotovelo só dobra para a frente")
	check(hip[0] > -140.0 and hip[1] < 40.0, "coxa dentro do alcance")
	check(knee[1] > 10.0, "joelho dobra de fato")
	return true


func _range(r: Array, v: float) -> void:
	r[0] = minf(r[0], v)
	r[1] = maxf(r[1], v)


## Ângulo (graus) da junta em torno de `axis`, no espaço de descanso.
func _bend(a: Variant, parent: String, child: String, axis: Vector3) -> float:
	var skel: Skeleton3D = a.skeleton
	var q := {}
	for b: Variant in a.ragdoll.bones:
		if b.name in [parent, child]:
			var rest: Quaternion = skel.get_bone_global_rest(b.bone_idx).basis.get_rotation_quaternion()
			q[String(b.name)] = b.global_basis.get_rotation_quaternion() * rest.inverse()
	var d: Quaternion = (q[parent].inverse() * q[child]).normalized()
	return rad_to_deg(2.0 * atan2(Vector3(d.x, d.y, d.z).dot(axis), d.w)) if d.w >= 0.0 \
		else rad_to_deg(2.0 * atan2(-Vector3(d.x, d.y, d.z).dot(axis), -d.w))


## Sem gravidade e com força total, os motores das juntas têm de reproduzir a pose do clipe.
func t_muscles_reach_animated_pose() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 3.0, 0))
	await sim(0.05)
	a.go_ragdoll()
	for b: Variant in a.ragdoll.bones:
		b.gravity_scale = 0.0
		b.linear_velocity = Vector3.ZERO
	a.intent.crouch_held = true         # encolhe: joelhos e braços bem dobrados
	await sim(2.5)
	var worst := 0.0
	var worst_name := ""
	for i: int in a.ragdoll.joints.size():
		var child: Variant = a.ragdoll.bones[i + 1]
		var parent: Variant = null
		for b: Variant in a.ragdoll.bones:
			if b.part.bone == child.part.parent:
				parent = b
		var now: Quaternion = parent.global_basis.get_rotation_quaternion().inverse() * child.global_basis.get_rotation_quaternion()
		var err := rad_to_deg(now.normalized().angle_to(a.ragdoll.targets[i]))
		print("    %s %.0f°" % [child.name, err])
		if err > worst:
			worst = err
			worst_name = child.name
	check(worst < 40.0, "músculos chegam perto da pose (pior: %s %.0f°)" % [worst_name, worst])
	return true


func t_big_fall_breaks_bones() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 12.0, 0))
	await sim(2.5)
	check(a.mode == 4, "queda de 12 m vira ragdoll")
	check(a.damage.total() > 0.05, "machuca (%.2f)" % a.damage.total())
	var b: Variant = g.actor(Vector3(6, 2.0, 0))
	await sim(1.5)
	check(b.mode == 0 and b.damage.total() == 0.0, "queda de 2 m não machuca")
	return true


func t_run_into_wall() -> bool:
	var g: Variant = await _gym()
	g.block(Vector3(0, 3, -12), Vector3(6, 6, 1))
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.2)
	a.intent.move = FWD
	a.intent.sprint = true
	await sim(1.9)
	check(a.mode == 4, "disparado contra a parede: cai")
	return true


func t_struck_by_heavy_body() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	var car: RigidBody3D = g.crate(Vector3(0, 0.75, 14), Vector3(1.8, 1.2, 4.0), 1100.0, 0.02)
	await sim(0.2)
	car.linear_velocity = Vector3(0, 0, -12)
	await sim(1.5)
	check(a.mode == 4, "atropelado vira ragdoll")
	check(a.ragdoll.center().z < -2.0 or a.ragdoll.center().y > 1.0, "arremessado (%s)" % a.ragdoll.center())
	check(a.damage.total() > 0.0, "machuca")
	check(car.linear_velocity.length() > 4.0 or car.global_position.z < 0.0, "o carro não para seco")
	return true


func t_seated_is_not_invulnerable() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	var car: RigidBody3D = g.crate(Vector3(0, 0.75, 14), Vector3(1.8, 1.2, 4.0), 1100.0, 0.02)
	a.sit_at(Transform3D(Basis(), Vector3(0, 0.45, 0)))
	await sim(0.5)
	check(a.mode == 6, "sentado")
	car.linear_velocity = Vector3(0, 0, -12)
	await sim(1.5)
	check(a.mode == 4, "atropelado sentado também cai")
	a.teleport(Transform3D(Basis(), Vector3(6, 0.05, 0)))
	var chair := Node3D.new()
	g.add_child(chair)
	chair.position = Vector3(6, 0.45, 0)
	a.sit_at(chair.global_transform, chair)
	await sim(0.5)
	check(a.mode == 6, "sentado na cadeira")
	chair.position.x += 0.6
	await sim(0.1)
	check(a.mode == 4, "puxaram a cadeira: cai")
	return true


func t_repeated_rides_keep_the_body_whole() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	var chair := Node3D.new()
	g.add_child(chair)
	for i in 4:
		# Trocar de pai (sentar no carro) com o ragdoll já montado e largado.
		a.go_ragdoll(Vector3(0, 3, -9))
		var top := 0.0
		for f in 90:
			await physics_frame
			if f > 2:
				for b: Variant in a.ragdoll.bones:
					top = maxf(top, b.linear_velocity.length())
		check(top < 18.0, "queda %d sem explosão (%.0f m/s)" % [i + 1, top])
		a.teleport(Transform3D(Basis(), Vector3(0, 0.05, 0)))
		a.reparent(chair if i % 2 == 0 else g, true)
		await sim(0.1)
	return true


func t_carry_and_throw() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	var box: RigidBody3D = g.crate(Vector3(0, 0.25, -0.75), Vector3(0.45, 0.45, 0.45), 8.0)
	await sim(0.4)
	a.intent.grab_pressed = true
	await sim(0.6)
	check(a.hands.is_busy(), "pegou")
	near(box.global_position.y, 1.12, 0.12, "segura na altura do peito")
	a.intent.move = FWD
	await sim(1.0)
	check(box.global_position.distance_to(a.global_position + Vector3.UP * 1.1) < 1.0, "carrega andando")
	a.intent.move = Vector3.ZERO
	await sim(0.4)
	a.intent.interact_pressed = true
	await sim(0.05)
	check(not a.hands.is_busy() and box.linear_velocity.length() > 5.0, "arremessa")
	return true


func t_push_heavy() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	var box: RigidBody3D = g.crate(Vector3(0, 0.6, -1.2), Vector3(1.2, 1.2, 1.2), 120.0)
	await sim(0.5)
	a.intent.grab_pressed = true
	await sim(0.2)
	check(a.hands.is_pushing(), "agarrou o pesado")
	var z := box.global_position.z
	a.intent.move = FWD
	await sim(1.5)
	check(box.global_position.z < z - 0.8, "empurra (%.2f m)" % (z - box.global_position.z))
	z = box.global_position.z
	a.intent.move = -FWD
	await sim(1.5)
	check(box.global_position.z > z + 0.8, "puxa (%.2f m)" % (box.global_position.z - z))
	return true


func t_state_roundtrip() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(2, 0.05, 1), 0.7)
	await sim(0.2)
	a.go_ragdoll(Vector3(3, 3, 0))
	await sim(1.5)
	var s: Dictionary = JSON.parse_string(JSON.stringify(a.serialize()))
	var b: Variant = g.actor(Vector3(20, 0.05, 0))
	b.apply_state(s)
	await sim(0.2)
	check(b.mode == 4 and b.ragdoll.center().distance_to(a.ragdoll.center()) < 0.3, "ragdoll salvo volta na mesma pose")
	return true


## Aparecer noutro lugar e pousar não é salto; correr e pular de verdade é.
func t_long_jump_counts_only_real_flight() -> bool:
	var got := []
	var ev: Node = root.get_node("Events")
	var on := func(_a: Node3D, id: StringName, v: float) -> void:
		if id == &"longjump": got.append(v)
	ev.connect("stunt", on)
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.1, 0))
	await sim(0.3)
	a.teleport(Transform3D(Basis(), Vector3(30, 0.6, 0)))
	await sim(0.6)
	check(got.is_empty(), "teletransporte não vira salto (%s)" % [got])
	a.intent.move = FWD
	a.intent.sprint = true
	await sim(1.2)
	a.velocity.y = 6.0
	await sim(1.6)
	check(got.size() == 1 and got[0] > 4.0 and got[0] < 14.0, "voo real conta uma vez (%s)" % [got])
	ev.disconnect("stunt", on)
	return true


func t_trampoline_bounces_actor() -> bool:
	var g: Variant = await _gym()
	var t: Node3D = (load("res://src/world/prop_factory.gd") as GDScript).call("create", "trampolim")
	check(t != null, "existe trampolim no catálogo")
	if t == null:
		return true
	t.position = Vector3(0, 0.0, 0)
	g.add_child(t)
	var a: Variant = g.actor(Vector3(0, 5.0, 0))
	var top := 0.0
	var bounced := false
	for i in 240:
		await physics_frame
		if a.velocity.y > 3.0: bounced = true
		if bounced: top = maxf(top, a.global_position.y)
	check(bounced and top > 2.0 and a.mode == 0, "quica em pé (altura %.1f, modo %d)" % [top, a.mode])
	return true


func t_fan_drags_standing_actor() -> bool:
	var g: Variant = await _gym()
	var fan: Node3D = (load("res://src/world/prop_factory.gd") as GDScript).call("create", "ventilador")
	g.add_child(fan)
	var a: Variant = g.actor(Vector3(0, 0.05, -2))
	await sim(2.0)
	check(a.global_position.z < -3.5 and a.mode == 0, "o vento arrasta quem está de pé (z=%.1f)" % a.global_position.z)
	fan.get("mechanism").active = false
	var z: float = a.global_position.z
	await sim(1.0)
	near(a.global_position.z, z, 0.05, "desligado, solta")
	return true


func t_emotes_all_play_and_break() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.4)
	var bad := []
	for def: Dictionary in root.get_node("Catalog").call("all", "emotes"):
		a.play_emote(def.id)
		await sim(0.1)
		if a.mode != 1 or (def.has("expr") and a.model.expression != def.expr):
			bad.append(def.id)
		a.stop_emote()
		await physics_frame
	check(bad.is_empty(), "todo emote toca com a expressão dele (%s)" % [bad])
	a.play_emote("danca_passinho")
	await sim(0.5)
	check(a.mode == 1, "está dançando")
	a.intent.move = FWD
	await sim(0.4)
	check(a.mode == 0 and a.locomotion.speed() > 1.0 and a.model.expression == "neutro", "andar interrompe a dança")
	a.intent.move = Vector3.ZERO
	await sim(0.8)
	a.play_emote("danca_passinho")
	await sim(0.3)
	check(a.mode == 1, "voltou a dançar")
	a.go_ragdoll(Vector3(2, 3, 0))
	check(a.mode == 4 and a.model.expression == "susto", "golpe derruba no meio da dança")
	return true


func t_ejected_driver_stands_upright() -> bool:
	var g: Variant = await _gym()
	g.block(Vector3(0, 1.5, -14), Vector3(10, 3, 1))
	var v: Variant = (load("res://src/vehicles/vehicle.gd") as GDScript).call("create", "compacto")
	v.position = Vector3(0, 0.05, 0)
	g.add_child(v)
	var a: Variant = g.actor(Vector3(3, 0.1, 0))
	a.enter_vehicle(v)
	await sim(0.5)
	v.linear_velocity = Vector3(0, 0, -17)
	var roof := 0.0
	for i in 90:
		await physics_frame
		if a.mode == 4:
			var head: Vector3 = v.to_local(a.ragdoll.bones[3].global_position)
			if head.z > -0.3:
				roof = maxf(roof, head.y)
	check(a.mode == 4 and roof < 1.36, "sai sem furar o teto (cabeça a %.2f m)" % roof)
	await sim(8.0)
	check(a.mode == 0 and a.global_basis.y.y > 0.999, "levanta reto (modo %d, prumo %.3f)" % [a.mode, a.global_basis.y.y])
	return true


## Empurra de 8 lados e conta quem ficou em pé. Devolve [em pé, caídos, pico de velocidade].
func _shove_ring(force: float) -> Array:
	var g: Variant = await _gym()
	var all := []
	for i in 8:
		var a: Variant = g.actor(Vector3((i % 4) * 6.0 - 9.0, 0.05, (i / 4) * 6.0 - 3.0))
		all.append(a)
	await sim(0.4)
	for i in 8:
		all[i].go_ragdoll(Vector3(force, 0, 0).rotated(Vector3.UP, i * TAU / 8.0), all[i].global_position + Vector3.UP * 1.3)
	var peak := 0.0
	var down := {}
	for f in 200:
		await physics_frame
		for i in 8:
			if all[i].mode != 4:
				continue
			for b: Variant in all[i].ragdoll.bones:
				peak = maxf(peak, b.linear_velocity.length())
			if all[i].ragdoll.center().y < 0.4:
				down[i] = true
	var up := 0
	for a: Variant in all:
		if a.mode == 0 and absf(a.global_position.y) < 0.06:
			up += 1
	return [up, down.size(), peak]


func t_light_push_is_caught_by_steps() -> bool:
	var r: Array = await _shove_ring(2.0)
	check(r[0] >= 7, "empurrão leve: se equilibra (%d de 8)" % r[0])
	check(r[2] < 12.0, "sem explosão (pico %.1f m/s)" % r[2])
	return true


func t_hard_push_knocks_down() -> bool:
	var r: Array = await _shove_ring(4.8)
	check(r[1] >= 7, "empurrão forte: cai (%d de 8)" % r[1])
	check(r[2] < 16.0, "sem explosão (pico %.1f m/s)" % r[2])
	return true


## Caindo de frente, as mãos chegam ao chão antes do peito e da cabeça.
func t_hands_break_the_fall() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.4)
	a.go_ragdoll(FWD * 4.8, a.global_position + Vector3.UP * 1.3)
	var hand := -1
	var chest := -1
	for i in 150:
		await physics_frame
		for b: Variant in a.ragdoll.bones:
			if b.touching and hand < 0 and String(b.name).get_slice("_", 0) in ["hand", "lowerarm"]:
				hand = i
			if b.touching and chest < 0 and String(b.name) in ["spine_03", "Head"]:
				chest = i
	check(hand >= 0 and (chest < 0 or hand <= chest), "mãos no passo %d, peito no %d" % [hand, chest])
	return true


## Apagado não reage: nenhum músculo puxa.
func t_unconscious_is_limp() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.4)
	a.go_ragdoll(FWD * 2.0)
	check(a.ragdoll.reflex.is_balancing(), "consciente tenta se equilibrar")
	a.ragdoll._knock = 1.0
	await sim(0.2)
	check(not a.ragdoll.reflex.is_balancing() and a.ragdoll.reflex.act == 0, "apagado: corpo mole")
	await sim(1.0)
	check(a.ragdoll.center().y < 0.45, "e cai (%.2f)" % a.ragdoll.center().y)
	return true


## Depois de um tombo feio ele levanta com dor, e a dor passa.
func t_soreness_shows_and_fades() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	await sim(0.4)
	a.go_ragdoll(Vector3(3, 2, 0))
	await sim(2.6)
	a.ragdoll.reflex.hurt(&"pernas_e", 8.0)
	a.recover()
	await sim(2.4)
	check(a.mode == 0, "de pé")
	check(a.body_mod.sore.left > 0.0 and a.body_mod.sore.region == &"pernas_e", "sente a perna (%.1f s)" % a.body_mod.sore.left)
	await sim(6.0)
	check(a.body_mod.sore.left <= 0.0, "a dor passa")
	return true


func t_grab_button_shoves_people() -> bool:
	var g: Variant = await _gym()
	var a: Variant = g.actor(Vector3(0, 0.05, 0))
	var b: Variant = g.actor(Vector3(0, 0.05, -1.0))
	var c: Variant = g.actor(Vector3(0, 0.05, 1.0))
	await sim(0.4)
	a.intent.grab_pressed = true
	await sim(0.1)
	check(b.mode == 4 and b.ragdoll.reflex.is_balancing(), "quem está na frente leva o empurrão e se equilibra")
	check(c.mode == 0, "quem está atrás não")
	await sim(3.0)
	check(b.global_position.z < -1.4, "andou para trás (%.2f)" % b.global_position.z)
	check(a.body_mod.hand_target.is_empty() and a.mode == 0, "as mãos voltam")
	return true
