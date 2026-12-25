class_name Parkour
extends RefCounted
## Decide e executa o parkour. O jogador escolhe direção, hora e botão; o corpo
## se adapta às medidas do obstáculo: trajetória, duração e mãos saem do sensor.

enum Move { NONE, VAULT, MANTLE, HANG, WALLRUN, LADDER }

const VAULT_MAX := 1.3
const MANTLE_MAX := 1.5
const GRAB_MIN := 1.3
const GRAB_MAX := 2.35         # alcance das mãos acima dos pés
const RUNUP_MAX := 3.4
const HANG_DROP := 1.98        # pés abaixo da borda, pendurado

var a: Actor
var sensor: ParkourSensor
var move: Move = Move.NONE
var hang: LedgeHang
var wallrun: WallRun
var ladder: LadderClimb
var climb: ClimbPath

var _cooldown := 0.0
var _last_time := 0.0


func _init(actor: Actor) -> void:
	a = actor
	sensor = ParkourSensor.new(actor)
	hang = LedgeHang.new(self)
	wallrun = WallRun.new(self)
	ladder = LadderClimb.new(self)
	climb = ClimbPath.new(self)


func reset() -> void:
	if move != Move.NONE:
		finish(Vector3.ZERO, false)
	_cooldown = 0.0


## Lado da parede na corrida (-1/+1), para a câmera inclinar. 0 fora dela.
func wall_side() -> float:
	return wallrun.side if move == Move.WALLRUN else 0.0


# --- Decisão ----------------------------------------------------------------------

## Chamado a cada passo da locomoção. Devolve true se um movimento começou.
func try_start() -> bool:
	_cooldown -= a.get_physics_process_delta_time()
	if _cooldown > 0.0 or a.mode != Actor.Mode.CONTROLLED or a.hands.is_busy():
		return false
	if a.locomotion.stance == Locomotion.Stance.PRONE:
		return false
	return _from_ground() if a.is_on_floor() else _from_air()


func _from_ground() -> bool:
	var push := a.intent.move
	var speed := a.locomotion.speed()
	var jump := a.intent.wants_jump()
	# Sem apertar nada só passa por cima de coisa baixa, correndo, se a opção estiver ligada.
	var auto: bool = speed > 3.6 and (a.intent.parkour_held or Settings.get_value("controls/auto_vault")
		if a.is_player else true)
	if push.length() < 0.3 or not (jump or auto) or a.locomotion.stance == Locomotion.Stance.SLIDE:
		return false
	var dir := push.normalized()
	var o := sensor.scan(dir, 0.3 + speed * (0.17 if jump else 0.13), Locomotion.STEP_HEIGHT, RUNUP_MAX)
	if o == null:
		return false
	if o.height <= VAULT_MAX and o.can_pass and speed > 2.4 and o.drop < 3.5:
		return _begin(Move.VAULT, o)
	if o.height <= MANTLE_MAX and o.can_crouch and (jump or a.intent.parkour_held or speed > 3.6):
		return _begin(Move.MANTLE, o)
	if not jump and not a.intent.parkour_held:
		return false
	if o.height <= GRAB_MAX + 0.25:
		return _begin(Move.HANG, o)
	# Alto: dois passos na parede e as mãos procuram a borda no ar.
	if speed > 2.0:
		a.intent.consume_jump()
		a.velocity = -o.normal() * 0.6 + Vector3.UP * sqrt(2.0 * Locomotion.GRAVITY_DOWN * maxf(o.height - GRAB_MAX + 0.55, 0.7))
		a.locomotion.leave_ground()
		a.animator.play_action(&"Ladder_Loop", 0.08, 2.6)
		Sfx.play_3d("escalar", a.global_position)
		_cooldown = 0.12
	return false


func _from_air() -> bool:
	var push := a.intent.move
	var jump := a.intent.wants_jump()
	if a.locomotion.air_time < 0.08 or a.locomotion.flip.active():
		return false
	var dir := push.normalized() if push.length() > 0.3 else a.forward()
	var toward := push.length() > 0.3 or a.intent.parkour_held or a.intent.jump_held
	if toward and a.velocity.y < 3.6 and a.velocity.y > -14.0:
		var o := sensor.scan(dir, 0.42, 0.08, GRAB_MAX, ParkourSensor.AIR_HEIGHTS)
		if o and o.height >= GRAB_MIN:
			return _begin(Move.HANG, o)
		if o and o.can_crouch and o.height < GRAB_MIN and a.velocity.y < 2.0:
			return _begin(Move.MANTLE, o)
	if jump and _wall_jump(dir):
		return false
	if (a.intent.parkour_held or a.intent.jump_held) and wallrun.can_start():
		move = Move.WALLRUN
		a.set_mode(Actor.Mode.PARKOUR)
		wallrun.begin()
		return true
	return false


func _begin(kind: Move, o: Obstacle) -> bool:
	a.intent.consume_jump()
	move = kind
	a.locomotion.air_time = 0.0
	a.set_mode(Actor.Mode.PARKOUR)
	a.body_mod.reset()
	match kind:
		Move.VAULT:
			climb.begin_vault(o)
			Events.stunt.emit(a, &"vault", o.height)
		Move.MANTLE:
			climb.begin_mantle(o, 0.0, a.locomotion.speed())
			Events.stunt.emit(a, &"climb", o.height)
		Move.HANG:
			hang.begin(o)
			Events.stunt.emit(a, &"hang", o.height)
	return true


## Agarrar a escada de mão (chamado pela interação).
func start_ladder(area: Node3D) -> void:
	move = Move.LADDER
	a.set_mode(Actor.Mode.PARKOUR)
	a.body_mod.reset()
	ladder.begin(area)


func _wall_jump(dir: Vector3) -> bool:
	for d: Vector3 in [dir, -dir, dir.cross(Vector3.UP), -dir.cross(Vector3.UP)]:
		var hit := sensor.wall(d, 0.35, [0.7, 1.2])
		if not hit.is_empty():
			a.intent.consume_jump()
			var n := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
			kick_off(n * 4.6 + Vector3.UP * 5.9 + a.intent.move * 1.2)
			return true
	return false


## Salto a partir de uma parede.
func kick_off(v: Vector3) -> void:
	a.velocity = v
	a.rotation.y = atan2(-v.x, -v.z)
	a.locomotion.leave_ground()
	_cooldown = 0.18
	Fx.burst(&"dust", a.global_position + Vector3.UP * 0.5, Vector3.UP, 0.25)
	Sfx.play_3d("pulo", a.global_position)
	Events.stunt.emit(a, &"walljump", v.length())


# --- Execução -----------------------------------------------------------------------

func step(delta: float) -> void:
	match move:
		Move.VAULT, Move.MANTLE:
			climb.step(delta)
		Move.HANG:
			hang.step(delta)
		Move.WALLRUN:
			wallrun.step(delta)
		Move.LADDER:
			ladder.step(delta)
		_:
			finish(Vector3.ZERO)


## Da borda para cima dela.
func pull_up(o: Obstacle) -> void:
	move = Move.MANTLE
	climb.begin_mantle(o, HANG_DROP)
	Events.stunt.emit(a, &"climb", o.height)


func finish(v: Vector3, to_control := true) -> void:
	move = Move.NONE
	_cooldown = 0.14
	a.velocity = v
	a.body_mod.hand_target.clear()
	a.body_mod.roll_target = 0.0
	a.capsule.disabled = false
	if to_control:
		a.set_capsule_height(Actor.HEIGHT)
		if not a.locomotion.has_headroom(0.0) or not sensor.fits(a.global_position, Actor.HEIGHT):
			a.locomotion.force_crouch()
		a.set_mode(Actor.Mode.CONTROLLED)


## Põe o corpo num ponto por velocidade, para a interpolação e as plataformas verem.
func glide_to(p: Vector3) -> void:
	a.global_position = p
