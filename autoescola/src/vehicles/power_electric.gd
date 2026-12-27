class_name PowerElectric
extends Powertrain
## Motor elétrico: torque na hora, frenagem regenerativa e bateria. No híbrido o
## motor a combustão entra quando a demanda sobe, em velocidade ou com a bateria
## baixa; os dois somam até `power`.

const EFFICIENCY := 0.93
const REGEN_BACK := 0.62          ## Parte da energia da frenagem que volta.

var torque_max := 1900.0          ## N·m no eixo.
var power_max := 70000.0
var ev_power := 0.0               ## Híbrido: até aqui vai só no elétrico.
var creep := 1.9
var regen_torque := 0.0           ## N·m no eixo com o pé fora do acelerador.
var battery_j := 1.6e8
var hybrid := false
var wheel_radius := 0.3
var _regen_g := 0.1
var _hold_ice := 0.0
var _filtered := 0.0


func setup(p: Dictionary, energy: StringName) -> void:
	super(p, energy)
	var m: Dictionary = p.motor
	torque_max = float(m.torque) * float(m.ratio)
	power_max = float(m.power) * 1000.0
	ev_power = float(m.get("ev_power", 0.0)) * 1000.0
	top_speed = float(m.get("top_kmh", 0.0)) / 3.6
	creep = float(m.get("creep_kmh", 0.0)) / 3.6
	battery_j = float(p.get("battery_kwh", 40.0)) * 3.6e6
	_regen_g = m.get("regen_g", 0.1)
	hybrid = energy == &"hibrido"
	creeps = creep > 0.0
	selector = &"P" if creeps else &"D"
	gear = 0 if creeps else 1
	battery = 0.6 if hybrid else 1.0


## `regen_g` do JSON é a desaceleração em g com o pé fora do acelerador.
func fit_to(mass: float, radius: float) -> void:
	wheel_radius = radius
	regen_torque = _regen_g * mass * radius * 9.8


func start() -> bool:
	if creeps and selector != &"P" and selector != &"N" or level <= 0.0:
		return false
	on = true
	return true


func solve(_a: float, _b: float, spin: float, throttle: float, brake: float, _clutch: float, speed: float, dt: float) -> float:
	_cut = maxf(_cut - dt, 0.0)
	regen = 0.0
	if not on:
		_run_ice(0.0, dt)
		return 0.0
	var dir := 0.0 if gear == 0 else signf(gear)
	var v := speed * dir
	var t := 0.0
	if dir != 0.0 and _cut <= 0.0:
		_filtered = lerpf(_filtered, throttle, 1.0 - exp(-22.0 * dt))
		t = _filtered * max_axle_torque(spin) * _limit(speed)
		if throttle < 0.04:
			if creep > 0.0 and brake < 0.04:
				t = maxf(t, clampf((creep - v) * 0.12, 0.0, 0.14) * torque_max)
			var fade := clampf((v - maxf(creep, 0.6)) / 2.5, 0.0, 1.0)
			regen = fade * (0.4 + 0.6 * brake)
			t -= regen_torque * fade * (1.0 - throttle / 0.04)
	else:
		_filtered = 0.0
	_spend(maxf(t, 0.0) * absf(spin), regen * regen_torque * 2.2 * absf(spin), dt)
	return t * dir


func _spend(used: float, back: float, dt: float) -> void:
	if hybrid:
		_run_ice(used, dt)
		var spare := engine.power - used
		battery = clampf(battery + (back * REGEN_BACK + (spare * 0.85 if spare > 0.0 else spare)) * dt / battery_j, 0.05, 1.0)
		return
	battery = clampf(battery - (used / 0.88 + 350.0 - back * REGEN_BACK) * dt / battery_j, 0.0, 1.0)
	level = battery
	if level <= 0.0:
		stop()


## Liga e desliga o motor a combustão do híbrido, com alguns segundos de histerese.
func _run_ice(used: float, dt: float) -> void:
	if not hybrid:
		return
	_hold_ice = maxf(_hold_ice - dt, 0.0)
	if used > ev_power or (battery < 0.3 and on):
		_hold_ice = 4.0
	engine.on = _hold_ice > 0.0 and on and level > 0.0
	var share := clampf((used - ev_power * 0.4) / power_max, 0.0, 1.0)
	engine.power = maxf(used - ev_power * 0.5, 0.0) if engine.on else 0.0
	if engine.on and battery < 0.45:
		engine.power += 9000.0
	engine.load = share if engine.on else 0.0
	var want := lerpf(engine.idle * 1.15, engine.redline, share) if engine.on else 0.0
	engine.omega = lerpf(engine.omega, want, 1.0 - exp(-3.5 * dt))
	if engine.on:
		_burn(dt)


func max_axle_torque(spin: float) -> float:
	return minf(torque_max, power_max / maxf(absf(spin), 1.0)) * EFFICIENCY


func drag_axle_torque(spin: float) -> float:
	return regen_torque * clampf((absf(spin) * wheel_radius - maxf(creep, 0.6)) / 2.5, 0.0, 1.0)


func creep_axle_torque(spin: float) -> float:
	return clampf((creep - absf(spin) * wheel_radius) * 0.12, 0.0, 0.14) * torque_max if creep > 0.0 else 0.0
