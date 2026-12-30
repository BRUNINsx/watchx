class_name Recovery
extends RefCounted
## Levantar do ragdoll: descobre como o corpo caiu, põe o Actor embaixo dele e
## cruza a pose física com o clipe de levantar.

const RATE := 1.2              # os clipes de levantar foram feitos com calma demais para um jogo

var a: Actor
var _left := 0.0
var _face_up := true


func _init(actor: Actor) -> void:
	a = actor


## Se equilibrou: volta ao controle de onde está, em pé.
func stand() -> void:
	var facing := a.ragdoll.facing()
	var hip := a.ragdoll.center()
	_place(hip, facing, 0.3)
	a.locomotion.reset()
	a.set_capsule_height(Actor.HEIGHT)
	a.animator.set_state("stand", 0.0)
	a.set_mode(Actor.Mode.CONTROLLED)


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
	var reflex := a.ragdoll.reflex
	if reflex.pain_worst > 4.0:
		a.body_mod.sore.start(reflex.pain_region, reflex.pain_worst / 11.0)
	_place(a.ragdoll.center(), facing, 0.4)
	a.locomotion.reset()
	a.set_mode(Actor.Mode.RECOVERING)
	# Nos dois clipes o quadril começa em cima da raiz: o corpo levanta de onde caiu.
	var clip := &"Levantar_Costas" if _face_up else &"Levantar_Frente"
	a.animator.play_action(clip, 0.0, RATE)
	_left = a.animator.clip_length(clip) / RATE - 0.12


## Põe o Actor no chão embaixo do quadril, virado para `facing`.
func _place(hip: Vector3, facing: Vector3, blend: float) -> void:
	var space := a.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(hip + Vector3.UP * 0.4, hip + Vector3.DOWN * 1.5, Layers.SOLID)
	var ground := space.intersect_ray(q)
	var y: float = ground.position.y if not ground.is_empty() else hip.y - 0.12
	a.ragdoll.deactivate(blend)
	a.global_position = _room(Vector3(hip.x, y + 0.02, hip.z), hip)
	a.rotation = Vector3(0, atan2(-facing.x, -facing.z), 0)
	a.velocity = Vector3.ZERO
	a.model.position = Vector3.ZERO
	a.set_capsule_height(Locomotion.LOW_HEIGHT)
	a.capsule.disabled = false
	a.reset_physics_interpolation()
	a.body_mod.reset()


## Lugar mais perto onde a cápsula cabe. O corpo mole escorrega para vãos de um
## palmo (entre casa e muro); em pé ali, ficaria entalado para sempre.
func _room(at: Vector3, hip: Vector3) -> Vector3:
	if _fits(at):
		return at
	var space := a.get_world_3d().direct_space_state
	for need_sight: bool in [true, false]:
		for ring in 10:
			var r := 0.3 * (ring + 1)
			for up: float in [0.0, 0.8, 1.8, 3.2]:
				for k in 12:
					var p := at + Vector3(r, up, 0).rotated(Vector3.UP, k * TAU / 12.0)
					if not _fits(p):
						continue
					if need_sight and not space.intersect_ray(PhysicsRayQueryParameters3D.create(hip, p + Vector3.UP * 0.6, Layers.WORLD)).is_empty():
						continue
					var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 4.0, Layers.WORLD))
					if not down.is_empty() and _fits(down.position + Vector3.UP * 0.02):
						return down.position + Vector3.UP * 0.02
	return at


## Encostar na parede é normal; só conta quando nem um corpo magro cabe.
func _fits(at: Vector3) -> bool:
	var thin := CapsuleShape3D.new()
	thin.radius = Actor.RADIUS * 0.7
	thin.height = Locomotion.LOW_HEIGHT - 0.35
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = thin
	q.collision_mask = Layers.WORLD
	q.transform.origin = at + Vector3.UP * (0.35 + thin.height * 0.5)
	return a.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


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
	if _left <= 0.0:
		a.set_mode(Actor.Mode.CONTROLLED)
		if a.locomotion.has_headroom(Actor.HEIGHT):
			a.set_capsule_height(Actor.HEIGHT)
		else:
			a.locomotion.force_crouch()
