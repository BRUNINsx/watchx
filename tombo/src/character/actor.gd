class_name Actor
extends CharacterBody3D
## Personagem completo: controlado, animado, em parkour, desequilibrado ou
## ragdoll. Esta classe só guarda o estado e passa a vez ao módulo certo.

signal mode_changed(mode: Mode)

enum Mode { CONTROLLED, EMOTE, PARKOUR, STAGGER, RAGDOLL, RECOVERING, SEATED }

const MODEL_SCENE := "res://assets/characters/voluntario.tscn"
const RADIUS := 0.3
const HEIGHT := 1.8

var is_player := false
var mode: Mode = Mode.CONTROLLED
var vehicle: Vehicle
var vehicle_seat := 0
var look: Dictionary = {}

var intent := ActorIntent.new()
var model: Node3D
var skeleton: Skeleton3D
var animator: ActorAnimator
var body_mod: BodyModifier
var locomotion: Locomotion
var parkour: Parkour
var ragdoll: Ragdoll
var damage: BodyDamage
var hands: ActorHands
var carry: PersonCarry
var fight: FightMoves
## Quem está me levando no colo, e quem está cuidando de mim.
var carried_by: Actor
var tended_by: Actor
## Morto: fica caído até alguém mandar levantar (ferramenta ou desfazer).
var dead := false
var interaction: ActorInteraction
var emotes: EmotePlayer
var recovery: Recovery
var hit_sensor: HitSensor

var capsule: CollisionShape3D
var _capsule_shape: CapsuleShape3D


static func create() -> Actor:
	return Actor.new()


func _init() -> void:
	collision_layer = Layers.CHARACTER
	collision_mask = Layers.MASK_CHARACTER
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	platform_floor_layers = Layers.SOLID
	add_to_group("actors")
	_capsule_shape = CapsuleShape3D.new()
	_capsule_shape.radius = RADIUS
	_capsule_shape.height = HEIGHT
	capsule = CollisionShape3D.new()
	capsule.shape = _capsule_shape
	capsule.position.y = HEIGHT * 0.5
	add_child(capsule)


func _ready() -> void:
	model = (load(MODEL_SCENE) as PackedScene).instantiate()
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	animator = _module(ActorAnimator.new(), "Animator")
	animator.setup(skeleton)
	body_mod = BodyModifier.new()
	body_mod.name = "BodyModifier"
	body_mod.actor = self
	skeleton.add_child(body_mod)
	damage = BodyDamage.new(self)
	ragdoll = _module(Ragdoll.new(), "Ragdoll")
	ragdoll.setup(self)
	locomotion = Locomotion.new(self)
	parkour = Parkour.new(self)
	hands = ActorHands.new(self)
	carry = PersonCarry.new(self)
	fight = FightMoves.new(self)
	interaction = ActorInteraction.new(self)
	emotes = EmotePlayer.new(self)
	recovery = Recovery.new(self)
	hit_sensor = HitSensor.new(self)
	if not look.is_empty():
		apply_look(look)


func _module(node: Node, n: String) -> Node:
	node.name = n
	add_child(node)
	return node


func _physics_process(delta: float) -> void:
	if is_controlled():
		intent.read_player(Game.gameplay.camera.yaw)
	intent.tick(delta)
	animator.tick(delta)
	match mode:
		Mode.CONTROLLED, Mode.EMOTE, Mode.STAGGER:
			if intent.ragdoll_pressed:
				go_ragdoll()
			elif not hit_sensor.check(delta):
				locomotion.step(delta)
				hands.step(delta)
				interaction.step(delta)
		Mode.PARKOUR:
			if intent.ragdoll_pressed:
				go_ragdoll()
			elif not hit_sensor.check(delta):
				parkour.step(delta)
		Mode.RAGDOLL:
			ragdoll.step(delta)
		Mode.RECOVERING:
			recovery.step(delta)
		Mode.SEATED:
			interaction.step_seated(delta)
	carry.step(delta)
	fight.step(delta)
	intent.clear_presses()


func is_controlled() -> bool:
	return is_player and Game.is_playing() and (Game.gameplay.control_target == self
		or (vehicle != null and Game.gameplay.control_target == vehicle))


func set_mode(new_mode: Mode) -> void:
	if mode == new_mode:
		return
	mode = new_mode
	mode_changed.emit(mode)


func set_capsule_height(h: float) -> void:
	if is_equal_approx(_capsule_shape.height, h):
		return
	_capsule_shape.height = h
	capsule.position.y = h * 0.5


func capsule_height() -> float:
	return _capsule_shape.height


# --- API pública --------------------------------------------------------------

func teleport(xf: Transform3D) -> void:
	if mode == Mode.RAGDOLL or mode == Mode.RECOVERING:
		ragdoll.deactivate()
	body_mod.sore.clear()
	if mode == Mode.SEATED:
		interaction.leave_seat()
	velocity = Vector3.ZERO
	global_position = xf.origin
	rotation = Vector3(0.0, Basis(xf.basis.get_rotation_quaternion()).get_euler().y, 0.0)
	capsule.disabled = false
	set_capsule_height(HEIGHT)
	hands.release()
	carry.put_down()
	locomotion.reset()
	parkour.reset()
	animator.set_state("stand", 0.0)
	set_mode(Mode.CONTROLLED)
	reset_physics_interpolation()


func apply_look(new_look: Dictionary) -> void:
	look = new_look
	if model and model.has_method("apply_look"):
		model.call("apply_look", new_look)


## Rosto. Com `seconds` > 0 a expressão passa sozinha.
func express(id: String, seconds := 0.0) -> void:
	if model and model.has_method("set_expression"):
		model.call("set_expression", id, seconds)


func forward() -> Vector3:
	return -global_basis.z


## Ponto que a câmera segue: peito do personagem ou quadril do ragdoll.
func focus_point() -> Vector3:
	if mode == Mode.RAGDOLL:
		return ragdoll.center_interpolated() + Vector3.UP * 0.35
	var xf := get_global_transform_interpolated()
	return xf.origin + Vector3.UP * (capsule_height() * 0.5 + 0.55)


func focus_velocity() -> Vector3:
	if mode == Mode.RAGDOLL:
		return ragdoll.average_velocity()
	if vehicle:
		return vehicle.linear_velocity
	return velocity


## Solta o corpo na física. `velocity_add` soma à velocidade atual; `at` é o
## ponto do golpe (gira o corpo); `min_time` antes de poder levantar.
func go_ragdoll(velocity_add := Vector3.ZERO, at := Vector3.INF, min_time := 0.8) -> void:
	if mode == Mode.RAGDOLL:
		ragdoll.hold(min_time)
		ragdoll.push(velocity_add, at)
		return
	if mode == Mode.SEATED:
		exit_vehicle(velocity_add)
		if mode == Mode.RAGDOLL:
			ragdoll.hold(min_time)
			return
	var stumble := min_time <= 1.0 and _can_stumble(velocity_add)
	hands.release()
	parkour.reset()
	emotes.cancel()
	var v := velocity
	velocity = Vector3.ZERO
	capsule.set_deferred("disabled", true)
	set_mode(Mode.RAGDOLL)
	ragdoll.activate(v, velocity_add, at, min_time, stumble)
	express("susto", 1.2)
	if is_player:
		Controls.vibrate(40)


## Em pé, consciente e com um empurrão que dá para aguentar: luta para não cair.
func _can_stumble(dv: Vector3) -> bool:
	if not (mode in [Mode.CONTROLLED, Mode.EMOTE, Mode.STAGGER]) or not is_on_floor() or intent.ragdoll_pressed:
		return false
	var flat := Vector2(velocity.x + dv.x, velocity.z + dv.z).length()
	return locomotion.stance == Locomotion.Stance.STAND and dv.length() > 0.5 and dv.y < 1.7 and flat < 5.8


## Empurrão externo (explosão, ventilador, martelo): só derruba se for forte.
func shove(velocity_add: Vector3, at := Vector3.INF) -> void:
	if mode == Mode.RAGDOLL or velocity_add.length() > 1.8:
		go_ragdoll(velocity_add, at)
	elif mode != Mode.SEATED and mode != Mode.RECOVERING:
		velocity += velocity_add
		body_mod.kick(velocity_add, at)


## Lançamento sem queda (trampolim): troca a velocidade na direção de `v`.
func launch(v: Vector3) -> void:
	if mode in [Mode.RAGDOLL, Mode.RECOVERING, Mode.SEATED]:
		return
	parkour.reset()
	emotes.cancel()
	set_mode(Mode.CONTROLLED)
	velocity = velocity.slide(v.normalized()) + v
	locomotion.leave_ground()


func recover() -> void:
	if dead:
		revive()
	if mode == Mode.RAGDOLL:
		recovery.start()


## Desenho animado: cai mole de vez, sem sangue.
func die(by: Actor) -> void:
	if dead:
		return
	dead = true
	if mode != Mode.RAGDOLL:
		go_ragdoll()
	Events.provoked.emit(self, by, &"kill")


func revive() -> void:
	dead = false
	damage.heal()
	fight.health = 1.0
	ragdoll.wake_up(9.0)


func play_emote(id: String) -> void:
	emotes.play(id)


func stop_emote() -> void:
	emotes.stop()


func enter_vehicle(v: Vehicle, seat := 0) -> void:
	interaction.enter_vehicle(v, seat)


## `launch` != ZERO arremessa o ocupante como ragdoll com essa velocidade.
func exit_vehicle(launch := Vector3.ZERO) -> void:
	interaction.exit_vehicle(launch)


## Senta num lugar fixo. `xf`: frente -Z, origem na altura do assento.
func sit_at(xf: Transform3D, chair: Node3D = null) -> void:
	interaction.sit_at(xf, chair)


func serialize() -> Dictionary:
	var out := {
		"pos": [global_position.x, global_position.y, global_position.z],
		"yaw": rotation.y,
		"look": look.duplicate(true),
		"emote": emotes.current,
		"damage": damage.serialize(),
		"dead": dead,
		"health": fight.health,
	}
	if mode == Mode.RAGDOLL:
		out["ragdoll"] = ragdoll.serialize()
	return out


func apply_state(state: Dictionary) -> void:
	var p: Array = state.get("pos", [0, 0, 0])
	teleport(Transform3D(Basis(Vector3.UP, float(state.get("yaw", 0.0))), Vector3(p[0], p[1], p[2])))
	apply_look(state.get("look", {}))
	damage.apply_state(state.get("damage", {}))
	dead = bool(state.get("dead", false))
	fight.health = float(state.get("health", 1.0))
	if state.has("ragdoll"):
		go_ragdoll()
		ragdoll.apply_state(state.ragdoll)
	elif String(state.get("emote", "")) != "":
		play_emote(state.emote)
