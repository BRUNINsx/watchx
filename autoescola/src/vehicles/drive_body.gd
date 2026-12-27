class_name DriveBody
extends SimVehicle
## Corpo dirigível de carro, caminhão e ônibus: junta suspensão, pneus, motor e
## comandos, e publica as leituras do contrato SimVehicle.

const FELL_TIME := 0.35
const HIT_COOLDOWN := 0.8

var params: VehicleParams
var gearset := RunningGear.new()
var power: Powertrain
var visual: VehicleVisualLink
var _brake := 0.0                 ## Pressão do freio já com o atraso do ar.
var _air := 0.0
var _side_slip := 0.0
var _down_time := 0.0
var _last_vel := Vector3.ZERO
var _hit_at: Dictionary = {}      ## id do corpo -> instante (ms) da última batida.
var _space: PhysicsDirectSpaceState3D


func setup(p: VehicleParams, train: Powertrain) -> void:
	params = p
	power = train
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
	continuous_cd = false
	gearset.setup(p, get_rid())
	gearset.reset()
	surfaces.resize(p.wheels.size())
	surfaces.fill(&"asphalt")
	power.stalled.connect(_on_stalled)
	power.gear_changed.connect(func(g: int) -> void: gear = g; gear_changed.emit(g))
	power.gear_grind.connect(func() -> void: gear_grind.emit())
	if power is PowerElectric:
		(power as PowerElectric).set_regen(_total_mass() * p.wheels[0].radius)
	gear = power.gear
	selector = power.selector


func _total_mass() -> float:
	return mass


func _physics_process(dt: float) -> void:
	var xf := global_transform
	var vel := linear_velocity
	var ang := angular_velocity
	forward_speed = -(vel + ang.cross(xf.origin - xf * params.com)).dot(xf.basis.z)
	speed_kmh = absf(forward_speed) * 3.6
	if _space == null:
		_space = get_world_3d().direct_space_state
	_steer(dt, xf, vel)
	_apply_brakes(dt)
	gearset.begin(_space, xf, vel, ang, dt)
	var thr := 0.0 if fallen else clampf(input.throttle, 0.0, 1.0)
	var drive := power.solve(gearset.driven_a, gearset.driven_b, gearset.driven_spin, thr, _brake, clampf(input.clutch, 0.0, 1.0), forward_speed, dt)
	gearset.finish(xf, vel, drive, dt)
	var torque := gearset.torque
	if params.esc:
		torque += _stability(xf.basis.y, ang)
	apply_central_force(gearset.force)
	apply_torque(torque + _extra_torque(xf, vel, ang, dt))
	_publish()
	_check_fall(xf, dt)
	_last_vel = vel


func _steer(dt: float, xf: Transform3D, vel: Vector3) -> void:
	var target := clampf(input.steer, -1.0, 1.0) * params.steer_limit(forward_speed)
	if params.esc and forward_speed > 5.0:
		# Contraesterço leve quando o carro começa a escapar de lado.
		_side_slip = atan2(vel.dot(xf.basis.x), forward_speed)
		target = clampf(target + clampf(_side_slip * 0.5, -0.35, 0.35), -params.max_steer, params.max_steer)
	steer_angle = move_toward(steer_angle, target, params.max_steer / params.steer_time * dt)
	gearset.steer_wheels(steer_angle)


## Pedal que faz o volante girar esta curvatura (1/m, + direita).
func steer_for(curvature: float) -> float:
	return clampf(atan(params.wheelbase * curvature) / params.steer_limit(forward_speed), -1.0, 1.0)


func _apply_brakes(dt: float) -> void:
	var pedal := clampf(input.brake, 0.0, 1.0)
	# Freio a ar: a pressão viaja pelos tubos antes de chegar à câmara.
	_air = move_toward(_air, pedal, dt / maxf(params.brake_delay, 0.001))
	_brake = lerpf(_brake, _air, 1.0 - exp(-dt / maxf(params.brake_lag, 0.001)))
	if _brake < 0.004 and pedal == 0.0:
		_brake = 0.0
	var pawl := power.parked() and absf(forward_speed) < 1.2
	for w in gearset.wheels:
		w.brake_torque = _brake * w.brake_max
		w.park_torque = handbrake * w.park_max
		if pawl and w.drive > 0.0:
			w.park_torque = maxf(w.park_torque, w.static_load * w.radius * 0.8)


## Amortece a guinada que o motorista não pediu (controle de estabilidade).
func _stability(up: Vector3, ang: Vector3) -> Vector3:
	if absf(forward_speed) < 5.0 or handbrake > 0.2 or gearset.on_ground < 3:
		return Vector3.ZERO
	var wanted := -forward_speed * tan(steer_angle) / params.wheelbase
	var top := VehicleParams.G * params.grip / absf(forward_speed)
	return up * ((clampf(wanted, -top, top) - ang.dot(up)) * params.inertia.y * 1.4)


## Gancho da moto (equilíbrio) e do conjunto articulado (junta).
func _extra_torque(_xf: Transform3D, _vel: Vector3, _ang: Vector3, _dt: float) -> Vector3:
	return Vector3.ZERO


func _publish() -> void:
	engine_on = power.on
	rpm = power.rpm()
	energy_level = power.level
	regen = power.regen
	engine_load = power.engine.load if power.engine else clampf(input.throttle, 0.0, 1.0)
	wheels_on_ground = gearset.on_ground
	var worst := 0.0
	for i in gearset.wheels.size():
		var w := gearset.wheels[i]
		surfaces[i] = w.surface
		if w.grounded and speed_kmh > 2.0 or absf(w.spin * w.radius) > 3.0:
			worst = maxf(worst, w.slip)
	# Até 90% do pico o pneu trabalha calado.
	tire_slip = clampf((worst - 0.9) / 1.6, 0.0, 1.0)


func _check_fall(xf: Transform3D, dt: float) -> void:
	if fallen:
		return
	_down_time = _down_time + dt if xf.basis.y.y < 0.4 else 0.0
	if _down_time > FELL_TIME:
		_fall()


func _fall() -> void:
	fallen = true
	if engine_on:
		stop_engine()
	fell.emit()


func _on_stalled() -> void:
	engine_on = false
	stalled.emit()
	engine_changed.emit(false)


# --- Ações ------------------------------------------------------------------------

func start_engine() -> bool:
	if power.on or fallen or not power.start():
		return false
	engine_on = true
	engine_changed.emit(true)
	return true


func stop_engine() -> void:
	if not power.on:
		return
	power.stop()
	engine_on = false
	engine_changed.emit(false)


func shift_to(g: int) -> bool:
	return power.shift_to(g, input.clutch, forward_speed)


func set_selector(s: StringName) -> bool:
	if not power.set_selector(s, input.brake, forward_speed):
		return false
	selector = s
	return true


func place(xf: Transform3D) -> void:
	super(xf)
	fallen = false
	_down_time = 0.0
	steer_angle = 0.0
	_last_vel = Vector3.ZERO
	forward_speed = 0.0
	speed_kmh = 0.0
	tire_slip = 0.0
	gearset.reset()
	if has_clutch():
		power._set_gear(0)


func part(part_name: StringName) -> Node3D:
	return visual.part(part_name) if visual else null


# --- Medidas ----------------------------------------------------------------------

func front_point() -> Vector3:
	return global_transform * Vector3(0, 0, params.body_z - params.size.z * 0.5)


func rear_point() -> Vector3:
	return global_transform * Vector3(0, 0, params.body_z + params.size.z * 0.5)


func corners() -> PackedVector3Array:
	return corners_of(global_transform, params)


static func corners_of(xf: Transform3D, p: VehicleParams) -> PackedVector3Array:
	var x := p.size.x * 0.5
	var f := p.body_z - p.size.z * 0.5
	var r := p.body_z + p.size.z * 0.5
	return PackedVector3Array([xf * Vector3(-x, 0, f), xf * Vector3(x, 0, f), xf * Vector3(-x, 0, r), xf * Vector3(x, 0, r)])


# --- Batidas ----------------------------------------------------------------------

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	for i in state.get_contact_count():
		report_hit(state, i, _last_vel)


## `speed` do sinal em m/s: velocidade do choque antes do impacto.
func report_hit(state: PhysicsDirectBodyState3D, i: int, before: Vector3) -> void:
	var other := state.get_contact_collider_object(i) as Node
	if other == null or other == self or other == trailer_body:
		return
	var n := state.get_contact_local_normal(i)
	var body := other as CollisionObject3D
	var layer := body.collision_layer if body else Layers.WORLD
	var rel := before - state.get_contact_collider_velocity_at_position(i)
	var speed := rel.length()
	if layer & Layers.WORLD:
		# Raspar no chão não é bater; cair de lado já tem o sinal `fell`.
		if absf(n.y) > 0.6:
			return
		speed = absf(rel.dot(n))
	if speed < 0.25:
		return
	var now := int(Engine.get_physics_frames() * 1000.0 / Engine.physics_ticks_per_second)
	var id := other.get_instance_id()
	var last: int = _hit_at.get(id, -100000)
	_hit_at[id] = now
	if now - last < int(HIT_COOLDOWN * 1000.0):
		return
	var what := &"world"
	if layer & (Layers.CHARACTER | Layers.RAGDOLL):
		what = &"ped"
	elif layer & Layers.VEHICLES:
		what = &"moto" if (other is SimVehicle and (other as SimVehicle).is_moto()) or other.get_meta(&"kind", &"car") == &"moto" else &"car"
	elif layer & Layers.PROPS:
		what = &"prop"
	crashed.emit(what, speed, other)
	_on_hit(what, speed)


func _on_hit(_what: StringName, _speed: float) -> void:
	pass
