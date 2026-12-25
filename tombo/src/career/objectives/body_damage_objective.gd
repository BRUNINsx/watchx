extends Objective
## Somar dano no corpo. {target} em pontos: 100 = uma região no limite.


func step(_delta: float) -> void:
	report(runner.score.metric(&"body_damage"), float(def.target))
