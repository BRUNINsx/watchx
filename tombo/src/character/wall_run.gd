class_name WallRun
extends RefCounted
## Corrida na parede: gravidade reduzida enquanto há embalo e parede ao lado.

const MIN_SPEED := 3.8
const MAX_TIME := 1.35
const GRAVITY := 7.5

var pk: Parkour
var a: Actor
var side := 0.0

var _time := 0.0
var _speed := 0.0
var _dist := 0.0
var _step := 0.0


func _init(p: Parkour) -> void:
	pk = p
	a = p.a


func can_start() -> bool:
	var h := Vector3(a.velocity.x, 0, a.velocity.z)
	if h.length() < MIN_SPEED or a.velocity.y < -5.0 or a.locomotion.air_time > 0.9:
		return false
	var hit := pk.sensor.side_wall(h.normalized())
	if hit.is_empty():
		return false
	# Só em ângulo raso: de frente é escalada, de costas não existe.
	return absf(h.normalized().dot(hit.normal)) < 0.75 and a.intent.move.dot(h.normalized()) > 0.3


func begin() -> void:
	var h := Vector3(a.velocity.x, 0, a.velocity.z)
	var hit := pk.sensor.side_wall(h.normalized())
	side = hit.side
	_time = 0.0
	_dist = 0.0
	_speed = maxf(h.length(), 5.6)
	a.velocity.y = maxf(a.velocity.y, 2.4)
	a.animator.set_state("stand", 0.12)
	Sfx.play_3d("escalar", a.global_position, 0.6)


func step(delta: float) -> void:
	_time += delta
	var h := Vector3(a.velocity.x, 0, a.velocity.z)
	var hit := pk.sensor.side_wall(h.normalized()) if h.length() > 1.0 else {}
	if hit.is_empty() or hit.side != side or _time > MAX_TIME or a.intent.crouch_pressed or a.is_on_floor() and _time > 0.15:
		_end()
		return
	var n := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
	if a.intent.wants_jump():
		a.intent.consume_jump()
		_report()
		pk.finish(Vector3.ZERO)
		pk.kick_off(n * 4.4 + h.normalized() * _speed * 0.85 + Vector3.UP * 5.6)
		return
	var along := h - n * h.dot(n)
	_speed = move_toward(_speed, 3.6, 1.5 * delta)
	# Puxa de leve para a parede para acompanhar curvas suaves.
	var gap: float = (a.global_position + Vector3.UP - hit.position).dot(n) - 0.36
	var v := along.normalized() * _speed - n * clampf(gap * 8.0, -1.5, 1.5)
	a.velocity = Vector3(v.x, a.velocity.y - GRAVITY * delta, v.z)
	var before := a.velocity
	a.move_and_slide()
	if Vector2(a.velocity.x, a.velocity.z).length() < _speed * 0.45:
		a.velocity = before * 0.3
		_end()
		return
	_dist += _speed * delta
	_step += _speed * delta
	if _step > 1.6:
		_step = 0.0
		Sfx.play_3d("passo_concrete", a.global_position, 0.8)
	a.rotation.y = lerp_angle(a.rotation.y, atan2(-along.x, -along.z), 1.0 - exp(-12.0 * delta))
	a.animator.set_ground_speed(_speed + 1.0)
	# Pés na parede, tronco para fora.
	a.body_mod.roll_target = 0.42 * side
	a.body_mod.hand_target["r" if side > 0.0 else "l"] = (hit.position as Vector3) + Vector3.UP * 0.35 + along.normalized() * 0.2


func _end() -> void:
	_report()
	pk.finish(a.velocity)
	pk._cooldown = 0.3
	a.locomotion.leave_ground()


func _report() -> void:
	if _dist > 1.5:
		Events.stunt.emit(a, &"wallrun", _dist)
