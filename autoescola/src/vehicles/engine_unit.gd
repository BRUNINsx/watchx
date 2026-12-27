class_name EngineUnit
extends RefCounted
## Motor a combustão: curva de torque, atrito (freio-motor), inércia, marcha
## lenta com governador e corte de giro.

const RPM := 60.0 / TAU

var curve_rpm := PackedFloat32Array()
var curve_nm := PackedFloat32Array()
var peak := 100.0
var idle := 89.0                  ## rad/s
var redline := 680.0
var inertia := 0.12
var on := false
var omega := 0.0                  ## rad/s
var load := 0.0                   ## 0..1, para som e consumo.
var power := 0.0                  ## W entregues.
var diesel := false
var exhaust_brake := 0.0          ## Freio-motor de cabeçote ou borboleta (pesados).
var _throttle := 0.0
var _gov := 0.0
var _catch := 0.0                 ## Tempo desde a partida: o arranque ajuda a pegar.


func setup(p: Dictionary, energy: StringName) -> void:
	for point: Array in p.get("torque_curve", [[800, 80], [6000, 80]]):
		curve_rpm.append(point[0])
		curve_nm.append(point[1])
		peak = maxf(peak if curve_nm.size() > 1 else 0.0, point[1])
	idle = float(p.get("idle_rpm", 850)) / RPM
	redline = float(p.get("redline", 6500)) / RPM
	inertia = p.get("engine_inertia", 0.12)
	diesel = energy == &"diesel"
	exhaust_brake = p.get("exhaust_brake", 0.0) if diesel else 0.0


func start() -> void:
	on = true
	omega = maxf(omega, idle * 1.1)
	_catch = 0.0
	_gov = 0.25


func stop() -> void:
	on = false
	load = 0.0
	power = 0.0


func max_torque(w: float) -> float:
	var rpm := w * RPM
	var n := curve_rpm.size()
	if rpm <= curve_rpm[0]:
		return curve_nm[0] * clampf(rpm / curve_rpm[0], 0.3, 1.0)
	for i in range(1, n):
		if rpm <= curve_rpm[i]:
			return lerpf(curve_nm[i - 1], curve_nm[i], (rpm - curve_rpm[i - 1]) / (curve_rpm[i] - curve_rpm[i - 1]))
	return curve_nm[n - 1]


func friction(w: float) -> float:
	return peak * (0.07 + 0.11 * w / redline)


## Torque líquido no virabrequim. `retard` liga o freio-motor dos pesados.
func torque(throttle: float, retard: bool, dt: float) -> float:
	if not on:
		return 0.0
	_catch += dt
	_throttle = lerpf(_throttle, throttle, 1.0 - exp(-14.0 * dt))
	# Governador da marcha lenta: ajuda um pouco e devagar. É ele que deixa sair
	# só na embreagem no plano; se a embreagem subir rápido, não dá tempo.
	var need := (idle - omega) / idle
	var most := 0.85 if diesel else 0.62
	_gov = clampf(_gov + need * dt * 3.5, 0.0, most)
	var thr := maxf(_throttle, clampf(_gov + need * 2.2, 0.0, most))
	# Corte de giro.
	if omega > redline * 0.985:
		thr *= clampf((redline * 1.015 - omega) / (redline * 0.03), 0.0, 1.0)
	var drag := friction(omega)
	if retard and exhaust_brake > 0.0 and omega > idle * 1.45:
		drag += peak * exhaust_brake * minf(omega / redline * 1.3, 1.0)
		thr = 0.0
	var gross := thr * (max_torque(omega) + friction(omega))
	load = thr
	power = gross * omega
	return gross - drag


## Limite abaixo do qual o motor morre.
func stall_omega() -> float:
	return idle * (0.48 if _catch > 0.35 else 0.15)
