class_name ToolPistol
extends SandboxTool
## Pistola: segura para atirar. Derruba, fura pneu, estoura barril e mata; os
## bonecos ouvem e correm. Desfazer devolve quem levou o tiro.

const EVERY := 0.24
const HOLD_AIM := 1.1
const PROP_ENERGY := 2600.0
const PROP_PUSH := 5.0

var _fx: PistolFx
var _down := false
var _wait := 0.0
var _aiming := 0.0


func _init() -> void:
	id = "pistol"
	title = "Pistola"
	icon = "pistol"
	hint = "Segure para atirar"


func primary_label() -> String:
	return "Atirar"


func enter() -> void:
	_fx = PistolFx.create(mode.game)
	mode.add_child(_fx)


func exit() -> void:
	super.exit()
	if _fx:
		_fx.queue_free()
		_fx = null


func cancel() -> void:
	_down = false
	_aiming = 0.0
	_lower()


func primary_pressed() -> void:
	_down = true
	if _wait <= 0.0:
		_fire()


func primary_released() -> void:
	_down = false


func tick(delta: float) -> void:
	_wait -= delta
	_aiming -= delta
	if _down and _wait <= 0.0:
		_fire()
	if _aiming > 0.0:
		_raise()
	elif _aiming > -1.0:
		_aiming = -1.0
		_lower()


func _shooter() -> Actor:
	var who := mode.game.control_target as Actor
	return who if who and who.mode == Actor.Mode.CONTROLLED else null


## Braço esticado na direção da mira, corpo virado para lá.
func _raise() -> void:
	var a := _shooter()
	if a == null or _fx == null:
		return
	var from := _shoulder(a)
	var way := (mode.aim.position - from).normalized()
	a.locomotion.aiming = true
	a.locomotion.aim_yaw = atan2(-way.x, -way.z)
	a.body_mod.hand_target["r"] = from + way * 0.62 + a.global_basis.x * 0.1
	a.body_mod.hand_target["l"] = from + way * 0.58 + a.global_basis.x * 0.02 + Vector3.DOWN * 0.05
	_fx.aim(way)


func _shoulder(a: Actor) -> Vector3:
	return a.global_position + Vector3.UP * (a.capsule_height() * 0.8)


## Boca do cano com o braço já esticado: o primeiro tiro sai antes de ele subir.
func _muzzle(a: Actor) -> Vector3:
	var from := _shoulder(a)
	return from + (mode.aim.position - from).normalized() * 0.86 + a.global_basis.x * 0.1 + Vector3.UP * 0.06


func _lower() -> void:
	var a := mode.game.control_target as Actor
	if a:
		a.locomotion.aiming = false
		a.body_mod.hand_target.clear()


func _fire() -> void:
	# Voando, a bala sai da câmera, mas a culpa continua sendo do jogador.
	var flying := mode.is_flying()
	var me := mode.game.player if flying else _shooter()
	if me == null:
		_down = false
		say("Só dá para atirar em pé")
		return
	_wait = EVERY
	_aiming = HOLD_AIM
	_raise()
	var aim := mode.aim
	_fx.fire(aim.position, aim.origin + Vector3.DOWN * 0.3 if flying else _muzzle(me))
	Sfx.play_3d("tiro", aim.origin, 1.0)
	Events.camera_shake.emit(0.08)
	Controls.vibrate(18)
	var e := aim.entity
	if e:
		mode.undo.begin("Tiro", mode.world.uids_of([e]))
	Events.gunshot.emit(me, aim.origin, aim.position)
	if aim.hit:
		_strike(e, me)
	if e:
		mode.undo.commit()
		mode.touch()


func _strike(e: Node3D, me: Actor) -> void:
	var at := mode.aim.position
	var way := mode.aim.direction
	if e is Actor:
		if not SandboxItem.is_frozen(e):
			(e as Actor).fight.take_shot(_region(e as Actor, at), way, at, me)
		return
	Fx.burst(&"sparks", at, mode.aim.normal, 0.3)
	Sfx.play_3d("lataria_leve" if e is Vehicle else "concreto_batida", at, 0.6)
	if e is Vehicle:
		(e as Vehicle).damage.on_bullet(at, way)
	elif e is Prop:
		if not SandboxItem.is_held_still(e):
			SandboxItem.add_velocity(e, way * minf(PROP_PUSH * 12.0 / maxf((e as Prop).mass, 12.0), PROP_PUSH))
		(e as Prop).take_hit(PROP_ENERGY, at, way)


func _region(a: Actor, at: Vector3) -> StringName:
	var bone := mode.aim.collider as RagdollBone
	return bone.region if bone else a.body_mod.nearest_region(at)
