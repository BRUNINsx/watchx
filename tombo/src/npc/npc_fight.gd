class_name NpcFight
extends RefCounted
## Tirar satisfação: chega perto, encara e resolve. Com o jogador começa num
## empurrão e só vira soco se ele insistir; entre bonecos, vai até alguém cair
## ou desistir.

const LONGEST := 16.0

var b: NpcBrain
var a: Actor
var _wait := 0.0
var _back := 0.0
var _swings := 0
var _side := 1.0


func _init(brain: NpcBrain) -> void:
	b = brain
	a = brain.a


func begin() -> void:
	a.fight.foe = b.culprit
	_wait = randf_range(0.1, 0.5)
	_back = 0.0
	_swings = 0
	_side = 1.0 if randf() < 0.5 else -1.0


func end() -> void:
	a.locomotion.aiming = false
	a.fight.foe = null


func step(delta: float, since: float) -> void:
	var foe := b.culprit
	if not is_instance_valid(foe) or not foe.is_inside_tree() or since > LONGEST or b.senses.distance_to(foe) > 16.0 or b.walker.stuck > 3:
		_stop("desiste", 0.4)
		return
	if foe.dead:
		_stop("", 0.0)
		return
	b.life.look(foe, 1.0)
	if foe.mode in [Actor.Mode.RAGDOLL, Actor.Mode.RECOVERING]:
		if foe.mode == Actor.Mode.RAGDOLL and foe.ragdoll.reflex.is_balancing():
			b.walker.halt()          # cambaleou: espera para ver se cai
			return
		var won := foe.mode == Actor.Mode.RAGDOLL and foe.ragdoll.is_out() and _swings > 0
		a.express("riso", 2.5)
		_stop("venceu" if won else "bem_feito", 0.15)
		if won:
			b.life.show("gesto_vitoria", 2.5)
		return
	if foe.vehicle:
		if b.walker.toward(foe.vehicle.global_position, NpcWalker.Pace.JOG, 3.4):
			_stop("sai_do_carro", 0.5)
			b.life.show("gesto_provocacao", 2.0)
		return
	var way := foe.global_position - a.global_position
	way.y = 0.0
	var d := way.length()
	var near := d < 3.2
	a.locomotion.aiming = near
	a.locomotion.aim_yaw = atan2(-way.x, -way.z)
	_wait -= delta
	_back -= delta
	if near and _back > 0.0:
		# Entre um golpe e outro, recua e roda em volta.
		b.walker.go((-way.normalized() * 0.5 + way.normalized().cross(Vector3.UP) * _side).normalized(), NpcWalker.Pace.WALK)
		return
	if not b.walker.toward(foe.global_position, NpcWalker.Pace.RUN if d > 5.0 else NpcWalker.Pace.JOG, 1.0):
		return
	if _wait > 0.0 or a.fight.is_swinging() or a.forward().dot(way.normalized()) < 0.88:
		return
	if foe.is_player and b.offences < 3:
		b.voice.say("revide", 3)
		a.intent.grab_pressed = true
		_stop("", 0.25)
		return
	_swing(foe)


func _swing(foe: Actor) -> void:
	_swings += 1
	var clip: StringName = [&"Punch_Jab", &"Punch_Cross", &"Punch_Jab", &"Melee_Hook"][_swings % 4]
	a.fight.punch(foe, clip)
	b.voice.say("soco", 1, 0.3)
	_wait = randf_range(0.65, 1.25)
	if randf() < 0.4:
		_back = randf_range(0.5, 1.1)
		_side = -_side
	if foe.is_player and _swings >= 3:
		_stop("desiste", 0.3)


func _stop(topic: String, keep: float) -> void:
	end()
	if not topic.is_empty():
		b.voice.say(topic, 2)
	b.cool_down(keep)


## Levou um soco: encara, ou pede arrego se o fôlego está acabando.
func on_punched(by: Actor) -> void:
	b.culprit = by
	b.feel(0.1, 0.35, 0.0)
	b.regard_add(by, -0.2)
	if a.mode == Actor.Mode.RAGDOLL:
		if a.ragdoll.is_out():
			b.body.grievance = "perdeu"
			b.anger = 0.0
			b.fear = maxf(b.fear, 0.3)
		return
	if a.fight.grit < 0.35 and b.persona.courage < 0.6 or b.persona.courage < 0.25:
		b.fear = 0.9
		b.anger = 0.0
		b.flee_from(by, "arrego")
	else:
		b.voice.say("apanhou", 1, 0.5)
		b.start_fight(by)
