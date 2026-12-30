class_name NpcLife
extends RefCounted
## O dia a dia do boneco quando ninguém o incomoda: olhar em volta, cumprimentar,
## conversar, dançar junto, aplaudir, socorrer, passear e seguir o jogador.

const STROLL_REACH := 13.0
const GREET_AGAIN := 50.0

var b: NpcBrain
var a: Actor

var _look_node: Node3D
var _look_spot := Vector3.INF
var _look_left := 0.0
var _turning := false

var _shown := ""               # gesto ou dança que ele mesmo começou
var _show_left := 0.0
var _greet_wait := 1.0
var _applaud_wait := 0.0
var _chatter := 0.0
var _noticed := {}             # id de quem caiu e já foi comentado
var _saw_emote := ""

var _partner: NpcBrain
var _script: Array = []
var _turn := 0
var _turn_wait := 0.0
var _talk_wait := 0.0
var _leading := false
var _quarrel := false

var _stroll_to := Vector3.INF
var _pause := 1.0


func _init(brain: NpcBrain) -> void:
	b = brain
	a = brain.a
	_chatter = randf_range(8.0, 20.0)
	_talk_wait = randf_range(3.0, 9.0)


func tick(delta: float) -> void:
	_look_left -= delta
	_greet_wait -= delta
	_applaud_wait -= delta
	_chatter -= delta
	_talk_wait -= delta
	_pause -= delta
	if not _shown.is_empty():
		_show_left -= delta
		if a.emotes.current != _shown:
			_shown = ""
		elif _show_left <= 0.0:
			end_show()
	if a.mode == Actor.Mode.CONTROLLED:
		_turn_body(delta)
	if _leading:
		_talk(delta)


# --- Olhar -------------------------------------------------------------------------

func look(at: Node3D, seconds := 2.0) -> void:
	_look_node = at
	_look_left = seconds


func glance(spot: Vector3) -> void:
	_look_node = null
	_look_spot = spot
	_look_left = 2.5


## Escolhe para onde olhar: o jogador perto, um conhecido, ou qualquer lado.
func watch() -> void:
	if _look_left > 0.0:
		_aim_head()
		return
	var me := b.senses.player()
	if me and b.senses.distance_to(me) < 8.0 and randf() < 0.75:
		look(me, randf_range(2.0, 5.0))
	else:
		_look_node = null
		_look_spot = a.global_position + a.forward().rotated(Vector3.UP, randf_range(-1.0, 1.0)) * 6.0 + Vector3.UP * randf_range(0.8, 2.6)
		_look_left = randf_range(1.5, 4.0)
	_aim_head()


func _target() -> Vector3:
	if is_instance_valid(_look_node) and _look_node.is_inside_tree():
		return NpcSenses.spot_of(_look_node) + Vector3.UP * (0.4 if _look_node is Actor and (_look_node as Actor).mode == Actor.Mode.RAGDOLL else 1.6)
	return _look_spot


func _aim_head() -> void:
	var t := _target()
	if t == Vector3.INF:
		a.body_mod.look_ahead()
	else:
		a.body_mod.look_at_dir((t - a.global_position - Vector3.UP * 1.6).normalized())


## Parado, o corpo acompanha a cabeça quando ela não alcança mais.
func _turn_body(delta: float) -> void:
	var t := _target()
	if _look_left <= 0.0 or t == Vector3.INF or b.walker.active:
		_turning = false
		return
	var to := t - a.global_position
	var yaw := atan2(-to.x, -to.z)
	var off := absf(wrapf(yaw - a.rotation.y, -PI, PI))
	if off > 0.95:
		_turning = true
	elif off < 0.12:
		_turning = false
	if _turning:
		a.rotation.y = rotate_toward(a.rotation.y, yaw, 4.0 * delta)


# --- Gestos -------------------------------------------------------------------------

func is_showing() -> bool:
	return not _shown.is_empty()


func show(emote: String, seconds: float) -> void:
	if a.mode != Actor.Mode.CONTROLLED:
		return
	a.play_emote(emote)
	if a.emotes.current == emote:
		_shown = emote
		_show_left = seconds


func end_show() -> void:
	if not _shown.is_empty() and a.emotes.current == _shown:
		a.stop_emote()
	_shown = ""


func applaud() -> void:
	if _applaud_wait > 0.0 or is_showing():
		return
	_applaud_wait = 9.0
	look(b.senses.player())
	b.voice.say("uau", 1)
	a.express("feliz", 2.0)
	show("gesto_palmas", 2.5)
	b.feel(0.0, -0.1, 0.05)


func thank(helper: String) -> void:
	b.voice.say("obrigado", 3, 1.0, helper)


## Algo mais urgente apareceu.
func interrupt() -> void:
	b.care.stop_rest()
	end_show()
	stop_talking()
	_stroll_to = Vector3.INF


# --- Convívio ----------------------------------------------------------------------

## Uma pensada de quem está tranquilo. true = ocupado com isso.
func social() -> bool:
	watch()
	if _partner:
		return true
	if _react_to_fall() or _react_to_player():
		return true
	if is_showing():
		return true
	if _talk_wait <= 0.0 and b.orders != NpcBrain.Orders.FOLLOW and b.doing == NpcBrain.Do.IDLE:
		_talk_wait = randf_range(4.0, 8.0)
		var other := b.senses.idle_neighbour(5.5)
		if other:
			_start_talk(NpcBrain.of(other))
			return true
	_idle_words()
	return false


func _react_to_fall() -> bool:
	for id: int in _noticed.keys():
		var who := instance_from_id(id) as Actor
		if who == null or who.mode != Actor.Mode.RAGDOLL:
			_noticed.erase(id)
	var fallen := b.senses.someone_down(11.0)
	if fallen == null or _noticed.has(fallen.get_instance_id()):
		return false
	_noticed[fallen.get_instance_id()] = true
	look(fallen, 3.5)
	var disliked := b.regard(fallen) < -0.25
	if disliked:
		b.voice.say("bem_feito", 1)
		a.express("riso", 2.5)
	elif fallen.tended_by == null and not SandboxItem.is_frozen(fallen) and (b.persona.heart > 0.35 or b.regard(fallen) > 0.3):
		if b.voice.say("viu_queda", 1):
			a.express("surpreso", 1.5)
		b.help(fallen)
		return true
	elif b.persona.humor > 0.4:
		b.voice.say("riu", 1)
		show("reacao_risada", 2.6)
	else:
		b.voice.say("viu_queda", 1)
		a.express("surpreso", 2.0)
	return false


func _react_to_player() -> bool:
	var me := b.senses.player()
	if me == null or me.vehicle:
		_saw_emote = ""
		return false
	var d := b.senses.distance_to(me)
	var doing := me.emotes.current
	if doing != _saw_emote:
		_saw_emote = doing
		if d < 9.0 and not doing.is_empty():
			_answer(doing, me)
	if is_showing() and _shown.begins_with("danca_"):
		if doing.begins_with("danca_") and d < 11.0:
			_show_left = maxf(_show_left, 1.2)       # dança enquanto o jogador dançar
		return true
	if d < (7.0 if b.terrified else 1.9) and b.trust < -0.45:
		# Já apanhou demais: não quer essa pessoa perto.
		b.culprit = me
		b.voice.say("fica_longe" if b.terrified else "desconfiado", 1)
		b.feel(0.12, 0.05)
		b.walker.away(me.global_position, NpcWalker.Pace.JOG)
		return true
	if d < 4.5 and _greet_wait <= 0.0:
		_greet_wait = GREET_AGAIN * randf_range(0.8, 1.4)
		look(me, 3.0)
		if b.trust < -0.15:
			b.voice.say("desconfiado", 1)
			a.express("bravo", 2.0)
		else:
			b.voice.say("oi", 1)
			a.express("feliz", 2.0)
			show("gesto_aceno", 2.2)
	return false


## Responde ao gesto, à dança ou à pose que o jogador acabou de fazer.
func _answer(emote: String, me: Actor) -> void:
	look(me, 4.0)
	match emote:
		"gesto_aceno", "gesto_reverencia", "gesto_joinha":
			b.voice.say("oi", 1)
			a.express("feliz", 2.0)
			b.feel(-0.1, -0.15, 0.12)
			show("gesto_aceno", 2.2)
			_greet_wait = GREET_AGAIN
		"gesto_provocacao", "gesto_aqui_nao":
			b.culprit = me
			b.feel(0.05, 0.3, -0.1)
			b.voice.say("provocado", 2)
			a.express("bravo", 2.5)
		_:
			if emote.begins_with("danca_"):
				b.feel(0.0, -0.2, 0.1)
				b.voice.say("danca", 1)
				a.express("riso", 3.0)
				if b.persona.humor > 0.3:
					show(emote, 3.0)
				else:
					show("gesto_palmas", 3.0)
			elif emote.begins_with("pose_") or emote == "gesto_vitoria":
				b.voice.say("pose", 1, 0.8)


func _idle_words() -> void:
	if _chatter > 0.0:
		return
	_chatter = randf_range(16.0, 34.0)
	var me := b.senses.player()
	if me == null or b.senses.distance_to(me) > 14.0:
		return
	b.voice.say("chateado" if b.trust < -0.3 else "tedio", 1)
	if b.doing == NpcBrain.Do.IDLE and not b.walker.active:
		show(["pose_cintura", "pose_bracos_cruzados", "gesto_ombros"].pick_random(), randf_range(3.0, 5.0))


# --- Conversa entre bonecos -----------------------------------------------------------

func can_talk() -> bool:
	return _partner == null and _talk_wait <= 0.0 and not is_showing()


func _start_talk(other: NpcBrain) -> void:
	# Dois esquentados, ou uma rixa antiga: a conversa azeda.
	_quarrel = b.persona.temper + other.persona.temper - b.regard(other.a) > 1.35 and randf() < 0.45
	var talks: Array = Catalog.get_def("npc_lines", "discussoes" if _quarrel else "conversas").get("talks", [])
	if talks.is_empty():
		return
	_script = talks.pick_random()
	_partner = other
	other.life._partner = b
	other.life._leading = false
	other.life.look(a, 30.0)
	look(other.a, 30.0)
	_leading = true
	_turn = 0
	_turn_wait = 0.4


func stop_talking() -> void:
	var other := _partner
	_partner = null
	_leading = false
	_talk_wait = randf_range(14.0, 30.0)
	_look_left = minf(_look_left, 0.5)
	if is_instance_valid(other) and other.life._partner == b:
		other.life.stop_talking()


## Quem puxou assunto conduz: um fala, espera, o outro responde.
func _talk(delta: float) -> void:
	if not is_instance_valid(_partner) or not _partner.awake() or _partner.life._partner != b \
			or a.mode != Actor.Mode.CONTROLLED or b.senses.distance_to(_partner.a) > 7.0:
		stop_talking()
		return
	if not b.walker.toward(_partner.a.global_position, NpcWalker.Pace.WALK, 1.7) and b.walker.stuck < 2:
		return
	b.walker.halt()
	_turn_wait -= delta
	if _turn_wait > 0.0:
		return
	if _turn >= _script.size():
		var other := _partner
		var quarrel := _quarrel
		stop_talking()
		if quarrel:
			b.regard_add(other.a, -0.4)
			other.regard_add(a, -0.4)
			b.anger = 0.8
			b.start_fight(other.a)
		else:
			b.regard_add(other.a, 0.15)
			other.regard_add(a, 0.15)
		return
	var who := b if _turn % 2 == 0 else _partner
	var line := String(_script[_turn]).replace("{nome}", (_partner if who == b else b).persona.name)
	who.voice.speak(line, 1)
	who.a.animator.play_upper([&"Gesto_Ombros", &"Gesto_Joinha", &"Yes"].pick_random())
	who.a.express(["feliz", "surpreso", "confiante", "neutro"].pick_random(), 2.0)
	_turn_wait = 1.9 + line.length() * 0.05
	_turn += 1


# --- Ordens ------------------------------------------------------------------------------

func stroll() -> void:
	if _stroll_to == Vector3.INF:
		b.walker.halt()
		if _pause <= 0.0:
			_stroll_to = b.home + Vector3(randf_range(3.0, STROLL_REACH), 0, 0).rotated(Vector3.UP, randf() * TAU)
		return
	if b.walker.toward(_stroll_to, NpcWalker.Pace.WALK, 0.8) or b.walker.stuck > 1:
		b.walker.halt()
		_stroll_to = Vector3.INF
		_pause = randf_range(1.5, 6.0)


## Acompanha a pé e entra de carona quando o jogador dirige.
func follow() -> void:
	var me := b.senses.player()
	if me == null:
		b.walker.halt()
		return
	b.home = a.global_position
	var d := b.senses.distance_to(me)
	if me.vehicle:
		if d < 3.4 and me.vehicle.speed_kmh() < 15.0:
			b.walker.halt()
			if board(me.vehicle):
				b.voice.say("carona", 1)
		else:
			b.walker.toward(me.vehicle.global_position, NpcWalker.Pace.SPRINT if d > 8.0 else NpcWalker.Pace.RUN, 2.0)
		return
	if d < (2.6 if not b.walker.active else 2.0):
		b.walker.halt()
	else:
		look(me, 1.0)
		b.walker.toward(me.global_position, _pace_for(d), 1.9)


func _pace_for(d: float) -> NpcWalker.Pace:
	if d > 9.0:
		return NpcWalker.Pace.SPRINT
	return NpcWalker.Pace.RUN if d > 4.5 else (NpcWalker.Pace.JOG if d > 3.0 else NpcWalker.Pace.WALK)


## Senta no primeiro banco de passageiro vazio.
func board(car: Vehicle) -> bool:
	for i in range(1, car.seats.count()):
		a.enter_vehicle(car, i)
		if a.vehicle == car:
			return true
	return false
