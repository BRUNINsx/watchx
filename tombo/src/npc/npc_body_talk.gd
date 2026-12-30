class_name NpcBodyTalk
extends RefCounted
## O que o boneco diz do próprio corpo: voando, caído, com dor, pendurado,
## levantando ou de carona.

const PAIN := {"cabeca": "dor_cabeca", "pescoco": "dor_cabeca", "coluna": "dor_costas", "quadril": "dor_costas",
	"bracos": "dor_braco", "antebracos": "dor_braco", "maos": "dor_braco", "coxas": "dor_perna", "pernas": "dor_perna", "pes": "dor_perna"}

var b: NpcBrain
var held := false
## Assunto da reclamação ao levantar ("empurrado_1", "atropelado"...).
var grievance := ""
var was_down := false

var _said_pain := false
var _screamed := false
var _fainted := false
var _broken := 0
var _wait := 0.0


func _init(brain: NpcBrain) -> void:
	b = brain


func fell() -> void:
	was_down = true
	_said_pain = false
	_screamed = false
	_fainted = false
	_broken = b.a.damage.fractures.size()
	_wait = 0.0
	if b.awake() and b.a.ragdoll.reflex.is_balancing():
		b.voice.say("desequilibrio", 2, 0.8)


## Uma vez por pensada enquanto o corpo está solto.
func down() -> void:
	var r := b.a.ragdoll
	var v := r.average_velocity()
	_wait -= NpcBrain.THINK
	if b.a.dead:
		return
	if r._knock > 0.6:
		_fainted = true
		return
	if b.a.damage.fractures.size() > _broken:
		_broken = b.a.damage.fractures.size()
		b.voice.say("fratura", 3)
		_said_pain = true
		return
	if held:
		if _wait <= 0.0 and b.voice.say("pendurado", 1):
			_wait = randf_range(3.0, 5.5)
		return
	if not r.is_touching():
		if not _screamed and v.length() > 6.5:
			_screamed = true
			b.voice.say("voando", 3)
			b.voice.shout("grito_queda", 0.6)
		return
	var reflex := r.reflex
	if not _said_pain and v.length() < 1.6 and reflex.act == RagdollReflex.Act.HURT:
		_said_pain = true
		b.voice.shout("ai", 0.7)
		var region := String(reflex.pain_region).trim_suffix("_e").trim_suffix("_d")
		b.voice.say(PAIN.get(region, "dor_costas"), 2)


## `standing`: já está em pé (se equilibrou), sem passar pelo chão.
func rose(standing: bool) -> void:
	if not was_down or (standing and b.a.ragdoll.time > 0.0 and _said_pain):
		return
	held = false
	if _fainted:
		b.voice.say("acordou", 2)
		b.a.express("tonto", 3.0)
	elif not grievance.is_empty():
		b.voice.say(grievance, 2)
		b.a.express("bravo" if b.persona.courage > 0.4 else "triste", 3.0)
	elif standing:
		b.voice.say("ufa", 1, 0.8)
	elif b.a.ragdoll.reflex.pain_worst > 4.0:
		b.voice.say("levantou_dor", 1)
		b.a.express("dor", 2.0)
	else:
		b.voice.say("levantou", 1, 0.6)
	grievance = ""
	_fainted = false
	_said_pain = true


func riding() -> void:
	_wait -= NpcBrain.THINK
	var car := b.a.vehicle
	if car == null:
		return
	# Vai pegar fogo, atiraram, ou a pessoa que ele segue desceu: sai também.
	var me := b.senses.player()
	var left := b.orders == NpcBrain.Orders.FOLLOW and me and me.vehicle != car
	if (left or b.fear > 0.6 or car.explosion.is_burning()) and car.speed_kmh() < 25.0:
		b.a.exit_vehicle()
		return
	if _wait > 0.0:
		return
	var topic := ""
	if car.global_basis.y.y < 0.2:
		topic = "capotou"
	elif car.explosion.is_burning():
		topic = "fogo_no_carro"
	elif car.speed_kmh() > 75.0:
		topic = "rapido"
		b.a.express("susto" if b.persona.courage < 0.5 else "riso", 2.5)
	elif car.speed_kmh() > 12.0:
		topic = "passeio"
	if topic.is_empty():
		return
	_wait = randf_range(5.0, 9.0) if topic != "passeio" else randf_range(14.0, 26.0)
	b.voice.say(topic, 1)
