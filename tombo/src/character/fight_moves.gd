class_name FightMoves
extends RefCounted
## Briga de bar de desenho animado: jab, cruzado e gancho com o tronco, e o corpo
## de quem apanha reage na física. `grit` é o fôlego; acabou, cai apagado.

## clipe -> [instante do contato (s), fôlego que tira, velocidade que dá (m/s)]
const MOVES := {
	&"Punch_Jab": [0.2, 0.13, 0.7],
	&"Punch_Cross": [0.3, 0.18, 1.1],
	&"Melee_Hook": [0.36, 0.24, 2.0],
}
const REACH := 1.3
const REST := 0.05             # fôlego que volta por segundo

var a: Actor
var grit := 1.0
## Só tiro tira; chegou a zero, morre.
var health := 1.0
## Com quem está brigando agora. O empurrão de quem briga com você vira soco.
var foe: Actor
var _combo := 0

var _target: Actor
var _clip: StringName = &""
var _time := 0.0
var _length := 0.0


func _init(actor: Actor) -> void:
	a = actor


func is_swinging() -> bool:
	return not _clip.is_empty()


func punch(target: Actor, clip: StringName) -> void:
	if is_swinging() or a.mode != Actor.Mode.CONTROLLED or a.hands.is_busy() or not a.animator.play_upper(clip):
		return
	_clip = clip
	_target = target
	_time = 0.0
	_length = minf(a.animator.clip_length(clip), 0.85)
	Sfx.play_3d("giro", a.global_position + Vector3.UP * 1.3, 0.4)


## Próximo golpe da sequência (botão do jogador).
func combo(target: Actor) -> void:
	if is_swinging():
		return
	punch(target, [&"Punch_Jab", &"Punch_Cross", &"Melee_Hook"][_combo % 3])
	_combo += 1


func step(delta: float) -> void:
	grit = minf(grit + REST * delta, 1.0)
	if not is_swinging():
		return
	if a.mode != Actor.Mode.CONTROLLED:
		_clip = &""             # apanhou no meio do golpe
		return
	var before := _time
	_time += delta
	var hit_at: float = MOVES[_clip][0]
	if before < hit_at and _time >= hit_at:
		_land()
	if _time >= _length:
		_clip = &""


func _land() -> void:
	if not is_instance_valid(_target) or not _target.is_inside_tree() or not (_target.mode in [Actor.Mode.CONTROLLED, Actor.Mode.EMOTE, Actor.Mode.STAGGER]):
		return
	var to := _target.global_position - a.global_position
	if absf(to.y) > 0.8 or to.length() > REACH or Vector3(to.x, 0, to.z).normalized().dot(a.forward()) < 0.5:
		return
	to.y = 0.0
	_target.fight.take(to.normalized(), MOVES[_clip][1], MOVES[_clip][2], a)


func take(way: Vector3, cost: float, push: float, by: Actor) -> void:
	grit -= cost
	var head := randf() < 0.6
	var at := a.global_position + Vector3.UP * (1.6 if head else 1.25) - way * 0.15
	a.damage.bruise(&"cabeca" if head else &"coluna", cost * 0.35)
	a.emotes.cancel()
	a.express("dor", 0.7)
	Sfx.play_3d("corpo_leve", at, 0.8)
	if grit <= 0.0:
		grit = 0.5
		a.go_ragdoll(way * 3.4 + Vector3.UP * 0.6, at, 2.0)
		a.ragdoll.knock_out(1.6)          # passa de 1: demora mais a acordar
	elif push >= 1.9:
		a.go_ragdoll(way * push, at)
	else:
		a.velocity += way * push
		a.body_mod.kick(way * push * 2.4, at)
		a.animator.play_upper(&"Hit_Head" if head else &"Hit_Chest")
	Events.provoked.emit(a, by, &"punch")


## Tiro: a parte do corpo decide. Braço faz cambalear, tronco derruba, cabeça mata.
func take_shot(region: StringName, way: Vector3, at: Vector3, by: Actor) -> void:
	var where := String(region).trim_suffix("_e").trim_suffix("_d")
	var cost := 0.2
	var push := 2.4
	if where in ["cabeca", "pescoco"]:
		cost = 1.0
		push = 3.6
	elif where in ["coluna", "quadril"]:
		cost = 0.4
		push = 3.4
	elif where in ["bracos", "antebracos", "maos"]:
		push = 1.8
	health -= cost
	a.damage.bruise(region, cost)
	a.emotes.cancel()
	a.express("dor", 2.0)
	Sfx.play_3d("corpo_leve", at, 1.0)
	Fx.burst(&"dust", at, -way, 0.08)
	a.go_ragdoll(way * push, at)
	Events.provoked.emit(a, by, &"shot")
	if health <= 0.0:
		a.die(by)
