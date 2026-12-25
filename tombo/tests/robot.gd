extends RefCounted
## Robô que joga de verdade: só aperta ações do InputMap, como um dedo na tela.
## Sem tipos do jogo aqui (o arquivo é compilado antes dos autoloads existirem).

var tree: SceneTree
var gp: Variant                     ## Gameplay da partida aberta
var results: Array[Dictionary] = []
var trace := false                  ## Imprime o estado a cada `trace_every` segundos de jogo
var trace_every := 1
var ended_at := 0.0

var _held := {}


func _init(t: SceneTree) -> void:
	tree = t
	tree.root.get_node("Events").connect("level_finished", func(r: Dictionary) -> void: results.append(r))


func open(level: String, vehicle := "") -> void:
	if not vehicle.is_empty():
		var profile := tree.root.get_node("Profile")
		if not profile.call("owns", "vehicles", vehicle):
			(profile.get("data").owned.vehicles as Array).append(vehicle)
		profile.call("select_vehicle", vehicle)
	await tree.root.get_node("Game").call("start_level", level)
	gp = tree.root.get_node("Game").get("gameplay")
	results.clear()


## Joga até a fase acabar. `brain.call(t)` roda a cada passo de física.
func play(brain: Callable, limit := 60.0) -> Dictionary:
	var steps := 0
	while results.is_empty() and steps < int(limit * 60.0):
		if trace and steps % (60 * trace_every) == 0:
			print(state(steps / 60.0))
		brain.call(steps / 60.0)
		await tree.physics_frame
		steps += 1
	release()
	ended_at = steps / 60.0
	return results[0] if not results.is_empty() else {}


func state(t: float) -> String:
	var p: Variant = gp.player
	var where: Vector3 = p.focus_point()
	var out := "t=%4.1f %s %s v=%.1f pts=%d" % [t, ["CTRL", "EMOTE", "PARK", "STAG", "RAGD", "RECO", "SEAT"][p.mode], where.snappedf(0.1), p.focus_velocity().length(), int(gp.mode.score.score) if gp.mode.get("score") else 0]
	if is_instance_valid(gp.vehicle):
		out += " carro=%s %.0fkm/h vida=%.2f" % [(gp.vehicle.global_position as Vector3).snappedf(0.1), gp.vehicle.speed_kmh(), gp.vehicle.health]
	var goals: Array[String] = []
	if gp.mode.get("runner"):
		for o: Variant in gp.mode.runner.objectives:
			goals.append("%s%s" % [o.id, "+" if o.done else ("x" if o.failed else " %.0f%%" % (o.progress * 100.0))])
	return out + " | " + " ".join(goals)


# --- Botões -------------------------------------------------------------------

func hold(action: String, strength := 1.0) -> void:
	if strength <= 0.02:
		if _held.has(action):
			Input.action_release(action)
			_held.erase(action)
		return
	Input.action_press(action, strength)
	_held[action] = true


## Aperta e solta no passo seguinte.
func tap(action: String) -> void:
	Input.action_press(action)
	await tree.physics_frame
	await tree.physics_frame
	Input.action_release(action)


func release() -> void:
	for action: String in _held:
		Input.action_release(action)
	_held.clear()


# --- Volante ------------------------------------------------------------------

## Vira para `target` (só XZ) com o acelerador em `gas` e o freio em `stop`.
func drive_to(target: Vector3, gas := 1.0, stop := 0.0) -> void:
	var v: Node3D = gp.vehicle
	var local := v.global_basis.inverse() * (target - v.global_position)
	var angle := atan2(local.x, -local.z)
	_steer(clampf(angle * 2.0, -1.0, 1.0))
	hold("veh_accel", gas)
	hold("veh_brake", stop)


func _steer(s: float) -> void:
	hold("move_right", maxf(s, 0.0))
	hold("move_left", maxf(-s, 0.0))


# --- A pé ---------------------------------------------------------------------

func foot() -> Vector3:
	return gp.player.global_position


## Analógico apontado para `target`, corrigido pela câmera. Devolve a distância.
func walk_to(target: Vector3, sprint := true) -> float:
	var to := target - foot()
	to.y = 0.0
	push(to.normalized() if to.length() > 0.05 else Vector3.ZERO)
	hold("sprint", 1.0 if sprint else 0.0)
	return to.length()


## Analógico numa direção do mundo.
func push(dir: Vector3) -> void:
	var v := dir.rotated(Vector3.UP, -float(gp.camera.yaw))
	hold("move_right", maxf(v.x, 0.0))
	hold("move_left", maxf(-v.x, 0.0))
	hold("move_back", maxf(v.z, 0.0))
	hold("move_forward", maxf(-v.z, 0.0))
