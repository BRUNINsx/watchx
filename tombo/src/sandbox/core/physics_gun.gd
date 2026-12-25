class_name PhysicsGun
extends Node3D
## Mão física: segura um corpo à distância e o leva até um ponto.
##
## O puxão é um motor linear do próprio motor de física, com força limitada pelo
## peso do conjunto. Por ser resolvido junto com colisões e juntas, não atravessa
## parede nem arranca o braço do ragdoll, e continua estável com qualquer massa.

signal grabbed(entity: Node3D)
signal released(entity: Node3D)

const FOLLOW := 10.0         ## 1/s: quão rápido fecha a distância até o alvo
const MAX_SPEED := 24.0      ## m/s
const FORCE := 34.0          ## m/s² de aceleração máxima sobre o conjunto
const BODY_FORCE := 15.0      ## gente: puxão mais macio, para não esticar o braço
const BODY_SPEED := 13.0
const ASSIST := 0.85         ## parte do peso dos demais corpos que o feixe carrega
const GROUP_DAMP := 4.0      ## 1/s: o resto do conjunto acompanha sem balançar
const TURN := 12.0           ## 1/s
const MAX_SPIN := 14.0       ## rad/s

var links: SandboxLinks

var entity: Node3D
var body: PhysicsBody3D
## Onde o ponto agarrado deve ficar (quem usa atualiza a cada passo).
var target := Vector3.ZERO
## Orientação desejada; só vale quando `keep_rotation`.
var target_basis := Basis.IDENTITY
var keep_rotation := true

var _local := Vector3.ZERO
var _motor: Generic6DOFJoint3D
var _group: Array[PhysicsBody3D] = []
var _mass := 1.0
var _ccd: Dictionary = {}


func is_holding() -> bool:
	return entity != null and is_instance_valid(entity) and is_instance_valid(body)


func grab_point() -> Vector3:
	return body.global_transform * _local


func grab_point_interpolated() -> Vector3:
	return body.get_global_transform_interpolated() * _local


func held_rids() -> Array[RID]:
	var out: Array[RID] = []
	for b: PhysicsBody3D in _group:
		if is_instance_valid(b):
			out.append(b.get_rid())
	return out


## Pega `b` pelo ponto `at` (mundo). O corpo precisa ser dinâmico.
func grab(e: Node3D, b: PhysicsBody3D, at: Vector3) -> void:
	release()
	entity = e
	body = b
	_local = b.global_transform.affine_inverse() * at
	target = at
	target_basis = b.global_basis.orthonormalized()
	# Osso solto fica pendurado; objeto inteiro mantém a orientação.
	keep_rotation = e is not Actor
	_collect_group()
	_motor = Generic6DOFJoint3D.new()
	add_child(_motor)
	_motor.global_transform = Transform3D(Basis.IDENTITY, at)
	for axis: String in ["x", "y", "z"]:
		_motor.set("linear_limit_%s/enabled" % axis, false)
		_motor.set("angular_limit_%s/enabled" % axis, false)
		_motor.set("linear_motor_%s/enabled" % axis, true)
		_motor.set("linear_drive_%s/force_limit" % axis, _mass * (BODY_FORCE if e is Actor else FORCE))
	_motor.node_b = b.get_path()
	grabbed.emit(e)


## Solta com a velocidade que o gesto deu.
func release(extra := Vector3.ZERO) -> void:
	if _motor:
		_motor.queue_free()
		_motor = null
	var old := entity
	for b: PhysicsBody3D in _group:
		if is_instance_valid(b):
			if b is RigidBody3D:
				(b as RigidBody3D).continuous_cd = _ccd.get(b, false)
			if not extra.is_zero_approx():
				b.set("linear_velocity", (b.get("linear_velocity") as Vector3) + extra)
			SandboxItem.wake(b)
	entity = null
	body = null
	_group.clear()
	_ccd.clear()
	if old and is_instance_valid(old):
		released.emit(old)


## Todos os corpos presos a este por juntas, com a massa somada.
func _collect_group() -> void:
	_group = SandboxItem.bodies(entity)
	if links:
		for uid: int in links.group_of(links.world.uid_of(entity)):
			var e := links.world.find(uid)
			if e and e != entity:
				_group.append_array(SandboxItem.bodies(e))
	_mass = 0.0
	for b: PhysicsBody3D in _group:
		_mass += float(b.get("mass"))
		if b is RigidBody3D:
			_ccd[b] = (b as RigidBody3D).continuous_cd
			(b as RigidBody3D).continuous_cd = true
	_mass = maxf(_mass, 0.1)


func _physics_process(delta: float) -> void:
	if entity == null:
		return
	if not is_holding() or not body.is_inside_tree():
		release()
		return
	var want := ((target - grab_point()) * FOLLOW).limit_length(BODY_SPEED if entity is Actor else MAX_SPEED)
	_motor.set("linear_motor_x/target_velocity", want.x)
	_motor.set("linear_motor_y/target_velocity", want.y)
	_motor.set("linear_motor_z/target_velocity", want.z)
	SandboxItem.wake(body)
	for b: PhysicsBody3D in _group:
		if is_instance_valid(b) and b != body:
			_carry(b, want, delta)
	if keep_rotation:
		_turn(delta)
	else:
		body.set("angular_velocity", (body.get("angular_velocity") as Vector3) * (1.0 - 4.0 * delta))


## Alivia os corpos ligados: sem isto, uma mão de meio quilo seguraria oitenta.
func _carry(b: PhysicsBody3D, want: Vector3, delta: float) -> void:
	var s := PhysicsServer3D.body_get_direct_state(b.get_rid())
	if s == null or PhysicsServer3D.body_get_mode(b.get_rid()) == PhysicsServer3D.BODY_MODE_STATIC:
		return
	var v := s.linear_velocity
	v -= s.total_gravity * ASSIST * delta
	v += (want - v) * minf(GROUP_DAMP * delta, 1.0)
	s.linear_velocity = v
	s.angular_velocity *= 1.0 - 3.0 * delta


## Leva a orientação ao alvo pela menor rotação, com torque compatível com o
## tamanho do conjunto.
func _turn(delta: float) -> void:
	var s := PhysicsServer3D.body_get_direct_state(body.get_rid())
	if s == null:
		return
	var diff := (target_basis * s.transform.basis.orthonormalized().inverse()).get_rotation_quaternion()
	if diff.w < 0.0:
		diff = -diff
	var angle := diff.get_angle()
	var want := Vector3.ZERO
	if angle > 0.001:
		want = (diff.get_axis() * angle * TURN).limit_length(MAX_SPIN)
	# Num conjunto soldado, um corpo só empurra a parte dele da inércia.
	var share := clampf(_mass / float(body.get("mass")), 1.0, 4.0)
	s.angular_velocity += (want - s.angular_velocity) * minf(0.6 * share, 1.0)
