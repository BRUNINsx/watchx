extends Objective
## Aguentar inteiro. {max_fractures: ossos permitidos, max_falls: quedas
## permitidas, seconds: tempo a resistir (sem ele, até cumprir os outros)}

var _falls := 0
var _was_ragdoll := false


func start() -> void:
	passive = not def.has("seconds")


func step(_delta: float) -> void:
	var player := runner.game.player
	var ragdoll := is_instance_valid(player) and player.mode == Actor.Mode.RAGDOLL
	if ragdoll and not _was_ragdoll:
		_falls += 1
	_was_ragdoll = ragdoll
	if _falls > int(def.get("max_falls", 9999)) or runner.score.metric(&"fractures") > float(def.get("max_fractures", 9999)):
		fail()
	elif passive:
		progress = 1.0
	else:
		report(runner.time, float(def.seconds))


func at_end(reached: bool) -> void:
	if passive and not failed:
		done = reached
		failed = not done
