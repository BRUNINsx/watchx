class_name LivingFx
extends Node3D
## Detalhes de quem se mexe: poeira e pegada a cada passo, freada, pé molhado,
## bafo no frio, sulco e poeira do pneu em chão fofo, escapamento e respingo.
## Só o jogador e o carro dele: o resto da rua não gasta nada.

const RUN_LOUD := 0.55           ## passo mais forte que isto é corrida
const WET_STEPS := 9
const BREATH_EVERY := 2.8
const COLD_MAPS := ["serra_gelada"]
const FOOT_GAP := 0.10           ## m do pé até a linha do meio
const RUT_SPEED := 1.2

var pool: BurstPool
var skids: SkidMarks

var _left := false
var _wet := 0
var _fast := 0.0                 # velocidade recente do jogador
var _brake_wait := 0.0
var _breath := BREATH_EVERY
var _splash_wait := 0.0
var _exhaust: GPUParticles3D
var _exhaust_car: Vehicle
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ray.collision_mask = Layers.WORLD
	Sfx.stepped.connect(_on_step)


func reset() -> void:
	_wet = 0
	_fast = 0.0
	_breath = BREATH_EVERY


## Chão da roda `wheel_id` (id do carro * 4 + índice, como o Vehicle manda).
func ground_of_wheel(wheel_id: int) -> Dictionary:
	var car := instance_from_id(wheel_id >> 2) as Vehicle if wheel_id > 1000 else null
	return SurfaceFx.of(String(car.dynamics.wheels[wheel_id & 3].surface)) if car and car.dynamics else {}


func _physics_process(delta: float) -> void:
	if not Game.is_playing():
		return
	var gp := Game.gameplay
	_brake_wait -= delta
	_splash_wait -= delta
	if is_instance_valid(gp.player) and gp.player.mode != Actor.Mode.SEATED:
		_foot(gp.player, delta)
	var car: Vehicle = gp.vehicle if is_instance_valid(gp.vehicle) and gp.vehicle.spec else null
	_pipe(car)
	if car and car.linear_velocity.length_squared() > RUT_SPEED * RUT_SPEED:
		_tires(car)


# --- A pé -----------------------------------------------------------------------

func _on_step(surface: String, pos: Vector3, loud: float) -> void:
	if not Game.is_playing() or not is_instance_valid(Game.gameplay.player):
		return
	var who := Game.gameplay.player
	if who.global_position.distance_squared_to(pos) > 0.05:
		return
	var ahead := who.velocity
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length_squared() > 0.2 else who.forward()
	_left = not _left
	var side := ahead.cross(Vector3.UP) * (-FOOT_GAP if _left else FOOT_GAP)
	var g := SurfaceFx.of(surface)
	if g.has("splash"):
		_wet = WET_STEPS
		pool.fire(&"splash", pos + side, (Vector3.UP * 2.0 - ahead * 0.5).normalized(), loud * 0.8)
		pool.fire(&"mist", pos + side + Vector3.UP * 0.2, Vector3.UP, loud * 0.6)
		return
	var mark := float(g["print"]) * (1.0 if loud > 0.3 else 0.8)
	var tone := int(g.tone)
	if mark <= 0.0 and _wet > 0:
		# Saiu da água: pegada escura que vai secando.
		mark = 0.34 * _wet / WET_STEPS
		tone = 0
	_wet = maxi(_wet - 1, 0)
	if mark > 0.0:
		_ray.from = pos + side + Vector3.UP * 0.3
		_ray.to = pos + side + Vector3.DOWN * 0.3
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		if hit:
			skids.footprint(hit.position, ahead, hit.normal, 1 if _left else 2, tone, mark)
	if loud < RUN_LOUD:
		return
	var back := (Vector3.UP - ahead * 1.1).normalized()
	_kick(g, pos + side + Vector3.UP * 0.06, back, loud * 0.75)


## Tufo da cor do chão e, onde tem, torrão, grama ou neve voando.
func _kick(g: Dictionary, pos: Vector3, dir: Vector3, k: float) -> void:
	if float(g.dust) * k > 0.1:
		pool.fire(&"step", pos, dir, k, 1.0, _faded(g.tint, float(g.dust)))
	if float(g.bits) > 0.0 and Quality.preset != "low":
		pool.fire(&"step_bits", pos, dir, k * float(g.bits), 1.0, g.bit)


func _foot(who: Actor, delta: float) -> void:
	var flat := Vector2(who.velocity.x, who.velocity.z).length()
	var ground := who.mode == Actor.Mode.CONTROLLED and who.is_on_floor()
	# Freada: vinha rápido, soltou o comando e a sola escorrega.
	if ground and _fast > 5.5 and flat < _fast * 0.72 and flat > 1.0 and _brake_wait <= 0.0:
		_brake_wait = 0.7
		var dir := Vector3(who.velocity.x, 0, who.velocity.z).normalized()
		var g := SurfaceFx.of(who.locomotion.surface)
		_kick(g, who.global_position + dir * 0.25 + Vector3.UP * 0.08, (dir + Vector3.UP * 0.7).normalized(), 1.0)
	_fast = flat if flat > _fast else lerpf(_fast, flat, 1.0 - exp(-delta * 5.0))
	if not ground:
		_fast = minf(_fast, flat)
	if String(Game.session.get("map", "")) in COLD_MAPS and who.skeleton:
		_breath -= delta * (1.0 + flat * 0.16)
		if _breath <= 0.0:
			_breath = BREATH_EVERY
			pool.fire(&"breath", who.focus_point() + Vector3.UP * 0.62 + who.forward() * 0.2, (who.forward() + Vector3.UP * 0.15).normalized(), 0.7)


# --- Carro ----------------------------------------------------------------------

func _tires(car: Vehicle) -> void:
	var speed := car.linear_velocity.length()
	for w in car.dynamics.wheels:
		if not w.grounded or not w.attached:
			continue
		var g := SurfaceFx.of(String(w.surface))
		if g.has("splash"):
			if _splash_wait <= 0.0 and speed > 3.0:
				_splash_wait = 0.09
				pool.fire(&"splash", w.point + Vector3.UP * 0.1, (Vector3.UP + car.global_basis.x * w.side * 0.9).normalized(), clampf(speed / 14.0, 0.3, 1.0), 1.9)
			continue
		if int(g.tone) == 0 or w.slide_speed > VehicleVisual.SKID_SPEED:
			continue            # asfalto não guarda marca; deslizando, o Vehicle já risca
		var dust := clampf((speed - 4.0) / 16.0, 0.0, 1.0) * float(g.dust) * (1.0 if w.axle == 1 else 0.0)
		skids.mark(car.get_instance_id() * 4 + w.index, w.point, w.normal, car.spec.wheel_width * 1.1, float(g["print"]), g, dust)


## Fumacinha do escapamento: segue o acelerador, some com motor morto.
func _pipe(car: Vehicle) -> void:
	if car != _exhaust_car:
		if is_instance_valid(_exhaust):
			_exhaust.queue_free()
		_exhaust = null
		_exhaust_car = car
		if car:
			var s := car.spec.size
			_exhaust = Fx.attach(&"exhaust", car, Vector3(s.x * 0.3, 0.28, s.z * 0.5))
			_exhaust.rotation.x = PI * 0.5
	if not is_instance_valid(_exhaust):
		return
	var on: bool = car.driver != null and not car.dynamics.train.dead
	_exhaust.emitting = on
	if on:
		_exhaust.amount_ratio = clampf(0.3 + car.throttle * 0.7, 0.0, 1.0) * (1.0 if car.linear_velocity.length() < 16.0 else 0.3)


static func _faded(c: Color, k: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * k)
