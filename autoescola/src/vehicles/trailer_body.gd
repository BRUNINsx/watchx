class_name TrailerBody
extends RigidBody3D
## Reboque ou parte traseira do ônibus articulado. Origem no chão, embaixo do
## pino. Não decide nada: o cavalo chama `step` e repassa os freios.

var params: VehicleParams
var gearset := RunningGear.new()
var truck: DriveBody
var _last_vel := Vector3.ZERO


func setup(p: VehicleParams, owner_body: DriveBody) -> void:
	params = p
	truck = owner_body
	top_level = true
	mass = p.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = p.com
	inertia = p.inertia
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.05
	collision_layer = Layers.VEHICLES
	collision_mask = Layers.MASK_VEHICLE
	contact_monitor = true
	max_contacts_reported = 4
	set_meta(&"kind", &"truck")
	gearset.setup(p, get_rid())
	gearset.reset()


func step(space: PhysicsDirectSpaceState3D, brake: float, park: float, extra: Vector3, dt: float) -> void:
	var xf := global_transform
	for w in gearset.wheels:
		w.brake_torque = brake * w.brake_max
		w.park_torque = park * w.park_max
	gearset.begin(space, xf, linear_velocity, angular_velocity, dt)
	gearset.finish(xf, linear_velocity, 0.0, dt)
	apply_central_force(gearset.force)
	apply_torque(gearset.torque + extra)
	_last_vel = linear_velocity


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	for i in state.get_contact_count():
		if state.get_contact_collider_object(i) != truck:
			truck.report_hit(state, i, _last_vel)
