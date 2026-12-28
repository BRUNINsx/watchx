class_name MotoBody
extends DriveBody
## Moto: duas rodas e equilíbrio por inclinação. O corpo rola de verdade. O
## guidão pede uma curva; o piloto inclina a moto (contraesterço embutido) e a
## curva só acontece conforme ela deita. Perdeu aderência na dianteira, cai.

const DIRECT_BELOW := 2.2         ## m/s: até aqui o guidão manda direto.
const LEAN_ABOVE := 5.5           ## m/s: daqui para cima quem manda é a inclinação.
const FOOT_DOWN := 0.55           ## m/s (~2 km/h)
const FOOT_UP := 0.95
const FALL_LEAN := 1.05           ## rad
const LEAN_CMD := 0.82            ## Parte da inclinação máxima que o guidão pede sozinho.

var lean := 0.0                   ## rad, + direita.
var _lean_goal := 0.0
var _squeeze := 0.0                     ## Freio dianteiro já apertado.
var _balance := 1.0               ## 0 = o piloto perdeu a moto.
var _loss := 0.0                  ## Acumula enquanto a roda arrasta.
var _wobble_t := 0.0
var _curvature := 0.0
var _lean_max := 0.66
var _roll_rate := 1.6
var _cbs := 0.0
var _front_max := 0.0
var _rear_max := 0.0


func setup(p: VehicleParams, train: Powertrain) -> void:
	super(p, train)
	handbrake = 0.0
	angular_damp = 0.3
	params.esc = false
	_lean_max = deg_to_rad(p.raw.get("lean_max", 38.0))
	_roll_rate = deg_to_rad(p.raw.get("roll_rate", 95.0))
	_cbs = p.raw.get("cbs", 0.0)
	var weight := p.mass * VehicleParams.G * p.wheels[0].radius
	_front_max = weight * float(p.raw.get("brake_front_g", 0.8))
	_rear_max = weight * float(p.raw.get("brake_rear_g", 0.35))


## Curvatura com o guidão no fim do curso, nesta velocidade.
func curvature_limit(speed: float) -> float:
	var v2 := maxf(speed * speed, 0.05)
	return minf(tan(params.max_steer) / params.wheelbase, VehicleParams.G * tan(_lean_max * LEAN_CMD) / v2)


func steer_for(curvature: float) -> float:
	return clampf(curvature / curvature_limit(forward_speed), -1.0, 1.0)


func _steer(dt: float, xf: Transform3D, _vel: Vector3) -> void:
	lean = -asin(clampf(xf.basis.x.y, -1.0, 1.0))
	if xf.basis.y.y < 0.0:
		lean = signf(lean) * PI - lean
	var v := absf(forward_speed)
	var stick := clampf(input.steer, -1.0, 1.0)
	# O guidão não gira de uma vez: em baixa segue a mão, em alta é um empurrão.
	_curvature = move_toward(_curvature, stick * curvature_limit(v), dt * lerpf(2.6, 0.5, clampf(v / 10.0, 0.0, 1.0)) * tan(params.max_steer) / params.wheelbase * 1.2)
	_curvature = clampf(_curvature, -curvature_limit(v), curvature_limit(v))
	var by_lean := VehicleParams.G * tan(clampf(lean, -1.0, 1.0)) / maxf(v * v, 1.0)
	var turn := lerpf(_curvature, by_lean, smoothstep(DIRECT_BELOW, LEAN_ABOVE, v))
	var angle := atan(params.wheelbase * turn)
	if v > 3.0 and _balance > 0.5:
		# O pneu deriva um pouco: corrige pela guinada real.
		var yaw := -angular_velocity.dot(xf.basis.y) / v
		angle += clampf((turn - yaw) * params.wheelbase * 0.5, -0.06, 0.06)
	if _balance < 0.5:
		angle = lerpf(steer_angle, signf(lean) * params.max_steer, 0.1)
	steer_angle = clampf(angle, -params.max_steer, params.max_steer)
	for w in chassis.wheels:
		w.steer = steer_angle * w.steers


func _apply_brakes(dt: float) -> void:
	var rear := clampf(input.brake, 0.0, 1.0)
	var front := maxf(clampf(input.front_brake, 0.0, 1.0), rear * _cbs)
	# A mão leva uns décimos para apertar tudo: dá tempo de o peso ir para a frente.
	front = minf(front, _squeeze + dt * 3.5)
	_squeeze = front
	if fallen:
		rear = 0.0
		front = 0.0
	_brake = maxf(rear, front)
	var f := chassis.wheels[0]
	var r := chassis.wheels[1]
	f.brake = front * _front_max
	r.brake = rear * _rear_max
	# Com o pé no chão as pernas seguram a moto parada numa rampa leve.
	var free := input.throttle < 0.02 and (gear == 0 or not has_clutch() or input.clutch > 0.6 or not engine_on)
	r.park = params.mass * 1.5 * r.radius if foot_down and free else 0.0


func _extra_torque(xf: Transform3D, _vel: Vector3, ang: Vector3, dt: float) -> Vector3:
	var fwd := -xf.basis.z
	var v := absf(forward_speed)
	_update_foot(v)
	_check_grip(v, dt)
	if _balance <= 0.0:
		return fwd * (signf(lean if absf(lean) > 0.02 else 1.0) * params.mass * 0.8)
	var goal := 0.0
	if stand_down and not engine_on and v < 0.5:
		goal = deg_to_rad(-9.0)
	elif foot_down:
		goal = deg_to_rad(-2.0)
	else:
		goal = atan(v * v * _curvature / VehicleParams.G) + input.lean * deg_to_rad(5.0)
		_wobble_t += dt
		var shaky := clampf(1.0 - v / 3.2, 0.0, 1.0) * deg_to_rad(1.6)
		goal += (sin(_wobble_t * 2.3) + 0.6 * sin(_wobble_t * 3.9 + 1.0)) * shaky
	goal = clampf(goal, -_lean_max, _lean_max)
	_lean_goal = move_toward(_lean_goal, goal, _roll_rate * dt)
	var m := params.mass
	var h := params.com.y
	var i_roll := params.inertia.z + m * h * h
	var roll := (_lean_goal - lean) * (i_roll * 42.0 + m * VehicleParams.G * h) - ang.dot(fwd) * i_roll * 11.0
	# As pernas não têm força infinita: um tranco forte derruba.
	var most := m * VehicleParams.G * h * 0.9
	var right := xf.basis.x
	var pitch := -ang.dot(right) * params.inertia.x * 3.0
	var out := fwd * clampf(roll, -most, most) + right * pitch
	if chassis.wheels[1].locked and v > 1.0:
		# Traseira travada em linha reta: o piloto segura o rabo da moto no corpo e
		# no guidão. Já deitada na curva, não há o que segurar.
		var save := clampf(1.0 - absf(lean) * 4.0, 0.0, 1.0)
		out -= xf.basis.y * ang.dot(xf.basis.y) * params.inertia.y * 12.0 * save
	return out


func _update_foot(v: float) -> void:
	if foot_down:
		foot_down = v < FOOT_UP
	else:
		foot_down = v < FOOT_DOWN and not fallen


## Dianteira travada ou arrastando de lado tira o equilíbrio; traseira, só se
## insistir deitado.
func _check_grip(v: float, dt: float) -> void:
	if fallen or _balance <= 0.0:
		return
	if absf(lean) > FALL_LEAN:
		_lose()
		return
	var f := chassis.wheels[0]
	var r := chassis.wheels[1]
	var tilt := absf(lean)
	var rate := 0.0
	if v > 2.5:
		if f.locked:
			rate += 1.5 + 9.0 * tilt
		elif f.grounded and f.slip > 1.5 and tilt > 0.2:
			rate += 5.0 * tilt
		if r.locked:
			rate += 3.0 * maxf(tilt - 0.08, 0.0)
		elif r.slip > 1.8 and tilt > 0.25:
			rate += 3.0 * tilt
	_loss = _loss + rate * dt if rate > 0.0 else maxf(_loss - 2.0 * dt, 0.0)
	if _loss > 1.0:
		_lose()


func _lose() -> void:
	_balance = 0.0
	_fall()


func _check_fall(xf: Transform3D, _dt: float) -> void:
	# Empinou até virar.
	if not fallen and (xf.basis.y.y < 0.35 or absf(xf.basis.z.y) > 0.9):
		_lose()


func _on_hit(what: StringName, speed: float) -> void:
	if not fallen and speed > (6.0 if what == &"prop" else 3.0):
		_lose()


func place(xf: Transform3D) -> void:
	super(xf)
	lean = 0.0
	_lean_goal = 0.0
	_curvature = 0.0
	_balance = 1.0
	_loss = 0.0
	foot_down = true
