class_name ActorHands
extends RefCounted
## Segurar, carregar, empurrar, puxar e arremessar objetos. O objeto continua na
## física: as mãos aplicam força, com limite humano.

enum Hold { NONE, CARRY, PUSH }

const CARRY_MAX := 25.0        # kg
const PUSH_MAX := 700.0
const PUSH_FORCE := 1500.0     # N
const THROW_SPEED := 9.0
const SHOVE_SPEED := 2.3       # m/s que um empurrão parado dá em alguém; correndo, mais
const SHOVE_TIME := 0.24

var a: Actor
var hold: Hold = Hold.NONE
var body: RigidBody3D

var _extent := Vector3.ONE * 0.3
var _grip := Vector3.ZERO      # no espaço do corpo empurrado
var _dist := 0.6
var _shoved: Actor
var _shove_left := 0.0


func _init(actor: Actor) -> void:
	a = actor


func is_busy() -> bool:
	return hold != Hold.NONE or a.carry.is_active()


func is_pushing() -> bool:
	return hold == Hold.PUSH


func step(delta: float) -> void:
	if _shove_left > 0.0:
		_follow_shove(delta)
		return
	if a.carry.is_active():
		return
	if hold == Hold.NONE:
		if a.intent.grab_pressed and a.is_on_floor():
			if not _try_shove():
				_try_grab()
		return
	if not is_instance_valid(body) or not body.is_inside_tree() or body.freeze or a.intent.grab_pressed or not a.is_on_floor() and hold == Hold.PUSH:
		release()
		return
	if hold == Hold.CARRY:
		_carry(delta)
	else:
		_push()


## Alguém em pé bem na frente leva um empurrão no peito (ou nas costas).
func _try_shove() -> bool:
	var best: Actor = null
	var best_d := 1.35
	for n: Node in a.get_tree().get_nodes_in_group("actors"):
		var other := n as Actor
		if other == null or other == a or not (other.mode in [Actor.Mode.CONTROLLED, Actor.Mode.EMOTE, Actor.Mode.STAGGER]):
			continue
		var to := other.global_position - a.global_position
		if absf(to.y) > 0.8 or Vector3(to.x, 0, to.z).normalized().dot(a.forward()) < 0.55:
			continue
		if to.length() < best_d:
			best_d = to.length()
			best = other
	if best == null:
		return false
	if best.fight.foe == a:
		a.fight.combo(best)
		return true
	var way := best.global_position - a.global_position
	way.y = 0.0
	way = (way.normalized() + a.forward()).normalized()
	_shoved = best
	_shove_left = SHOVE_TIME
	var at := best.global_position + Vector3.UP * 1.3 - way * 0.15
	best.go_ragdoll(way * (SHOVE_SPEED + a.locomotion.speed() * 0.45), at)
	Sfx.play_3d("arremesso", at, 0.8)
	Events.provoked.emit(best, a, &"shove")
	if a.is_player:
		Controls.vibrate(25)
	return true


## As mãos acompanham o corpo empurrado e voltam.
func _follow_shove(delta: float) -> void:
	_shove_left -= delta
	if _shove_left <= 0.0 or not is_instance_valid(_shoved):
		_shove_left = 0.0
		_shoved = null
		a.body_mod.hand_target.clear()
		return
	var from := a.global_position + Vector3.UP * 1.32
	var chest := _shoved.ragdoll.center() + Vector3.UP * 0.35 if _shoved.mode == Actor.Mode.RAGDOLL else _shoved.global_position + Vector3.UP * 1.3
	var way := (chest - from).limit_length(0.62)
	var right := a.global_basis.x
	a.body_mod.hand_target["l"] = from + way - right * 0.13
	a.body_mod.hand_target["r"] = from + way + right * 0.13


func _try_grab() -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.75
	q.shape = s
	q.collision_mask = Layers.PROPS | Layers.VEHICLES
	q.transform.origin = a.global_position + Vector3.UP * 0.75 + a.forward() * 0.6
	var best: RigidBody3D = null
	var best_d := INF
	for r: Dictionary in a.get_world_3d().direct_space_state.intersect_shape(q, 12):
		var rb := r.collider as RigidBody3D
		if rb == null or rb.freeze or rb.mass > PUSH_MAX:
			continue
		var d := rb.global_position.distance_to(q.transform.origin)
		if d < best_d:
			best_d = d
			best = rb
	if best == null:
		return
	body = best
	_extent = _half_extents(best)
	if best.mass <= CARRY_MAX and _extent.length() < 1.3:
		hold = Hold.CARRY
		a.add_collision_exception_with(body)
	else:
		_start_push()
	Sfx.play_3d("agarrar", best.global_position, 0.7)


func _start_push() -> void:
	var from := a.global_position + Vector3.UP * 0.9
	var hit := a.parkour.sensor.ray(from, from + a.forward() * 1.3)
	if hit.is_empty() or hit.collider != body:
		var to := body.global_position
		hit = a.parkour.sensor.ray(from, from + (Vector3(to.x, from.y, to.z) - from).normalized() * 1.6)
	if hit.is_empty() or hit.collider != body:
		body = null
		return
	hold = Hold.PUSH
	_grip = body.global_transform.affine_inverse() * (hit.position as Vector3)
	_dist = Actor.RADIUS + 0.28
	a.animator.play_action(&"Push_Loop", 0.2, 1.0)


func _carry(_delta: float) -> void:
	var f := a.forward()
	var goal := a.global_position + Vector3.UP * 1.12 + f * (0.3 + _extent.z)
	var err := goal - body.global_position
	if err.length() > 1.4:
		release()
		return
	body.linear_velocity = a.velocity + err * 14.0
	var want := a.global_basis.get_rotation_quaternion()
	var diff := (want * body.global_basis.get_rotation_quaternion().inverse()).normalized()
	if diff.w < 0.0:
		diff = -diff
	body.angular_velocity = Vector3(diff.x, diff.y, diff.z) * 2.0 * 9.0
	body.sleeping = false
	var right := a.global_basis.x
	a.body_mod.hand_target["l"] = body.global_position - right * minf(_extent.x, 0.32) - f * 0.02
	a.body_mod.hand_target["r"] = body.global_position + right * minf(_extent.x, 0.32) - f * 0.02
	if a.intent.interact_pressed:
		throw()


func _push() -> void:
	var grip := body.global_transform * _grip
	var to := Vector3(grip.x - a.global_position.x, 0, grip.z - a.global_position.z)
	if to.length() > 1.5 or absf(grip.y - a.global_position.y) > 1.9:
		release()
		return
	var dir := to.normalized()
	var along := a.intent.move.dot(dir)
	a.locomotion.aiming = true
	a.locomotion.aim_yaw = atan2(-dir.x, -dir.z)
	var goal_v := dir * along * 1.7
	var cur := Vector3(body.linear_velocity.x, 0, body.linear_velocity.z)
	var force := ((goal_v - cur) * body.mass * 10.0).limit_length(PUSH_FORCE)
	body.apply_force(force, (grip - body.global_position) * Vector3(1, 0.15, 1))
	# O corpo mantém a distância dos braços em relação ao ponto agarrado.
	var gap := (to.length() - _dist)
	a.velocity.x = body.linear_velocity.x + dir.x * gap * 6.0
	a.velocity.z = body.linear_velocity.z + dir.z * gap * 6.0
	a.animator.set_action_speed(clampf(cur.dot(dir) * 1.6, -1.6, 1.6))
	if a.animator.current_action() != &"Push_Loop":
		a.animator.play_action(&"Push_Loop", 0.2)
	var right := Vector3.UP.cross(-dir)
	a.body_mod.hand_target["l"] = grip - right * 0.22 + Vector3.UP * 0.35
	a.body_mod.hand_target["r"] = grip + right * 0.22 + Vector3.UP * 0.35


func throw() -> void:
	if hold != Hold.CARRY:
		return
	var b := body
	var v := a.velocity + a.forward() * THROW_SPEED * clampf(12.0 / maxf(b.mass, 1.0), 0.45, 1.25) + Vector3.UP * 3.0
	release()
	b.linear_velocity = v
	b.angular_velocity = a.global_basis.x * -4.0
	a.animator.play_upper(&"OverhandThrow")
	Sfx.play_3d("arremesso", a.global_position)


func release() -> void:
	if _shove_left > 0.0:
		_shove_left = 0.0
		a.body_mod.hand_target.clear()
	if hold == Hold.NONE:
		return
	if is_instance_valid(body):
		a.remove_collision_exception_with(body)
	if hold == Hold.PUSH:
		a.locomotion.aiming = false
	hold = Hold.NONE
	body = null
	a.body_mod.hand_target.clear()


static func _half_extents(rb: RigidBody3D) -> Vector3:
	var box := AABB()
	for c: Node in rb.get_children():
		if c is CollisionShape3D and c.shape:
			var b: AABB = c.transform * (c.shape as Shape3D).get_debug_mesh().get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
	return box.size * 0.5 if box.size != Vector3.ZERO else Vector3.ONE * 0.25
