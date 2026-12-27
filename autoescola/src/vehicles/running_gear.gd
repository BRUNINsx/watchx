class_name RunningGear
extends RefCounted
## Suspensão por raio e pneus de um corpo (veículo ou reboque). Por passo:
## `begin` lê o chão e prepara os pneus, a transmissão calcula o torque e
## `finish` fecha o giro das rodas e soma as forças.

const G := 9.8
const PEAK_LONG := 0.10           ## Escorregamento longitudinal no pico.
const PEAK_LAT := 0.13            ## Tangente do ângulo de deriva no pico.
const LOW_SPEED := 4.0            ## Abaixo disto o pneu vira amortecedor (evita tremor).
const LOAD_SENS := 0.07           ## Pneu mais carregado agarra proporcionalmente menos.
const HOLD_SPEED := 0.45
const HOLD_STIFF := 32.0
const AQUA_START := 22.0          ## m/s: a água começa a levantar o pneu.
## nome -> [aderência, resistência ao rolar (×), aderência que sobra depois do pico]
const SURFACES := {
	&"asphalt": [1.0, 1.0, 0.78], &"paint": [0.93, 1.0, 0.76], &"sidewalk": [0.95, 1.1, 0.8],
	&"cobble": [0.84, 1.6, 0.82], &"bump": [1.0, 1.0, 0.78], &"dirt": [0.68, 3.0, 0.92],
	&"grass": [0.52, 5.0, 0.95],
}

var params: VehicleParams
var wheels: Array[AxleWheel] = []
var on_ground := 0
var driven_a := 0.0               ## Giro médio das motrizes no fim do passo, sem motor.
var driven_b := 0.0               ## Quanto esse giro muda por N·m no eixo.
var driven_spin := 0.0
var force := Vector3.ZERO
var torque := Vector3.ZERO
var _query := PhysicsRayQueryParameters3D.new()
var _wet_grip := 1.0


func setup(p: VehicleParams, body: RID) -> void:
	params = p
	wheels = p.wheels
	_query.collision_mask = Layers.WORLD
	_query.exclude = [body]


func reset() -> void:
	for w in wheels:
		w.reset_motion()
	on_ground = wheels.size()


func begin(space: PhysicsDirectSpaceState3D, xf: Transform3D, vel: Vector3, ang: Vector3, dt: float) -> void:
	var com := xf * params.com
	_wet_grip = Climate.grip()
	var speed := vel.length()
	if Climate.wet > 0.0 and speed > AQUA_START:
		# Aquaplanagem: a perda cresce com a velocidade e com a chuva.
		_wet_grip *= 1.0 - minf((speed - AQUA_START) * 0.028, 0.5) * Climate.wet * (0.45 + 0.55 * Climate.rain)
	_read_ground(space, xf, dt)
	_load_springs(xf, vel, ang, com)
	on_ground = 0
	driven_a = 0.0
	driven_b = 0.0
	driven_spin = 0.0
	for w in wheels:
		if w.grounded:
			on_ground += 1
			_prepare_tire(w, xf, vel + ang.cross(w.point - com), dt)
		else:
			w.slip = 0.0
			w.hold = Vector2.ZERO
			w.locked = false
			w.fmax = 0.0
			w.num = w.inertia * w.spin
			w.div = w.inertia
			w.stop = dt * (w.brake_torque + w.park_torque + 2.0)
		if w.drive > 0.0:
			driven_spin += w.spin * w.drive
			if absf(w.num) > w.stop:
				driven_a += w.drive * (w.num - signf(w.num) * w.stop) / w.div
				driven_b += w.drive * w.drive * dt / w.div
			elif w.brake_torque + w.park_torque < 1.0:
				driven_b += w.drive * w.drive * dt / w.div


func _read_ground(space: PhysicsDirectSpaceState3D, xf: Transform3D, dt: float) -> void:
	var up := xf.basis.y
	for w in wheels:
		var hub := xf * w.anchor
		_query.from = hub + up * params.travel
		_query.to = hub - up * (w.radius + params.droop)
		var hit := space.intersect_ray(_query)
		w.grounded = not hit.is_empty() and (hit.normal as Vector3).dot(up) > 0.3
		if not w.grounded:
			w.load = 0.0
			w.collider_id = 0
			w.compression = maxf(w.compression - 4.0 * dt, -params.droop)
			continue
		w.point = hit.position
		w.normal = hit.normal
		w.compression = w.radius - (hub - w.point).dot(up)
		if hit.collider_id != w.collider_id:
			_set_surface(w, hit.collider, hit.collider_id)


func _set_surface(w: AxleWheel, collider: Object, id: int) -> void:
	w.collider_id = id
	w.surface = StringName(collider.get_meta(&"surface", &"asphalt")) if collider else &"asphalt"
	var s: Array = SURFACES.get(w.surface, SURFACES[&"asphalt"])
	w.surface_grip = lerpf(s[0], 1.0, params.offroad * 0.45) if s[0] < 0.9 else s[0]
	w.surface_roll = s[1]
	w.surface_keep = s[2]


func _load_springs(xf: Transform3D, vel: Vector3, ang: Vector3, com: Vector3) -> void:
	var up := xf.basis.y
	for i in wheels.size():
		var w := wheels[i]
		if not w.grounded:
			continue
		var rate := -(vel + ang.cross(w.point - com)).dot(up)
		var f := w.static_load + w.spring * w.compression + w.damper * (0.85 if rate > 0.0 else 1.15) * rate
		if w.antiroll > 0.0:
			var other := wheels[i + 1] if w.side < 0.0 else wheels[i - 1]
			f += w.antiroll * (w.compression - other.compression)
		# Batente de borracha no fim do curso.
		var over := w.compression - params.travel * 0.7
		if over > 0.0:
			f += w.spring * 5.0 * over
		w.load = clampf(f, 0.0, w.static_load * 6.0)


func _prepare_tire(w: AxleWheel, xf: Transform3D, v: Vector3, dt: float) -> void:
	var fwd := -xf.basis.z
	if w.steer != 0.0:
		fwd = fwd.rotated(xf.basis.y, -w.steer)
	w.lateral = fwd.cross(w.normal).normalized()
	w.forward = w.normal.cross(w.lateral)
	w.vx = v.dot(w.forward)
	w.vy = v.dot(w.lateral)
	var mu := params.grip * w.surface_grip * _wet_grip * (1.0 - LOAD_SENS * (w.load / w.static_load - 1.0))
	w.fmax = maxf(mu, 0.05) * w.load
	var den := maxf(absf(w.vx), LOW_SPEED)
	var peak := PEAK_LONG * den
	var sx := (w.spin * w.radius - w.vx) / peak
	var sy := -w.vy / (PEAK_LAT * den)
	w.slip = sqrt(sx * sx + sy * sy)
	w.k = w.fmax * _over(w.slip, w.surface_keep)
	w.kx = w.k / peak
	var brk := w.brake_torque
	if params.has_abs and absf(w.vx) > 1.4:
		# ABS: segura a roda pouco antes do pico, deixando sobra para virar.
		var used := clampf(w.k * sy / maxf(w.fmax, 1.0), -0.9, 0.9)
		brk = minf(brk, w.fmax * w.radius * 0.97 * sqrt(1.0 - used * used))
	brk += w.park_torque
	# Passo implícito do giro: estável mesmo com o pneu muito rígido.
	w.num = w.inertia * w.spin + dt * w.kx * w.radius * w.vx
	w.div = w.inertia + dt * w.kx * w.radius * w.radius
	w.stop = dt * brk
	w.locked = brk > 1.0 and absf(w.num) <= w.stop and absf(w.vx) > 1.4


## Fecha o passo com o torque total no eixo motriz e soma forças e torques.
func finish(xf: Transform3D, vel: Vector3, axle_torque: float, dt: float) -> void:
	var com := xf * params.com
	force = -vel * (0.6 * params.drag * vel.length())
	torque = Vector3.ZERO
	for w in wheels:
		var total := w.num
		if w.drive > 0.0:
			var t := axle_torque * w.drive
			if w.grounded:
				var most := w.fmax * w.radius * params.tcs
				t = clampf(t, -most, most)
			total += dt * t
		w.spin = 0.0 if absf(total) <= w.stop else (total - signf(total) * w.stop) / w.div
		w.angle = wrapf(w.angle + w.spin * dt, -PI, PI)
		if not w.grounded:
			continue
		var f := _tire_force(w, absf(axle_torque * w.drive), dt)
		force += f
		torque += (w.point - com).cross(f)
	_differential(dt)


func _tire_force(w: AxleWheel, driving: float, dt: float) -> Vector3:
	var den := maxf(absf(w.vx), LOW_SPEED)
	var fx := w.kx * (w.spin * w.radius - w.vx)
	var fy := -w.k * w.vy / (PEAK_LAT * den)
	fx -= params.roll * w.surface_roll * w.load * clampf(w.vx * 2.0, -1.0, 1.0)
	# Parado: a borracha torce e segura (sem isso o carro escorre na ladeira).
	if absf(w.vx) < HOLD_SPEED and absf(w.vy) < HOLD_SPEED:
		w.hold.x = w.hold.x + w.vx * dt if w.spin == 0.0 and w.stop > 0.0 else 0.0
		w.hold.y += w.vy * dt - w.hold.y * minf(1.0, absf(w.vx) * dt * 4.0)
		w.hold = w.hold.limit_length(1.0 / HOLD_STIFF)
		fx -= w.hold.x * w.fmax * HOLD_STIFF
		fy -= w.hold.y * w.fmax * HOLD_STIFF
	else:
		w.hold = Vector2.ZERO
	var mag := sqrt(fx * fx + fy * fy)
	if mag > w.fmax:
		fx *= w.fmax / mag
		fy *= w.fmax / mag
	return w.normal * w.load + w.forward * fx + w.lateral * fy


## Curva do pneu dividida pelo escorregamento (rigidez secante, sempre positiva).
static func _over(rho: float, keep: float) -> float:
	if rho < 1.0:
		return 1.5 - 0.5 * rho * rho
	var past := rho - 1.0
	return (keep + (1.0 - keep) / (1.0 + past * past * 0.6)) / rho


## Diferencial com atrito: aproxima as rodas motrizes do mesmo eixo.
func _differential(dt: float) -> void:
	var t := 1.0 - exp(-4.0 * dt)
	for i in wheels.size() - 1:
		var l := wheels[i]
		if l.drive <= 0.0 or l.side >= 0.0:
			continue
		var r := wheels[i + 1]
		var mid := (l.spin + r.spin) * 0.5
		l.spin = lerpf(l.spin, mid, t)
		r.spin = lerpf(r.spin, mid, t)


## Gira as rodas do eixo dianteiro com a geometria de Ackermann.
func steer_wheels(angle: float) -> void:
	for w in wheels:
		if w.steers == 0.0:
			continue
		var a := angle * w.steers
		if absf(a) > 0.01 and w.side != 0.0:
			a = atan(params.wheelbase / (params.wheelbase / tan(a) - w.side * params.front_track * 0.5))
		w.steer = a
