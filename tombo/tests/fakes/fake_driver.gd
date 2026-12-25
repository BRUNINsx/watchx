extends "res://src/character/actor.gd"
## Motorista falso: cumpre a interface do Actor sem modelo nem ragdoll.

var launched := Vector3.ZERO


func _ready() -> void:
	pass


func _physics_process(_delta: float) -> void:
	pass


func enter_vehicle(v: Vehicle, seat := 0) -> void:
	vehicle = v
	capsule.disabled = true
	reparent(v.seat_node(seat), false)
	transform = Transform3D()
	mode = Mode.SEATED
	v.set_driver(self)


func exit_vehicle(launch := Vector3.ZERO) -> void:
	var v := vehicle
	vehicle = null
	launched = launch
	reparent(v.get_parent(), true)
	v.set_driver(null)
	mode = Mode.RAGDOLL if launch != Vector3.ZERO else Mode.CONTROLLED
