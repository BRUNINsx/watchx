class_name AiDriver
extends Node
## Motorista automático simples: segue um rumo ou uma lista de pontos numa
## velocidade. Serve para trânsito e testes. Adicione como filho do Vehicle.

signal arrived()

@export var target_speed := 10.0          ## m/s
## Raio para considerar um ponto alcançado.
@export var reach := 4.0
@export var loop := false
## Para quando há algo sólido na frente.
@export var avoid_obstacles := true

var path: PackedVector3Array = []
var heading := Vector3.ZERO               ## Usado quando não há `path`.
var active := true

var _i := 0
var _tick := 0
var _blocked := 0.0                        ## Distância livre desejada: 0 = livre, 1 = pare.
var _query := PhysicsRayQueryParameters3D.new()


static func attach(v: Vehicle, speed: float, points := PackedVector3Array()) -> AiDriver:
	var ai := AiDriver.new()
	ai.name = "AiDriver"
	ai.target_speed = speed
	ai.path = points
	ai.heading = -v.global_basis.z
	v.add_child(ai)
	return ai


func _physics_process(_delta: float) -> void:
	var v := get_parent() as Vehicle
	# O jogador assumiu, ou não há mais ninguém ao volante de um carro capotado.
	if not active or (Game.gameplay and Game.gameplay.control_target == v):
		return
	var xf := v.global_transform
	var dir := _wanted_direction(xf.origin)
	if dir == Vector3.ZERO:
		_drive(v, 0.0, 0.0)
		return
	var local := xf.basis.inverse() * dir
	var angle := atan2(local.x, -local.z)
	_tick += 1
	if avoid_obstacles and _tick % 8 == 0:
		_look_ahead(v, xf)
	var speed := target_speed * clampf(1.2 - absf(angle), 0.35, 1.0) * (1.0 - _blocked)
	_drive(v, clampf(angle * 2.2, -1.0, 1.0), speed)


func _wanted_direction(from: Vector3) -> Vector3:
	if path.is_empty():
		return heading
	var to := path[_i] - from
	to.y = 0.0
	if to.length() < reach:
		if _i + 1 < path.size():
			_i += 1
		elif loop:
			_i = 0
		else:
			arrived.emit()
			path = []
			heading = Vector3.ZERO
			return Vector3.ZERO
		to = path[_i] - from
		to.y = 0.0
	return to.normalized()


func _look_ahead(v: Vehicle, xf: Transform3D) -> void:
	var speed := maxf(v.dynamics.forward_speed, 0.0)
	var reach_m := 3.0 + speed * speed / 12.0
	_query.from = xf * Vector3(0, v.spec.com.y + 0.1, -v.spec.size.z * 0.5)
	_query.to = _query.from - xf.basis.z * reach_m
	_query.collision_mask = Layers.VEHICLES | Layers.PROPS | Layers.WORLD | Layers.CHARACTER
	_query.exclude = [v.get_rid()]
	var hit := v.get_world_3d().direct_space_state.intersect_ray(_query)
	_blocked = 0.0
	if not hit.is_empty() and (hit.normal as Vector3).y < 0.6:
		_blocked = clampf(1.15 - _query.from.distance_to(hit.position) / reach_m, 0.0, 1.0)


func _drive(v: Vehicle, wheel: float, speed: float) -> void:
	v.steer = wheel
	var now := v.dynamics.forward_speed
	var err := speed - now
	v.throttle = clampf(err * 0.45, 0.0, 1.0) if speed > 0.2 else 0.0
	# Só freia andando: parado, o pedal engataria a ré.
	v.brake = clampf(-err * 0.35, 0.0, 1.0) if now > 1.0 else 0.0
	v.handbrake = 1.0 if speed <= 0.2 and now <= 1.0 else 0.0
