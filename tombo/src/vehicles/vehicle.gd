class_name Vehicle
extends RigidBody3D
## Veículo dirigível. Aqui ficam a API pública e a ordem do passo de física; a
## conta mora em VehicleDynamics (rodas), VehicleCrash (batidas), VehicleDamage
## (avarias), VehicleVisual (malha) e VehicleSeats (ocupantes).

signal health_changed(value: float)
signal part_lost(part: StringName)
signal exploded_now()

const SLEEP_SPEED := 0.12
const SLEEP_DELAY := 0.7
## Assistência no ar: aceleração angular pedida (rad/s²) e giro em que ela para.
const AIR_PITCH := 1.1
const AIR_ROLL := 1.3
const AIR_SPIN_MAX := 1.4
## Nada passa disto: acima, a colisão começaria a atravessar parede.
const MAX_SPEED := 95.0
const MAX_SPIN := 16.0

var vehicle_id := ""
var def: Dictionary = {}
var setup_data: Dictionary = {}

## Entrada. O jogador ou a IA escrevem; -1..1 em `steer`, 0..1 nos demais.
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var handbrake := 0.0

var driver: Actor
var health := 1.0

var spec: VehicleSpec
var dynamics := VehicleDynamics.new()
var crash: VehicleCrash
var damage: VehicleDamage
var visual: VehicleVisual
var seats: VehicleSeats
var explosion: VehicleExplosion
var beached := Beached.new()
var trail: VehicleTrail
## Já explodiu: carcaça, não dirige até `repair()`.
var exploded: bool:
	get: return explosion != null and explosion.exploded

## Velocidade antes do último passo: o que valia no instante da batida.
var pre_velocity := Vector3.ZERO
var pre_angular := Vector3.ZERO

# Numa batida entre dois carros, um é processado antes do outro no mesmo passo;
# o segundo precisa ler a velocidade antiga do primeiro.
var _older_velocity := Vector3.ZERO
var _older_angular := Vector3.ZERO
var _pre_tick := -1
var _still := 0.0


static func create(id: String, setup := {}) -> Vehicle:
	var v := Vehicle.new()
	v.vehicle_id = id
	v.def = Catalog.get_def("vehicles", id)
	v.setup_data = setup
	v.collision_layer = Layers.VEHICLES
	v.collision_mask = Layers.MASK_VEHICLE
	v._build()
	return v


func _build() -> void:
	if def.is_empty():
		push_error("Vehicle: veículo desconhecido '%s'" % vehicle_id)
	name = "Vehicle_%s" % vehicle_id
	add_to_group(&"vehicles")
	spec = VehicleSpec.from(def, setup_data.get("upgrades", {}), Catalog.all("upgrades"))
	dynamics.setup(spec, get_rid())
	crash = VehicleCrash.new(self)
	_apply_body_spec()
	contact_monitor = true
	max_contacts_reported = 8
	continuous_cd = true
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.08
	var mat := PhysicsMaterial.new()
	mat.friction = 0.32
	mat.bounce = 0.05
	physics_material_override = mat
	visual = VehicleVisual.new()
	visual.name = "Visual"
	visual.setup(self)
	add_child(visual)
	damage = VehicleDamage.new(self)
	explosion = VehicleExplosion.new(self)
	trail = VehicleTrail.new(self)
	seats = VehicleSeats.new()
	seats.name = "Seats"
	seats.setup(self)
	add_child(seats)
	var pd := PlayerDriver.new()
	pd.name = "PlayerDriver"
	add_child(pd)


func _apply_body_spec() -> void:
	mass = spec.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = spec.com
	# Caixa maciça com um pouco mais de guinada: massa nas pontas.
	var s := spec.size
	inertia = Vector3(s.y * s.y + s.z * s.z, (s.x * s.x + s.z * s.z) * 1.05, s.x * s.x + s.y * s.y * 1.3) * (spec.mass / 12.0)


func _ready() -> void:
	Sfx.attach_vehicle(self)


func _exit_tree() -> void:
	if damage:
		damage.parts.free_loose()
		visual.stop_skids()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	crash.process(state)
	var gas := throttle
	var stop := brake
	if dynamics.train.gear < 0:
		gas = brake
		stop = throttle
	# Sem motorista e quase parado: freio de estacionamento.
	var hand := handbrake
	if driver == null and gas < 0.01 and absf(dynamics.forward_speed) < 1.0:
		hand = 1.0
	dynamics.step(state, gas, stop, steer, hand)
	beached.step(state, dynamics, throttle - brake)
	if driver and dynamics.on_ground == 0 and state.get_contact_count() == 0:
		_air_assist(state)
	state.linear_velocity = state.linear_velocity.limit_length(MAX_SPEED)
	state.angular_velocity = state.angular_velocity.limit_length(MAX_SPIN)
	_older_velocity = pre_velocity
	_older_angular = pre_angular
	_pre_tick = Engine.get_physics_frames()
	pre_velocity = state.linear_velocity
	pre_angular = state.angular_velocity
	_park(state)


func _physics_process(delta: float) -> void:
	_pick_direction()
	if sleeping and (throttle > 0.01 or brake > 0.01 or absf(steer) > 0.01):
		sleeping = false
	damage.process(delta)
	explosion.process(delta)
	visual.process(delta)
	trail.process(delta)


## No ar, o volante rola e o acelerador/freio levanta ou baixa o bico, de leve:
## corrige um pouso torto, não desfaz uma capotagem.
func _air_assist(state: PhysicsDirectBodyState3D) -> void:
	var b := state.transform.basis
	var push := Vector3.ZERO
	for axis: Array in [[b.x, throttle - brake, AIR_PITCH, inertia.x], [-b.z, steer, AIR_ROLL, inertia.z]]:
		var want: float = axis[1]
		var spin := state.angular_velocity.dot(axis[0])
		if absf(want) > 0.05 and spin * signf(want) < AIR_SPIN_MAX:
			push += axis[0] * (want * float(axis[2]) * float(axis[3]))
	state.apply_torque(push)


## Freio com o carro parado engata a ré; acelerador volta para a frente.
func _pick_direction() -> void:
	var train := dynamics.train
	if train.gear > 0 and brake > 0.1 and throttle < 0.1 and dynamics.forward_speed < 0.7 and handbrake < 0.5:
		train.set_reverse(true)
	elif train.gear < 0 and throttle > 0.1 and dynamics.forward_speed > -0.7:
		train.set_reverse(false)


## Parado e sem comando, o corpo dorme: carro estacionado não custa nada.
func _park(state: PhysicsDirectBodyState3D) -> void:
	var idle := throttle < 0.02 and brake < 0.02 and absf(steer) < 0.02
	var slow := state.linear_velocity.length_squared() < SLEEP_SPEED * SLEEP_SPEED and state.angular_velocity.length_squared() < 0.02
	_still = _still + state.step if idle and slow else 0.0
	# Sem motorista (ou parado há um instante) o freio de estacionamento segura.
	if _still > SLEEP_DELAY and (dynamics.on_ground > 0 or state.get_contact_count() > 0):
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		state.sleeping = true
		_still = 0.0


func teleport(xf: Transform3D) -> void:
	global_transform = xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	pre_velocity = Vector3.ZERO
	pre_angular = Vector3.ZERO
	dynamics.reset_motion()
	crash.reset()
	sleeping = false
	reset_physics_interpolation()


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


## Marcha atual (-1 = ré, 0 = neutro) e giro 0..1 para o HUD e o som.
func gear() -> int:
	if dynamics.train.cut > 0.0 or (driver == null and throttle < 0.01):
		return 0
	return dynamics.train.gear


func rpm_ratio() -> float:
	return clampf(dynamics.train.rpm / spec.redline, 0.0, 1.0)


## Rodas escorregando agora (0..1), para o som dos pneus.
func skid_amount() -> float:
	var s := 0.0
	for w in dynamics.wheels:
		if w.grounded:
			s = maxf(s, clampf((w.slide_speed - 1.5) / 7.0, 0.0, 1.0))
	return s


## Velocidade de um ponto do carro logo antes da batida em curso.
func pre_velocity_at(p: Vector3) -> Vector3:
	var arm := p - to_global(center_of_mass)
	if _pre_tick == Engine.get_physics_frames():
		return _older_velocity + _older_angular.cross(arm)
	return pre_velocity + pre_angular.cross(arm)


## Nó onde o Actor é encaixado (origem = quadril, frente = -Z). 0 = motorista.
func seat_node(index := 0) -> Node3D:
	return seats.node(index)


## Onde o ocupante aparece ao sair (já livre de colisão), com os pés na origem.
func exit_transform(index := 0) -> Transform3D:
	return seats.exit_transform(index)


## Chamado pelo Actor ao entrar e ao sair.
func set_driver(actor: Actor) -> void:
	driver = actor
	seats.refresh()
	if actor == null:
		throttle = 0.0
		brake = 0.0
		steer = 0.0
		handbrake = 0.0


func occupied() -> bool:
	return not seats.occupants().is_empty()


func is_player_inside() -> bool:
	return seats.occupants().any(func(a: Actor) -> bool: return a.is_player)


## Pega fogo e explode em `time` segundos.
func ignite(time := VehicleExplosion.FUSE) -> void:
	explosion.ignite(time)


func explode() -> void:
	explosion.explode()


## Conserta tudo e devolve as peças.
func repair() -> void:
	damage.repair()


## Vira o carro de pé onde está.
func flip_upright() -> void:
	var fwd := -global_basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = global_basis.y
		fwd.y = 0.0
	var pos := global_position
	var query := PhysicsRayQueryParameters3D.create(global_transform * spec.com + Vector3.UP * 1.0, pos + Vector3.DOWN * 4.0, Layers.WORLD | Layers.PROPS, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		pos = Vector3((global_transform * spec.com).x, hit.position.y, (global_transform * spec.com).z)
	teleport(Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), pos + Vector3.UP * 0.25))


## Troca melhorias e pintura sem recriar o carro (garagem).
func apply_setup(setup: Dictionary) -> void:
	setup_data = setup
	spec = VehicleSpec.from(def, setup.get("upgrades", {}), Catalog.all("upgrades"))
	dynamics.setup(spec, get_rid())
	_apply_body_spec()
	damage.reapply()
	visual.apply_paint(setup.get("paint", {}))


func serialize() -> Dictionary:
	return VehicleState.save(self)


func apply_state(state: Dictionary) -> void:
	VehicleState.restore(self, state)
