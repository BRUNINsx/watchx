class_name CameraRig
extends Node3D
## Câmera de terceira pessoa com colisão, vistas por tipo de alvo, tremor e voo
## livre. Roda por quadro, lendo as posições interpoladas.

## vista -> [distância, altura do pivô, deslocamento lateral, fov]
const ACTOR_VIEWS := [[4.0, 0.25, 0.35, 66.0], [6.5, 0.5, 0.0, 62.0], [2.2, 0.15, 0.5, 72.0]]
const VEHICLE_VIEWS := [[1.0, 1.0, 0.0, 66.0], [1.6, 1.5, 0.0, 60.0], [0.0, 0.0, 0.0, 76.0]]
const PITCH_MIN := -1.35
const PITCH_MAX := 1.1
const FLY_SPEED := 9.0

var camera: Camera3D
var target: Node3D
## O Sandbox liga para voar com a câmera sem personagem.
var free_fly := false
## Direção em volta do alvo. `yaw` também define a frente do analógico.
var yaw := 0.0
var pitch := -0.2
var view := 0

var _focus := Vector3.ZERO
var _dist := 4.0
var _shoulder := 0.35
var _fov := 66.0
var _roll := 0.0
var _trauma := 0.0
var _look_idle := 9.0
var _shape := SphereShape3D.new()
var _noise := FastNoiseLite.new()
var _t := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 50
	camera = Camera3D.new()
	camera.near = 0.08
	camera.far = 900.0
	add_child(camera)
	camera.make_current()
	_shape.radius = 0.22
	_noise.frequency = 1.0
	Events.camera_shake.connect(func(amount: float) -> void:
		_trauma = minf(_trauma + amount * float(Settings.get_value("game/camera_shake")), 1.0))


func set_target(t: Node3D) -> void:
	var from_vehicle := is_instance_valid(target) and target is Vehicle
	target = t
	view = 0
	free_fly = t == null
	if t == null:
		_focus = camera.global_position
		return
	if t is Vehicle and not from_vehicle:
		yaw = _yaw_of(t.global_basis)
		pitch = -0.22
	elif t is Actor and not from_vehicle:
		yaw = _yaw_of(t.global_basis)
	if _focus.distance_to(t.global_position) > 25.0:
		snap()


## Pula direto para o alvo, sem varrer o mapa.
func snap() -> void:
	if is_instance_valid(target):
		_focus = _wanted_focus()
		yaw = _yaw_of(target.global_basis)


func next_view() -> void:
	view = (view + 1) % 3


## Direção em que a câmera olha.
func aim_dir() -> Vector3:
	return -camera.global_basis.z


func _process(delta: float) -> void:
	_t += delta
	var look := Controls.consume_look()
	yaw = wrapf(yaw - look.x, -PI, PI)
	pitch = clampf(pitch - look.y, PITCH_MIN, PITCH_MAX)
	_look_idle = 0.0 if look.length() > 0.0005 else _look_idle + delta
	if free_fly or not is_instance_valid(target):
		_fly(delta)
	elif target is Vehicle:
		_follow_vehicle(target as Vehicle, delta)
	else:
		_follow_actor(target as Actor, delta)
	_shake(delta)


func _wanted_focus() -> Vector3:
	if target is Actor:
		return (target as Actor).focus_point()
	return target.get_global_transform_interpolated().origin


func _follow_actor(a: Actor, delta: float) -> void:
	var v: Array = ACTOR_VIEWS[view]
	var speed := a.focus_velocity().length()
	var rag := a.mode == Actor.Mode.RAGDOLL
	var goal: Vector3 = a.focus_point() + Vector3.UP * float(v[1])
	# Vertical mais macia que a horizontal: degrau e pulo não sacodem a tela.
	var k_h := 1.0 - exp(-22.0 * delta)
	var k_v := 1.0 - exp(-(14.0 if speed > 9.0 or rag else 9.0) * delta)
	_focus.x = lerpf(_focus.x, goal.x, k_h)
	_focus.z = lerpf(_focus.z, goal.z, k_h)
	_focus.y = lerpf(_focus.y, goal.y, k_v)
	var dist: float = v[0] + (1.2 if rag else 0.0) + clampf(speed - 6.0, 0.0, 14.0) * 0.12
	_roll = lerpf(_roll, -(a.parkour.wall_side() if a.parkour else 0.0) * 0.12, 1.0 - exp(-7.0 * delta))
	_place(dist, 0.0 if rag else v[2], v[3] + _speed_fov(speed), delta, [a.get_rid()])


## A corrida abre o campo de visão de verdade; a queda livre, mais ainda.
static func _speed_fov(speed: float) -> float:
	return clampf(speed - 5.0, 0.0, 4.5) * 2.2 + clampf(speed - 9.5, 0.0, 14.0) * 0.7


func _follow_vehicle(v: Vehicle, delta: float) -> void:
	var size := vehicle_size(v)
	var xf := v.get_global_transform_interpolated()
	var spec: Array = VEHICLE_VIEWS[view]
	var speed := v.linear_velocity.length()
	if view == 2:
		# Capô: presa ao carro, com o olhar livre por cima.
		_focus = xf * Vector3(0, size.y * 0.78, -size.z * 0.12)
		var free := wrapf(yaw - _yaw_of(xf.basis), -PI, PI) if _look_idle < 1.2 else 0.0
		yaw = _yaw_of(xf.basis) + lerpf(free, 0.0, 1.0 - exp(-3.0 * delta) if _look_idle > 0.6 else 0.0)
		camera.global_transform = Transform3D(xf.basis.orthonormalized() * Basis(Vector3.UP, free), _focus)
		_fov = lerpf(_fov, spec[3] + speed * 0.25, 1.0 - exp(-4.0 * delta))
		camera.fov = _fov
		return
	var goal: Vector3 = xf.origin + Vector3.UP * (size.y * 0.55 + 0.35 * float(spec[1]))
	_focus = _focus.lerp(goal, 1.0 - exp(-26.0 * delta))
	# Sem o dedo na câmera ela volta para trás do carro, seguindo para onde ele VAI.
	if _look_idle > 0.9 and speed > 2.0:
		var dir := v.linear_velocity
		if dir.dot(-xf.basis.z) < -1.0:
			dir = -dir if speed < 9.0 else dir
		var want := atan2(-dir.x, -dir.z)
		yaw = lerp_angle(yaw, want, 1.0 - exp(-clampf(speed * 0.35, 0.8, 4.5) * delta))
		pitch = lerpf(pitch, -0.2, 1.0 - exp(-1.6 * delta))
	_roll = lerpf(_roll, 0.0, 1.0 - exp(-5.0 * delta))
	_place(size.z * 0.5 + 2.9 * spec[0] + size.y * 0.7, 0.0, spec[3] + clampf(speed, 0.0, 45.0) * 0.38, delta, [v.get_rid()])


func _place(dist: float, shoulder: float, fov: float, delta: float, exclude: Array[RID]) -> void:
	var basis_now := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	_shoulder = lerpf(_shoulder, shoulder, 1.0 - exp(-6.0 * delta))
	var pivot := _focus + basis_now.x * _shoulder
	var free := _clearance(pivot, basis_now.z, dist, exclude)
	# Aproxima na hora para não atravessar parede; afasta devagar.
	_dist = free if free < _dist else lerpf(_dist, free, 1.0 - exp(-5.0 * delta))
	_fov = lerpf(_fov, minf(fov, 92.0), 1.0 - exp(-4.0 * delta))
	camera.fov = _fov
	camera.global_transform = Transform3D(basis_now * Basis(Vector3.BACK, _roll), pivot + basis_now.z * _dist)


func _clearance(from: Vector3, dir: Vector3, dist: float, exclude: Array[RID]) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape
	q.transform.origin = from
	q.motion = dir * dist
	q.collision_mask = Layers.WORLD
	q.exclude = exclude
	var r := get_world_3d().direct_space_state.cast_motion(q)
	return maxf(dist * r[0], 0.45)


func _fly(delta: float) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var m := Controls.move_vector()
	var up := Input.get_action_strength("jump") - Input.get_action_strength("crouch")
	var boost := 3.0 if Controls.read_sprint() else 1.0
	_focus += (b * Vector3(m.x, 0, m.y) + Vector3.UP * up) * FLY_SPEED * boost * delta
	camera.global_transform = Transform3D(b, camera.global_position.lerp(_focus, 1.0 - exp(-14.0 * delta)))
	_fov = lerpf(_fov, 66.0, 1.0 - exp(-4.0 * delta))
	camera.fov = _fov
	_roll = 0.0


func _shake(delta: float) -> void:
	_trauma = maxf(_trauma - delta * 1.5, 0.0)
	if _trauma <= 0.0:
		return
	var p := _trauma * _trauma
	var s := _t * 26.0
	camera.global_basis = camera.global_basis * Basis.from_euler(Vector3(
		_noise.get_noise_2d(s, 0.0) * 0.06, _noise.get_noise_2d(s, 50.0) * 0.05, _noise.get_noise_2d(s, 90.0) * 0.07) * p)


static func vehicle_size(v: Vehicle) -> Vector3:
	if v.has_meta("size"):
		return v.get_meta("size")
	var box := AABB(Vector3(-0.9, 0, -2.0), Vector3(1.8, 1.45, 4.0))
	for m: Node in v.find_children("*", "MeshInstance3D", true, false):
		if not (m as MeshInstance3D).is_visible_in_tree():
			continue
		box = box.merge(v.global_transform.affine_inverse() * (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb())
	v.set_meta("size", box.size)
	return box.size


static func _yaw_of(b: Basis) -> float:
	return atan2(b.z.x, b.z.z)
