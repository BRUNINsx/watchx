class_name TestBaseFisica
extends TestBase
## Base dos testes de veículo: pista plana ou em rampa e atalhos de direção.
## (O nome começa com test_base para o run.sh não tratar como teste.)

var ground: StaticBody3D


## Pista de 4 x 12 km. `slope` = subida no sentido -Z (0,12 = 12%).
func track(slope := 0.0, surface := &"asphalt") -> void:
	if ground:
		ground.free()
	ground = StaticBody3D.new()
	ground.collision_layer = 1
	ground.set_meta("surface", surface)
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(4000, 4, 12000)
	c.shape = b
	c.position.y = -2.0
	ground.add_child(c)
	root.add_child(ground)
	ground.rotation.x = atan(slope)


func spawn(id: String, z := 0.0, with_art := false) -> SimVehicle:
	(load("res://src/vehicles/vehicle_visual_link.gd") as GDScript).set("enabled", with_art)
	var v := SimVehicle.create(id)
	root.add_child(v)
	v.place(Transform3D(ground.global_basis, ground.global_basis * Vector3(0, 0, z)))
	if v.is_moto():
		v.helmet = true
	return v


func weather(rain: float) -> void:
	root.get_node("Climate").set_state(12.0, rain, 0.0)


## Liga e deixa pronto para sair: D no automático, 1ª com a embreagem no fundo no manual.
func ready_to_go(v: SimVehicle, g := 1) -> void:
	v.input.brake = 1.0
	v.input.clutch = 1.0
	await sim(0.5)
	v.start_engine()
	await sim(0.5)
	if v.has_selector():
		v.set_selector(&"R" if g < 0 else &"D")
	elif v.shifts_by_hand():
		v.shift_to(g)
	v.handbrake = 0.0
	await sim(0.3)


func ids() -> Array[String]:
	return root.get_node("Catalog").ids("vehicles")


## Distância percorrida para a frente desde `from`.
func along(v: SimVehicle, from: Vector3) -> float:
	return (v.global_position - from).dot(-ground.global_basis.z)


## Freia com tudo a partir da velocidade dada e devolve os metros até parar.
func brake_distance(v: SimVehicle, kmh: float) -> float:
	push_to(v, kmh)
	v.input.throttle = 0.0
	v.input.clutch = 1.0
	await sim(0.1)
	push_to(v, kmh)
	var from := v.global_position
	v.input.brake = 1.0
	v.input.front_brake = 1.0
	for i in 900:
		await physics_frame
		if absf(v.forward_speed) < 0.1 or v.fallen:
			break
	return along(v, from)


## Põe o veículo (e o reboque) já rodando.
func push_to(v: SimVehicle, kmh: float) -> void:
	var vel := -v.global_basis.z * kmh / 3.6
	v.linear_velocity = vel
	v.chassis.reset()
	for w in v.chassis.wheels:
		w.spin = kmh / 3.6 / w.radius
	if v.trailer_body:
		v.trailer_body.linear_velocity = vel
		for w in v.trailer_body.chassis.wheels:
			w.spin = kmh / 3.6 / w.radius
