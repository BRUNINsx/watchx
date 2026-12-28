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
var _slide := {}                   ## Traçado em S seguido agora: {rev, from_x, to_x, a, b, stop}
var _slides: Array[Dictionary] = []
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
		if (-v.global_basis.z).dot(-xf.basis.z) < 0.9 or absf(lateral) > 8.0:
			lateral = out * float(spot.get("side", 3.0))   # Ainda na rua anterior: vale a faixa da vaga.
		var gap := 0.6 if spot.len > len_v * 1.6 or v.is_moto() else 0.35
		var side := maxf(absf(lateral) if gap > 0.5 else 0.0, float(spot.width) * 0.5 + v.size().x * 0.5 + gap)
		var hl := float(spot.len) * 0.5
		if v.is_moto():
			# CTB, art. 48, § 2º: duas rodas ficam perpendiculares à guia.
			var deep := -out * (float(spot.width) * 0.5 - 0.15)
			_legs.append({"p": xf * Vector3(out * side, 0, 1.3), "rev": false, "tol": 0.6})
			_legs.append({"p": xf * Vector3(deep + out * 1.5, 0, -0.75), "rev": false, "tol": 0.45})
			_legs.append({"p": xf * Vector3(deep + out * 0.1, 0, -0.9), "rev": false, "tol": 0.3})
			return
		_slides.clear()
		if len_v > 6.5:
			# Veículo longo encosta de frente, num S que acaba paralelo à guia. Só
			# começa a fechar quando a frente já passou de quem está atrás da vaga.
			var stop := -hl + 0.8
			_slides.append(_s(false, out * side, _curb_x(), hl + 1.0, stop + minf(len_v * 0.55, 7.0), stop))
		else:
			# Baliza: emparelha com a frente da vaga, entra de ré em S e ajeita.
			_slides.append(_s(false, lateral, out * side, hl + len_v * 1.5, hl, -hl - len_v * 0.8))
			# Na vaga justa entra mais fundo: o volante tem limite e o carro sempre fica aquém.
			var deep := 0.0 if gap > 0.5 else -out * 0.55
			_slides.append(_s(true, out * side, _curb_x() + deep, -hl - (0.1 if gap > 0.5 else 1.5), hl - (0.9 if gap > 0.5 else 0.4), hl - 0.35))
			_slides.append(_s(false, _curb_x() + deep, _curb_x() + deep * 0.4, 0.6, -hl + 0.6, -len_v * 0.5 - (0.0 if gap > 0.5 else 0.45)))
		_slide = _slides.pop_front()
		return
	var hl := float(spot.len) * 0.5
	if nose_out:
		# Passa da vaga abrindo para fora, até a traseira apontar para ela, e entra de ré.
		var local := xf.affine_inverse() * v.global_position
		var way := -signf(local.x) if absf(local.x) > 1.0 else 1.0
		var far := maxf(len_v * 1.05, 5.4)
		if (-v.global_basis.z).dot(xf.basis.z) < 0.7:
			_legs.append({"p": xf * Vector3(way * far * 0.35, 0, local.z), "rev": false, "tol": 1.5})
			_legs.append({"p": xf * Vector3(way * far * 1.15, 0, local.z + far * 0.5), "rev": false, "tol": 1.0})
		_legs.append({"p": xf * Vector3(0, 0, hl + 0.4), "rev": true, "tol": 0.8, "line": true})
		_legs.append({"p": xf * Vector3(0, 0, -len_v * 0.5), "rev": true, "tol": 0.4, "line": true})
		return
	_legs.append({"p": xf * Vector3(0, 0, hl + len_v * 0.35), "rev": false, "tol": 1.6})
	_legs.append({"p": xf * Vector3(0, 0, 0.5), "rev": false, "tol": 1.0})
	_legs.append({"p": xf * Vector3(0, 0, -len_v * 0.5), "rev": false, "tol": 0.35})


func _s(rev: bool, from_x: float, to_x: float, a: float, b: float, stop: float) -> Dictionary:
	return {"rev": rev, "from_x": from_x, "to_x": to_x, "a": a, "b": b, "stop": stop}


## Segue o traçado com a ponta que vai à frente. Devolve true quando chegou.
func _follow_slide(v: SimVehicle, dt: float) -> bool:
	var rev: bool = _slide.rev
	var xf := _xf()
	var tip := xf.affine_inverse() * (v.rear_point() if rev else v.front_point())
	var way := 1.0 if rev else -1.0
	var left: float = (_slide.stop - tip.z) * way
	if left < 0.12:
		return true
	var z := tip.z + way * clampf(v.size().z * 0.4, 1.4, 5.0)
	var t := clampf(inverse_lerp(_slide.a, _slide.b, z), 0.0, 1.0)
	# Dois arcos de mesmo raio, um para cada lado.
	var k := 2.0 * t * t if t < 0.5 else 1.0 - 2.0 * (1.0 - t) * (1.0 - t)
	pilot.reverse = rev
	pilot.target_point = xf * Vector3(lerpf(_slide.from_x, _slide.to_x, k), 0, z)
	pilot.target_speed = minf(SLOW if rev else 2.2, sqrt(maxf(2.0 * 0.5 * (left - 0.08), 0.03)))
	pilot.drive(v, dt)
	return false


## Centro lateral que deixa a roda a uns 25 cm da guia.
func _curb_x() -> float:
	var side := 1.0 if spot.get("curb", "right") == "right" else -1.0
	return side * (float(spot.width) * 0.5 - session.vehicle.size().x * 0.5 - 0.25)


func drive(v: SimVehicle, dt: float) -> void:
	_t += dt
	session.driver.note_look(&"left")
	session.driver.note_look(&"right")
	if not _slide.is_empty() or _i < _legs.size():
		if not v.engine_on:
			v.start_engine()
		if v.handbrake > 0.0:
			v.handbrake = 0.0
	if not _slide.is_empty():
		if _follow_slide(v, dt):
			_slide = _slides.pop_front() if not _slides.is_empty() else {}
			var now := ParkingCheck.at_spot(v, spot)
			if tries > 0 and now.center_in and now.ids.is_empty():
				_slide = {}
				_slides.clear()
		return
	if _i < _legs.size():
		var leg: Dictionary = _legs[_i]
		var nose := v.rear_point() if leg.rev else v.front_point()
		var ax := _xf().basis.z
		var d := Vector2(nose.x - leg.p.x, nose.z - leg.p.z).length()
		pilot.reverse = leg.rev
		pilot.target_point = leg.p
		if v.is_moto() and spot.kind == "parallel" and _i == 0 and d > 7.0:
			# Ainda longe: segue reto pela faixa, sem ir fechando em cima de quem está estacionado.
			pilot.target_point = (leg.p as Vector3) + ax * (d - 6.0)
		var stop_here: bool = _i == _legs.size() - 1 or _legs[_i + 1].rev != leg.rev
		pilot.target_speed = minf(SLOW * (2.0 if d > 12.0 else 1.0), sqrt(maxf(2.0 * 0.8 * (d - float(leg.tol) * 0.5), 0.02))) if stop_here else SLOW
		# Passou do ponto sem acertar: segue para a próxima perna.
		var along := (nose - (leg.p as Vector3)).dot(-v.global_basis.z) * (-1.0 if leg.rev else 1.0)
		if d < float(leg.tol) or (along > 0.0 and (d < 3.0 or leg.get("line", false))):
			_i += 1
			_hold = 0.0
		pilot.line_dir = ax if leg.get("line", _i >= _legs.size() - 2 and not v.is_moto()) else Vector3.ZERO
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
	if (not c.ids.is_empty() or not c.center_in) and tries < 8 and not v.is_moto() and v.trailer_body == null:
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
		# Recua até o fundo da vaga e volta fechando para a guia.
		var hl := float(spot.len) * 0.5
		var x := (xf.affine_inverse() * v.global_position).x
		var off := _curb_x() - x
		off = signf(off) * clampf(absf(off) * 2.2, 0.35, 1.3)
		_slides.append(_s(true, x, x + off * 0.6, hl - 0.3 - (hl * 2.0 - len_v - 0.7), hl - 0.4, hl - 0.3))
		_slides.append(_s(false, x + off * 0.6, x + off, hl - len_v, -hl + 0.6, -hl + 0.4))
		_slide = _slides.pop_front()
	else:
		_legs.append({"p": xf * Vector3(0, 0, float(spot.len) * 0.5 + len_v * 1.2), "rev": not nose_out, "tol": 0.8})
		_legs.append({"p": xf * Vector3(0, 0, 0.0), "rev": nose_out, "tol": 0.7})
		_legs.append({"p": xf * Vector3(0, 0, -len_v * 0.5), "rev": nose_out, "tol": 0.35})
