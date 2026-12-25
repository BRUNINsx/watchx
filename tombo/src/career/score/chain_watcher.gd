class_name ChainWatcher
extends RefCounted
## Efeito em cadeia: vários objetos diferentes atingidos ou quebrados em
## sequência viram "Dominó" e "Quebra-quebra".

const GAP := 1.6
const HIT_STEPS := [5, 9, 14, 20]
const BREAK_STEPS := [4, 8, 14, 22]

var score: ScoreSystem
var _hits := {}
var _hit_left := 0.0
var _breaks := 0
var _break_left := 0.0


func _init(owner: ScoreSystem) -> void:
	score = owner


func reset() -> void:
	_hits.clear()
	_breaks = 0
	_hit_left = 0.0
	_break_left = 0.0


func step(delta: float) -> void:
	_hit_left -= delta
	if _hit_left <= 0.0 and not _hits.is_empty():
		_hits.clear()
	_break_left -= delta
	if _break_left <= 0.0:
		_breaks = 0


func on_impact(info: Impact) -> void:
	var place := ScoreRules.cell(info.position, 20.0)
	if info.kind == Impact.Kind.PROP:
		for body: Node3D in [info.source, info.other]:
			if body is Prop:
				_hits[body.get_instance_id()] = true
		_hit_left = GAP
		if HIT_STEPS.has(_hits.size()):
			# O mesmo degrau não paga duas vezes enquanto a corrente está viva.
			score.award("domino%d@%s" % [_hits.size(), place], "Dominó x%d" % _hits.size(), 70.0 * _hits.size())
	elif info.kind == Impact.Kind.PROP_BREAK:
		_breaks += 1
		_break_left = GAP
		score.metric_add(&"props_broken", 1.0)
		if BREAK_STEPS.has(_breaks):
			score.award("spree%d@%s" % [_breaks, place], "Quebra-quebra x%d" % _breaks, 90.0 * _breaks)
