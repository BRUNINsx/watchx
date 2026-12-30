extends SandboxTestBase
## Mão física: chega, estabiliza, não atravessa parede, congela, arremessa.


## A Mão sem a ferramenta por cima, que apontaria o alvo para a mira.
func _bare_gun() -> Variant:
	rig.mode.select_tool("select")
	return rig.mode.gun


func t_reaches_target_and_settles() -> bool:
	await open()
	var gun: Variant = _bare_gun()
	for id: String in ["t_caixa", "t_bloco"]:
		var e: RigidBody3D = rig.prop(id, Vector3(0, 0.6, 0))
		await sim(0.5)
		gun.grab(e, e, e.global_position)
		gun.target = Vector3(4, 5, 3)
		await sim(2.0)
		near(e.global_position.distance_to(gun.target), 0.0, 0.05, "%s chega ao alvo" % id)
		near(e.linear_velocity.length(), 0.0, 0.05, "%s para sem tremer" % id)
		gun.release()
	await close()
	return true


func t_rotation_follows() -> bool:
	await open()
	var gun: Variant = _bare_gun()
	var e: RigidBody3D = rig.prop("t_viga", Vector3(0, 0.6, 0))
	gun.grab(e, e, e.global_position)
	gun.target = Vector3(0, 3, 0)
	gun.target_basis = Basis(Vector3.UP, 1.2) * Basis(Vector3.RIGHT, 0.7)
	await sim(1.5)
	near(e.global_basis.get_rotation_quaternion().angle_to(gun.target_basis.get_rotation_quaternion()), 0.0, 0.02, "orientação chega ao pedido")
	near(e.angular_velocity.length(), 0.0, 0.05, "sem girar sozinho")
	await close()
	return true


func t_does_not_cross_wall() -> bool:
	await open()
	var gun: Variant = _bare_gun()
	for id: String in ["t_caixa", "t_bloco"]:
		var e: RigidBody3D = rig.prop(id, Vector3(0, 2, -10))
		gun.grab(e, e, e.global_position)
		# Alvo muito além da parede (z = -20), puxando na velocidade máxima.
		gun.target = Vector3(0, 2, -60)
		await sim(3.0)
		check(e.global_position.z > -20.0, "%s fica do lado de cá da parede (z=%.2f)" % [id, e.global_position.z])
		gun.release()
		rig.mode.world.remove(rig.mode.world.uid_of(e))
	await close()
	return true


func t_ragdoll_joints_survive() -> bool:
	await open()
	var gun: Variant = _bare_gun()
	var a: Variant = rig.actor(Vector3(0, 0.1, 0))
	a.go_ragdoll(Vector3.ZERO, Vector3.INF, 60.0)
	await sim(1.0)
	var hand: RigidBody3D = rig.bone(a, "hand_r")
	var chest: RigidBody3D = rig.bone(a, "spine_03")
	gun.grab(a, hand, hand.global_position)
	var worst := 0.0
	for goal: Vector3 in [Vector3(3, 6, 0), Vector3(-4, 5, 2), Vector3(0, 7, -4)]:
		gun.target = goal
		for i in 90:
			await physics_frame
			worst = maxf(worst, hand.global_position.distance_to(chest.global_position))
	near(hand.global_position.distance_to(Vector3(0, 7, -4)), 0.0, 0.1, "mão segura o corpo inteiro no alvo")
	check(worst < 0.95, "junta não estica (máximo %.2f m, braço esticado 0,79)" % worst)
	# Ele se debate até cansar; só então o balanço morre.
	await sim(1.0)
	near(chest.linear_velocity.length(), 0.0, 0.6, "corpo pendurado para de balançar")
	await close()
	return true


func t_aim_grab_freeze_and_throw() -> bool:
	await open()
	var m: Variant = rig.mode
	var e: RigidBody3D = rig.prop("t_caixa", Vector3(0, 0.26, 0))
	await sim(0.5)
	rig.look(Vector3(0, 1.5, 6), Vector3(0, 0.26, 0))
	await press("tool_primary")
	check(m.gun.is_holding() and m.gun.entity == e, "toque rápido pega e trava na mão")
	rig.look(Vector3(0, 1.5, 6), Vector3(0, 3.0, 0))
	await sim(1.0)
	check(e.global_position.y > 2.0, "sobe com a mira (y=%.2f)" % e.global_position.y)
	await press("tool_secondary")
	check(not m.gun.is_holding() and e.freeze, "congelar solta e prende no ar")
	var at := e.global_position
	await sim(1.0)
	near(e.global_position.distance_to(at), 0.0, 0.001, "congelado não cai")
	rig.look(Vector3(0, 1.5, 6), e.global_position)
	await press("tool_primary")
	check(m.gun.is_holding() and not e.freeze, "pegar descongela")
	m.tool.action("throw", true)
	await physics_frame
	await physics_frame
	check(e.linear_velocity.length() > 12.0, "arremesso sai rápido (%.1f m/s)" % e.linear_velocity.length())
	await close()
	return true


func t_hold_releases_with_gesture_speed() -> bool:
	await open()
	var m: Variant = rig.mode
	var e: RigidBody3D = rig.prop("t_caixa", Vector3(0, 0.26, 0))
	await sim(0.3)
	rig.look(Vector3(0, 1.5, 6), Vector3(0, 0.26, 0))
	Input.action_press("tool_primary")
	await sim(0.5)
	check(m.gun.is_holding(), "segurando")
	for i in 20:
		rig.look(Vector3(0, 1.5, 6), Vector3(i * 0.3, 2.0, 0))
		await physics_frame
	Input.action_release("tool_primary")
	await process_frame
	await process_frame
	check(not m.gun.is_holding(), "segurar e soltar larga o objeto")
	check(e.linear_velocity.x > 5.0, "leva a velocidade do gesto (%.1f m/s)" % e.linear_velocity.x)
	await close()
	return true


func t_snap_angles() -> bool:
	await open()
	var m: Variant = rig.mode
	var e: RigidBody3D = rig.prop("t_viga", Vector3(0, 0.2, 0))
	await sim(0.3)
	rig.look(Vector3(0, 1.5, 6), Vector3(0, 0.2, 0))
	await press("tool_primary")
	m.tool.action("snap", true)
	m.tool.look(Vector2(0.31, 0.1))
	rig.look(Vector3(0, 1.5, 6), Vector3(0, 3, 0))
	await sim(1.5)
	var yaw := rad_to_deg(e.global_basis.get_euler().y)
	near(absf(yaw - snappedf(yaw, 45.0)), 0.0, 1.5, "encaixe de 45° (%.1f°)" % yaw)
	await close()
	return true


func t_standing_actor_becomes_ragdoll_when_grabbed() -> bool:
	await open()
	var m: Variant = rig.mode
	var a: Variant = rig.actor(Vector3(0, 0.1, 0))
	await sim(0.3)
	rig.look(Vector3(0, 1.5, 6), Vector3(0, 1.2, 0))
	await press("tool_primary")
	await sim(0.3)
	check(m.gun.is_holding() and m.gun.entity == a, "pega o personagem em pé pelo osso mais perto")
	await press("tool_primary")
	check(not m.gun.is_holding(), "solta")
	await sim(5.0)
	check(a.mode != 4, "volta a levantar depois de solto")
	await close()
	return true
