class_name ParkBot
extends RefCounted
## Estaciona sozinho, pelos pedais: monta uma sequência de pontos (de frente ou de
## ré) para o tipo da vaga e corrige se terminar torto. Demonstração e testes.

const SLOW := 1.3                  ## m/s na manobra.

var session: Session
var spot: Dictionary
var pilot: RefCounted
var full_stop := false             ## Também desliga o motor (fim de exame).
var nose_out := false              ## Entrar de ré em vaga perpendicular.
var tries := 0
var _legs: Array = []              ## [{p: Vector3, rev: bool, tol}]
var _i := 0
var _hold := 0.0
var _t := 0.0


func setup(s: Session, sp: Dictionary, stop_engine: bool, back_in := false) -> void:
	nose_out = back_in
	session = s
	spot = sp
	full_stop = stop_engine
	pilot = load("res://src/vehicles/vehicle_pilot.gd").new()
	_plan()


func _xf() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(spot.yaw)), spot.pos)


## Vaga paralela longa o bastante entra de frente, em S; as outras, em arco.
func _plan() -> void:
	_legs.clear()
	_i = 0
	var v := session.vehicle
	var len_v := v.size().z
	var xf := _xf()
	var out := -1.0 if spot.get("curb", "right") == "right" else 1.0
	if spot.kind == "parallel":
		var lateral := (xf.affine_inverse() * v.global_position).x
		var side := maxf(absf(lateral), float(spot.width) * 0.5 + v.size().x * 0.5 + 0.6)
		if spot.len >= len_v * 1.45:
			# De ré: avança ao lado, recua em S.
			_legs.append({"p": xf * Vector3(out * side, 0, -float(spot.len) * 0.5 - len_v * 0.85), "rev": false, "tol": 0.8})
			_legs.append({"p": xf * Vector3(out * side * 0.45, 0, len_v * 0.02), "rev": true, "tol": 0.7})
			_legs.append({"p": xf * Vector3(_curb_x(), 0, len_v * 0.5 + 0.5), "rev": true, "tol": 0.5})
			_legs.append({"p": xf * Vector3(_curb_x(), 0, -len_v * 0.5 - 0.1), "rev": false, "tol": 0.4})
		else:
			_legs.append({"p": xf * Vector3(_curb_x(), 0, -len_v * 0.5), "rev": false, "tol": 0.5})
		return
	var hl := float(spot.len) * 0.5
	if nose_out:
		# Passa da vaga, abre para fora e entra de ré.
		var local := xf.affine_inverse() * v.global_position
		var way := -signf(local.x) if absf(local.x) > 1.0 else 1.0
		_legs.append({"p": xf * Vector3(way * len_v * 1.25, 0, hl + len_v * 0.85), "rev": false, "tol": 1.2})
		_legs.append({"p": xf * Vector3(0, 0, hl + 0.6), "rev": true, "tol": 0.9})
		_legs.append({"p": xf * Vector3(0, 0, -len_v * 0.5), "rev": true, "tol": 0.4})
		return
	_legs.append({"p": xf * Vector3(0, 0, hl + len_v * 0.35), "rev": false, "tol": 1.6})
	_legs.append({"p": xf * Vector3(0, 0, 0.5), "rev": false, "tol": 1.0})
	_legs.append({"p": xf * Vector3(0, 0, -len_v * 0.5), "rev": false, "tol": 0.35})


## Centro lateral que deixa a roda a uns 25 cm da guia.
func _curb_x() -> float:
	var side := 1.0 if spot.get("curb", "right") == "right" else -1.0
	return side * (float(spot.width) * 0.5 - session.vehicle.size().x * 0.5 - 0.25)


func drive(v: SimVehicle, dt: float) -> void:
	_t += dt
	session.driver.note_look(&"left")
	session.driver.note_look(&"right")
	if _i < _legs.size():
		if not v.engine_on:
			v.start_engine()
		if v.handbrake > 0.0:
			v.handbrake = 0.0
		var leg: Dictionary = _legs[_i]
		var nose := v.rear_point() if leg.rev else v.front_point()
		var ax := _xf().basis.z
		var d := Vector2(nose.x - leg.p.x, nose.z - leg.p.z).length()
		pilot.reverse = leg.rev
		pilot.target_point = leg.p
		var stop_here: bool = _i == _legs.size() - 1 or _legs[_i + 1].rev != leg.rev
		pilot.target_speed = minf(SLOW * (2.0 if d > 12.0 else 1.0), sqrt(maxf(2.0 * 0.8 * (d - float(leg.tol) * 0.5), 0.02))) if stop_here else SLOW
		# Passou do ponto sem acertar: segue para a próxima perna.
		var along := (nose - (leg.p as Vector3)).dot(-v.global_basis.z) * (-1.0 if leg.rev else 1.0)
		if d < float(leg.tol) or (along > 0.0 and d < 3.0):
			_i += 1
			_hold = 0.0
		pilot.drive(v, dt)
		return
	pilot.target_speed = 0.0
	pilot.drive(v, dt)
	if v.speed_kmh > 0.4:
		_hold = 0.0
		return
	_hold += dt
	if _hold < 0.6:
		return
	var c := ParkingCheck.at_spot(v, spot)
	if (not c.ids.is_empty() or not c.center_in) and tries < 5:
		tries += 1
		_adjust(c)
		return
	v.handbrake = 1.0
	if v.has_selector():
		v.set_selector(&"P")
	if full_stop or v.is_moto():
		v.stop_engine()


## Sai um pouco de ré alinhado e volta: o "desfaz e refaz" de quem está aprendendo.
func _adjust(_c: Dictionary) -> void:
	var v := session.vehicle
	var len_v := v.size().z
	var xf := _xf()
	_legs.clear()
	_i = 0
	_hold = 0.0
	if spot.kind == "parallel":
		var back := float(spot.len) * 0.5 - 0.2
		_legs.append({"p": xf * Vector3(_curb_x() * (0.6 if tries % 2 else 1.0), 0, back), "rev": true, "tol": 0.4})
		_legs.append({"p": xf * Vector3(_curb_x(), 0, -len_v * 0.5 - 0.1), "rev": false, "tol": 0.35})
	else:
		_legs.append({"p": xf * Vector3(0, 0, float(spot.len) * 0.5 + len_v * 1.2), "rev": not nose_out, "tol": 0.8})
		_legs.append({"p": xf * Vector3(0, 0, 0.0), "rev": nose_out, "tol": 0.7})
		_legs.append({"p": xf * Vector3(0, 0, -len_v * 0.5), "rev": nose_out, "tol": 0.35})
