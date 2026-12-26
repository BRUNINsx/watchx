class_name VehicleTracker
extends RefCounted
## Observa o veículo do jogador: salto, capotagem, mortal, derrapagem e
## velocidade. Usa só a física do corpo, então serve para qualquer veículo.

const DRIFT_SIDE := 3.5        ## m/s de lado para contar como derrapagem
const SPEED_MARKS := [80, 110, 140, 180]

var score: ScoreSystem
var _probe := GroundProbe.new(Layers.WORLD | Layers.PROPS)
var _spin := SpinTracker.new()
var _vehicle: Vehicle
var _exclude: Array[RID] = []
## Meia altura da carroceria e altura do centro, no chão, em qualquer posição.
var _center := 0.75
var _clearance := 1.7
var _last_pos := Vector3.ZERO
var _takeoff := Vector3.ZERO
var _air_time := 0.0
var _air_flips := 0
var _upside := false
var _drift := 0.0
var _drift_gap := 0.0
var _min_health := 1.0


func _init(owner: ScoreSystem) -> void:
	score = owner


func airborne() -> bool:
	return _air_time > 0.25 and _air_time < 10.0


func reset() -> void:
	_bind(null)


func step(delta: float, vehicle: Vehicle) -> void:
	if vehicle != _vehicle:
		_bind(vehicle)
	if vehicle == null:
		return
	var pos := vehicle.global_position
	var vel := vehicle.linear_velocity
	var moved := pos.distance_to(_last_pos)
	_last_pos = pos
	if moved > 5.0:
		# Teleporte (reinício, ferramenta do Sandbox): nada disso foi manobra.
		_bind(vehicle)
		return
	if vehicle.driver == score.game.player and vehicle.driver != null:
		score.metric_add(&"distance_drive", moved)
		_track_speed(vel.length() * 3.6)
	var center := pos + vehicle.global_basis.y * _center
	var grounded := _probe.height(vehicle, center, _clearance + 0.3, _exclude) < _clearance
	_track_air(delta, pos, vel, grounded)
	_track_flips(vehicle, pos, grounded)
	_track_drift(delta, vehicle, vel, moved, grounded)


## Dano só conta abaixo do pior estado já visto: consertar e bater de novo não rende.
func on_damaged(vehicle: Node3D, health: float) -> void:
	if vehicle != score.game.vehicle:
		return
	if vehicle != _vehicle:
		_bind(vehicle)
	if health >= _min_health:
		return
	var lost := _min_health - maxf(health, 0.0)
	_min_health = maxf(health, 0.0)
	score.metric_max(&"vehicle_damage", 1.0 - _min_health)
	score.award("vehdmg:%.2f" % _min_health, "Prejuízo", 1400.0 * lost, false)


func _bind(vehicle: Vehicle) -> void:
	if vehicle != _vehicle:
		_min_health = 1.0
	_vehicle = vehicle
	_spin.reset()
	_air_time = 0.0
	_air_flips = 0
	_upside = false
	_drift = 0.0
	if vehicle:
		_exclude = [vehicle.get_rid()]
		_last_pos = vehicle.global_position
		_takeoff = _last_pos
		var size: Array = (vehicle.def.get("physics", {}) as Dictionary).get("size", [1.8, 1.5, 4.0])
		_center = float(size[1]) * 0.5
		_clearance = maxf(float(size[0]), float(size[1])) * 0.55 + 0.65


func _track_speed(kmh: float) -> void:
	score.metric_max(&"speed", kmh)
	for mark: int in SPEED_MARKS:
		if kmh >= mark:
			score.award_once("speed%d" % mark, "%d por hora!" % mark, mark * 1.5)


func _track_air(delta: float, pos: Vector3, vel: Vector3, grounded: bool) -> void:
	if not grounded:
		_air_time += delta
		if _air_time > 0.35:
			score.metric_max(&"car_jump", _flat_distance(pos, _takeoff))
		return
	if _air_time > 0.45:
		var dist := _flat_distance(pos, _takeoff)
		if dist > 5.0:
			score.metric_max(&"car_jump", dist)
			score.metric_add(&"car_jumps", 1.0)
			score.award("jump@" + ScoreRules.cell(_takeoff, 15.0), ("Carro voador %d m" if _blown() else "Salto de %d m") % roundi(dist), 45.0 * dist)
			if _blown():
				score.metric_max(&"car_flight", dist)
		elif vel.length() > 2.0:
			score.award("drop@" + ScoreRules.cell(_takeoff, 15.0), "Tirou do chão", 80.0 * _air_time)
	_air_time = 0.0
	_air_flips = 0
	_takeoff = pos


## Quem jogou o carro longe foi a explosão, não a rampa.
func _blown() -> bool:
	return _vehicle.get(&"exploded") == true


func _track_flips(vehicle: Vehicle, pos: Vector3, grounded: bool) -> void:
	var up := vehicle.global_basis.y.y
	var turns := _spin.feed(vehicle.global_basis)
	var place := ScoreRules.cell(pos, 20.0)
	if turns > 0 and not grounded:
		_air_flips += turns
		score.metric_add(&"car_flips", turns)
		score.award("carflip%d@%s" % [_air_flips, place], "Mortal de carro" if _air_flips == 1 else "Mortal x%d de carro" % _air_flips, 900.0 * _air_flips)
	elif turns > 0:
		score.metric_add(&"car_flips", turns)
		score.award("roll@" + place, "Rolou inteiro", 600.0)
	if up < -0.25 and not _upside and grounded:
		_upside = true
		score.metric_add(&"rollovers", 1.0)
		score.award("over@" + place, "Capotou!", 700.0)
	elif up > 0.5:
		_upside = false


func _track_drift(delta: float, vehicle: Vehicle, vel: Vector3, moved: float, grounded: bool) -> void:
	var side := absf(vel.dot(vehicle.global_basis.x))
	var upright := vehicle.global_basis.y.y > 0.7
	if grounded and upright and side > DRIFT_SIDE and vel.length() > 6.0:
		_drift += moved
		_drift_gap = 0.0
		return
	_drift_gap += delta
	if _drift_gap > 0.35 and _drift > 0.0:
		if _drift > 7.0:
			score.metric_add(&"drift", _drift)
			score.award("drift@" + ScoreRules.cell(vehicle.global_position, 25.0), "Derrapagem %d m" % roundi(_drift), 11.0 * _drift)
		_drift = 0.0


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
