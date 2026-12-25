extends Objective
## Distância em metros. {of: "car" (salto do veículo) | "body" (arremesso), target}


func step(_delta: float) -> void:
	report(runner.score.metric(&"throw" if def.get("of") == "body" else &"car_jump"), float(def.target))
