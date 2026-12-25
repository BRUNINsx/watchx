class_name VehicleDynamics
extends RefCounted
## Suspensão, pneus, direção e aerodinâmica. Roda uma vez por passo, dentro de
## `_integrate_forces`, e aplica uma única força e um único torque no corpo.

const PEAK_LONG := 0.10           ## Escorregamento longitudinal no pico.
const PEAK_LAT := 0.14            ## Tangente do ângulo de deriva no pico (~8°).
const LOW_SPEED := 4.0            ## Abaixo disto o pneu vira amortecedor (evita tremor).
const LOAD_SENS := 0.07           ## Pneu mais carregado agarra proporcionalmente menos.
const HOLD_SPEED := 0.45
const HANDBRAKE_GRIP := 0.62      ## Aderência lateral da traseira travada.
## nome -> [aderência, resistência ao rolar, aderência que sobra depois do pico]
const SURFACES := {
	&"asphalt": [1.0, 0.012, 0.8], &"concrete": [0.97, 0.012, 0.8], &"wood": [0.85, 0.014, 0.85],
	&"metal": [0.72, 0.012, 0.85], &"dirt": [0.72, 0.03, 0.95], &"grass": [0.6, 0.045, 0.95],
	&"sand": [0.55, 0.1, 1.0], &"snow": [0.36, 0.05, 1.0], &"ice": [0.13, 0.01, 1.0],
}

var spec: VehicleSpec
var wheels: Array[VehicleWheel] = []
var train := Drivetrain.new()
var on_ground := 0                ## Rodas no chão.
var forward_speed := 0.0
var side_angle := 0.0             ## Deriva do carro inteiro (rad).
var steer_angle := 0.0

var _query := PhysicsRayQueryParameters3D.new()
var _drive_mul := PackedFloat32Array([0.0, 0.0])
var _wheel_inertia := 1.0


func setup(s: VehicleSpec, body: RID) -> void:
	spec = s
	wheels.clear()
	for i in 4:
		var w := VehicleWheel.new()
		w.index = i
		w.axle = i / 2
		w.side = -1.0 if i % 2 == 0 else 1.0
		w.radius = s.wheel_radius
		w.anchor = Vector3(w.side * s.track * 0.5, s.wheel_radius, s.axle_front if w.axle == 0 else s.axle_rear)
		wheels.append(w)
	_drive_mul = PackedFloat32Array([s.drive_front * 0.5, (1.0 - s.drive_front) * 0.5])
	_wheel_inertia = 0.6 * (18.0 + s.mass * 0.006) * s.wheel_radius * s.wheel_radius
	_query.collision_mask = Layers.SOLID
	_query.exclude = [body]


func set_ray_exclusions(rids: Array[RID]) -> void:
	_query.exclude = rids


func reset_motion() -> void:
	for w in wheels:
		w.reset_motion()
	train.reset()
	steer_angle = 0.0


## `throttle` e `brake` já resolvidos pela marcha (0..1).
func step(state: PhysicsDirectBodyState3D, throttle: float, brake: float, steer: float, handbrake: float) -> void:
	var dt := state.step
	var xf := state.transform
	var up := xf.basis.y
	var vel := state.linear_velocity
	var ang := state.angular_velocity
	var com := xf * spec.com
	var origin_vel := vel + ang.cross(xf.origin - com)
	forward_speed = -origin_vel.dot(xf.basis.z)
	var side_speed := origin_vel.dot(xf.basis.x)
	side_angle = atan2(side_speed, maxf(absf(forward_speed), 3.0))
	_suspension(state, xf, up)
	_steering(steer, handbrake, dt)
	var driven_spin := 0.0
	for w in wheels:
		driven_spin += w.spin * _drive_mul[w.axle]
	var torque := train.step(spec, throttle, driven_spin, dt)
	var force_sum := Vector3.ZERO
	var torque_sum := Vector3.ZERO
	on_ground = 0
	var brake_axle := brake * spec.brake_g * spec.mass * 9.8 * 0.5 * spec.wheel_radius
	for w in wheels:
		w.drive_torque = torque * _drive_mul[w.axle]
		# 62% do freio na frente; o de mão só trava a traseira.
		w.brake_torque = brake_axle * (0.62 if w.axle == 0 else 0.38)
		if not w.attached:
			w.grounded = false
		if not w.grounded:
			_spin_free(w, handbrake, dt)
			continue
		on_ground += 1
		var f := _tire(w, xf, vel + ang.cross(w.point - com), handbrake, throttle, dt)
		force_sum += f
		torque_sum += (w.point - com).cross(f)
	_differential(dt)
	# Ar: arrasto contrário ao movimento e pressão para baixo.
	var speed := vel.length()
	force_sum -= vel * (0.6 * spec.drag * speed)
	if on_ground > 0:
		force_sum -= up * (0.6 * spec.downforce * forward_speed * forward_speed)
		torque_sum += _stability(up, ang, handbrake)
	state.apply_central_force(force_sum)
	state.apply_torque(torque_sum)


func _suspension(state: PhysicsDirectBodyState3D, xf: Transform3D, up: Vector3) -> void:
	var space := state.get_space_state()
	for w in wheels:
		w.grounded = false
		w.load = 0.0
		if not w.attached:
			w.compression = -spec.droop
			continue
		var hub := xf * w.anchor
		_query.from = hub + up * spec.travel
		_query.to = hub - up * (w.radius + spec.droop)
		var hit := space.intersect_ray(_query)
		if hit.is_empty():
			w.compression = maxf(w.compression - 4.0 * state.step, -spec.droop)
			w.collider_id = 0
			continue
		var n: Vector3 = hit.normal
		# Parede encostada na roda não é chão.
		if n.dot(up) < 0.3:
			w.compression = maxf(w.compression - 4.0 * state.step, -spec.droop)
			continue
		w.grounded = true
		w.point = hit.position
		w.normal = n
		w.compression = w.radius - (hub - w.point).dot(up)
		if hit.collider_id != w.collider_id:
			_set_surface(w, hit.collider, hit.collider_id)
		w.ground_velocity = Vector3.ZERO
		if hit.collider is RigidBody3D:
			w.ground_velocity = hit.collider.linear_velocity
		elif hit.collider is StaticBody3D:
			w.ground_velocity = hit.collider.constant_linear_velocity
	var com := xf * spec.com
	for a in 2:
		var l := wheels[a * 2]
		var r := wheels[a * 2 + 1]
		var bar := spec.antiroll[a] * (l.compression - r.compression)
		for w: VehicleWheel in [l, r]:
			if not w.grounded:
				continue
			var v := state.linear_velocity + state.angular_velocity.cross(w.point - com) - w.ground_velocity
			var rate := -v.dot(up)
			var c := spec.damper[a] * w.damper_mul * (0.8 if rate > 0.0 else 1.2)
			var f := spec.static_load[a] * w.spring_mul + spec.spring[a] * w.spring_mul * w.compression + c * rate
			f += bar if w == l else -bar
			# Batente de borracha no fim do curso.
			var over := w.compression - spec.travel * 0.7
			if over > 0.0:
				f += spec.spring[a] * 5.0 * over
			w.load = clampf(f, 0.0, spec.static_load[a] * 7.0)


func _set_surface(w: VehicleWheel, collider: Object, id: int) -> void:
	w.collider_id = id
	w.surface = StringName(collider.get_meta(&"surface", &"asphalt")) if collider else &"asphalt"
	var s: Array = SURFACES.get(w.surface, SURFACES[&"asphalt"])
	w.surface_grip = s[0]
	if w.surface_grip < 0.8:
		w.surface_grip = clampf(lerpf(s[0], 1.0, spec.offroad * 0.45), 0.08, 1.0)
	w.surface_roll = s[1] * (1.0 - 0.5 * maxf(spec.offroad, 0.0))
	w.surface_keep = s[2]


## Volante limitado pela velocidade e com contra-esterço leve: em alta, o dedo no
## fim do curso pede só o que o pneu aguenta.
func _steering(input: float, handbrake: float, dt: float) -> void:
	var v2 := maxf(forward_speed * forward_speed, 0.01)
	var wheelbase := spec.axle_rear - spec.axle_front
	var limit := atan(wheelbase * 9.8 * spec.grip[0] * 1.05 / v2) + 0.085
	limit = minf(limit, spec.max_steer)
	var target := input * limit
	if forward_speed > 5.0:
		var assist := 0.55 if handbrake < 0.5 else 0.3
		target += clampf(side_angle * assist, -0.45, 0.45)
	target = clampf(target, -spec.max_steer, spec.max_steer)
	var rate := 3.4 if absf(target) > absf(steer_angle) else 5.0
	steer_angle = move_toward(steer_angle, target, rate * spec.max_steer * dt)
	for w in wheels:
		if w.axle == 1:
			w.steer = w.toe
			continue
		# Ackermann: a roda de dentro vira mais.
		var a := steer_angle
		if absf(a) > 0.01:
			var turn := wheelbase / tan(a)
			a = atan(wheelbase / (turn - w.side * spec.track * 0.5)) if absf(turn) > spec.track else a
		w.steer = a + w.toe


## Força do pneu no plano do chão mais a da mola. Elipse de aderência combinada.
func _tire(w: VehicleWheel, xf: Transform3D, point_vel: Vector3, handbrake: float, throttle: float, dt: float) -> Vector3:
	var n := w.normal
	var fwd := -xf.basis.z
	if w.steer != 0.0:
		fwd = fwd.rotated(xf.basis.y, -w.steer)
	var side := fwd.cross(n).normalized()
	fwd = n.cross(side)
	var v := point_vel - w.ground_velocity
	var vx := v.dot(fwd)
	var vy := v.dot(side)
	var a := w.axle
	var mu := spec.grip[a] * w.grip_mul * w.surface_grip * (1.0 - LOAD_SENS * (w.load / spec.static_load[a] - 1.0))
	var fmax := maxf(mu, 0.05) * w.load
	var den := maxf(absf(vx), LOW_SPEED)
	var locked := a == 1 and handbrake > 0.1
	var limit := fmax * w.radius
	# Controle de tração e ABS: no toque não há meio-pedal, então o carro modula.
	var drive := clampf(w.drive_torque, -limit * spec.tcs, limit * spec.tcs)
	var brk := minf(w.brake_torque, limit * 1.02)
	if locked:
		brk = maxf(brk, limit * 2.5 * handbrake)
		drive *= 1.0 - handbrake
	var peak_long := PEAK_LONG * den
	var sx := (w.spin * w.radius - vx) / peak_long
	var sy := -vy / (PEAK_LAT * den)
	var rho := sqrt(sx * sx + sy * sy)
	var k := fmax * _over(rho, w.surface_keep)
	var kx := k / peak_long
	# Passo implícito da rotação: estável mesmo com o pneu muito rígido.
	var inertia := _wheel_inertia
	if _drive_mul[a] > 0.0 and train.cut <= 0.0:
		var r := train.ratio(spec)
		inertia += Drivetrain.ENGINE_INERTIA * r * r * _drive_mul[a]
	var r2 := w.radius * w.radius
	var num := inertia * w.spin + dt * (drive + kx * w.radius * vx)
	var div := inertia + dt * kx * r2
	var stop := dt * brk
	var spin_new := 0.0 if absf(num) <= stop else (num - signf(num) * stop) / div
	w.spin = spin_new
	var fx := kx * (spin_new * w.radius - vx)
	var fy := k * sy
	if locked:
		fy *= lerpf(1.0, HANDBRAKE_GRIP, handbrake)
	fx -= w.surface_roll * w.load * clampf(vx, -1.0, 1.0)
	# Parado: a borracha torce e segura (sem isso o carro escorre na ladeira).
	if absf(vx) < HOLD_SPEED and absf(vy) < HOLD_SPEED:
		var rolling := brk < limit * 0.3 and throttle < 0.05
		w.hold.x = 0.0 if spin_new != 0.0 or rolling else w.hold.x + vx * dt
		w.hold.y += vy * dt
		w.hold = w.hold.limit_length(0.03)
		fx -= w.hold.x * fmax * 32.0
		fy -= w.hold.y * fmax * 32.0
	else:
		w.hold = Vector2.ZERO
	var mag := sqrt(fx * fx + fy * fy)
	if mag > fmax:
		fx *= fmax / mag
		fy *= fmax / mag
	w.slip = rho
	w.slide_speed = Vector2(spin_new * w.radius - vx, vy).length() if rho > 1.0 else 0.0
	w.angle = wrapf(w.angle + spin_new * dt, -PI, PI)
	return n * w.load + fwd * fx + side * fy


## Curva do pneu dividida pelo escorregamento (rigidez secante, sempre positiva).
static func _over(rho: float, keep: float) -> float:
	if rho < 1.0:
		return 1.5 - 0.5 * rho * rho
	var past := rho - 1.0
	return (keep + (1.0 - keep) / (1.0 + past * past * 0.6)) / rho


func _spin_free(w: VehicleWheel, handbrake: float, dt: float) -> void:
	w.slip = 0.0
	w.slide_speed = 0.0
	w.hold = Vector2.ZERO
	if not w.attached:
		return
	var brk := w.brake_torque + (2000.0 * handbrake if w.axle == 1 else 0.0)
	w.spin += clampf(w.drive_torque, -400.0, 400.0) / (_wheel_inertia * 4.0) * dt
	w.spin = move_toward(w.spin, 0.0, (brk / _wheel_inertia + 2.0) * dt)
	w.spin = clampf(w.spin, -260.0, 260.0)
	w.angle = wrapf(w.angle + w.spin * dt, -PI, PI)


## Diferencial autoblocante suave: aproxima as rodas motrizes do mesmo eixo.
func _differential(dt: float) -> void:
	var t := 1.0 - exp(-6.0 * dt)
	for a in 2:
		if _drive_mul[a] <= 0.0:
			continue
		var l := wheels[a * 2]
		var r := wheels[a * 2 + 1]
		var mid := (l.spin + r.spin) * 0.5
		l.spin = lerpf(l.spin, mid, t)
		r.spin = lerpf(r.spin, mid, t)


## Amortece a guinada que o motorista não pediu. O freio de mão desliga a ajuda.
func _stability(up: Vector3, ang: Vector3, handbrake: float) -> Vector3:
	if absf(forward_speed) < 4.0 or handbrake > 0.2:
		return Vector3.ZERO
	var wheelbase := spec.axle_rear - spec.axle_front
	var yaw := ang.dot(up)
	var wanted := -forward_speed * tan(steer_angle) / wheelbase
	var top := 9.8 * spec.grip[0] / absf(forward_speed)
	wanted = clampf(wanted, -top, top)
	var inertia := spec.mass * (spec.size.x * spec.size.x + spec.size.z * spec.size.z) / 12.0
	return up * ((wanted - yaw) * inertia * 1.6 * on_ground / 4.0)
