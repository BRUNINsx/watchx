class_name NpcCare
extends RefCounted
## Primeiros socorros: chega em quem caiu, tira do perigo no colo se preciso,
## ajoelha e cuida até a pessoa levantar. E se cuida sozinho quando está em paz.

enum Stage { GO, CARRY, TREAT }

const MEND := 0.22             # dano por segundo que o cuidado tira
const SELF_MEND := 0.13
const KNEEL := "pose_socorro"
const PLACE_REACH := 14.0

var b: NpcBrain
var a: Actor
var who: Actor

var _stage := Stage.GO
var _time := 0.0
var _place := Vector3.ZERO
var _resting := false
var _treated := false          # chegou a cuidar: merece o obrigado


func _init(brain: NpcBrain) -> void:
	b = brain
	a = brain.a


func begin(patient: Actor) -> void:
	who = patient
	who.tended_by = a
	_stage = Stage.GO
	_time = 0.0
	_treated = false


## Solta tudo: quem estava no colo desce, quem estava deitado segue por conta.
func end() -> void:
	a.carry.put_down()
	if is_instance_valid(who) and who.tended_by == a:
		who.tended_by = null
	who = null
	a.body_mod.hand_target.clear()
	b.life.end_show()


func is_kneeling() -> bool:
	return who != null and _stage == Stage.TREAT


func step(delta: float) -> void:
	_time += delta
	if not is_instance_valid(who) or not who.is_inside_tree() or who.dead or b.walker.stuck > 3 or _time > 15.0:
		b.begin(NpcBrain.Do.IDLE)
		return
	b.life.look(who, 1.0)
	if who.mode != Actor.Mode.RAGDOLL:
		if who.mode != Actor.Mode.RECOVERING:
			_finish()
		else:
			b.walker.halt()
		return
	match _stage:
		Stage.GO:
			_go()
		Stage.CARRY:
			_carry()
		Stage.TREAT:
			_treat(delta)


func _go() -> void:
	var at := who.ragdoll.center()
	var far := a.global_position.distance_to(at) > 4.5
	if not b.walker.toward(at, NpcWalker.Pace.RUN if far else NpcWalker.Pace.JOG, 0.8):
		return
	if _should_move() and a.carry.lift(who):
		b.voice.say("carrega", 2)
		_stage = Stage.CARRY
		_time = 0.0
		return
	_kneel()


## Só se carrega quem não anda: apagado, quebrado, ou com perigo por perto.
func _should_move() -> bool:
	if who.is_player or who.ragdoll.is_frozen():
		return false
	var danger := b.senses.danger_near(who.ragdoll.center(), who)
	if danger == Vector3.INF and not who.ragdoll.is_out() and who.damage.fractures.is_empty():
		return false
	_place = _safe_place(danger)
	return true


func _safe_place(danger: Vector3) -> Vector3:
	var from := who.ragdoll.center()
	var d := b.home.distance_to(from)
	if d > 3.0 and d < PLACE_REACH and (danger == Vector3.INF or b.home.distance_to(danger) > 7.0):
		return b.home
	var way := from - danger if danger != Vector3.INF else -a.forward()
	way.y = 0.0
	way = way.normalized() if way.length() > 0.2 else a.forward()
	return from + way * (7.0 if danger != Vector3.INF else 4.0)


func _carry() -> void:
	if not a.carry.is_active():
		_stage = Stage.GO                    # escapou dos braços: tenta de novo
		return
	who.ragdoll.hold(0.5)
	if b.walker.toward(_place, NpcWalker.Pace.RUN, 0.8) or b.walker.stuck > 1 or _time > 9.0:
		b.walker.halt()
		a.carry.lower()
		_stage = Stage.TREAT
		_time = -1.1                         # abaixa e deixa o corpo assentar


func _kneel() -> void:
	b.walker.halt()
	_stage = Stage.TREAT
	_time = 0.0


func _treat(delta: float) -> void:
	var at := who.ragdoll.center()
	if _time < 0.0:
		return
	if a.global_position.distance_to(at) > 1.35:
		_stage = Stage.GO
		return
	b.walker.halt()
	if not b.life.is_showing():
		b.life.show(KNEEL, 99.0)
		if not b.life.is_showing():
			return                           # ainda freando
		var other := NpcBrain.of(who)
		b.voice.say("ajuda", 2, 1.0, other.persona.name if other else "")
	_treated = true
	var way := at - a.global_position
	a.rotation.y = rotate_toward(a.rotation.y, atan2(-way.x, -way.z), 4.0 * delta)
	# Mãos no peito, subindo e descendo.
	var chest: Vector3 = who.ragdoll.by_name["spine_03"].global_position + Vector3.UP * (0.1 + 0.03 * sin(_time * 7.0))
	a.body_mod.hand_target["l"] = chest - a.global_basis.x * 0.07
	a.body_mod.hand_target["r"] = chest + a.global_basis.x * 0.07
	var well := who.damage.mend(MEND * delta)
	who.ragdoll.wake_up(delta * 0.5)
	who.ragdoll.reflex.pain_worst = maxf(who.ragdoll.reflex.pain_worst - delta * 3.0, 0.0)
	if who.is_player:
		return                               # o jogador levanta quando quiser
	if (well and _time > 1.6 or _time > 5.0) and not who.ragdoll.is_out():
		who.ragdoll.hold(0.0)
		if who.ragdoll.can_recover():
			who.recover()
	else:
		who.ragdoll.hold(0.5)


func _finish() -> void:
	var other := NpcBrain.of(who)
	if _treated:
		b.voice.say("ajuda_fim", 2)
		b.regard_add(who, 0.2)
		if other and other.awake():
			other.regard_add(a, 0.5)
			other.life.thank(b.persona.name)
	b.begin(NpcBrain.Do.IDLE)


# --- Sozinho ------------------------------------------------------------------------

func needs_rest() -> bool:
	return a.damage.worst() > (0.02 if _resting else 0.12)


## Senta, cuida do machucado e levanta curado. true = ainda ocupado com isso.
func rest() -> bool:
	if not needs_rest():
		if _resting:
			_resting = false
			b.life.end_show()
			a.damage.mend(1.0)
			a.body_mod.sore.clear()
			a.express("feliz", 2.0)
			b.voice.say("curado", 1)
		return false
	if not _resting:
		_resting = true
		b.voice.say("cura", 1)
	if not b.life.is_showing():
		b.life.show("pose_sentado", 3.0)
	return true


## A cada passo: sentado, vai sarando.
func tick(delta: float) -> void:
	if _resting and a.emotes.current == "pose_sentado":
		if a.damage.mend(SELF_MEND * delta):
			b.life.end_show()


func stop_rest() -> void:
	_resting = false
