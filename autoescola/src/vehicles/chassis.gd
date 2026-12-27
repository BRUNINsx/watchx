class_name Chassis
extends RefCounted
## Rodas, molas e chão de um corpo (veículo ou reboque). Em cada passo: `sense`
## mede o chão e prepara os pneus, a transmissão responde com o torque e `push`
## fecha o giro das rodas e soma as forças no corpo.

const AIR := 1.2                  ## kg/m³
const WATER_FROM := 22.0          ## m/s: daqui para cima a água começa a levantar o pneu.
## grip = seco; wet = perda extra no molhado; drag = resistência ao rolar;
## loose = quanto sobra escorregando.
const GROUND := {
	&"asphalt": {"grip": 1.0, "wet": 1.0, "drag": 1.0, "loose": 0.78},
	&"paint": {"grip": 0.94, "wet": 0.8, "drag": 1.0, "loose": 0.72},
	&"sidewalk": {"grip": 0.95, "wet": 0.95, "drag": 1.2, "loose": 0.8},
	&"cobble": {"grip": 0.82, "wet": 0.88, "drag": 1.8, "loose": 0.8},
	&"bump": {"grip": 1.0, "wet": 1.0, "drag": 1.0, "loose": 0.78},
	&"dirt": {"grip": 0.66, "wet": 0.9, "drag": 3.2, "loose": 0.93},
	&"grass": {"grip": 0.5, "wet": 0.85, "drag": 5.5, "loose": 0.95},
}

var params: VehicleParams
var wheels: Array[RoadWheel] = []
var on_ground := 0
var driven_spin := 0.0            ## Giro médio das motrizes (rad/s).
var driven_next := 0.0            ## O mesmo no fim do passo, se o motor não fizesse nada.
var driven_give := 0.0            ## Quanto ele muda por N·m no eixo.
var force := Vector3.ZERO
var torque := Vector3.ZERO
var _ray := PhysicsRayQueryParameters3D.new()


func setup(p: VehicleParams, body: RID) -> void:
	params = p
	wheels = p.wheels
	_ray.collision_mask = Layers.WORLD
	_ray.exclude = [body]


func reset() -> void:
	for w in wheels:
		w.settle()
	on_ground = wheels.size()


func sense(space: PhysicsDirectSpaceState3D, xf: Transform3D, vel: Vector3, ang: Vector3, dt: float) -> void:
	var com := xf * params.com
	var wet := Climate.grip()
	var film := _water_film(vel.length())
	for w in wheels:
		_find_ground(space, xf, w)
	on_ground = 0
	driven_spin = 0.0
	driven_next = 0.0
	driven_give = 0.0
	for w in wheels:
		if w.grounded:
			on_ground += 1
			var v := vel + ang.cross(w.point - com)
			w.load = _spring(w, -v.dot(w.normal), dt)
			var mu := params.grip * w.grip * wet * lerpf(1.0, w.wet_factor, Climate.wet) * film
			w.touch(xf.basis, v, mu, params.roll, params.has_abs, dt)
		else:
			w.float_free(dt)
		if w.drive > 0.0:
			driven_spin += w.drive * w.spin
			var free := absf(w.num) > w.stop
			if free:
				driven_next += w.drive * (w.num - signf(w.num) * w.stop) / w.div
			if free or w.brake + w.park < 1.0:
				driven_give += w.drive * w.drive * dt / w.div


## Aquaplanagem leve: cresce com a velocidade e com a chuva que está caindo.
func _water_film(speed: float) -> float:
	if Climate.wet <= 0.0 or speed <= WATER_FROM:
		return 1.0
	return 1.0 - Climate.wet * (0.45 + 0.55 * Climate.rain) * minf((speed - WATER_FROM) / 36.0, 0.5)


func _find_ground(space: PhysicsDirectSpaceState3D, xf: Transform3D, w: RoadWheel) -> void:
	var up := xf.basis.y
	var hub := xf * w.anchor
	_ray.from = hub + up * params.bump
	_ray.to = hub - up * (w.radius + params.sag)
	var hit := space.intersect_ray(_ray)
	w.grounded = false
	if hit.is_empty() or up.dot(hit.normal) < 0.35:
		w.travel = -params.sag
		w.ground_id = 0
		return
	w.grounded = true
	w.point = hit.position
	w.normal = hit.normal
	w.travel = w.radius - up.dot(hub - w.point)
	if hit.collider_id != w.ground_id:
		w.ground_id = hit.collider_id
		var body: Object = hit.collider
		w.surface = StringName(body.get_meta(&"surface", &"asphalt"))
		var g: Dictionary = GROUND.get(w.surface, GROUND[&"asphalt"])
		# Pneu de uso misto recupera parte do que se perde fora do asfalto.
		w.grip = g.grip + (1.0 - g.grip) * params.offroad * 0.4 if g.drag > 2.0 else g.grip
		w.wet_factor = g.wet
		w.resist = g.drag
		w.loose = g.loose


## Carga na roda: mola (com a posição prevista para o fim do passo), amortecedor,
## barra estabilizadora e batente. `closing` = velocidade de compressão.
func _spring(w: RoadWheel, closing: float, dt: float) -> float:
	var f := w.rest_load + w.rate * (w.travel + closing * dt)
	f += w.damping * closing * (1.0 if closing < 0.0 else 0.75)
	if w.twin:
		f += w.bar * (w.travel - w.twin.travel)
	var deep := w.travel / params.bump - 0.65
	if deep > 0.0:
		f += w.rest_load * deep * 9.0
	return clampf(f, 0.0, w.rest_load * 5.5)


func push(xf: Transform3D, vel: Vector3, axle_torque: float, dt: float) -> void:
	var com := xf * params.com
	force = vel * (-0.5 * AIR * params.drag * vel.length())
	torque = Vector3.ZERO
	for w in wheels:
		var t := 0.0
		if w.drive > 0.0:
			t = axle_torque * w.drive
			if w.twin:
				# Diferencial com um pouco de atrito: a roda que dispara passa torque à outra.
				t += clampf((w.twin.spin - w.spin) * w.inertia * 6.0, -80.0, 80.0) * w.radius
			if w.grounded and w.slip > params.traction:
				t *= maxf(1.0 - (w.slip - params.traction) * 3.0, 0.15)
		w.turn(t, dt)
		if w.grounded:
			var f := w.ground_force(dt)
			force += f
			torque += (w.point - com).cross(f)


## Rodas dianteiras com geometria de Ackermann: a de dentro vira mais.
func steer_wheels(angle: float) -> void:
	for w in wheels:
		if w.steers == 0.0:
			continue
		if w.twin == null or absf(angle) < 0.005:
			w.steer = angle * w.steers
		else:
			w.steer = atan(1.0 / (1.0 / tan(angle * w.steers) - w.side * params.front_track * 0.5 / params.wheelbase))


## Controle de estabilidade: freia uma roda para puxar a frente de volta.
## `drift` = quanto a guinada passa (+) ou falta (-) da pedida; `turn` = lado.
func stabilize(drift: float, turn: float) -> void:
	for w in wheels:
		w.esc = 0.0
	if absf(drift) < 0.1:
		return
	var want_axle := 0 if drift > 0.0 else 1
	var want_side := -turn if drift > 0.0 else turn
	for w in wheels:
		if w.axle == want_axle and w.side == want_side:
			w.esc = minf((absf(drift) - 0.1) * 2.2, 0.8) * w.limit * w.radius
