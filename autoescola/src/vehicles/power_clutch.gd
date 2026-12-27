class_name PowerClutch
extends Powertrain
## Motor + embreagem + caixa. Serve ao câmbio manual (embreagem do pedal ou
## manete), à motoneta semiautomática e à scooter CVT (embreagem centrífuga).

const BITE_FREE := 0.74           ## Acima deste curso do pedal não transmite nada.
const BITE_FULL := 0.24           ## Abaixo disto está toda acoplada.
const SYNC := 0.6                 ## Pedal mínimo para engatar sem arranhar.
const EFFICIENCY := 0.92

enum Mode { MANUAL, SEMI, CVT }

var mode := Mode.MANUAL
var clutch_max := 180.0
var slipping := 0.0               ## rad/s de diferença entre motor e caixa.
var clutch_torque := 0.0          ## N·m passando agora.
var _engage := 0.0                ## Centrífuga: começa a pegar (rad/s).
var _full := 0.0
var _low := 25.0
var _high := 8.0
var _cruise := 480.0
var _peak_w := 770.0
var _cvt := 25.0


func setup(p: Dictionary, energy: StringName) -> void:
	super(p, energy)
	clutch_max = p.get("clutch_torque", engine.peak * 1.7)
	var auto: Dictionary = p.get("cvt", p.get("semi", {}))
	if not auto.is_empty():
		_engage = float(auto.engage) / EngineUnit.RPM
		_full = float(auto.full) / EngineUnit.RPM
	if p.has("cvt"):
		mode = Mode.CVT
		gear = 1
		_low = auto.low
		_high = auto.high
		_cvt = _low
		_cruise = float(auto.rpm_cruise) / EngineUnit.RPM
		_peak_w = float(auto.rpm_full) / EngineUnit.RPM
	elif p.has("semi"):
		mode = Mode.SEMI


func ratio() -> float:
	return _cvt if mode == Mode.CVT else super()


## Torque que a embreagem aguenta neste curso do pedal (1 = no fundo).
func capacity(pedal: float) -> float:
	var x := clampf((BITE_FREE - pedal) / (BITE_FREE - BITE_FULL), 0.0, 1.0)
	return clutch_max * x * x * (1.6 - 0.6 * x)


## Curso do pedal que transmite `nm` (o piloto usa).
func pedal_for(nm: float) -> float:
	var want := clampf(nm / clutch_max, 0.0, 1.0)
	var x := sqrt(want / 1.6)
	for i in 3:
		x = clampf(sqrt(want / (1.6 - 0.6 * x)), 0.0, 1.0)
	return BITE_FREE - x * (BITE_FREE - BITE_FULL)


func shift_to(g: int, clutch: float, speed: float) -> bool:
	if mode == Mode.CVT or g < (-1 if mode == Mode.MANUAL and reverse > 0.0 else 0) or g > gears.size():
		return false
	if g == gear:
		return true
	if mode == Mode.MANUAL and g != 0:
		var moving := absf(speed) > 0.6
		var bad := clutch < SYNC and (engine.on or moving)
		# Ré e 1ª não têm como sincronizar com o veículo rodando para o outro lado.
		if g < 0 and speed > 1.5 or g > 0 and speed < -1.5:
			bad = true
		if bad:
			gear_grind.emit()
			return false
	if mode == Mode.SEMI:
		_cut = 0.22
	_set_gear(g)
	return true


func solve(a: float, b: float, spin: float, throttle: float, brake: float, clutch: float, speed: float, dt: float) -> float:
	var thr := throttle * _limit(speed)
	_cut = maxf(_cut - dt, 0.0)
	if mode == Mode.CVT:
		_vary(spin, thr, dt)
	var r := ratio()
	var cap := _capacity_now(clutch) if r != 0.0 else 0.0
	var e := engine
	var free: float
	if e.on:
		free = e.omega + dt * e.torque(thr, brake > 0.03 and throttle < 0.02, dt) / e.inertia
	else:
		free = move_toward(e.omega, 0.0, dt * e.friction(e.omega) * 1.5 / e.inertia)
	clutch_torque = 0.0
	if cap > 0.0:
		var bg := b * r * r
		var t := (free - a * r) / (bg + dt / e.inertia)
		if not e.on and e.omega < 1.0 and absf(a * r) < e.friction(0.0) * 1.5 * bg:
			# Motor parado e engrenado: a compressão segura as rodas.
			t = -a * r / bg
			clutch_torque = clampf(t, -cap, cap)
			free = 0.0
		else:
			clutch_torque = clampf(t, -cap, cap)
			free -= dt * clutch_torque / e.inertia
	e.omega = maxf(free, 0.0)
	slipping = e.omega - spin * r
	if e.on:
		_burn(dt)
		if e.omega < e.stall_omega():
			stop()
			stalled.emit()
	return clutch_torque * r * (EFFICIENCY if clutch_torque > 0.0 else 1.0)


func _capacity_now(pedal: float) -> float:
	if _cut > 0.0:
		return 0.0
	if mode == Mode.MANUAL:
		return capacity(pedal)
	if not engine.on:
		return 0.0
	var x := clampf((engine.omega - _engage) / (_full - _engage), 0.0, 1.0)
	return clutch_max * x * x


## Variador: procura o giro que o acelerador pede.
func _vary(spin: float, throttle: float, dt: float) -> void:
	var target := lerpf(_cruise, _peak_w, throttle)
	var want := clampf(target / maxf(absf(spin), 1.0), _high, _low)
	_cvt = lerpf(_cvt, want, 1.0 - exp(-5.0 * dt))


func max_axle_torque(spin: float) -> float:
	var r := ratio()
	var w := clampf(absf(spin * r), engine.idle * 1.3, engine.redline)
	return minf(engine.max_torque(w), clutch_max) * absf(r) * EFFICIENCY


func drag_axle_torque(spin: float) -> float:
	var r := ratio()
	return engine.friction(minf(absf(spin * r), engine.redline)) * absf(r)
