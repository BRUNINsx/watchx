class_name PersonCarry
extends RefCounted
## Levar alguém no colo. O corpo carregado continua mole na física: quadril e
## peito seguem os braços de quem leva, cabeça e pernas pendem sozinhas.

const HEIGHT := 1.08
const FOLLOW := 11.0
const MAX_PULL := 4.5
## Longe assim por meio segundo, escapou dos braços.
const LOST := 1.3

var a: Actor
var who: Actor

var _lost := 0.0
var _side := 1.0               # cabeça à direita (1) ou à esquerda (-1)
var _raise := 0.0
var _lowering := false


func _init(actor: Actor) -> void:
	a = actor


func is_active() -> bool:
	return who != null


## Pega do chão alguém caído que esteja ao alcance.
func lift(victim: Actor) -> bool:
	if who or victim == a or victim.mode != Actor.Mode.RAGDOLL or victim.carried_by or a.mode != Actor.Mode.CONTROLLED:
		return false
	if victim.ragdoll.is_frozen() or victim.ragdoll.center().distance_to(a.global_position) > 2.0:
		return false
	who = victim
	victim.carried_by = a
	a.hands.release()
	_lost = 0.0
	_raise = 0.0
	_lowering = false
	var head: Vector3 = victim.ragdoll.by_name["Head"].global_position - victim.ragdoll.center()
	_side = 1.0 if head.dot(a.global_basis.x) >= 0.0 else -1.0
	Sfx.play_3d("agarrar", victim.ragdoll.center(), 0.7)
	return true


## Abaixa devagar e solta quando o corpo encosta.
func lower() -> void:
	_lowering = true


func put_down() -> void:
	if who == null:
		return
	if is_instance_valid(who):
		who.carried_by = null
		if who.mode == Actor.Mode.RAGDOLL:
			who.ragdoll.hold(0.8)
	who = null
	a.body_mod.hand_target.clear()


func step(delta: float) -> void:
	if who == null:
		return
	if not is_instance_valid(who) or not who.is_inside_tree() or who.is_queued_for_deletion() or who.mode != Actor.Mode.RAGDOLL \
			or a.mode != Actor.Mode.CONTROLLED or who.ragdoll.is_frozen():
		put_down()
		return
	_raise = move_toward(_raise, 0.0 if _lowering else 1.0, delta * 1.6)
	if _lowering and _raise <= 0.0:
		put_down()
		return
	var r := who.ragdoll
	var hip: RagdollBone = r.by_name["pelvis"]
	var chest: RagdollBone = r.by_name["spine_03"]
	var right := a.global_basis.x * _side
	var hold := a.global_position + Vector3.UP * lerpf(0.3, HEIGHT, smoothstep(0.0, 1.0, _raise)) + a.forward() * 0.42
	var hip_at := hold - right * 0.16
	var chest_at := hold + right * 0.2 + Vector3.UP * 0.1
	_pull(hip, hip_at)
	_pull(chest, chest_at)
	# De barriga para cima, cabeça de um lado e peito virado para quem leva.
	var head := (right + Vector3.UP * 0.35).normalized()
	var front := (Vector3.UP - a.forward() * 0.35 - head * (Vector3.UP - a.forward() * 0.35).dot(head)).normalized()
	_turn(hip, Basis(head.cross(front), head, front))
	_turn(chest, Basis(head.cross(front), head, front))
	# As pernas passam por cima do outro braço em vez de arrastar no chão.
	for s: String in ["l", "r"]:
		_pull(r.by_name["calf_" + s], hold - right * 0.55 - Vector3.UP * 0.02, 0.5)
	_lost = _lost + delta if hip.global_position.distance_to(hip_at) > LOST and _raise >= 1.0 else 0.0
	if _lost > 0.5:
		put_down()
		return
	var under := Vector3.DOWN * 0.1
	var near_side := hold + right * 0.26 + under + a.forward() * 0.04
	var far_side := hold - right * 0.34 + under + a.forward() * 0.04
	a.body_mod.hand_target["r"] = near_side if _side > 0.0 else far_side
	a.body_mod.hand_target["l"] = far_side if _side > 0.0 else near_side


## Gira o osso até o tronco ficar em `want` (Y = cabeça, Z = frente do corpo).
func _turn(b: RagdollBone, want: Basis) -> void:
	var now := b.global_basis.get_rotation_quaternion() * who.skeleton.get_bone_global_rest(b.bone_idx).basis.get_rotation_quaternion().inverse()
	var off := want.get_rotation_quaternion() * now.inverse()
	if off.w < 0.0:
		off = -off
	b.angular_velocity = b.angular_velocity.lerp(off.get_axis() * minf(off.get_angle() * 8.0, 7.0) if off.get_angle() > 0.02 else Vector3.ZERO, 0.4)


func _pull(b: RagdollBone, to: Vector3, grip := 1.0) -> void:
	var want := a.velocity + ((to - b.global_position) * FOLLOW).limit_length(MAX_PULL)
	b.sleeping = false
	b.linear_velocity = b.linear_velocity.lerp(want, 0.6 * grip)
	b.angular_velocity *= 0.9
