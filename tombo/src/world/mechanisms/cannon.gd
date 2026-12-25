extends PropMechanism
## Canhão de lançar: o personagem entra pela interação; objeto solto que cair na
## boca também é disparado. Mira em -Z com a elevação de `pitch`.

const PIVOT := Vector3(0, 1.0, -0.05)
const MUZZLE := 1.75
const MUZZLE_SPEED := 21.0
const FUSE := 0.7

var pitch := deg_to_rad(42.0)

var _barrel: Node3D
var _mouth: Area3D
var _loaded: Dictionary = {}   # corpo -> tempo na boca
var _recoil := 0.0


func _ready() -> void:
	_barrel = PropFactory.mesh_node("canhao__cano")
	add_child(_barrel)
	var ball := SphereShape3D.new()
	ball.radius = 0.5
	_mouth = make_area(ball, Vector3.ZERO, Layers.PROPS | Layers.RAGDOLL)
	var use := Interactable.attach(self, "Entrar no canhão", 1.9, Vector3(0, 0.9, 0))
	use.priority = 1
	use.used.connect(fire_actor)
	_pose()


func aim(angle: float) -> void:
	pitch = clampf(angle, deg_to_rad(10.0), deg_to_rad(80.0))
	_pose()


func serialize() -> Dictionary:
	var out := super()
	out["pitch"] = pitch
	return out


func apply_state(state: Dictionary) -> void:
	super(state)
	aim(float(state.get("pitch", pitch)))


func direction() -> Vector3:
	return (global_basis.orthonormalized() * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD).normalized()


func muzzle_speed() -> float:
	return MUZZLE_SPEED * sqrt(strength)


func muzzle_position() -> Vector3:
	return global_transform * PIVOT + direction() * MUZZLE * scale.x


func fire_actor(actor: Actor) -> void:
	if not active:
		return
	var dir := direction()
	# Corpo alinhado ao cano, já fora da boca para não raspar.
	var at := muzzle_position() + dir * 0.6
	actor.teleport(Transform3D(prop.global_basis.orthonormalized(), at - Vector3.UP * 0.9))
	actor.go_ragdoll(dir * muzzle_speed(), Vector3.INF, 1.5)
	_bang()


func _pose() -> void:
	_barrel.transform = Transform3D(Basis(Vector3.RIGHT, pitch), PIVOT + Basis(Vector3.RIGHT, pitch) * Vector3(0, 0, _recoil))
	if _mouth:
		_mouth.position = PIVOT + Basis(Vector3.RIGHT, pitch) * Vector3(0, 0, -MUZZLE)


func step(delta: float) -> void:
	if not active:
		return
	var inside := _mouth.get_overlapping_bodies()
	for body: Node3D in inside:
		if body == prop:
			continue
		_loaded[body] = float(_loaded.get(body, 0.0)) + delta
		if _loaded[body] > FUSE:
			_loaded.erase(body)
			add_velocity(body, direction() * muzzle_speed() - velocity_of(body))
			_bang()
	for body: Variant in _loaded.keys():
		if not is_instance_valid(body) or body not in inside:
			_loaded.erase(body)


func _bang() -> void:
	_recoil = 0.45
	Events.camera_shake.emit(0.5)
	Fx.burst(&"smoke", muzzle_position(), direction(), 0.8)
	Sfx.play_3d("cannon", muzzle_position(), 1.0)


func _process(delta: float) -> void:
	if _recoil > 0.0:
		_recoil = maxf(_recoil - delta * 1.2, 0.0)
		_pose()
