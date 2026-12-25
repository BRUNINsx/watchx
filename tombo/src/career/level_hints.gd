class_name LevelHints
extends Node
## Dicas curtas da fase, na hora em que servem. Param depois das primeiras
## partidas. JSON: hints: [{when, text}], when = start | seated | rolling |
## airborne | ragdoll | goal.

const MAX_PLAYS := 3
const GAP := 1.5

var runner: LevelRunner

var _waiting: Array[Dictionary] = []
var _cooldown := 0.0


func start(def: Dictionary, plays: int) -> void:
	_waiting.clear()
	_cooldown = 0.6
	if plays < MAX_PLAYS:
		for hint: Dictionary in def.get("hints", []):
			_waiting.append(hint)


func _physics_process(delta: float) -> void:
	if _waiting.is_empty() or not runner.running:
		return
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	for hint: Dictionary in _waiting:
		if _ready_for(String(hint.when)):
			Events.toast.emit(hint.text)
			_waiting.erase(hint)
			_cooldown = GAP
			return


func _ready_for(when: String) -> bool:
	var player := runner.game.player
	if not is_instance_valid(player):
		return false
	var seated := player.mode == Actor.Mode.SEATED
	match when:
		"start":
			return true
		"seated":
			return seated
		"rolling":
			return seated and is_instance_valid(runner.game.vehicle) and runner.game.vehicle.speed_kmh() > 25.0
		"airborne":
			return runner.score.body.airborne() or runner.score.car.airborne()
		"ragdoll":
			return player.mode == Actor.Mode.RAGDOLL
		"goal":
			return runner.goal_time >= 0.0
	return false
