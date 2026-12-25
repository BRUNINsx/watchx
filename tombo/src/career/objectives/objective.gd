class_name Objective
extends RefCounted
## Base dos objetivos de fase. Cada tipo vive num arquivo e só precisa dizer
## quanto do alvo já foi feito (`report`). Campos do JSON: type, id, label,
## optional, secret, bonus e os próprios do tipo.

const SCRIPTS := {
	"score": "score_objective", "body_damage": "body_damage_objective", "fractures": "fractures_objective",
	"targets": "targets_objective", "distance": "distance_objective", "zone": "zone_objective",
	"zones": "zone_sequence_objective", "time_limit": "time_limit_objective", "survive": "survive_objective",
	"combo": "combo_objective", "vehicle": "vehicle_objective", "enter": "enter_objective",
	"hit": "hit_objective", "metric": "metric_objective",
}

var def: Dictionary
var id := ""
var label := ""
var optional := false
var secret := false
## Dinheiro na primeira vez (só opcionais e secretos).
var bonus := 0
## Só se decide no fim da tentativa (tempo, sobrevivência, veículo certo).
var passive := false
var progress := 0.0
var done := false
var failed := false
var runner: LevelRunner


static func create(data: Dictionary, owner: LevelRunner) -> Objective:
	var file := String(SCRIPTS.get(data.get("type", ""), ""))
	if file.is_empty():
		push_error("Fase %s: objetivo de tipo desconhecido '%s'" % [owner.level_id, data.get("type", "")])
		return null
	var o: Objective = (load("res://src/career/objectives/%s.gd" % file) as GDScript).new()
	o.def = data
	o.runner = owner
	o.optional = data.get("optional", false)
	o.secret = data.get("secret", false)
	o.bonus = int(data.get("bonus", 0))
	o.id = String(data.get("id", data.type))
	o.label = String(data.get("label", ""))
	return o


## Principal = precisa cumprir para vencer.
func is_main() -> bool:
	return not optional and not secret


func start() -> void:
	pass


func step(_delta: float) -> void:
	pass


## Última chance de decidir; `reached` = os outros principais foram cumpridos.
func at_end(_reached: bool) -> void:
	pass


## Solta sinais. Sempre chamado, mesmo em reinício.
func stop() -> void:
	pass


func report(value: float, target: float) -> void:
	if done or failed:
		return
	progress = clampf(value / maxf(target, 0.001), 0.0, 1.0)
	if progress >= 1.0:
		done = true


func fail() -> void:
	if not done:
		failed = true
		progress = 0.0


func text() -> String:
	return "???" if secret and not done else label
