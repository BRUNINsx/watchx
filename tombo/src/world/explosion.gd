class_name Explosion
extends RefCounted
## Explosão: impulso radial em tudo ao redor, dano em objetos e ragdoll nos
## personagens. Usada pelo barril, pelos carros e pelas ferramentas do Sandbox.

const MAX_SPEED := 34.0              ## Ninguém sai daqui mais rápido do que isto (m/s).
const MAX_BODIES := 96
const CAR_REFERENCE := 400000.0      ## Energia que joga um compacto a ~20 m.


## `energy` em joules na origem (barril: 60 mil; carro: 400 mil). O raio cresce
## com a raiz cúbica. `style` "car" troca o efeito e o som.
static func blast(from: Node3D, pos: Vector3, energy: float, source: Node3D = null, style := &"") -> void:
	var radius := 0.17 * pow(energy, 1.0 / 3.0)
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = radius
	query.shape = ball
	query.transform = Transform3D(Basis(), pos)
	query.collision_mask = Layers.PROPS | Layers.VEHICLES | Layers.CHARACTER | Layers.RAGDOLL
	var seen := {}
	for hit: Dictionary in from.get_world_3d().direct_space_state.intersect_shape(query, MAX_BODIES):
		var body := hit.collider as Node3D
		if body == null or body == source or seen.has(body):
			continue
		seen[body] = true
		_push(body, pos, radius, energy, source)
	var info := Impact.make(Impact.Kind.PROP_BREAK, pos, 30.0, energy * 0.05, source)
	info.material = &"metal"
	info.tag = &"explosao"
	Events.impact.emit(info)
	_show(pos, style)


static func _show(pos: Vector3, style: StringName) -> void:
	# O efeito completo já traz tremor pela distância e câmera lenta.
	var kind: StringName = &"car_explosion" if style == &"car" else &"explosion"
	if FxLibrary.KINDS.has(kind):
		Fx.burst(kind, pos, Vector3.UP, 1.0)
	else:
		Events.camera_shake.emit(1.0)
		for part: StringName in [&"fire", &"smoke", &"sparks"]:
			Fx.burst(part, pos, Vector3.UP, 1.0)
	Sfx.play_3d("explosao_carro" if style == &"car" and Sfx.library.has("explosao_carro") else "explosion", pos, 1.0)


static func capped(v: Vector3) -> Vector3:
	return v.limit_length(MAX_SPEED) if v.is_finite() else Vector3.ZERO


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
	elif body is Vehicle:
		push_vehicle(body as Vehicle, away, falloff, energy)
	elif body is RigidBody3D:
		var rigid := body as RigidBody3D
		if not rigid.freeze:
			rigid.sleeping = false
			# Peso conta menos que na física de escola: poste e contêiner também voam.
			var dv := minf(impulse / rigid.mass, 24.0)
			rigid.linear_velocity = capped(rigid.linear_velocity + dir * dv)
			rigid.angular_velocity = (rigid.angular_velocity + dir.cross(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5)) * dv).limit_length(14.0)
		if body is Prop and body != source:
			(body as Prop).take_hit(energy * 0.12 * falloff, center, dir)
	elif body is PhysicalBone3D:
		var bone := body as PhysicalBone3D
		bone.apply_central_impulse(dir * minf(impulse * 0.05, bone.mass * 20.0))


## Carro voa pela massa: compacto dá cambalhota, caminhão mal sai do chão.
static func push_vehicle(car: Vehicle, away: Vector3, falloff: float, energy: float) -> void:
	var power := sqrt(energy / CAR_REFERENCE)
	var flat := Vector3(away.x, 0, away.z)
	var dir := (flat.normalized() + Vector3.UP * 0.75).normalized()
	var dv := dir * minf(16.5 * power * falloff * pow(950.0 / car.mass, 0.55), 22.0)
	if not car.freeze:
		car.sleeping = false
		car.linear_velocity = capped(car.linear_velocity + dv)
		var roll := Vector3.UP.cross(dir) * dv.length() * 0.28 + Vector3.UP * randf_range(-0.8, 0.8) * falloff
		car.angular_velocity = (car.angular_velocity + roll).limit_length(9.0)
	car.damage.on_blast(dv, power * falloff)
