extends SandboxTestBase
## Ligações: solda mantém a distância, corda limita, elástico puxa, dobradiça
## gira, eixo tem motor, e tudo isso aguenta congelar e excluir.


func _two(gap := 0.6) -> Array:
	return [rig.prop("t_caixa", Vector3(0, 3, 0)), rig.prop("t_caixa", Vector3(gap, 3, 0))]


func _link(type: String, a: Node3D, pa: Vector3, b: Node3D, pb: Vector3, axis := Vector3.UP, motor := 0.0) -> Variant:
	return rig.mode.links.connect_bodies(type, a, pa, b, pb, axis, motor)


func t_weld_keeps_distance() -> bool:
	await open()
	var pair := _two()
	_link("weld", pair[0], Vector3(0.3, 3, 0), pair[1], Vector3(0.3, 3, 0))
	var rel: Transform3D = pair[0].global_transform.affine_inverse() * pair[1].global_transform
	pair[0].apply_impulse(Vector3(30, 10, 45), Vector3(0.1, 0.2, 0))
	var worst := 0.0
	for i in 240:
		await physics_frame
		var now: Transform3D = pair[0].global_transform.affine_inverse() * pair[1].global_transform
		worst = maxf(worst, now.origin.distance_to(rel.origin))
	check(worst < 0.03, "solda não abre depois de tombo (pior %.3f m)" % worst)
	await close()
	return true


func t_weld_to_frozen_holds_heavy() -> bool:
	await open()
	var top: Variant = rig.prop("t_bloco", Vector3(0, 6, 0))
	rig.mode.world.uid_of(top)
	load("res://src/sandbox/core/sandbox_item.gd").set_frozen(top, true)
	var hang: RigidBody3D = rig.prop("t_bloco", Vector3(0, 4.9, 0))
	_link("weld", hang, Vector3(0, 5.45, 0), top, Vector3(0, 5.45, 0))
	await sim(3.0)
	near(hang.global_position.y, 4.9, 0.02, "bloco de 400 kg pendurado num congelado não cede")
	await close()
	return true


func t_rope_limits() -> bool:
	await open()
	var weight: RigidBody3D = rig.prop("t_bloco", Vector3(0, 6, 0))
	var l: Variant = _link("rope", weight, Vector3(0, 6.5, 0), null, Vector3(0, 8, 0))
	near(l.length, 1.5, 0.001, "corda nasce com a distância entre os pontos")
	var worst := 0.0
	weight.linear_velocity = Vector3(6, 0, 0)
	for i in 300:
		await physics_frame
		worst = maxf(worst, l.anchor_a().distance_to(l.anchor_b()))
	check(worst < 1.62, "pêndulo pesado não passa do comprimento (pior %.3f de 1,5 m)" % worst)
	# Frouxa: perto do ponto, cai livre até esticar.
	weight.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 7.2, 0)))
	await sim(0.1)
	check(weight.linear_velocity.y < -0.5, "frouxa não segura")
	await close()
	return true


func t_rope_between_bodies_tows() -> bool:
	await open()
	var car: RigidBody3D = rig.car(Vector3(0, 0.05, 0))
	var box: RigidBody3D = rig.prop("t_caixa", Vector3(0, 0.26, 5))
	await sim(0.5)
	var l: Variant = _link("rope", box, box.global_position, car, car.global_position + Vector3(0, 0.3, 1.9))
	car.linear_velocity = Vector3(0, 0, -12)
	var worst := 0.0
	for i in 90:
		await physics_frame
		worst = maxf(worst, l.anchor_a().distance_to(l.anchor_b()) - l.length)
	check(box.global_position.z < 3.5, "carro reboca a caixa (z=%.2f)" % box.global_position.z)
	check(worst < 0.25, "corda estica pouco no tranco (%.3f m)" % worst)
	await close()
	return true


func t_elastic_pulls_back() -> bool:
	await open()
	var e: RigidBody3D = rig.prop("t_caixa", Vector3(0, 7, 0))
	var l: Variant = _link("elastic", e, e.global_position, null, Vector3(0, 8, 0))
	e.linear_velocity = Vector3(0, -8, 0)
	var longest := 0.0
	for i in 60:
		await physics_frame
		longest = maxf(longest, l.anchor_a().distance_to(l.anchor_b()))
	check(longest > 1.6, "estica (%.2f m)" % longest)
	await sim(12.0)
	var rest: float = l.anchor_a().distance_to(l.anchor_b())
	check(rest > 1.05 and rest < 1.8 and e.linear_velocity.length() < 0.6, "assenta esticado pelo peso (%.2f m)" % rest)
	await close()
	return true


func t_hinge_swings_and_axle_spins() -> bool:
	await open()
	var item: Variant = load("res://src/sandbox/core/sandbox_item.gd")
	var post: Variant = rig.prop("t_bloco", Vector3(0, 3, 0))
	item.set_frozen(post, true)
	var door: RigidBody3D = rig.prop("t_viga", Vector3(2.1, 3, 0))
	_link("hinge", door, Vector3(0.6, 3, 0), post, Vector3(0.6, 3, 0), Vector3.UP)
	door.apply_impulse(Vector3(0, 0, 120), Vector3(1.4, 0, 0))
	await sim(0.6)
	check(absf(door.global_position.z) > 0.4, "porta gira (z=%.2f)" % door.global_position.z)
	near(door.global_position.y, 3.0, 0.05, "sem cair do batente")
	near(Vector2(door.global_position.x - 0.6, door.global_position.z).length(), 1.5, 0.05, "raio constante")

	var hub: Variant = rig.prop("t_bloco", Vector3(10, 3, 0))
	item.set_frozen(hub, true)
	var wheel: RigidBody3D = rig.prop("t_bloco", Vector3(11.2, 3, 0))
	var l: Variant = _link("axle", wheel, Vector3(10.6, 3, 0), hub, Vector3(10.6, 3, 0), Vector3.RIGHT, 10.0)
	await sim(3.0)
	near(absf(wheel.angular_velocity.x), 10.0, 0.6, "motor chega à rotação pedida")
	var sense := signf(wheel.angular_velocity.x)
	l.set_motor(-10.0)
	await sim(3.0)
	near(wheel.angular_velocity.x, -10.0 * sense, 0.6, "inverter muda o sentido")
	await close()
	return true


func t_removing_a_body_drops_its_links() -> bool:
	await open()
	var pair := _two()
	_link("weld", pair[0], Vector3(0.3, 3, 0), pair[1], Vector3(0.3, 3, 0))
	_link("rope", pair[0], Vector3(0, 3, 0), null, Vector3(0, 6, 0))
	check(rig.mode.links.all().size() == 2, "duas ligações")
	rig.mode.world.remove(rig.mode.world.uid_of(pair[0]))
	await sim(0.2)
	check(rig.mode.links.all().is_empty(), "excluir a peça solta as ligações dela")
	check(pair[1].global_position.y < 3.0, "a outra ponta cai livre")
	await close()
	return true


func t_link_tool_flow() -> bool:
	await open()
	var m: Variant = rig.mode
	var a: Variant = rig.prop("t_caixa", Vector3(0, 0.26, 0))
	rig.prop("t_caixa", Vector3(1, 0.26, 0))
	await sim(0.3)
	m.select_tool("weld")
	rig.look(Vector3(0.5, 1.5, 4), Vector3(0, 0.26, 0))
	await press("tool_primary")
	check(m.links.all().is_empty(), "primeiro ponto só marca")
	rig.look(Vector3(0.5, 1.5, 4), Vector3(1, 0.26, 0))
	await press("tool_primary")
	check(m.links.all().size() == 1 and m.links.all()[0].type == "weld", "segundo ponto solda")
	check(m.links.group_of(m.world.uid_of(a)).size() == 2, "viram um conjunto")
	rig.look(Vector3(0.5, 1.5, 4), Vector3(0, 0.26, 0))
	await press("tool_secondary")
	check(m.links.all().is_empty(), "soltar tira a ligação")
	m.undo_last()
	check(m.links.all().size() == 1, "desfazer devolve a solda")
	await close()
	return true
