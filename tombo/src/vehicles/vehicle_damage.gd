class_name VehicleDamage
extends RefCounted
## Transforma golpes em avarias: saúde por zona, motor, rodas, faróis. O dano
## muda o jeito de dirigir porque escreve direto nas rodas e no motor.

const ZONES: Array[StringName] = [&"front", &"rear", &"left", &"right", &"roof", &"under"]
const WHEEL_NAMES: Array[StringName] = [&"wheel_fl", &"wheel_fr", &"wheel_rl", &"wheel_rr"]
const MIN_SEVERITY := 1.2
const SMOKE_AT := 0.4
const LANDING_SPEED := 4.0           ## Queda (m/s) a partir da qual o pouso é notícia.

var vehicle: Vehicle
var dents: VehicleDents
var parts: VehicleParts
var glass: VehicleGlass

var zones := {}                      ## zona -> 0..1 de dano
var engine := 0.0
var wheels := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var lamps := PackedByteArray([0, 0, 0, 0])   ## 1 = quebrado: DE, DD, TE, TD.

var _toe_sign := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
var _smoke: GPUParticles3D
var _spark_wait := 0.0
var _air_time := 0.0
var _fall := 0.0
var _fall_velocity := Vector3.ZERO
var _engine_pos := Vector3.ZERO


func _init(v: Vehicle) -> void:
	vehicle = v
	dents = VehicleDents.new(v)
	parts = VehicleParts.new(v)
	glass = VehicleGlass.new(v)
	_engine_pos = VehicleSpec.vec(v.def.get("physics", {}).get("engine", [0, 0.7, -1.3]))
	for z in ZONES:
		zones[z] = 0.0


func process(delta: float) -> void:
	var crash := vehicle.crash
	if not crash.pending.is_empty():
		var hits := crash.pending.duplicate()
		crash.pending.clear()
		for hit: VehicleCrash.Hit in hits:
			_apply(hit)
		dents.refresh_hull()
		reapply()
	_spark_wait -= delta
	if crash.scrape_speed > 0.0 and _spark_wait <= 0.0:
		_spark_wait = 0.07
		Fx.burst(&"sparks", crash.scrape_point, Vector3.UP, clampf(crash.scrape_speed / 25.0, 0.2, 1.0))
	parts.process(delta)
	_check_landing(delta)


func _apply(hit: VehicleCrash.Hit) -> void:
	if hit.fresh:
		_report(hit)
	if hit.severity < MIN_SEVERITY:
		return
	var toughness := sqrt(vehicle.spec.armor)
	var depth := clampf((hit.severity - MIN_SEVERITY) * 0.011 / toughness, 0.0, 0.07)
	if hit.travel > 0.0:
		depth = hit.travel + 0.006
	depth = minf(depth, maxf(dents.room(hit.local, hit.local_dir), 0.0))
	if depth > 0.004:
		dents.add(hit.local, hit.local_dir, depth, clampf(hit.extent + 0.3 + hit.full * 0.012, 0.38, 1.6))
	if not hit.fresh:
		return
	var zone := zone_of(hit.local, hit.local_dir)
	var amount := 0.6 * pow(hit.full / 16.7, 1.5) / vehicle.spec.armor
	if zone == &"under":
		amount *= 0.3
	zones[zone] = minf(zones[zone] + amount * 1.6, 1.0)
	_hurt_engine(hit, amount)
	_hurt_wheels(hit)
	_hurt_lamps(hit)
	parts.on_hit(hit)
	glass.on_hit(hit)
	_set_health(vehicle.explosion.spare(vehicle.health, amount, hit.full))
	vehicle.seats.check_ejection(hit.local_dir * hit.full, hit.before)
	vehicle.explosion.on_hit(hit.full, hit.speed)


func engine_position() -> Vector3:
	return _engine_pos


## Onda de choque de uma explosão vizinha: `dv` já aplicado, `strength` 0..1.
func on_blast(dv: Vector3, strength: float) -> void:
	if strength < 0.08:
		return
	var local := vehicle.global_basis.inverse() * dv
	_set_health(vehicle.health - 1.5 * strength / sqrt(vehicle.spec.armor))
	for pane: StringName in glass.states:
		if randf() < strength * 1.3:
			glass.shatter(pane, dv)
	for id: StringName in parts.states:
		if randf() < strength * 0.45:
			parts.detach(id, dv * 0.3)
	reapply()
	vehicle.seats.check_ejection(local, vehicle.linear_velocity)
	if vehicle.health <= 0.0:
		# Cadeia: o vizinho explode pouco depois, muitas vezes ainda no ar.
		vehicle.ignite(randf_range(0.35, 1.3))


func _report(hit: VehicleCrash.Hit) -> void:
	var info := Impact.make(Impact.Kind.VEHICLE, hit.position, hit.speed, hit.impulse, vehicle, hit.other)
	info.normal = hit.normal
	info.material = &"metal"
	info.tag = zone_of(hit.local, hit.local_dir)
	# Batida leve num cone não treme a tela como um muro.
	info.intensity = clampf(maxf(hit.full / 20.0, hit.speed / 60.0), 0.0, 1.0)
	Events.impact.emit(info)
	if hit.other is Prop:
		(hit.other as Prop).take_hit(hit.energy, hit.position, -hit.normal)


func zone_of(local: Vector3, dir: Vector3) -> StringName:
	if dir.y > 0.7:
		return &"under"
	if dir.y < -0.6:
		return &"roof"
	if absf(dir.z) >= absf(dir.x):
		return &"front" if dir.z > 0.0 else &"rear"
	return &"left" if local.x < 0.0 else &"right"


func _hurt_engine(hit: VehicleCrash.Hit, amount: float) -> void:
	var near := 1.0 - smoothstep(0.5, 1.6, hit.local.distance_to(_engine_pos))
	engine = minf(engine + amount * near * 0.95, 1.0)


func _hurt_wheels(hit: VehicleCrash.Hit) -> void:
	for w in vehicle.dynamics.wheels:
		if not w.attached:
			continue
		var d := Vector2(hit.local.x - w.anchor.x, hit.local.z - w.anchor.z).length() - w.radius
		var near := 1.0 - smoothstep(0.1, 1.1, d)
		var dmg := near * maxf(hit.full - 4.0, 0.0) / 17.0 / vehicle.spec.armor
		# Lados nunca sofrem igual: é a diferença que puxa a direção.
		dmg *= randf_range(0.65, 1.25)
		if dmg > 0.02:
			_toe_sign[w.index] = signf(hit.local_dir.x) if absf(hit.local_dir.x) > 0.4 else (-1.0 if randf() < 0.5 else 1.0)
			hurt_wheel(w.index, dmg, hit.before)


func hurt_wheel(i: int, amount: float, throw := Vector3.ZERO) -> void:
	wheels[i] = minf(wheels[i] + amount, 1.0)
	if wheels[i] >= 1.0 and vehicle.dynamics.wheels[i].attached:
		vehicle.dynamics.wheels[i].attached = false
		parts.drop_wheel(i, throw)


## Bala: fura o pneu em que pegar, estoura o vidro ou judia do motor.
func on_bullet(at: Vector3, way: Vector3) -> void:
	var local := vehicle.to_local(at)
	for w in vehicle.dynamics.wheels:
		if w.attached and Vector2(local.y - w.anchor.y, local.z - w.anchor.z).length() < w.radius + 0.12 and absf(local.x - w.anchor.x) < 0.35:
			hurt_wheel(w.index, 0.3, vehicle.linear_velocity)
			reapply()
			return
	if glass.on_bullet(local):
		return
	if local.distance_to(_engine_pos) < 1.1:
		_set_health(vehicle.health - 0.08)
		reapply()
	vehicle.apply_impulse(way * 180.0, at - vehicle.global_position)


func _hurt_lamps(hit: VehicleCrash.Hit) -> void:
	if hit.full < 3.5:
		return
	var s := vehicle.spec.size
	for i in 4:
		var at := Vector3((-0.36 if i % 2 == 0 else 0.36) * s.x, hit.local.y, -0.48 * s.z if i < 2 else 0.48 * s.z)
		if lamps[i] == 0 and at.distance_to(hit.local) < 0.35 + hit.extent + hit.full * 0.02:
			lamps[i] = 1
			Fx.burst(&"glass", vehicle.to_global(at), hit.normal, 0.4)


## Queda forte: a suspensão vai ao batente e paga a conta.
func _check_landing(delta: float) -> void:
	if vehicle.dynamics.on_ground == 0:
		_air_time += delta
		_fall = maxf(-vehicle.linear_velocity.y, 0.0)
		_fall_velocity = vehicle.linear_velocity
	elif _air_time > 0.0:
		if _air_time > 0.25 and _fall > LANDING_SPEED:
			var info := Impact.make(Impact.Kind.LANDING, vehicle.global_position, _fall, _fall * vehicle.mass, vehicle)
			info.material = &"metal"
			var closing := -_fall_velocity.dot(_ground_normal())
			vehicle.explosion.on_hit(closing, closing)
			info.intensity = clampf(_fall / 18.0, 0.0, 1.0)
			Events.impact.emit(info)
		_air_time = 0.0
	for w in vehicle.dynamics.wheels:
		if w.grounded and w.load > vehicle.spec.static_load[w.axle] * 6.5:
			hurt_wheel(w.index, 0.05 / vehicle.spec.armor)
			reapply()


func _ground_normal() -> Vector3:
	for w in vehicle.dynamics.wheels:
		if w.grounded:
			return w.normal
	return Vector3.UP


func _set_health(value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	if is_equal_approx(value, vehicle.health):
		return
	vehicle.health = value
	vehicle.health_changed.emit(value)
	Events.vehicle_damaged.emit(vehicle, value)


## Escreve o estado das avarias nas rodas, no motor e na malha.
func reapply() -> void:
	for w in vehicle.dynamics.wheels:
		var d := wheels[w.index]
		w.toe = d * 0.11 * _toe_sign[w.index]
		w.camber = d * 0.22 * w.side
		w.grip_mul = 1.0 - 0.4 * d
		w.spring_mul = 1.0 - 0.3 * d
		w.damper_mul = 1.0 - 0.75 * d
	var train := vehicle.dynamics.train
	train.power_mul = 1.0 - 0.65 * engine
	train.dead = engine >= 0.98 or vehicle.health <= 0.0
	var smoking := engine >= SMOKE_AT or train.dead
	if smoking and _smoke == null:
		_smoke = Fx.attach(&"smoke", vehicle, _engine_pos)
	if _smoke:
		_smoke.emitting = smoking and not vehicle.exploded
		_smoke.amount_ratio = clampf(engine, 0.2, 1.0)
	vehicle.visual.update_damage()


func repair() -> void:
	vehicle.explosion.reset()
	dents.clear()
	parts.restore()
	glass.restore()
	engine = 0.0
	wheels.fill(0.0)
	lamps.fill(0)
	for z in ZONES:
		zones[z] = 0.0
	for w in vehicle.dynamics.wheels:
		w.heal()
	_set_health(1.0)
	reapply()
	vehicle.trail.set_dirt(0.0)


func to_json() -> Dictionary:
	var z := {}
	for key: StringName in zones:
		z[String(key)] = zones[key]
	return {"health": vehicle.health, "engine": engine, "zones": z, "wheels": Array(wheels), "toe": Array(_toe_sign),
		"lamps": Array(lamps), "dents": dents.to_json(), "parts": parts.to_json(), "glass": glass.to_json(),
		"fire": vehicle.explosion.to_json()}


func from_json(d: Dictionary) -> void:
	repair()
	engine = d.get("engine", 0.0)
	for key: String in d.get("zones", {}):
		zones[StringName(key)] = float(d.zones[key])
	for i in 4:
		wheels[i] = (d.get("wheels", []) as Array)[i] if (d.get("wheels", []) as Array).size() > i else 0.0
		_toe_sign[i] = (d.get("toe", []) as Array)[i] if (d.get("toe", []) as Array).size() > i else 1.0
		lamps[i] = int((d.get("lamps", []) as Array)[i]) if (d.get("lamps", []) as Array).size() > i else 0
		vehicle.dynamics.wheels[i].attached = wheels[i] < 1.0
	dents.from_json(d.get("dents", []))
	parts.from_json(d.get("parts", {}))
	glass.from_json(d.get("glass", {}))
	_set_health(d.get("health", 1.0))
	reapply()
	vehicle.explosion.from_json(d.get("fire", {}))
