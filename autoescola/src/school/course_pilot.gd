class_name CoursePilot
extends RefCounted
## O instrutor fazendo o exercício pelos pedais, numa linha suave pelos portões. No
## slalom escolhe por onde passar: o mais reto possível, com folga para os cones.

signal finished()

const MARGIN := 0.28               ## Folga lateral até o cone (m).

var _pilot: RefCounted
var _course: Dictionary
var _line: Curve3D
var _at := 0.0                     ## Metros já percorridos da linha.
var _stop: Dictionary = {}
var _hold := 0.0
var _hill := false
var _climbed := false
var _rev := false
var _speed := 3.6                  ## m/s
var _time := 0.0
var _over := false


func setup(course: Dictionary, step: Dictionary) -> void:
	_pilot = load("res://src/vehicles/vehicle_pilot.gd").new()
	_course = course
	_hill = step.do == "hill"
	_stop = course.stop
	_rev = step.get("reverse", false)
	_pilot.reverse = _rev
	_speed = minf(float(step.get("vmax", step.get("vmin", 18.0) + 4.0)) * 0.8 / 3.6, 9.5)


## Pontos de passagem: cada um desliza no seu portão até a linha ficar esticada.
func _plan(v: SimVehicle) -> void:
	var gates: Array = _course.gates
	var side: Array[Vector3] = []
	var pts: Array[Vector3] = []
	var room: Array = []
	for g: Dictionary in gates:
		var r := Vector3.RIGHT.rotated(Vector3.UP, float(g.yaw))
		side.append(r)
		room.append(_free(g, r, v.size().x * 0.5 + (0.45 if v.size().z > 3.0 and _course.kind == "slalom" else MARGIN)))
		pts.append((g.pos as Vector3) + r * _nearest(room[-1], 0.0))
	var first := v.global_position
	var last: Vector3 = _stop.pos if not _stop.is_empty() else pts[-1] + _ahead(gates[-1]) * 6.0
	for turn in (30 if _course.kind == "slalom" else 0):
		for i in pts.size():
			var a := first if i == 0 else pts[i - 1]
			var b := last if i == pts.size() - 1 else pts[i + 1]
			var t := a.distance_to(pts[i]) / maxf(a.distance_to(pts[i]) + b.distance_to(pts[i]), 0.1)
			var c: Vector3 = gates[i].pos
			pts[i] = c + side[i] * _nearest(room[i], (a.lerp(b, t) - c).dot(side[i]))
	# Veículo longo varre com a frente por fora: a linha do meio dele passa por dentro da curva.
	var swing := clampf((v.size().z - 6.0) * 0.17, 0.0, 1.1)
	if v.trailer_body:
		swing = -0.7                   # O reboque corta por dentro: a linha abre.
	if swing != 0.0 and _course.kind == "curva":
		for i in range(1, pts.size() - 1):
			var turn := angle_difference(float(gates[i - 1].yaw), float(gates[i + 1].yaw))
			pts[i] -= side[i] * signf(turn) * swing * minf(absf(turn) * 1.6, 1.0)
	var all: Array[Vector3] = [first]
	all.append_array(pts)
	all.append(last)
	# Passa do ponto final na mesma reta, para o alvo nunca acabar.
	all.append(last + (last - all[-2]).normalized() * 12.0)
	_line = Curve3D.new()
	_line.bake_interval = 0.25
	for i in all.size():
		var tangent := Vector3.ZERO
		if i > 0 and i < all.size() - 1:
			tangent = (all[i + 1] - all[i - 1]).normalized()
			_line.add_point(all[i], -tangent * all[i].distance_to(all[i - 1]) * 0.36, tangent * all[i].distance_to(all[i + 1]) * 0.36)
		else:
			_line.add_point(all[i])


func _ahead(g: Dictionary) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, float(g.yaw)) * (-1.0 if _rev else 1.0)


## Desvios laterais que cabem no portão sem tocar cone.
func _free(g: Dictionary, r: Vector3, need: float) -> Array[float]:
	var out: Array[float] = []
	var w := float(g.width) * 0.5 - 0.1
	var k := -w
	while k <= w + 0.001:
		var p: Vector3 = (g.pos as Vector3) + r * k
		if _course.cones.all(func(c: Vector3) -> bool: return Vector2(c.x - p.x, c.z - p.z).length() > need):
			out.append(k)
		k += 0.05
	if out.is_empty():
		out.append(0.0)
	return out


func _nearest(room: Array, want: float) -> float:
	var best: float = room[0]
	for k: float in room:
		if absf(k - want) < absf(best - want):
			best = k
	return best


func drive(v: SimVehicle, dt: float) -> void:
	_time += dt
	if _line == null:
		_plan(v)
	if not v.engine_on:
		v.start_engine()
	if v.handbrake > 0.0:
		v.handbrake = 0.0
	# Procura o ponto mais perto só um pouco à frente, para não pular voltas.
	var best := INF
	var from := _at
	for k in 13:
		var d := _line.sample_baked(from + k * 0.25).distance_squared_to(v.global_position)
		if d < best:
			best = d
			_at = from + k * 0.25
	var tight: bool = _course.kind == "slalom"
	var look: float = _pilot.look_ahead(v) * (0.62 if tight else 1.0)
	_pilot.target_point = _line.sample_baked(minf(_at + look, _line.get_baked_length()))
	_pilot.target_speed = minf(_speed, 3.5) if _hill else minf(_speed, sqrt(1.7 / _bend(_at, 7.0)))
	if _stop.is_empty():
		if _at > _line.get_baked_length() - 13.0:
			_finish(v, dt)
	elif _hill and _climbed:
		_pilot.resume()
	elif _at > _line.get_baked_length() - 12.0 - 24.0 or _hill:
		_to_box(v, dt)
	_pilot.drive(v, dt)
	if _time > 75.0:
		_done()


## Maior curvatura (1/m) da linha nos próximos metros.
func _bend(from: float, dist: float) -> float:
	var out := 0.004
	var k := 0.0
	while k < dist:
		var a := _line.sample_baked(from + k)
		var b := _line.sample_baked(from + k + 0.8)
		var c := _line.sample_baked(from + k + 1.6)
		out = maxf(out, (b - a).angle_to(c - b) / 0.8 if a != b and b != c else 0.0)
		k += 0.8
	return out


## Para com a frente no meio da caixa. Na ladeira segura, e depois sai.
func _to_box(v: SimVehicle, dt: float) -> void:
	var f := Vector3.FORWARD.rotated(Vector3.UP, float(_stop.yaw)) * (-1.0 if _rev else 1.0)
	var left := ((_stop.pos as Vector3) - v.front_point()).dot(f)
	if _pilot.stop_distance == INF:
		_pilot.stop_at(maxf(left, 0.0))
	else:
		_pilot.stop_distance = maxf(left, 0.0)
	if v.speed_kmh > 0.5 or left > float(_stop.len) * 0.4:
		_hold = 0.0
		return
	_hold += dt
	if _hill:
		if _hold > 3.0:
			_climbed = true
			_hold = 0.0
	elif _hold > 1.6:
		_done()


func _finish(v: SimVehicle, dt: float) -> void:
	_pilot.target_speed = 0.0
	_hold += dt
	if _hold > 1.6 and v.speed_kmh < 0.6:
		_done()


func _done() -> void:
	if not _over:
		_over = true
		finished.emit()
