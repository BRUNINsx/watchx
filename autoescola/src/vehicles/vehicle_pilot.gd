class_name VehiclePilot
extends RefCounted
## Dirige qualquer veículo só pelos comandos de VehicleInput e pelas ações do
## contrato (partida, alavanca, marcha). É o instrutor na demonstração e o
## motorista dos testes. Uso: preencha `target_speed` e `target_point` e chame
## `drive` a cada passo de física. Com `target_speed` 0 ele para e segura.

const G := 9.8

var target_speed := 0.0                 ## m/s, sempre positivo.
var target_point := Vector3.INF         ## INF = segue reto.
var line_dir := Vector3.ZERO            ## Rumo da reta que passa pelo alvo; ZERO = só o ponto.
var reverse := false                    ## Moto não tem ré: fica parada.
var accel := 0.0                        ## m/s²; 0 = o normal da categoria.
var decel := 0.0

var stop_distance := INF                ## m que faltam até a parada pedida.
var _v: DriveBody
var _gears := PilotGears.new()
var _trim := 0.0
var _braking := false
var _hold := false
var _pedal := 0.0
var _slowing := 0.0                     ## Desaceleração medida (m/s²).
var _last_speed := 0.0
var _last_place := Vector3.INF          ## Mede a parada pelo chão percorrido.
var _steer_gap := 0.0                   ## Quanto falta o volante virar, em baixa.


## Para o veículo daqui a `meters` no sentido em que está andando.
func stop_at(meters: float) -> void:
	stop_distance = maxf(meters, 0.0)
	_last_place = Vector3.INF
	_braking = false


## Desiste da parada marcada e volta a seguir `target_speed`.
func resume() -> void:
	stop_distance = INF
	_braking = false


func is_stopped() -> bool:
	return _v != null and _v.speed_kmh < 0.4


## Distância boa para o próximo `target_point` nesta velocidade.
func look_ahead(v: SimVehicle) -> float:
	var base: float = (v as DriveBody).params.wheelbase
	if v.trailer_body and reverse:
		return 9.0
	return maxf(2.0 + base * 0.8, absf(v.forward_speed) * 1.1)


func drive(vehicle: SimVehicle, delta: float) -> void:
	var v := vehicle as DriveBody
	if v == null:
		return
	if v != _v:
		_v = v
		_gears.setup(v)
		_trim = 0.0
	var i := v.input
	i.lean = 0.0
	if v.fallen:
		i.throttle = 0.0
		i.brake = 0.0
		i.front_brake = 0.0
		return
	_steer(delta)
	var dir := -1.0 if reverse else 1.0
	var speed := v.forward_speed * dir
	_slowing = lerpf(_slowing, (_last_speed - speed) / delta, 0.35)
	_last_speed = speed
	if stop_distance < INF:
		if _last_place != Vector3.INF:
			stop_distance -= (_last_place - v.global_position).dot(v.global_basis.z) * dir
		_last_place = v.global_position
	var ready := _gears.prepare(reverse, delta)
	var want := _wanted_speed(speed) if ready else 0.0
	if want < 2.5 and want > 0.05 and absf(_steer_gap) > 0.3:
		want = minf(want, 0.35)         # Manobra: espera o volante chegar antes de andar.
	_hold = want < 0.05 and absf(speed) < 0.12
	if _hold or not ready:
		_trim = 0.0
		_stay(delta)
		return
	v.handbrake = 0.0
	var a := _wanted_accel(speed, want)
	if not v.has_clutch() and a > -0.2 and want > 0.05:
		# Conversor, variador e elétrico não têm conta exata: acerta pela resposta.
		_trim = clampf(_trim + (a + _slowing) * delta * 0.8, -0.6, 2.5)
	elif absf(want - speed) < 0.8 and want > 0.05:
		_trim = clampf(_trim + (want - speed) * delta * 0.4, -0.4, 0.5)
	var m := v._total_mass()
	var slope := -v.global_basis.z.y * dir
	var resist := 0.6 * v.params.drag * speed * absf(speed) + v.params.roll * m * G
	var f := m * (a + (_trim if want > 0.05 else 0.0)) * 1.05 + resist + m * G * slope
	var r := v.chassis.wheels[0].radius
	var free := _gears.idle_force(r)
	if f < free:
		_brake_with(free - f, m)
		_gears.coast(speed, delta)
	else:
		var left := _gears.pull(f, speed, m * G * slope, r, delta)
		_brake_with(left, m)


func _wanted_speed(speed: float) -> float:
	if stop_distance == INF:
		return target_speed
	if stop_distance <= 0.03 or (_braking and speed < 0.12 and stop_distance < 0.12):
		return 0.0
	if speed < 0.25 and stop_distance > 0.15:
		_braking = false                # Parou curto: chega mais um pouco.
	return minf(target_speed, maxf(0.35, sqrt(2.0 * _decel() * stop_distance) * 1.4))


func _wanted_accel(speed: float, want: float) -> float:
	if want < 0.05:
		# Firme no fim, senão o automático vai rastejando.
		return clampf(-speed * 2.4, -_decel() * (2.0 if stop_distance < INF else 1.25), -0.6)
	if stop_distance < INF:
		# Freada constante que termina na linha: v² / 2d.
		# O freio a ar demora: a conta é para onde o veículo estará quando ele agir.
		var late := _v.params.brake_delay + _v.params.brake_lag + 0.033 if not _v.is_moto() else 0.02
		var soon := maxf(speed - _slowing * late, 0.0)
		var left := stop_distance - (speed + soon) * 0.5 * late
		var need := soon * soon / (2.0 * maxf(left - 0.02, 0.04))
		if need > _decel():
			_braking = true
		if _braking:
			return -minf(need, _decel() * 2.2)
	return clampf((want - speed) * (1.1 if want > 2.0 else 1.8), -_decel(), _accel())


func _accel() -> float:
	if accel > 0.0:
		return accel
	match _v.kind:
		&"car": return 1.8
		&"moto": return 1.8
	return 0.9


func _decel() -> float:
	if decel > 0.0:
		return decel
	match _v.kind:
		&"car": return 1.9
		&"moto": return 1.8
	return 1.1


func _stay(delta: float) -> void:
	var i := _v.input
	_gears.idle(delta)
	_pedal = move_toward(_pedal, 0.55, delta * 2.5)
	i.brake = _pedal
	i.front_brake = 0.0


## Converte força em curso do pedal.
func _brake_with(force: float, mass: float) -> void:
	var i := _v.input
	if force <= 0.0:
		_pedal = 0.0
		i.brake = 0.0
		i.front_brake = 0.0
		return
	if _v is MotoBody:
		var raw := _v.params.raw
		var x := force / (mass * G * (float(raw.brake_front_g) + float(raw.brake_rear_g)))
		# Deitada na curva, o freio dianteiro pede pouca mão.
		x = minf(x, 0.75 - 0.9 * absf((_v as MotoBody).lean))
		i.brake = clampf(x, 0.0, 1.0)
		i.front_brake = clampf(x, 0.0, 1.0)
		_pedal = i.brake
		return
	_pedal = clampf(force / (mass * G * _v.params.brake_g), 0.0, 1.0)
	i.brake = _pedal


# --- Direção ----------------------------------------------------------------------

func _steer(delta: float) -> void:
	var i := _v.input
	var want := 0.0
	if target_point != Vector3.INF:
		var turn := _reverse_with_trailer() if reverse and _v.trailer_body else _pursue(_v.global_transform, _v.params.rear_z)
		if is_nan(turn):
			return
		want = _v.steer_for(turn)
	# Mãos de gente: o volante não pula de um lado para o outro.
	i.steer = move_toward(i.steer, want, delta * 4.0)
	_steer_gap = want - _v.steer_angle / _v.params.max_steer if absf(_v.forward_speed) < 2.5 and not _v.is_moto() else 0.0


## Arco que sai do eixo traseiro, tangente ao veículo, e passa pelo alvo. Com
## `line_dir`, o alvo corre pela reta à frente do eixo: chega em cima e alinhado.
func _pursue(xf: Transform3D, rear_z: float) -> float:
	var goal := target_point
	if line_dir != Vector3.ZERO:
		var axle := xf * Vector3(0, 0, rear_z)
		var way := line_dir.normalized()
		var reach := maxf(1.8, _v.params.wheelbase * 0.75) + absf(_v.forward_speed) * 0.7
		if _v.trailer_body and reverse:
			reach = maxf(5.0, (_v as ArticulatedBody).trailer.params.rear_z * 1.25)
		# A reta vale nos dois sentidos: longe, vai para o alvo; perto, segue em frente.
		var gap := (target_point - axle).dot(way)
		if absf(gap) < _v.params.wheelbase * 1.5:
			gap = way.dot(-xf.basis.z) * (-1.0 if reverse else 1.0)
		if gap < 0.0:
			way = -way
		goal += way * ((axle - target_point).dot(way) + reach)
	var p := xf.affine_inverse() * goal
	var ahead := rear_z - p.z
	var d2 := p.x * p.x + ahead * ahead
	return 2.0 * p.x / d2 if d2 > 1.0 else NAN


## De ré com reboque: escolhe a dobra que leva a traseira ao alvo e gira o
## cavalo ao contrário para chegar nela.
func _reverse_with_trailer() -> float:
	var t := (_v as ArticulatedBody).trailer
	var turn := _pursue(t.global_transform, t.params.rear_z)
	if is_nan(turn):
		return NAN
	var l2 := t.params.rear_z
	var fold := clampf(atan(l2 * turn), -0.55, 0.55)
	return sin(_v.hitch_angle) / l2 - 0.75 * (fold - _v.hitch_angle)
