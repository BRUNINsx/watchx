class_name Recovery
extends RefCounted
## Levantar do ragdoll: descobre como o corpo caiu, põe o Actor embaixo dele e
## cruza a pose física com o clipe de levantar.

const HIP_BEHIND := 0.24      # no clipe LayToIdle o quadril fica atrás da raiz

var a: Actor
var _left := 0.0
var _phase := 0
var _face_up := true


func _init(actor: Actor) -> void:
	a = actor


func start() -> void:
	var chest: RagdollBone = a.ragdoll.bones[2]
	var skel := a.skeleton
	var turn := chest.global_basis.get_rotation_quaternion() \
		* skel.get_bone_global_rest(chest.bone_idx).basis.get_rotation_quaternion().inverse()
	_face_up = (turn * Vector3.BACK).y > 0.0
	var head := turn * Vector3.UP
	var facing := Vector3(head.x, 0, head.z) * (-1.0 if _face_up else 1.0)
	if facing.length() < 0.2:
		facing = Vector3(-a.global_basis.z.x, 0, -a.global_basis.z.z)
	facing = facing.normalized()
	var hip := a.ragdoll.center()
	var space := a.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(hip + Vector3.UP * 0.4, hip + Vector3.DOWN * 1.5, Layers.SOLID)
	var ground := space.intersect_ray(q)
	var y: float = ground.position.y if not ground.is_empty() else hip.y - 0.12
	a.ragdoll.deactivate(0.4)
	a.global_position = Vector3(hip.x, y + 0.02, hip.z) + facing * (HIP_BEHIND if _face_up else 0.0)
	a.rotation = Vector3(0, atan2(-facing.x, -facing.z), 0)
	a.velocity = Vector3.ZERO
	a.model.position = Vector3.ZERO
	a.set_capsule_height(Locomotion.LOW_HEIGHT)
	a.capsule.disabled = false
	a.reset_physics_interpolation()
	a.body_mod.reset()
	a.locomotion.reset()
	a.set_mode(Actor.Mode.RECOVERING)
	_phase = 0
	if _face_up:
		a.animator.play_action(&"LayToIdle", 0.0, 1.35)
		_left = a.animator.clip_length(&"LayToIdle") / 1.35 - 0.12
	else:
		a.animator.play_action(&"Prone_Idle_Loop", 0.0)
		_left = 0.95


func step(delta: float) -> void:
	_left -= delta
	a.velocity.x = 0.0
	a.velocity.z = 0.0
	a.velocity.y = maxf(a.velocity.y - 18.0 * delta, -20.0) if not a.is_on_floor() else -0.5
	a.move_and_slide()
	if a.intent.ragdoll_pressed or a.hit_sensor.check(delta):
		if a.intent.ragdoll_pressed:
			a.go_ragdoll()
		return
	if not _face_up:
		if _phase == 0 and _left < 0.62:
			_phase = 1
			a.animator.set_state("crouch", 0.32)
		elif _phase == 1 and _left < 0.26:
			_phase = 2
			a.animator.set_state("stand", 0.26)
	if _left <= 0.0:
		a.set_mode(Actor.Mode.CONTROLLED)
		if a.locomotion.has_headroom(Actor.HEIGHT):
			a.set_capsule_height(Actor.HEIGHT)
		else:
			a.locomotion.force_crouch()
