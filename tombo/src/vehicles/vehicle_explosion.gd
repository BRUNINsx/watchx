class_name VehicleExplosion
extends RefCounted
## Fogo e explosão do carro. Três caminhos: pancada extrema ou pouso de voo longo
## explode na hora; saúde zerada pega fogo e dá uns segundos para pular fora; e a
## explosão de um vizinho acende o próximo, com teto de quantas por segundo.

const FUSE := 3.0
const VIOLENT := 34.0                ## m/s perdidos de uma vez (~120 km/h num muro).
const CRASH_LANDING := 14.0          ## Pouso assim, vindo de voo longo, explode.
const EMPTY_LANDING := 9.5           ## Carro vazio atirado longe precisa de menos.
const NORMAL_CRASH := 25.0           ## Até aqui (90 km/h) um carro são não morre de uma vez.
const ENERGY := 400000.0
const BURN_TIME := 8.0
const SMOKE_TIME := 15.0
const GAP := 0.28                    ## Tempo mínimo entre duas explosões de carro.

static var _next_free := 0           ## Passo de física em que cabe a próxima.

var vehicle: Vehicle
var exploded := false
var fuse := -1.0                     ## Segundos até explodir; < 0 = apagado.
var burn := 0.0                      ## Segundos desde a explosão.

var _slot := -1                      ## Passo reservado na fila.
var _air := 0.0
var _top := 0.0
var _takeoff := Vector3.ZERO
var _since_air := 9.0
var _flight := Vector3.ZERO          ## Último voo: [tempo, queda, distância].
var _fires: Array[Node3D] = []       ## Emissores e laço de som, criados por nós.
var _smoke: GPUParticles3D
var _shown_heat := -1.0


func _init(v: Vehicle) -> void:
	vehicle = v


static func enabled() -> bool:
	return Settings.get_value("game/car_explosions") != false


func is_burning() -> bool:
	return fuse >= 0.0 or (exploded and burn < BURN_TIME)


# --- Quando ---------------------------------------------------------------------

func process(delta: float) -> void:
	_track_flight(delta)
	if exploded:
		_cool_down(delta)
	elif fuse >= 0.0:
		fuse -= delta
		_set_heat(0.5 + 0.5 * sin(TAU * fuse * lerpf(7.0, 2.0, clampf(fuse / FUSE, 0.0, 1.0))))
		if fuse < 0.0:
			fuse = 0.0
			explode()


func _track_flight(delta: float) -> void:
	var pos := vehicle.global_position
	if vehicle.dynamics.on_ground == 0 and vehicle.get_contact_count() == 0 and not vehicle.sleeping:
		if _air == 0.0:
			_takeoff = pos
			_top = pos.y
		_air += delta
		_since_air = 0.0
		_top = maxf(_top, pos.y)
		_flight = Vector3(_air, _top - pos.y, Vector2(pos.x - _takeoff.x, pos.z - _takeoff.z).length())
	else:
		_air = 0.0
		_since_air += delta


## `speed`: variação de velocidade do carro; `closing`: velocidade do encontro.
func on_hit(speed: float, closing: float) -> void:
	if exploded:
		return
	if speed >= VIOLENT or _is_crash_landing(speed, closing):
		explode()
	elif vehicle.health <= 0.0:
		ignite()


func _is_crash_landing(speed: float, closing: float) -> bool:
	if _since_air > 0.12:
		return false
	if vehicle.occupied():
		return speed >= CRASH_LANDING and _flight.x > 0.9 and (_flight.y > 9.0 or _flight.z > 45.0)
	return closing >= EMPTY_LANDING and _flight.x > 0.5


## Saúde que sobra depois de uma batida: carro inteiro não acaba numa só batida comum.
func spare(health: float, amount: float, speed: float) -> float:
	var left := health - amount
	return maxf(left, 0.05) if health > 0.5 and speed < NORMAL_CRASH and _since_air > 0.12 else left


# --- O quê ----------------------------------------------------------------------

func ignite(time := FUSE) -> void:
	if exploded or not enabled() or not vehicle.is_inside_tree():
		return
	if fuse >= 0.0:
		fuse = minf(fuse, time)
		return
	fuse = time
	_add_fire(vehicle.damage.engine_position(), 1.0)
	if vehicle.occupied() and vehicle.is_player_inside():
		Events.toast.emit("Pegou fogo! Pula fora!")


func explode() -> void:
	if exploded or not enabled() or not vehicle.is_inside_tree():
		return
	# Fila: cada carro reserva a vez uma vez só e espera em chamas.
	var now := Engine.get_physics_frames()
	if _slot < 0:
		if _next_free > now + 600:
			_next_free = now
		_slot = maxi(now, _next_free)
		_next_free = _slot + int(GAP * Engine.physics_ticks_per_second)
	if now < _slot:
		if fuse < 0.0:
			ignite(0.0)
		fuse = float(_slot - now) / Engine.physics_ticks_per_second
		return
	_slot = -1
	exploded = true
	fuse = -1.0
	burn = 0.0
	_blow()


func _blow() -> void:
	var v := vehicle
	var light := pow(1000.0 / v.mass, 0.4)
	var center := v.global_transform * v.spec.com
	var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	# Sobe girando, conservando parte do embalo.
	v.sleeping = false
	v.linear_velocity = Explosion.capped(v.linear_velocity * 0.6 + Vector3.UP * randf_range(7.5, 9.5) * light + side * 1.5 * light)
	v.angular_velocity = (v.angular_velocity + v.global_basis * Vector3(randf_range(2.5, 4.5) * (1.0 if randf() < 0.5 else -1.0), randf_range(-1.5, 1.5), randf_range(-2.5, 2.5)) * light).limit_length(9.0)
	v.seats.throw_out.call_deferred(center)
	_wreck()
	Explosion.blast(v, center, ENERGY, v, &"car")
	_dress()
	v.health = 0.0
	v.health_changed.emit(0.0)
	Events.vehicle_damaged.emit(v, 0.0)
	v.exploded_now.emit()


## Vidros, portas, capô e quase todas as rodas vão embora.
func _wreck() -> void:
	var v := vehicle
	var dmg := v.damage
	var before := v.linear_velocity
	for pane: StringName in dmg.glass.states:
		dmg.glass.shatter(pane, Vector3.UP * 6.0)
	for id: StringName in dmg.parts.states:
		var info: Dictionary = v.visual.parts[id]
		var out: Vector3 = v.global_basis * ((info.center - v.spec.com) as Vector3).normalized()
		dmg.parts.detach(id, out * randf_range(5.0, 11.0) + Vector3.UP * randf_range(3.0, 9.0), before)
	var kept := randi() % 6            # às vezes sobra uma roda no lugar
	for i in 4:
		if i != kept and v.dynamics.wheels[i].attached:
			dmg.wheels[i] = 1.0
			v.dynamics.wheels[i].attached = false
			dmg.parts.drop_wheel(i, before + v.global_basis.x * v.dynamics.wheels[i].side * 9.0 + Vector3.UP * randf_range(4.0, 9.0))
	dmg.lamps.fill(1)
	dmg.engine = 1.0
	for k in 4:
		var s := v.spec.size
		var at := Vector3(randf_range(-0.4, 0.4) * s.x, s.y * randf_range(0.5, 0.95), randf_range(-0.42, 0.42) * s.z)
		dmg.dents.add(at, Vector3(randf_range(-0.6, 0.6), -1.0, randf_range(-0.4, 0.4)).normalized(), randf_range(0.05, 0.13), randf_range(0.5, 0.9))
	dmg.dents.refresh_hull(true)
	dmg.reapply()


## Carcaça preta, fogo e fumaça conforme o tempo já queimado.
func _dress() -> void:
	vehicle.visual.set_burn(1.0)
	_clear_fire()
	if burn < BURN_TIME:
		_add_fire(vehicle.damage.engine_position(), 1.0)
		_add_fire(Vector3(0, vehicle.spec.com.y + 0.1, vehicle.spec.size.z * 0.12), 1.0, &"fire")
	if burn < SMOKE_TIME and vehicle.is_inside_tree():
		_smoke = Fx.attach(&"smoke", vehicle, Vector3(0, vehicle.spec.size.y * 0.7, 0))
	vehicle.seats.refresh()


func _cool_down(delta: float) -> void:
	if burn >= SMOKE_TIME:
		return
	burn += delta
	_set_heat(clampf(1.0 - burn / BURN_TIME, 0.0, 1.0))
	if burn >= BURN_TIME:
		_stop_fire()
	if _smoke and burn >= SMOKE_TIME:
		_smoke.emitting = false


func _set_heat(value: float) -> void:
	if absf(value - _shown_heat) > 0.04:
		_shown_heat = value
		vehicle.visual.set_heat(value)


func _add_fire(at: Vector3, strength: float, kind := &"car_fire") -> void:
	if not vehicle.is_inside_tree():
		return
	var p := Fx.attach(kind if FxLibrary.STREAMS.has(kind) else &"fire", vehicle, at)
	if p:
		p.amount_ratio = strength
		_fires.append(p)
	if _fires.size() <= 1 and Sfx.library.has("fogo_loop"):
		var sound := Sfx.loop_3d("fogo_loop", vehicle)
		if sound:
			_fires.append(sound)


func _stop_fire() -> void:
	for n in _fires:
		if n is GPUParticles3D:
			(n as GPUParticles3D).emitting = false
		elif n is AudioStreamPlayer3D:
			(n as AudioStreamPlayer3D).stop()


func _clear_fire() -> void:
	for n in _fires:
		n.queue_free()
	_fires.clear()
	if _smoke:
		_smoke.queue_free()
		_smoke = null


# --- Desfazer e salvar ------------------------------------------------------------

func reset() -> void:
	exploded = false
	fuse = -1.0
	burn = 0.0
	_slot = -1
	_air = 0.0
	_since_air = 9.0
	_clear_fire()
	_set_heat(0.0)
	vehicle.visual.set_burn(0.0)


func to_json() -> Dictionary:
	return {"exploded": exploded, "burn": burn, "fuse": fuse}


func from_json(d: Dictionary) -> void:
	burn = float(d.get("burn", 0.0))
	exploded = bool(d.get("exploded", false))
	if exploded:
		_dress()
		_set_heat(clampf(1.0 - burn / BURN_TIME, 0.0, 1.0))
	elif float(d.get("fuse", -1.0)) >= 0.0:
		ignite(float(d.fuse))
