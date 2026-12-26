class_name SandboxPhysics
extends RefCounted
## Brinquedos de mundo: gravidade, câmera lenta e explosão.

signal changed()

const GRAVITY := {"normal": 9.8, "lua": 1.62, "zero": 0.0}
const TIME := {"normal": 1.0, "lento": 0.4, "matrix": 0.12}
## nome -> [raio em metros, velocidade no centro em m/s]
const BLASTS := {"pequena": [4.0, 9.0], "media": [8.0, 16.0], "grande": [14.0, 26.0]}

var gravity := "normal"
var time := "normal"

var _game: Gameplay
var _default_gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))


func setup(game: Gameplay) -> void:
	_game = game


func set_gravity(name: String) -> void:
	gravity = name if GRAVITY.has(name) else "normal"
	var value: float = _default_gravity if gravity == "normal" else GRAVITY[gravity]
	PhysicsServer3D.area_set_param(_game.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, value)
	# Quem dorme não percebe que o mundo mudou.
	for n: Node in _game.find_children("*", "RigidBody3D", true, false):
		if not (n as RigidBody3D).freeze:
			SandboxItem.wake(n as RigidBody3D)
	changed.emit()


func set_time(name: String) -> void:
	time = name if TIME.has(name) else "normal"
	Engine.time_scale = TIME[time]
	changed.emit()


## O espaço físico continua vivo entre partidas: sair sem isto deixaria a
## Carreira na Lua.
func reset() -> void:
	set_gravity("normal")
	set_time("normal")


## Tudo que a explosão alcançaria: a coisa -> ponto dela mais perto do centro.
func in_blast(center: Vector3, size: String) -> Dictionary:
	var shape := SphereShape3D.new()
	shape.radius = BLASTS[size][0]
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, center)
	query.collision_mask = Layers.PROPS | Layers.VEHICLES | Layers.CHARACTER | Layers.RAGDOLL
	var out := {}
	for r: Dictionary in _game.get_world_3d().direct_space_state.intersect_shape(query, 128):
		var e := SandboxItem.entity_of(r.collider)
		if e and not SandboxItem.is_held_still(e):
			out[e] = true
	return out


func explode(center: Vector3, size: String) -> int:
	var radius: float = BLASTS[size][0]
	var speed: float = BLASTS[size][1]
	var targets := in_blast(center, size)
	for e: Node3D in targets:
		if not is_instance_valid(e):
			continue
		var away := SandboxVisuals.world_aabb(e).get_center() - center
		var strength := clampf(1.0 - away.length() / radius, 0.15, 1.0)
		# Para fora e um pouco para cima: arco em vez de arrastar no chão.
		var push := (away.normalized() + Vector3.UP * 0.6).normalized() * speed * strength
		var mass := SandboxItem.mass_of(e)
		if e is Actor:
			(e as Actor).go_ragdoll(push, center)
			continue
		if e is Vehicle:
			Explosion.push_vehicle(e as Vehicle, away, strength, {"pequena": 6.0e4, "media": 2.0e5, "grande": 5.0e5}[size])
			continue
		var body := e as RigidBody3D
		SandboxItem.wake(body)
		# Peso pesado anda menos, mas não a ponto de ignorar a explosão.
		push *= clampf(pow(60.0 / mass, 0.3), 0.35, 1.3)
		body.linear_velocity += push
		body.angular_velocity += push.cross(Vector3.UP).normalized() * -minf(push.length() * 0.35, 6.0)
		if e.has_method("take_hit"):
			e.call("take_hit", 0.5 * mass * push.length_squared(), center, push.normalized())
	var force := {"pequena": 0.5, "media": 0.8, "grande": 1.0}[size] as float
	Fx.burst(&"smoke", center, Vector3.UP, force)
	Fx.burst(&"sparks", center, Vector3.UP, force)
	Fx.burst(&"dirt", center, Vector3.UP, force)
	Sfx.play_3d("explosion", center, force)
	Events.camera_shake.emit(force)
	return targets.size()
