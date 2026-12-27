class_name TrailerBody
extends RigidBody3D
## Semirreboque ou parte traseira do ônibus articulado. A origem fica no chão,
## embaixo do pino. Não tem vontade própria: quem puxa chama `pull_along`.

var params: VehicleParams
var chassis := Chassis.new()
var truck: DriveBody
var _before := Vector3.ZERO       ## Velocidade antes do choque, para o relato da batida.


func couple(p: VehicleParams, puller: DriveBody) -> void:
	truck = puller
	params = p
	top_level = true                 # Filho na árvore, mas solto na física.
	p.apply_to(self)
	set_meta(&"kind", &"truck")
	chassis.setup(p, get_rid())
	chassis.reset()


## Um passo do reboque com a pressão de freio do cavalo e o torque da junta.
func pull_along(space: PhysicsDirectSpaceState3D, service: float, park: float, joint_torque: Vector3, dt: float) -> void:
	for w in chassis.wheels:
		w.brake = service * w.brake_max
		w.park = park * w.park_max
	_before = linear_velocity
	var here := global_transform
	chassis.sense(space, here, _before, angular_velocity, dt)
	chassis.push(here, _before, 0.0, dt)
	apply_central_force(chassis.force)
	apply_torque(chassis.torque + joint_torque)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	for i in state.get_contact_count():
		if state.get_contact_collider_object(i) != truck:
			truck.report_hit(state, i, _before)
