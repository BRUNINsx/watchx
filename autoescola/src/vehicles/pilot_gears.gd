class_name PilotGears
extends RefCounted
## Pés e mão direita do VehiclePilot: partida, alavanca, embreagem e marchas.

const RELEASE := 1.6              ## Curso do pedal por segundo ao soltar.
const PRESS := 7.0

var _v: DriveBody
var _clutch: PowerClutch          ## null no automático e no elétrico.
var _manual := false
var _pedal := 1.0
var _shift_t := 0.0
var _shift_to := 0
var _since := 9.0
var _strain := 0.0
var _gain := 0.0                  ## Aceleração recente (m/s²).
var _last := 0.0
var _rolling := false             ## Embreagem já toda acoplada.
var _coast_in := false            ## Embreagem embaixo até parar ou voltar a acelerar.


func setup(v: DriveBody) -> void:
	_v = v
	_clutch = v.power as PowerClutch
	_manual = v.has_clutch()
	_pedal = 1.0
	_rolling = false
	_shift_t = 0.0


## Liga, tira do P e põe a marcha de saída. true quando dá para andar.
func prepare(reverse: bool, _dt: float) -> bool:
	var v := _v
	var i := v.input
	if v.is_moto():
		v.stand_down = false
	if reverse and v.is_moto():
		return false
	if not v.engine_on:
		i.throttle = 0.0
		i.brake = maxf(i.brake, 0.4)
		_pedal = 1.0
		i.clutch = 1.0
		_rolling = false
		if v.has_selector() and v.selector != &"P" and v.selector != &"N":
			v.set_selector(&"N")
		v.start_engine()
		return false
	if v.has_selector():
		var want := &"R" if reverse else &"D"
		if v.selector == want:
			return true
		if absf(v.forward_speed) < 0.4 and i.brake > 0.2:
			v.set_selector(want)
		return false
	if not v.shifts_by_hand():
		return true
	var wrong := v.gear >= 0 if reverse else v.gear <= 0
	if not wrong or _shift_t > 0.0:
		return true
	if absf(v.forward_speed) > 0.5:
		return false
	_pedal = move_toward(_pedal, 1.0, 0.2)
	i.clutch = _pedal
	_rolling = false
	if _pedal > 0.95 or not _manual:
		v.shift_to(-1 if reverse else _start_gear())
	return false


## Caminhão de muitas marchas não precisa da 1ª no plano.
func _start_gear() -> int:
	var n := _v.gear_count()
	if absf(_v.global_basis.z.y) > 0.03 or n < 8:
		return 1
	return 2 if n < 11 else 3


## Parado: embreagem no fundo, marcha de saída engatada.
func idle(_dt: float) -> void:
	_v.input.throttle = 0.0
	_shift_t = 0.0
	_rolling = false
	_pedal = 1.0
	_v.input.clutch = 1.0
	if _v.shifts_by_hand() and _v.gear > 0 and _v.gear != _start_gear():
		_v.shift_to(_start_gear())


## Força nas rodas com o pé fora do acelerador (N): o automático empurra devagar,
## o motor engrenado segura.
func idle_force(r: float) -> float:
	if _manual and _pedal > 0.6:
		return 0.0
	return _v.power.creep_axle_torque(_v.chassis.driven_spin) / r - _v.power.drag_axle_torque(_v.chassis.driven_spin) / r


## Pé fora do acelerador; embreagem no fundo antes de o motor tremer.
func coast(speed: float, dt: float) -> void:
	_v.input.throttle = 0.0
	if not _manual:
		_since += dt
		if _v.shifts_by_hand() and _since > 0.6 and _revs() < _clutch.engine.idle * 1.5 and _v.gear > 1:
			_v.shift_to(_v.gear - 1)
			_since = 0.0
		return
	# Abaixo de uns 18 km/h, embreagem embaixo até o fim da freada.
	_coast_in = _coast_in and speed < 5.0
	var low := _revs() < _clutch.engine.idle * 1.12
	if low or _coast_in or _shift_t > 0.0:
		_coast_in = true
		_shift_t = 0.0
		_rolling = false
		_press(1.0, dt)
		# Reduz com a embreagem embaixo para a velocidade em que está.
		var g := _gear_for(speed)
		if _pedal > 0.9 and _v.gear > 0 and g != _v.gear:
			_v.shift_to(g)
	else:
		_press(0.0, dt)


## Faz força `f` (N) nas rodas. Devolve quanto freio ainda segurar (N): na
## ladeira o pé só sai do freio quando a embreagem já sustenta o peso.
func pull(f: float, speed: float, hill: float, r: float, dt: float) -> float:
	var v := _v
	var i := v.input
	var spin := v.chassis.driven_spin
	if not _manual:
		i.throttle = clampf(f * r / maxf(v.power.max_axle_torque(spin), 1.0), 0.0, 1.0)
		_since += dt
		if v.shifts_by_hand():
			_pick_gear(f, speed, hill, dt)
		var holds := hill > 0.0 and speed < 0.05 and i.throttle < 0.98 and _since < 0.0
		return hill if holds else 0.0
	_since += dt
	_coast_in = false
	if _shift_t > 0.0:
		_shifting(dt)
		return 0.0
	var e := _clutch.engine
	var ratio := absf(_clutch.ratio())
	var need := f * r / (ratio * PowerClutch.EFFICIENCY)
	if _rolling and _revs() > e.idle * 0.92:
		_press(0.0, dt)
		i.throttle = clampf(need / maxf(e.max_torque(e.omega), 1.0) + 0.1 * (1.0 - need / e.peak), 0.0, 1.0)
		if _clutch.slipping > e.idle * 0.15:
			i.throttle = 0.0         # Giro sobrando depois da troca: espera cair.
		_pick_gear(f, speed, hill, dt)
		return 0.0
	# Saindo ou andando mais devagar que a marcha lenta: embreagem no ponto.
	_rolling = false
	need = clampf(need, 0.0, e.peak * 0.95)
	var goal := e.idle * (1.3 + 0.9 * need / e.peak)
	goal = maxf(goal, _revs() * 1.04)
	i.throttle = clampf(need / e.max_torque(goal) * 0.9 + (goal - e.omega) / e.idle * 1.2, 0.0, 1.0)
	_press(_clutch.pedal_for(need if e.omega > e.idle * 0.85 else 0.0), dt)
	if _clutch.slipping < e.idle * 0.12 and _revs() > e.idle * 1.05:
		_rolling = true
	var held := _clutch.clutch_torque * ratio * PowerClutch.EFFICIENCY / r
	return hill * 1.3 if hill > 0.0 and speed < 0.06 and held < hill * 0.98 else 0.0


func _press(to: float, dt: float) -> void:
	_pedal = move_toward(_pedal, to, dt * (PRESS if to > _pedal else RELEASE))
	_v.input.clutch = _pedal


## Giro que o motor teria com a embreagem solta.
func _revs() -> float:
	return absf(_v.chassis.driven_spin * _clutch.ratio())


func _gear_for(speed: float) -> int:
	var e := _clutch.engine
	var low := _start_gear()
	var w := absf(speed) / _v.chassis.wheels[0].radius
	for g in range(_v.gear_count(), low, -1):
		if w * _clutch.gears[g - 1] * _clutch.final_ratio > e.idle * 1.7:
			return g
	return low


func _pick_gear(f: float, speed: float, hill: float, dt: float) -> void:
	var v := _v
	if v.gear < 1 or _since < 0.8:
		return
	var e := _clutch.engine
	var w := _revs()
	var n := v.gear_count()
	var frac := (0.72 if e.diesel else (0.52 if v.is_moto() else 0.45)) + clampf(hill / (_v._total_mass() * 9.8), 0.0, 0.12) * 1.6
	var step := 2 if n >= 8 and hill < _v._total_mass() * 0.25 else 1
	var r := v.chassis.wheels[0].radius
	var g := mini(v.gear + step, n)
	if v.gear < n and w > e.redline * minf(frac, 0.9):
		var after := w * _clutch.gears[g - 1] / _clutch.gears[v.gear - 1]
		var strong := e.max_torque(after) * _clutch.gears[g - 1] * _clutch.final_ratio * 0.9 / r
		if after > e.idle * 1.35 and (strong > f * (0.8 if e.diesel else 0.6) or (w > e.redline * 0.94 and strong > hill * 1.25)):
			_change(g)
			return
	# Só reduz por falta de força se estiver perdendo velocidade de verdade.
	_gain = lerpf(_gain, (speed - _last) / dt, 0.05)
	_last = speed
	_strain = _strain + dt if v.input.throttle > 0.93 and speed > 0.5 and _gain < 0.02 else 0.0
	if v.gear > 1 and (w < e.idle * 1.3 or (_strain > 0.7 and w * _clutch.gears[v.gear - 2] / _clutch.gears[v.gear - 1] < e.redline * 0.92)):
		_strain = 0.0
		_change(v.gear - 1)


func _change(g: int) -> void:
	_since = 0.0
	if _manual:
		_shift_to = g
		_shift_t = 0.5
	else:
		_v.shift_to(g)


func _shifting(dt: float) -> void:
	_shift_t -= dt
	_v.input.throttle = 0.0
	_press(1.0, dt)
	if _pedal > 0.95:
		if _v.gear != _shift_to:
			_v.shift_to(_shift_to)
		elif _clutch.engine.omega < _revs() * 1.25 or _shift_t <= 0.0:
			# Iguala o giro e solta: a troca fica macia.
			_shift_t = 0.0
			_rolling = true
	elif _shift_t <= 0.0:
		_shift_t = 0.05
