extends Objective
## Bater o veículo em alguma coisa. {speed: m/s mínimos}


func step(_delta: float) -> void:
	report(runner.score.metric(&"car_hit"), float(def.get("speed", 8.0)))
