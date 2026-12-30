class_name NpcBrain
extends Node
## Cabeça de um boneco: sente (medo, raiva, confiança em quem mexe com ele),
## lembra e decide. Só preenche a intenção do Actor, como o jogador faz; o corpo
## continua obedecendo à física. Dorme enquanto o jogador comanda este Actor.

enum Orders { STAY, WANDER, FOLLOW, FIGHT, OFF }
enum Do { IDLE, DODGE, FLEE, FIGHT, HELP, RETURN }

const ORDER_NAMES := ["Fica aqui", "Passeia", "Me segue", "Arruma briga", "Sem reação"]
const NODE_NAME := "Brain"
const THINK := 0.2
const FEAR_FADE := 0.13        # por segundo
const ANGER_FADE := 0.035
const TRUST_FADE := 0.004
const BLAST_REACH := 28.0
const SHOT_REACH := 38.0

var a: Actor
var persona: NpcPersona
var voice: NpcVoice
var walker: NpcWalker
var senses: NpcSenses
var life: NpcLife
var body: NpcBodyTalk
var brawl: NpcFight
var care: NpcCare

var orders := Orders.STAY
var doing := Do.IDLE
## 0..1. Medo passa logo, raiva demora, confiança (-1..1) quase não muda sozinha.
var fear := 0.0
var anger := 0.0
var trust := 0.0
## Quem causou o último aborrecimento, e quantas vezes já aprontou.
var culprit: Actor
var offences := 0
## Viu alguém morrer (ou levou tiro) por culpa do jogador: não chega mais perto.
var terrified := false
var home := Vector3.INF

var _since := 0.0
var _think := 0.0
var _danger := Vector3.ZERO    # de onde fugir ou para onde pular
var _bonds := {}               # id de outro boneco -> -1..1
var _dived := false
var _last_spot := Vector3.INF
var _was_loose := false
var _displaced := false
var _grudge_wait := 0.0


static func of(actor: Node) -> NpcBrain:
	return actor.get_node_or_null(NODE_NAME) as NpcBrain if is_instance_valid(actor) else null


static func attach(actor: Actor, id := 0) -> NpcBrain:
	var b := of(actor)
	if b == null:
		b = NpcBrain.new()
		b.name = NODE_NAME
		b.a = actor
		b._become(id if id > 0 else randi_range(1, 1 << 30))
		actor.add_child(b)
	elif id > 0 and b.persona.id != id:
		b._become(id)
	return b


func _become(id: int) -> void:
	persona = NpcPersona.from_id(id)
	voice = NpcVoice.new(a, persona)


func _ready() -> void:
	walker = NpcWalker.new(a)
	senses = NpcSenses.new(a)
	life = NpcLife.new(self)
	body = NpcBodyTalk.new(self)
	brawl = NpcFight.new(self)
	care = NpcCare.new(self)
	_think = randf() * THINK       # cada um pensa num quadro diferente
	a.mode_changed.connect(_on_mode)
	Events.impact.connect(_on_impact)
	Events.provoked.connect(_on_provoked)
	Events.gunshot.connect(_on_gunshot)
	Events.horn.connect(_on_horn)
	Events.stunt.connect(_on_stunt)


func awake() -> bool:
	return not a.is_player and orders != Orders.OFF and is_inside_tree() and can_process()


func set_orders(o: Orders) -> void:
	orders = o
	home = a.global_position
	begin(Do.IDLE)
	life.stop_talking()


func save() -> Dictionary:
	return {"id": persona.id, "orders": int(orders), "trust": trust, "offences": offences, "terrified": terrified}


func restore(raw: Dictionary) -> void:
	set_orders(clampi(int(raw.get("orders", 0)), 0, Orders.size() - 1) as Orders)
	trust = clampf(float(raw.get("trust", 0.0)), -1.0, 1.0)
	offences = int(raw.get("offences", 0))
	terrified = bool(raw.get("terrified", false))
	fear = 0.0
	anger = 0.0
	culprit = null


# --- Passo -------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not awake() or a.dead:
		walker.halt()
		return
	care.tick(delta)
	voice.tick(delta)
	# Caído não esquece o susto: ele volta quando a pessoa consegue levantar.
	if a.mode != Actor.Mode.RAGDOLL:
		fear = maxf(fear - FEAR_FADE * delta, 0.0)
	anger = maxf(anger - ANGER_FADE * delta, 0.0)
	trust = move_toward(trust, 0.0, TRUST_FADE * delta)
	_grudge_wait -= delta
	_since += delta
	_notice_moved()
	life.tick(delta)
	_think -= delta
	if _think <= 0.0:
		_think += THINK
		_decide()
	if can_act():
		_act()
	else:
		walker.halt()
	walker.step(delta)


func can_act() -> bool:
	return a.mode in [Actor.Mode.CONTROLLED, Actor.Mode.EMOTE, Actor.Mode.PARKOUR] and not holds_pose()


## O jogador mandou ficar nesta pose: só o rosto e a voz reagem.
func holds_pose() -> bool:
	return a.mode == Actor.Mode.EMOTE and not life.is_showing() and Catalog.get_def("emotes", a.emotes.current).get("kind", "") == "pose"


func begin(what: Do) -> void:
	if doing == Do.FIGHT and what != Do.FIGHT:
		brawl.end()
	elif doing == Do.HELP:
		care.end()
	doing = what
	_since = 0.0
	_dived = false
	walker.halt()
	if what != Do.IDLE:
		life.interrupt()


func is_calm() -> bool:
	return fear < 0.2 and anger < 0.45


func is_free_to_talk() -> bool:
	return awake() and a.mode == Actor.Mode.CONTROLLED and doing == Do.IDLE and is_calm() and life.can_talk()


## Sentimentos passam pela personalidade: o mesmo susto não pesa igual em todos.
func feel(scare: float, annoy: float, like := 0.0) -> void:
	fear = clampf(fear + scare * (1.35 - 0.85 * persona.courage), 0.0, 1.0)
	anger = clampf(anger + annoy * (0.6 + 0.8 * persona.temper), 0.0, 1.0)
	trust = clampf(trust + like, -1.0, 1.0)


## Carregado para outro lugar (ferramenta, desfazer): a casa passa a ser ali.
func _notice_moved() -> void:
	var now := a.global_position
	var loose := a.mode == Actor.Mode.RAGDOLL or a.vehicle != null
	if home == Vector3.INF or (_last_spot != Vector3.INF and now.distance_to(_last_spot) > 1.5 and not loose and not _was_loose):
		home = now
	_last_spot = now
	_was_loose = loose


# --- Decidir -------------------------------------------------------------------------

func _decide() -> void:
	match a.mode:
		Actor.Mode.RAGDOLL:
			body.down()
			return
		Actor.Mode.SEATED:
			body.riding()
			return
		Actor.Mode.CONTROLLED, Actor.Mode.EMOTE:
			pass
		_:
			return
	if holds_pose():
		life.watch()
		return
	if doing == Do.DODGE and _since < 0.9:
		return
	var car := senses.car_coming()
	if not car.is_empty():
		_dodge(car)
		return
	if doing == Do.DODGE:
		begin(Do.IDLE)
	if doing == Do.FLEE and ((fear < 0.22 and _since > 1.5) or walker.stuck > 4):
		begin(Do.IDLE)
	elif doing != Do.FLEE and fear > 0.5:
		voice.say("medo", 2)
		a.express("susto", 2.5)
		begin(Do.FLEE)
	elif not (doing in [Do.FLEE, Do.FIGHT]) and _wants_revenge():
		voice.say("bravo", 2)
		a.express("bravo", 5.0)
		start_fight(culprit)
	if doing == Do.IDLE or doing == Do.RETURN:
		if life.social():
			return
		if doing == Do.IDLE and fear < 0.1 and orders != Orders.FOLLOW and care.rest():
			return
		_obey()


func _obey() -> void:
	match orders:
		Orders.STAY:
			var off := Vector2(a.global_position.x - home.x, a.global_position.z - home.z).length()
			if doing == Do.IDLE and off > 1.6 and fear < 0.12 and _since > 2.5 and walker.stuck < 4:
				begin(Do.RETURN)
		Orders.WANDER:
			life.stroll()
		Orders.FOLLOW:
			life.follow()
		Orders.FIGHT:
			_pick_a_fight()


func _pick_a_fight() -> void:
	var foe := senses.rival(18.0) if _grudge_wait <= 0.0 and _since > 1.0 else null
	if foe:
		anger = maxf(anger, 0.8)
		voice.say("bravo", 2)
		a.express("bravo", 5.0)
		start_fight(foe)
	else:
		life.stroll()


func _wants_revenge() -> bool:
	return anger > 0.55 and anger > fear and persona.courage > 0.25 and _grudge_wait <= 0.0 \
		and is_instance_valid(culprit) and culprit.is_inside_tree() and senses.distance_to(culprit) < 14.0


func _dodge(car: Dictionary) -> void:
	_danger = car.way
	begin(Do.DODGE)
	walker.go(_danger, NpcWalker.Pace.SPRINT)
	voice.say("carro_vindo", 3)
	a.express("susto", 1.5)
	feel(0.12, 0.2, -0.05 if NpcSenses.culprit(car.car) == senses.player() else 0.0)
	if NpcSenses.culprit(car.car):
		culprit = NpcSenses.culprit(car.car)


func help(who: Actor) -> void:
	begin(Do.HELP)
	care.begin(who)


# --- Fazer --------------------------------------------------------------------------

func _act() -> void:
	match doing:
		Do.DODGE:
			walker.go(_danger, NpcWalker.Pace.SPRINT)
			if not _dived and _since > 0.3 and a.locomotion.speed() > 3.2 and a.mode == Actor.Mode.CONTROLLED:
				_dived = true
				a.intent.crouch_pressed = true      # correndo, agachar vira rolamento
		Do.FLEE:
			if fear > 0.0 and is_instance_valid(culprit) and culprit.is_inside_tree() and _danger == Vector3.INF:
				walker.away(NpcSenses.spot_of(culprit), _panic_pace())
			elif _danger != Vector3.INF:
				walker.away(_danger, _panic_pace())
			else:
				begin(Do.IDLE)
		Do.FIGHT:
			brawl.step(get_physics_process_delta_time(), _since)
		Do.HELP:
			care.step(get_physics_process_delta_time())
		Do.RETURN:
			if walker.toward(home, NpcWalker.Pace.JOG if a.global_position.distance_to(home) > 7.0 else NpcWalker.Pace.WALK, 0.5) or walker.stuck > 3:
				home = a.global_position
				begin(Do.IDLE)


func _panic_pace() -> NpcWalker.Pace:
	return NpcWalker.Pace.SPRINT if fear > 0.55 else NpcWalker.Pace.RUN


## Acabou a briga: a raiva cai para esta fração e não volta logo.
func cool_down(keep: float) -> void:
	anger *= keep
	_grudge_wait = 4.0
	begin(Do.IDLE)


func start_fight(who: Actor) -> void:
	culprit = who
	if doing == Do.FIGHT or not can_act():
		return
	begin(Do.FIGHT)
	brawl.begin()


func flee_from(who: Actor, topic: String) -> void:
	culprit = who
	_danger = Vector3.INF
	voice.say(topic, 3)
	a.express("susto", 2.5)
	begin(Do.FLEE)


# --- Laços ------------------------------------------------------------------------------

## O que sente por alguém, de -1 (rixa) a 1 (amigo).
func regard(who: Actor) -> float:
	if who == null:
		return 0.0
	return trust if who.is_player else float(_bonds.get(who.get_instance_id(), 0.0))


func regard_add(who: Actor, d: float) -> void:
	if who.is_player:
		trust = clampf(trust + d, -1.0, 1.0)
	else:
		_bonds[who.get_instance_id()] = clampf(regard(who) + d, -1.0, 1.0)


# --- Acontecimentos --------------------------------------------------------------------

func _on_mode(mode: Actor.Mode) -> void:
	if mode == Actor.Mode.RAGDOLL:
		begin(Do.IDLE)
		life.interrupt()
		body.fell()
	elif mode == Actor.Mode.CONTROLLED or mode == Actor.Mode.RECOVERING:
		if awake():
			body.rose(mode == Actor.Mode.CONTROLLED)
		if mode == Actor.Mode.CONTROLLED and doing == Do.IDLE and body.was_down:
			body.was_down = false
			if _displaced:
				home = a.global_position
			_displaced = false


func _on_impact(info: Impact) -> void:
	if not awake():
		return
	if info.tag == &"explosao":
		_on_blast(info.position)
	elif info.source == a:
		if is_instance_valid(info.other) and info.other is Vehicle and body.grievance != "atropelado":
			var who := NpcSenses.culprit(info.other)
			body.grievance = "atropelado"
			feel(0.25, 0.5, -0.3)
			offences += 1
			if who:
				culprit = who
				_danger = Vector3.INF
	elif info.kind == Impact.Kind.VEHICLE and info.speed > 6.0:
		if a.vehicle and info.source == a.vehicle:
			voice.say("batida_dentro", 2)
			a.express("susto", 1.5)
			feel(0.15, 0.1)
		elif a.vehicle == null and a.global_position.distance_to(info.position) < 20.0 and a.mode != Actor.Mode.RAGDOLL:
			life.glance(info.position)
			if voice.say("viu_batida", 1, 0.4):
				a.express("surpreso", 1.8)


func _on_blast(at: Vector3) -> void:
	var near := 1.0 - a.global_position.distance_to(at) / BLAST_REACH
	if near <= 0.0:
		return
	feel(0.35 + near, 0.0)
	_danger = at
	life.glance(at)
	a.express("susto", 2.0)
	if a.mode != Actor.Mode.RAGDOLL:
		voice.say("explosao", 3)


func _on_provoked(victim: Node3D, by: Node3D, how: StringName) -> void:
	if not awake() or a.dead and how != &"kill" or not (by is Actor):
		return
	if how == &"kill":
		_on_kill(victim as Actor, by as Actor)
		return
	if victim != a and how == &"shot":
		return                    # o susto do estampido já conta
	if victim != a:
		# Quem vê de perto toma partido.
		if by != a and how != &"release" and a.global_position.distance_to(victim.global_position) < 9.0 and is_calm():
			_take_sides(victim as Actor, by as Actor, how)
		return
	if how == &"punch":
		brawl.on_punched(by as Actor)
		return
	culprit = by as Actor
	_danger = Vector3.INF
	offences += 1
	match how:
		&"shove":
			body.grievance = "empurrado_%d" % clampi(offences, 1, 3)
			feel(0.08 + 0.06 * offences, 0.42 + 0.14 * offences)
			regard_add(culprit, -0.2)
		&"shot":
			body.grievance = "baleado"
			terrified = culprit.is_player
			regard_add(culprit, -0.6)
			fear = 1.0
			anger = 0.0
		&"grab":
			body.grievance = "solto"
			body.held = true
			_displaced = true
			feel(0.25, 0.1, -0.1)
			voice.say("pego", 3)
			if a.carried_by:
				a.carried_by.carry.put_down()
		&"release":
			body.held = false
			offences -= 1


## Tiro: ninguém enfrenta arma. Quem está perto corre; longe, só olha.
func _on_gunshot(by: Node3D, from: Vector3, to: Vector3) -> void:
	if not awake() or by == a or a.dead or not (by is Actor):
		return
	var d := minf(a.global_position.distance_to(from), a.global_position.distance_to(to) * 1.5)
	if d > SHOT_REACH:
		return
	fear = maxf(fear, clampf(1.15 - d / SHOT_REACH * 0.75, 0.0, 1.0))
	anger = 0.0
	regard_add(by as Actor, -0.08)
	_run_from(by as Actor, "tiro")


## Alguém morreu à vista: pânico, e o assassino fica marcado.
func _on_kill(victim: Actor, by: Actor) -> void:
	if victim == a:
		begin(Do.IDLE)
		life.stop_talking()
		return
	if by == a or a.global_position.distance_to(victim.global_position) > SHOT_REACH:
		return
	fear = 1.0
	anger = 0.0
	terrified = terrified or by.is_player
	regard_add(by, -0.6)
	_run_from(by, "matou")


func _run_from(who: Actor, topic: String) -> void:
	if fear > 0.5 and can_act():
		flee_from(who, topic)
	else:
		culprit = who
		_danger = Vector3.INF
		voice.say(topic, 3)
		a.express("susto", 2.5)


## Amigo apanhando: entra na briga. Os outros apartam ou torcem, só na voz.
func _take_sides(victim: Actor, by: Actor, how: StringName) -> void:
	life.look(victim)
	if how == &"punch":
		if regard(victim) > 0.3 and persona.courage > 0.4 and not by.is_player:
			voice.say("defende", 2)
			start_fight(by)
		else:
			voice.say("aparta" if persona.heart > persona.humor else "torcida", 1, 0.35)
	elif by == senses.player():
		voice.say("defende" if persona.heart > persona.humor else "riu", 1, 0.5)


func _on_horn(from: Node3D) -> void:
	if not awake() or a.vehicle == from or a.global_position.distance_to(from.global_position) > 13.0:
		return
	life.glance(from.global_position)
	feel(0.12, 0.12)
	a.express("susto", 0.8)
	voice.say("buzina", 1, 0.7)
	var way := a.global_position - from.global_position
	way.y = 0.0
	# Na frente do carro: sai do caminho.
	if can_act() and doing != Do.FLEE and way.length() < 9.0 and way.normalized().dot(-from.global_basis.z) > 0.8:
		begin(Do.DODGE)
		var side := from.global_basis.x
		_danger = Vector3(side.x, 0.0, side.z).normalized() * (1.0 if way.dot(side) > 0.0 else -1.0)
		_dived = true


func _on_stunt(who: Node3D, id: StringName, _value: float) -> void:
	if awake() and who == senses.player() and id in [&"flip", &"wallrun", &"longjump"] and senses.distance_to(who) < 14.0 and is_calm():
		life.applaud()
