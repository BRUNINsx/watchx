class_name LadderClimb
extends RefCounted
## Escada de mão. A área da escada (LadderArea, do mundo) informa `bottom()`,
## `top()` e `normal()` (aponta para quem sobe).

const SPEED := 1.9
const GAP := 0.36
const RUNG := 0.3

var pk: Parkour
var a: Actor
var _area: Node3D
var _h := 0.0
var _time := 0.0


func _init(p: Parkour) -> void:
	pk = p
	a = p.a


func begin(area: Node3D) -> void:
	_area = area
	_time = 0.0
	var bottom: Vector3 = area.call("bottom")
	_h = clampf(a.global_position.y - bottom.y, 0.05, _length() - 1.2)
	a.capsule.disabled = true
	a.velocity = Vector3.ZERO
	a.animator.play_action(&"Ladder_Loop", 0.15)


func step(delta: float) -> void:
	if not is_instance_valid(_area):
		pk.finish(Vector3.ZERO)
		return
	_time += delta
	var n: Vector3 = _area.call("normal")
	n = Vector3(n.x, 0, n.z).normalized()
	var climb := a.intent.move.dot(-n)
	if absf(climb) < 0.25:
		climb = 0.0
	if a.intent.wants_jump() and _time > 0.2:
		a.intent.consume_jump()
		pk.finish(Vector3.ZERO)
		pk.kick_off(n * 4.0 + Vector3.UP * 3.6)
		return
	if a.intent.crouch_held:
		climb = -2.2          # escorrega
	_h += climb * SPEED * delta
	var bottom: Vector3 = _area.call("bottom")
	var top: Vector3 = _area.call("top")
	if _h < 0.0:
		a.global_position = bottom + n * 0.45
		pk.finish(Vector3.ZERO)
		return
	if _h > _length() - 1.0:
		_step_off(top, n)
		return
	var axis := (top - bottom).normalized()
	pk.glide_to((bottom + axis * _h + n * GAP).lerp(a.global_position, exp(-16.0 * delta)))
	a.rotation.y = lerp_angle(a.rotation.y, atan2(n.x, n.z), 1.0 - exp(-14.0 * delta))
	a.animator.set_action_speed(climb * SPEED / (RUNG * 2.0))


## No topo procura o piso atrás da escada e sobe nele.
func _step_off(top: Vector3, n: Vector3) -> void:
	var o := pk.sensor.ledge({"position": top, "normal": n}, 0.4, 1.7)
	if o and o.can_crouch:
		pk.pull_up(o)
	else:
		_h = _length() - 1.0


func _length() -> float:
	return (_area.call("top") as Vector3).distance_to(_area.call("bottom"))
