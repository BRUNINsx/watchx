class_name PropMechanism
extends Node3D
## Parte viva de um objeto da categoria "mecanismos". O Sandbox liga/desliga
## (`active`) e ajusta (`strength`, 0.25 a 3, 1 = padrão).

const STRENGTH_MIN := 0.25
const STRENGTH_MAX := 3.0

var prop: Prop
var active := true:
	set = set_active
var strength := 1.0:
	set = set_strength
## Relógio próprio: reiniciar o mapa devolve o ciclo ao começo.
var time := 0.0

var _movers: Array[AnimatableBody3D] = []
var _settle := 0


func set_active(value: bool) -> void:
	active = value


func set_strength(value: float) -> void:
	strength = clampf(value, STRENGTH_MIN, STRENGTH_MAX)


func reset() -> void:
	time = 0.0
	settle()


## Depois de um salto de posição a parte móvel fica dois passos sem colidir;
## senão o deslocamento viraria velocidade e arremessaria o que está perto.
func settle() -> void:
	_settle = 3
	for body in _movers:
		body.collision_layer = 0


func _physics_process(delta: float) -> void:
	if _settle > 0:
		_settle -= 1
		if _settle == 0:
			for body in _movers:
				body.collision_layer = Layers.PROPS
	step(delta)


## Passo de física de cada mecanismo.
func step(_delta: float) -> void:
	pass


func serialize() -> Dictionary:
	return {"active": active, "strength": strength, "time": time}


func apply_state(state: Dictionary) -> void:
	active = bool(state.get("active", true))
	strength = float(state.get("strength", 1.0))
	time = float(state.get("time", 0.0))


## Parte móvel que empurra tudo e não é empurrada: corpo cinemático filho do
## objeto, com as formas dadas em [tipo, medidas, centro, rotação].
func make_kinematic(shapes: Array, mesh_id: String) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = Layers.PROPS
	body.collision_mask = 0
	body.set_meta("surface", "metal")
	for entry: Array in shapes:
		var made := PropFactory.make_shape(entry)
		var cs := CollisionShape3D.new()
		cs.shape = made[0]
		cs.transform = made[1]
		body.add_child(cs)
	if not mesh_id.is_empty():
		body.add_child(PropFactory.mesh_node(mesh_id))
	add_child(body)
	prop.add_collision_exception_with(body)
	_movers.append(body)
	settle()
	return body


## Área que só enxerga o que o mecanismo mexe.
func make_area(shape: Shape3D, at: Vector3, mask := Layers.PROPS | Layers.VEHICLES | Layers.CHARACTER | Layers.RAGDOLL) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = mask
	area.monitorable = false
	var cs := CollisionShape3D.new()
	cs.shape = shape
	area.add_child(cs)
	add_child(area)
	area.position = at
	return area


## Soma velocidade a qualquer corpo, do jeito que cada tipo aceita.
static func add_velocity(body: Node3D, dv: Vector3) -> void:
	if body is RigidBody3D:
		var rigid := body as RigidBody3D
		if not rigid.freeze:
			rigid.sleeping = false
			rigid.linear_velocity += dv
	elif body is PhysicalBone3D:
		(body as PhysicalBone3D).linear_velocity += dv
	elif body is CharacterBody3D:
		(body as CharacterBody3D).velocity += dv


## Troca só a componente da velocidade ao longo de `axis`.
static func set_axis_velocity_of(body: Node3D, axis: Vector3, speed: float) -> void:
	add_velocity(body, axis * (speed - velocity_of(body).dot(axis)))


static func velocity_of(body: Node3D) -> Vector3:
	if body is RigidBody3D:
		return (body as RigidBody3D).linear_velocity
	if body is PhysicalBone3D:
		return (body as PhysicalBone3D).linear_velocity
	if body is CharacterBody3D:
		return (body as CharacterBody3D).velocity
	return Vector3.ZERO
