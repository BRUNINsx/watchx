extends PropMechanism
## Martelo giratório: braço cinemático que gira na altura do peito.

const SPEED := 2.1          ## rad/s
const HEIGHT := 0.98

var _arm: AnimatableBody3D
var _head: Area3D


func _ready() -> void:
	_arm = make_kinematic([
		["box", [2.2, 0.18, 0.18], [1.25, 0.02, 0]],
		["cyl", [0.33, 0.84], [2.65, 0.02, 0], [90, 0, 0]],
		["box", [0.55, 0.27, 0.4], [-0.47, 0.0, 0]]], "martelo__braco")
	_arm.position.y = HEIGHT
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 0.75, 1.1)
	_head = make_area(box, Vector3.ZERO, Layers.CHARACTER)
	_head.reparent(_arm)
	_head.position = Vector3(1.95, 0.0, -0.1)
	_head.body_entered.connect(_on_hit)
	_pose()


func reset() -> void:
	super()
	_pose()


func step(delta: float) -> void:
	if active:
		var before := time
		time += delta * strength
		# Um assobio por volta, quando o braço passa pela frente.
		if floori(time * SPEED / TAU) != floori(before * SPEED / TAU):
			Sfx.play_3d("martelo", _head.global_position, 0.7)
		_pose()


func _pose() -> void:
	_arm.rotation.y = time * SPEED


## O corpo cinemático empurra objetos sozinho; o personagem vira ragdoll antes.
func _on_hit(body: Node3D) -> void:
	if not active or body is not Actor:
		return
	var arm := body.global_position - global_position
	arm.y = 0.0
	var dir := global_basis.y.cross(arm).normalized()
	var speed := SPEED * strength * arm.length()
	Sfx.play_3d("martelo_batida", _head.global_position)
	(body as Actor).go_ragdoll(dir * speed * 1.4 + Vector3.UP * (1.5 + speed * 0.35), _head.global_position)
