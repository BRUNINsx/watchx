extends Objective
## Segurar um combo até o multiplicador pedido. {target}, ex.: 3.0


func step(_delta: float) -> void:
	# O multiplicador começa em 1: a barra tem de começar vazia.
	report(maxf(runner.score.metric(&"combo") - 1.0, 0.0), float(def.target) - 1.0)
