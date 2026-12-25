class_name Drivetrain
extends RefCounted
## Motor e câmbio automático. Converte acelerador em torque nas rodas motrizes.

const SHIFT_TIME := 0.2
const MIN_BETWEEN_SHIFTS := 0.55
const IDLE_RATIO := 0.14          ## Marcha lenta em relação ao corte.
const ENGINE_INERTIA := 0.09
const EFFICIENCY := 0.88

var gear := 1                     ## -1 ré, 1..n.
var rpm := 900.0
var cut := 0.0                    ## Tempo restante sem torque (troca de marcha).
var power_mul := 1.0              ## Dano no motor.
var dead := false

var _since_shift := 1.0


func reset() -> void:
	gear = 1
	rpm = 900.0
	cut = 0.0
	_since_shift = 1.0


func ratio(spec: VehicleSpec, g := 0) -> float:
	var sel := gear if g == 0 else g
	if sel < 0:
		return -spec.gears[0] * spec.final_ratio
	return spec.gears[sel - 1] * spec.final_ratio


## Curva genérica: cheia no meio, cai perto do corte. `x` = giro / corte.
static func curve(x: float) -> float:
	if x >= 1.0:
		return 0.0
	if x < 0.55:
		return lerpf(0.62, 1.0, x / 0.55)
	return 1.0 - 0.32 * pow((x - 0.55) / 0.45, 2.0)


## Torque total nas rodas motrizes. `wheel_spin` = média das motrizes (rad/s).
func step(spec: VehicleSpec, throttle: float, wheel_spin: float, dt: float) -> float:
	_since_shift += dt
	var r := ratio(spec)
	var wheel_rpm := absf(wheel_spin * r) * 60.0 / TAU
	# Embreagem: parado, o motor gira livre até o ponto de arrancada.
	var floor_rpm := spec.redline * lerpf(IDLE_RATIO, 0.42, throttle)
	var target := maxf(wheel_rpm, floor_rpm if gear in [1, -1] else spec.redline * IDLE_RATIO)
	rpm = lerpf(rpm, minf(target, spec.redline * 1.03), 1.0 - exp(-14.0 * dt))
	if dead:
		rpm = lerpf(rpm, 0.0, 0.1)
		return 0.0
	_auto_shift(spec, throttle, wheel_rpm)
	if cut > 0.0:
		cut -= dt
		return 0.0
	var x := maxf(wheel_rpm, minf(rpm, floor_rpm)) / spec.redline
	var t := curve(x) * throttle * spec.torque * power_mul
	# Freio-motor: só puxa quando o acelerador alivia.
	t -= (1.0 - throttle) * 0.13 * spec.torque * clampf(wheel_rpm / spec.redline, 0.0, 1.0) * signf(wheel_spin * r)
	return t * r * EFFICIENCY


func _auto_shift(spec: VehicleSpec, throttle: float, wheel_rpm: float) -> void:
	if gear < 1 or cut > 0.0 or _since_shift < MIN_BETWEEN_SHIFTS:
		return
	var x := wheel_rpm / spec.redline
	if gear < spec.gears.size() and x > lerpf(0.5, 0.94, throttle):
		_shift(gear + 1)
	elif gear > 1:
		var lower := x * spec.gears[gear - 2] / spec.gears[gear - 1]
		if lower < lerpf(0.42, 0.8, throttle):
			_shift(gear - 1)


func _shift(to: int) -> void:
	gear = to
	cut = SHIFT_TIME
	_since_shift = 0.0


func set_reverse(on: bool) -> void:
	var g := -1 if on else 1
	if gear != g:
		_shift(g)
