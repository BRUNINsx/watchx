extends Objective
## Vencer usando certo veículo. {vehicle: id}


func start() -> void:
	passive = true


func step(_delta: float) -> void:
	progress = 1.0 if _matches() else 0.0


func at_end(reached: bool) -> void:
	done = reached and _matches()
	failed = not done


func _matches() -> bool:
	var v := runner.game.vehicle
	return is_instance_valid(v) and v.vehicle_id == String(def.vehicle)
