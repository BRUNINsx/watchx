class_name PowerAuto
extends Powertrain
## Câmbio automático: conversor de torque (anda devagar sem acelerar), bloqueio
## do conversor em cruzeiro e trocas por giro e acelerador.

const BETWEEN_SHIFTS := 0.7
const EFFICIENCY := 0.9

var _k := 0.0026                  ## Torque da bomba = k·ω².
var _multiply := 2.0
var _since := 1.0
var _lock := 0.0
var _calm := PackedFloat32Array() ## Giro de roda em que sai de cada marcha com pé leve...
var _full := PackedFloat32Array() ## ...e com o pé no fundo.


func setup(p: Dictionary, energy: StringName) -> void:
	super(p, energy)
	creeps = true
	selector = &"P"
	var c: Dictionary = p.get("converter", {"stall_rpm": 2200, "ratio": 2.0})
	var w := float(c.stall_rpm) / EngineUnit.RPM
	_k = engine.max_torque(w) / (w * w)
	_multiply = c.ratio
	_plan_shifts()


## Tabela de trocas: para cada marcha, a que giro de roda ela entrega a seguinte.
## Leve: cedo, mas sem deixar a próxima abaixo do giro útil. No fundo: perto do corte.
func _plan_shifts() -> void:
	for i in gears.size():
		_full.append(engine.redline * 0.92 / (gears[i] * final_ratio))
		if i + 1 < gears.size():
			var useful := engine.idle * (1.45 if engine.diesel else 1.75)
			_calm.append(minf(useful / (gears[i + 1] * final_ratio), _full[i]))
		else:
			_calm.append(INF)


func start() -> bool:
	if selector != &"P" and selector != &"N":
		return false
	return super()


func solve(a: float, b: float, spin: float, throttle: float, brake: float, _clutch: float, speed: float, dt: float) -> float:
	var e := engine
	var thr := throttle * _limit(speed)
	_since += dt
	_cut = maxf(_cut - dt, 0.0)
	if not e.on:
		e.omega = move_toward(e.omega, 0.0, dt * e.friction(e.omega) * 1.5 / e.inertia)
		return 0.0
	if selector == &"D":
		_choose_gear(absf(spin), thr)
	var r := ratio()
	var free := e.omega + dt * e.torque(thr if _cut <= 0.0 else thr * 0.25, brake > 0.03 and throttle < 0.02, dt) / e.inertia
	var out := 0.0
	if r != 0.0:
		var sr := spin * r / maxf(e.omega, 1.0)
		var pump := _k * e.omega * e.omega
		if sr < 1.0:
			pump *= 1.0 - pow(maxf(sr, 0.0), 6.0)
			out = pump * maxf(1.0, _multiply - (_multiply - 1.0) * maxf(sr, 0.0) / 0.88)
		else:
			pump *= -0.5 * (minf(sr, 1.6) - 1.0)
			out = pump
		free -= dt * pump / e.inertia
		# Bloqueio do conversor: vira embreagem de verdade em cruzeiro.
		var engage := gear >= 2 and sr > 0.84 and _cut <= 0.0 and spin * r > e.idle * 1.3
		_lock = move_toward(_lock, 1.0 if engage else 0.0, dt * (1.6 if engage else 6.0))
		if _lock > 0.0:
			var cap := e.peak * 1.5 * _lock
			var t := clampf((free - (a + b * out * r) * r) / (b * r * r + dt / e.inertia), -cap, cap)
			free -= dt * t / e.inertia
			out += t
	e.omega = clampf(free, e.idle * 0.6, e.redline * 1.05)
	_burn(dt)
	return out * r * EFFICIENCY


func _choose_gear(wheel: float, throttle: float) -> void:
	if gear < 1 or _since < BETWEEN_SHIFTS:
		return
	var i := gear - 1
	if gear < gears.size() and wheel > lerpf(_calm[i], _full[i], throttle):
		_go(gear + 1)
	elif gear > 1:
		# Volta com folga de 25% para não ficar caçando marcha.
		if wheel < lerpf(_calm[i - 1], _full[i - 1], throttle) * 0.75:
			_go(gear - 1)


func _go(g: int) -> void:
	_since = 0.0
	_cut = 0.18
	_set_gear(g)


func max_axle_torque(spin: float) -> float:
	var r := absf(ratio())
	var w_in := absf(spin) * r
	var w := clampf(w_in, engine.idle * 2.2, engine.redline)
	var gain := lerpf(_multiply, 1.0, clampf(w_in / w, 0.0, 1.0))
	return engine.max_torque(w) * gain * r * EFFICIENCY


func drag_axle_torque(spin: float) -> float:
	var r := absf(ratio())
	return engine.friction(absf(spin) * r) * r * 0.5


func creep_axle_torque(spin: float) -> float:
	var r := absf(ratio())
	var sr := clampf(absf(spin) * r / engine.idle, 0.0, 1.0)
	return _k * engine.idle * engine.idle * (1.0 - pow(sr, 6.0)) * lerpf(_multiply, 1.0, minf(sr / 0.88, 1.0)) * r * EFFICIENCY
