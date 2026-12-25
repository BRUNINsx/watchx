extends Objective
## Chegar a uma pontuação. {target}


func step(_delta: float) -> void:
	report(runner.score.score, float(def.target))
