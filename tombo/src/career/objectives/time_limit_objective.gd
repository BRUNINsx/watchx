extends Objective
## Cumprir os principais dentro do tempo. {seconds}
## Como principal, estourar o tempo encerra a fase.


func start() -> void:
	passive = true


func step(_delta: float) -> void:
	var limit := float(def.seconds)
	if runner.goal_time >= 0.0:
		if runner.goal_time <= limit:
			done = true
			progress = 1.0
		return
	progress = clampf(1.0 - runner.time / limit, 0.0, 1.0)
	if runner.time > limit:
		fail()


func at_end(reached: bool) -> void:
	if not failed:
		done = reached
		failed = not done
