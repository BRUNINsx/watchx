extends PropMechanism
## Trampolim: devolve a queda com ganho e um mínimo, na direção da lona.

const MIN_BOUNCE := 7.5
const MAX_BOUNCE := 24.0
const GAIN := 1.02
const TOP := 0.44

var _cloth: MeshInstance3D
var _squash := 0.0
## corpo -> passo de física em que pode quicar de novo
var _cooldown: Dictionary = {}


func _ready() -> void:
	prop.add_to_group(&"macio")      # o Actor não se machuca ao pousar aqui
	_cloth = PropFactory.mesh_node("trampolim__lona")
	_cloth.position.y = TOP
	add_child(_cloth)
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 0.34, 1.9)
	var area := make_area(box, Vector3(0, TOP + 0.13, 0))
	area.body_entered.connect(_on_touch)


func _on_touch(body: Node3D) -> void:
	if not active or body == prop:
		return
	var now := Engine.get_physics_frames()
	if now < int(_cooldown.get(body, 0)):
		return
	var up := global_basis.y.normalized()
	var fall := -velocity_of(body).dot(up)
	if fall < 0.4:
		return
	if _cooldown.size() > 32:
		_cooldown.clear()
	_cooldown[body] = now + 11
	var speed := clampf(fall * GAIN * sqrt(strength), MIN_BOUNCE * sqrt(strength), MAX_BOUNCE)
	# Carro pesa: a lona devolve menos.
	if body is RigidBody3D and (body as RigidBody3D).mass > 500.0:
		speed *= 0.7
	if body.has_method("launch"):
		body.call("launch", up * speed)
	else:
		set_axis_velocity_of(body, up, speed)
	_squash = 1.0
	Sfx.play_3d("trampoline", global_position, clampf(speed / 15.0, 0.3, 1.0))


func _process(delta: float) -> void:
	if _squash <= 0.0:
		return
	_squash = maxf(_squash - delta * 2.2, 0.0)
	_cloth.position.y = TOP - 0.16 * _squash * cos((1.0 - _squash) * 22.0)
