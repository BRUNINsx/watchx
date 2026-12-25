class_name LoosePart
extends RigidBody3D
## Peça que se soltou de um veículo. Vira objeto físico, com limite global: a
## mais antiga some quando o orçamento do aparelho estoura.

const GRACE := 0.9                  ## Tempo sem bater no próprio carro.

static var _live: Array[LoosePart] = []

var part: StringName
var active := false
var _owner_car: Vehicle
var _mesh := MeshInstance3D.new()
var _shape := CollisionShape3D.new()
var _age := 0.0
var _excepted := false


func _init() -> void:
	add_child(_mesh)
	add_child(_shape)
	continuous_cd = true
	var mat := PhysicsMaterial.new()
	mat.friction = 0.55
	mat.bounce = 0.18
	physics_material_override = mat


## Quantas peças soltas podem existir de uma vez.
static func budget() -> int:
	return maxi(8, Quality.debris_limit() / 2)


func launch(car: Vehicle, id: StringName, source: MeshInstance3D, size: Vector3, center: Vector3, kg: float, xf: Transform3D, vel: Vector3, spin: Vector3) -> void:
	_owner_car = car
	part = id
	_mesh.mesh = source.mesh
	_mesh.material_override = source.material_override
	# O shader amassa no espaço do carro: a peça leva junto de onde veio.
	_mesh.set_instance_shader_parameter(&"part_offset", source.get_instance_shader_parameter(&"part_offset"))
	_mesh.position = -center
	var round_part := String(id).begins_with("wheel")
	if round_part:
		var c := CylinderShape3D.new()
		c.radius = size.y * 0.5
		c.height = maxf(size.x, 0.12)
		_shape.shape = c
		_shape.rotation = Vector3(0, 0, PI * 0.5)
	else:
		var b := BoxShape3D.new()
		b.size = (size * 0.92).max(Vector3.ONE * 0.05)
		_shape.shape = b
		_shape.rotation = Vector3.ZERO
	mass = kg
	var small := kg < 6.0
	collision_layer = Layers.DEBRIS if small else Layers.PROPS
	collision_mask = Layers.MASK_DEBRIS if small else Layers.MASK_PROP
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	freeze = false
	active = true
	_age = 0.0
	if get_parent() == null:
		car.get_parent().add_child(self)
	global_transform = Transform3D(xf.basis, xf * center)
	linear_velocity = vel
	angular_velocity = spin.limit_length(30.0)
	reset_physics_interpolation()
	add_collision_exception_with(car)
	_excepted = true
	_live.append(self)
	while _live.size() > budget():
		_live[0].retire()


func _physics_process(delta: float) -> void:
	_age += delta
	if _excepted and _age > GRACE and is_instance_valid(_owner_car):
		if global_position.distance_to(_owner_car.global_position) > _owner_car.spec.size.z * 0.5 + 0.8:
			_drop_exception()
	if global_position.y < -80.0:
		retire()


func _drop_exception() -> void:
	_excepted = false
	if is_instance_valid(_owner_car):
		remove_collision_exception_with(_owner_car)
		_owner_car.damage.parts.refresh_exclusions()


func still_excepted() -> bool:
	return active and _excepted


## Guarda a peça para reuso.
func retire() -> void:
	if not active:
		return
	active = false
	_live.erase(self)
	_drop_exception()
	visible = false
	freeze = true
	collision_layer = 0
	collision_mask = 0
	process_mode = Node.PROCESS_MODE_DISABLED


func _exit_tree() -> void:
	_live.erase(self)
	active = false
