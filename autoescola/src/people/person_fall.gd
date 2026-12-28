class_name PersonFall
extends RigidBody3D
## Queda simples: um corpo cilíndrico com o peso da pessoa. O boneco acompanha
## mole. Sem ferimento nem sangue.

const RADIUS := 0.21

var human: Human
var _shape := CollisionShape3D.new()
var _half := 0.85


func _init() -> void:
	collision_layer = Layers.RAGDOLL
	collision_mask = Layers.MASK_RAGDOLL
	mass = 70.0
	angular_damp = 1.5
	linear_damp = 0.15
	continuous_cd = true
	var mat := PhysicsMaterial.new()
	mat.friction = 0.9
	physics_material_override = mat
	_shape.shape = CapsuleShape3D.new()
	add_child(_shape)


## `push`: velocidade que o veículo passou para a pessoa.
func start(h: Human, push: Vector3) -> void:
	human = h
	_half = h.height() * 0.5
	(_shape.shape as CapsuleShape3D).radius = RADIUS
	(_shape.shape as CapsuleShape3D).height = _half * 2.0 - 0.04
	global_transform = h.global_transform.translated_local(Vector3(0, _half + 0.02, 0))
	var flat := Vector3(push.x, 0, push.z)
	linear_velocity = flat.limit_length(7.5) + Vector3.UP * minf(0.5 + flat.length() * 0.12, 1.4)
	angular_velocity = Vector3.UP.cross(flat.normalized()) * -minf(1.2 + flat.length() * 0.35, 3.2)
	reset_physics_interpolation()


func _physics_process(_dt: float) -> void:
	if human:
		human.global_transform = Transform3D(global_basis, global_transform * Vector3(0, -_half, 0))


func still() -> bool:
	return linear_velocity.length_squared() < 0.06 and angular_velocity.length_squared() < 0.12
