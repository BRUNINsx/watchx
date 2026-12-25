extends PropMechanism
## Marreta em pêndulo: balança em volta de Z, cruzando o vão do pórtico.

const PIVOT := Vector3(0, 4.2, 0)
const SWING := deg_to_rad(62.0)
const PERIOD := 2.9
const LENGTH := 3.0

var _arm: AnimatableBody3D
var _head: Area3D


func _ready() -> void:
	_arm = make_kinematic([
		["box", [0.12, 2.6, 0.14], [0, -1.35, 0]],
		["cyl", [0.42, 1.1], [0, -LENGTH, 0], [0, 0, 90]]], "pendulo__braco")
	_arm.position = PIVOT
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 1.1, 1.0)
	_head = make_area(box, Vector3.ZERO, Layers.CHARACTER)
	_head.reparent(_arm)
	_head.position = Vector3(0, -LENGTH, 0)
	_head.body_entered.connect(_on_hit)
	_pose()


func reset() -> void:
	super()
	_pose()


func step(delta: float) -> void:
	if active:
		time += delta * strength
		_pose()


func _pose() -> void:
	_arm.rotation.z = SWING * sin(time * TAU / PERIOD)


func head_velocity() -> Vector3:
	var rate := SWING * cos(time * TAU / PERIOD) * TAU / PERIOD * strength
	return _arm.global_basis.x.normalized() * rate * LENGTH * scale.x


func _on_hit(body: Node3D) -> void:
	if active and body is Actor:
		var v := head_velocity()
		(body as Actor).go_ragdoll(v * 1.35 + Vector3.UP * (1.0 + v.length() * 0.3), _head.global_position)
