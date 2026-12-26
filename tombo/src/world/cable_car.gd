class_name CableCar
extends Node3D
## Teleférico: cabines que sobem por um cabo e descem pelo outro, sem parar.
## O chão da cabine é corpo cinemático: dá para embarcar na estação e ir de carona.

const SPEED := 4.0
const HANG := 6.9            ## Do cabo ao piso da cabine.
const TURN := 3.0            ## Metros da volta em cada ponta.

## Pontos do cabo, da estação de baixo à de cima, no eixo da linha.
@export var points := PackedVector3Array()
@export var side := 2.4
@export var cabins := 6

var _cars: Array[AnimatableBody3D] = []
var _up := Curve3D.new()
var _length := 0.0
var _clock := 0.0


func _ready() -> void:
	if points.size() < 2:
		return
	var along := points[-1] - points[0]
	along.y = 0.0
	var across := Vector3.UP.cross(along.normalized()) * side
	for p: Vector3 in points:
		_up.add_point(p - across)
	for i in range(points.size() - 1, -1, -1):
		_up.add_point(points[i] + across)
	_up.add_point(points[0] - across)
	_length = _up.get_baked_length()
	for i in cabins:
		_cars.append(_make_car())
	_place()


func _make_car() -> AnimatableBody3D:
	var car := AnimatableBody3D.new()
	car.collision_layer = Layers.WORLD
	car.collision_mask = 0
	car.set_meta("surface", "metal")
	for entry: Array in [[Vector3(2.0, 0.14, 2.6), Vector3(0, 0.07, 0)], [Vector3(2.0, 0.12, 2.6), Vector3(0, 2.36, 0)],
			[Vector3(0.08, 1.0, 2.6), Vector3(-0.96, 0.6, 0)], [Vector3(0.08, 1.0, 2.6), Vector3(0.96, 0.6, 0)]]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = entry[0]
		shape.shape = box
		shape.position = entry[1]
		car.add_child(shape)
	car.add_child(PropFactory.mesh_node("teleferico__cabine"))
	add_child(car)
	return car


func _physics_process(delta: float) -> void:
	_clock += delta
	_place()


func _place() -> void:
	for i in _cars.size():
		var s := fposmod(_clock * SPEED + _length * i / _cars.size(), _length)
		var p := _up.sample_baked(s)
		var ahead := _up.sample_baked(fposmod(s + TURN, _length)) - _up.sample_baked(fposmod(s - TURN, _length))
		ahead.y = 0.0
		_cars[i].transform = Transform3D(Basis.looking_at(ahead.normalized()), p + Vector3.DOWN * HANG)
