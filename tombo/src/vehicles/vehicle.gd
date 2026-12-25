class_name Vehicle
extends RigidBody3D
## Veículo dirigível (fundação: só a interface; o Vehicle System implementa).

signal health_changed(value: float)
signal part_lost(part: StringName)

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


static func create(id: String, setup := {}) -> Vehicle:
	var v := Vehicle.new()
	v.vehicle_id = id
	v.def = Catalog.get_def("vehicles", id)
	v.setup_data = setup
	v.collision_layer = Layers.VEHICLES
	v.collision_mask = Layers.MASK_VEHICLE
	return v


func teleport(xf: Transform3D) -> void:
	global_transform = xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


## Marcha atual (-1 = ré, 0 = neutro) e giro 0..1 para o HUD e o som.
func gear() -> int:
	return 0


func rpm_ratio() -> float:
	return 0.0


## Nó onde o Actor é encaixado. 0 = motorista.
func seat_node(_index := 0) -> Node3D:
	return self


## Onde o ocupante aparece ao sair (já livre de colisão).
func exit_transform(_index := 0) -> Transform3D:
	return global_transform.translated_local(Vector3(-1.8, 0, 0))


## Chamado pelo Actor ao entrar e ao sair.
func set_driver(actor: Actor) -> void:
	driver = actor


## Conserta tudo e devolve as peças.
func repair() -> void:
	health = 1.0


## Vira o carro de pé onde está.
func flip_upright() -> void:
	pass


func serialize() -> Dictionary:
	return {}


func apply_state(_state: Dictionary) -> void:
	pass
