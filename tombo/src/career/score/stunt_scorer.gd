class_name StuntScorer
extends RefCounted
## Pontua as manobras do personagem e a sequência de parkour. Manobras seguidas
## em menos de 4 s, sem virar ragdoll, formam a corrente.

const CHAIN_TIME := 4.0
## id -> [rótulo, pontos fixos, pontos por unidade do valor]. %d recebe o valor.
const TABLE := {
	&"flip": ["Mortal", 60.0, 280.0],
	&"vault": ["Por cima!", 70.0, 20.0],
	&"climb": ["Escalada", 70.0, 25.0],
	&"hang": ["Por um fio", 60.0, 12.0],
	&"wallrun": ["Parede %d m", 90.0, 28.0],
	&"walljump": ["Ricochete", 140.0, 0.0],
	&"roll": ["Rolamento", 50.0, 14.0],
	&"slide": ["Carrinho", 50.0, 8.0],
	&"longjump": ["Pulo de %d m", 20.0, 32.0],
}
const FLIPS := ["Mortal!", "Mortal duplo!", "Mortal triplo!"]
const VALUE_CAP := 25.0

var score: ScoreSystem
var _chain := 0
var _left := 0.0


func _init(owner: ScoreSystem) -> void:
	score = owner


func reset() -> void:
	_chain = 0
	_left = 0.0


func step(delta: float, actor: Actor) -> void:
	_left -= delta
	if _left <= 0.0 or (actor and actor.mode == Actor.Mode.RAGDOLL):
		_chain = 0


func on_stunt(actor: Node3D, id: StringName, value: float) -> void:
	var row: Array = TABLE.get(id, [])
	if row.is_empty():
		return
	var v := clampf(value, 0.0, VALUE_CAP)
	var label: String = row[0]
	if id == &"flip":
		label = FLIPS[clampi(roundi(v), 1, 3) - 1]
		score.metric_add(&"body_flips", maxf(roundf(v), 1.0))
	elif label.contains("%d"):
		label = label % roundi(v)
	# A mesma parede vale cada vez menos; um trajeto novo vale cheio.
	var place := ScoreRules.cell(actor.global_position, 3.0)
	if not score.award("st:%s@%s" % [id, place], label, float(row[1]) + float(row[2]) * v):
		return
	_chain += 1
	_left = CHAIN_TIME
	score.metric_add(&"parkour_moves", 1.0)
	score.metric_max(&"parkour_chain", _chain)
	if _chain >= 3:
		score.award("chain%d@%s" % [_chain, place], "Parkour x%d" % _chain, 45.0 * minf(_chain, 10.0))
