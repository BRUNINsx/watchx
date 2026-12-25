class_name Prop
extends RigidBody3D
## Objeto dinâmico do mundo (fundação; o World System completa).

signal broken(prop: Prop)

var prop_id := ""
var def: Dictionary = {}
var health := 1.0
var scale_factor := 1.0


func setup(id: String) -> void:
	prop_id = id
	def = Catalog.get_def("props", id)
	mass = maxf(float(def.get("mass", 10.0)), 0.1)
	collision_layer = Layers.PROPS
	collision_mask = Layers.MASK_PROP


func teleport(xf: Transform3D) -> void:
	global_transform = xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()


## `energy` em joules na região do golpe.
func take_hit(_energy: float, _pos: Vector3, _dir: Vector3) -> void:
	pass


func set_scale_factor(_s: float) -> void:
	pass


func serialize() -> Dictionary:
	return {}


func apply_state(_state: Dictionary) -> void:
	pass
