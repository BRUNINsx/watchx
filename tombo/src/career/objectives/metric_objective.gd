extends Objective
## Qualquer outro número da tentativa: speed, body_flips, car_flips, airtime,
## fall, drift, props_broken, parkour_chain... {metric, target}


func step(_delta: float) -> void:
	report(runner.score.metric(StringName(def.metric)), float(def.target))
