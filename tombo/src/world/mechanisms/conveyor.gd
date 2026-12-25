extends PropMechanism
## Esteira: carrega o que estiver em cima para -Z.

const SPEED := 3.0
const SLAT_STEP := 0.5

var _belt: AnimatableBody3D
var _slats: MeshInstance3D
var _offset := 0.0


func _ready() -> void:
	_belt = make_kinematic([["box", [1.34, 0.22, 4.1], [0, 0.29, 0]]], "esteira__lona")
	_belt.set_meta("surface", "metal")
	_slats = PropFactory.mesh_node("esteira__talisca", true)
	add_child(_slats)
	_drive()


func set_active(value: bool) -> void:
	super(value)
	_drive()


func set_strength(value: float) -> void:
	super(value)
	_drive()


func belt_speed() -> float:
	return SPEED * strength if active else 0.0


func _drive() -> void:
	if _belt and _belt.is_inside_tree():
		_belt.constant_linear_velocity = -global_basis.z.normalized() * belt_speed()


func step(_delta: float) -> void:
	# Acompanha a esteira se ela for girada ou tombada.
	_drive()


func _process(delta: float) -> void:
	_offset = wrapf(_offset + belt_speed() * delta / scale.z, -SLAT_STEP * 0.5, SLAT_STEP * 0.5)
	_slats.position.z = -_offset
