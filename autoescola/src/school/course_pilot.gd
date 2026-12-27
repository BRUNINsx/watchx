class_name CoursePilot
extends RefCounted
## O instrutor fazendo o exercício: segue os portões pelos pedais, como o aluno.

signal finished()

const REACH := 2.2

var _pilot: RefCounted
var _points: Array[Vector3] = []
var _i := 0
var _stop: Dictionary = {}
var _hold := 0.0
var _hill := false
var _climbed := false
var _speed := 3.6                  ## m/s
var _time := 0.0
var _over := false


func setup(course: Dictionary, step: Dictionary) -> void:
	_pilot = load("res://src/vehicles/vehicle_pilot.gd").new()
	_hill = step.do == "hill"
	for g: Dictionary in course.gates:
		_points.append(g.pos)
	_stop = course.stop
	_pilot.reverse = step.get("reverse", false)
	_speed = minf(float(step.get("vmax", step.get("vmin", 18.0) + 4.0)) * 0.8 / 3.6, 9.5)
	if not _hill and not _stop.is_empty():
		_points.append(_stop.pos)


func drive(v: SimVehicle, dt: float) -> void:
	_time += dt
	if not v.engine_on:
		v.start_engine()
	if v.handbrake > 0.0:
		v.handbrake = 0.0
	if _hill and not _climbed:
		_climb(v, dt)
	elif _i < _points.size():
		var nose := v.rear_point() if _pilot.reverse else v.front_point()
		_pilot.target_point = _points[_i]
		_pilot.target_speed = _speed
		var last := _i == _points.size() - 1
		var d := nose.distance_to(_points[_i])
		if last and not _stop.is_empty():
			_pilot.target_speed = minf(_speed, sqrt(maxf(2.0 * 2.0 * (d - 0.4), 0.0)))
		if d < (0.9 if last else REACH + _speed * 0.25):
			_i += 1
	else:
		_pilot.target_speed = 0.0
		_hold += dt
		if _hold > 1.6 and v.speed_kmh < 0.6:
			_done()
	_pilot.drive(v, dt)
	if _time > 75.0:
		_done()


func _climb(v: SimVehicle, dt: float) -> void:
	var d := v.front_point().distance_to(_stop.pos)
	_pilot.target_point = _points[-1]
	_pilot.target_speed = minf(3.5, sqrt(maxf(2.0 * 1.5 * (d - 0.3), 0.0)))
	if d < 0.9 or v.speed_kmh < 0.4 and d < 2.0:
		_pilot.target_speed = 0.0
		_hold += dt
		if _hold > 2.5:
			_climbed = true
			_hold = 0.0


func _done() -> void:
	if not _over:
		_over = true
		finished.emit()
