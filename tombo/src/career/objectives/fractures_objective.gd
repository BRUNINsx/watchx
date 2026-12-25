extends Objective
## Quebrar ossos (regiões diferentes). {target}


func step(_delta: float) -> void:
	report(runner.score.metric(&"fractures"), float(def.target))
