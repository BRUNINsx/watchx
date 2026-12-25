extends Objective
## Entrar num veículo (ensina o botão Entrar).


func step(_delta: float) -> void:
	var player := runner.game.player
	if is_instance_valid(player) and player.mode == Actor.Mode.SEATED:
		report(1.0, 1.0)
