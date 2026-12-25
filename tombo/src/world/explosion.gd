class_name Explosion
extends RefCounted
## Explosão: impulso radial em tudo ao redor, dano em objetos e ragdoll nos
## personagens. Usada pelo barril explosivo; o Sandbox pode chamar direto.


## `energy` em joules na origem (barril: 60 mil). O raio cresce com a raiz cúbica.
static func blast(from: Node3D, pos: Vector3, energy: float, source: Node3D = null) -> void:
	var radius := 0.17 * pow(energy, 1.0 / 3.0)
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = radius
	query.shape = ball
	query.transform = Transform3D(Basis(), pos)
	query.collision_mask = Layers.PROPS | Layers.VEHICLES | Layers.CHARACTER | Layers.RAGDOLL
	var seen := {}
	for hit: Dictionary in from.get_world_3d().direct_space_state.intersect_shape(query, 64):
		var body := hit.collider as Node3D
		if body == null or body == source or seen.has(body):
			continue
		seen[body] = true
		_push(body, pos, radius, energy, source)
	var info := Impact.make(Impact.Kind.PROP_BREAK, pos, 30.0, energy * 0.05, source)
	info.material = &"metal"
	info.tag = &"explosao"
	Events.impact.emit(info)
	Events.camera_shake.emit(1.0)
	Fx.burst(&"smoke", pos, Vector3.UP, 1.0)
	Fx.burst(&"sparks", pos, Vector3.UP, 1.0)
	Sfx.play_3d("explosion", pos, 1.0)


static func _push(body: Node3D, pos: Vector3, radius: float, energy: float, source: Node3D) -> void:
	var center := body.global_position
	if body is RigidBody3D:
		center = body.global_transform * (body as RigidBody3D).center_of_mass
	var away := center - pos
	var falloff := clampf(1.0 - away.length() / (radius * 1.15), 0.0, 1.0)
	# Um pouco para cima: arremesso mais legível do que raspar no chão.
	var dir := (away.normalized() + Vector3.UP * 0.6).normalized()
	var impulse := sqrt(energy) * 22.0 * falloff
	if body is Actor:
		(body as Actor).go_ragdoll(dir * 20.0 * falloff, pos)
	elif body is RigidBody3D:
		var rigid := body as RigidBody3D
		rigid.sleeping = false
		rigid.apply_impulse(dir * minf(impulse, rigid.mass * 24.0), (pos - center).limit_length(0.3))
		if body is Prop and body != source:
			(body as Prop).take_hit(energy * 0.12 * falloff, center, dir)
	elif body is PhysicalBone3D:
		var bone := body as PhysicalBone3D
		bone.apply_central_impulse(dir * minf(impulse * 0.05, bone.mass * 20.0))
