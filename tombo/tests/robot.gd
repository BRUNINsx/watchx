extends RefCounted
## Robô que joga de verdade: só aperta ações do InputMap, como um dedo na tela.
## Sem tipos do jogo aqui (o arquivo é compilado antes dos autoloads existirem).

var tree: SceneTree
var gp: Variant                     ## Gameplay da partida aberta
var results: Array[Dictionary] = []
var trace := false                  ## Imprime o estado a cada `trace_every` segundos de jogo
var trace_every := 1
var ended_at := 0.0
var watch := Callable()            ## Chamado a cada passo, só para medir

var _held := {}
var _stuck := 0
var _reverse := 0
var _blink := 0
var _slow := 0
var _step := 0
var _go := false
var _arm_last := 0.0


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
	attach()


## Assume a partida que já está aberta (ou que acabou de recomeçar).
func attach() -> void:
	release()
	gp = tree.root.get_node("Game").get("gameplay")
	results.clear()
	_step = 0
	_stuck = 0
	_reverse = 0
	_go = false


## Joga até a fase acabar. `brain.call(t)` roda a cada passo de física.
func play(brain: Callable, limit := 60.0) -> Dictionary:
	var steps := 0
	while results.is_empty() and steps < int(limit * 60.0):
		if watch.is_valid():
			watch.call(steps / 60.0)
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


## Persegue os objetos de pé do grupo; empacou, dá ré; caiu do carro, volta.
func wreck(group: String) -> void:
	var p: Variant = gp.player
	var v: Variant = gp.vehicle
	if p.mode != 6:
		back_to_car()
		return
	hold("interact", 0.0)
	var goal: Node3D = null
	var best := INF
	for node: Node in tree.get_nodes_in_group(group):
		if node.get("is_broken"):
			continue
		var local: Vector3 = v.global_basis.inverse() * ((node as Node3D).global_position - v.global_position)
		# Alvo atrás ou de lado custa a volta.
		var cost := Vector2(local.x, local.z).length() + (16.0 if local.z > -absf(local.x) else 0.0)
		if cost < best:
			best = cost
			goal = node
	_stuck = _stuck + 1 if v.linear_velocity.length() < 0.8 else 0
	if _stuck > 45:
		_reverse = 90
		_stuck = 0
	if _reverse > 0:
		_reverse -= 1
		hold("veh_accel", 0.0)
		hold("veh_brake", 1.0)
		_steer(0.6)
	elif goal:
		drive_to(goal.global_position)


## Levanta, anda até a porta mais perto e entra.
func back_to_car() -> void:
	var v: Variant = gp.vehicle
	var door: Vector3 = v.global_position
	var best := INF
	for d: Node3D in v.seats.doors:
		if d.global_position.distance_to(foot()) < best:
			best = d.global_position.distance_to(foot())
			door = d.global_position
	hold("veh_accel", 0.0)
	hold("veh_brake", 0.0)
	walk_to(door, best > 5.0)
	_blink += 1
	hold("interact", 1.0 if best < 2.0 and _blink % 20 < 3 else 0.0)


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
	# A corrida é de um toque: aperta só quando o estado não é o desejado.
	hold("sprint", 1.0 if sprint != tree.root.get_node("Controls").get("sprinting") else 0.0)
	return to.length()


## Percorre os pontos [x, z] em ordem, pulando beiradas e subindo paredes.
func follow(path: Array) -> void:
	var a: Variant = gp.player
	if _step >= path.size():
		push(Vector3.ZERO)
		return
	var goal := Vector3(path[_step][0], 0, path[_step][1])
	var left := walk_to(goal)
	_blink += 1
	if a.mode != 0 or not a.is_on_floor():
		hold("jump", 1.0 if a.mode == 0 else 0.0)
		return
	if left < 0.7:
		_step += 1
		return
	var at: Vector3 = a.global_position
	var dir := Vector3(goal.x - at.x, 0, goal.z - at.z).normalized()
	var ahead := at + dir * 0.45
	var edge := _ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN).is_empty()
	var wall := not _ray(at + Vector3.UP * 0.55, at + Vector3.UP * 0.55 + dir * 1.15).is_empty()
	# Ombro enganchado numa quina que o raio do centro não vê: pula, como uma pessoa.
	_slow = _slow + 1 if a.locomotion.speed() < 0.6 else 0
	hold("jump", 1.0 if (edge or wall or _slow > 20) and _blink % 4 != 0 else 0.0)


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return gp.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 3))


## Corredor dos martelos, de +X para -X: espera antes de cada golpe e passa logo
## atrás dele, olhando o braço como um jogador faria.
func hammers() -> void:
	var p: Variant = gp.player
	hold("jump", 0.0)
	if p.mode in [4, 5]:
		push(Vector3.LEFT)                     # mexer o analógico levanta
		return
	var at := foot()
	var gate: Variant = null
	for node: Node3D in tree.get_nodes_in_group("prova_martelos"):
		var id := String(node.get("prop_id"))
		if id == "plataforma_movel" or node.global_position.x > at.x + 0.3:
			continue
		if gate == null or node.global_position.x > gate.global_position.x + 0.5 \
				or (absf(node.global_position.x - gate.global_position.x) < 0.5 and absf(node.global_position.z - at.z) < absf(gate.global_position.z - at.z)):
			gate = node
	if gate == null:
		walk_to(Vector3(6.5, 0, -45))
		return
	var ahead: float = at.x - gate.global_position.x
	var arm: Node3D = gate.mechanism.get("_arm")
	if String(gate.prop_id) == "pendulo":
		var lane: float = gate.global_position.z
		var angle := arm.rotation.z
		var leaving := angle * (angle - _arm_last) > 0.0
		_arm_last = angle
		# Acabou de passar pelo meio e está subindo: a hora é esta.
		var open := leaving and absf(angle) > 0.25 and absf(angle) < 0.75
		_go = ahead < 1.9 and (_go or open)
		walk_to(Vector3(gate.global_position.x - (1.5 if _go or ahead > 4.0 else -1.7), 0, lane), _go or ahead > 4.0)
	else:
		var turn := wrapf(arm.rotation.y, 0.0, TAU)
		_go = ahead < 3.9 and (_go or (turn > 0.9 and turn < 1.5))
		# Lado -Z: o braço gira no mesmo sentido em que se anda.
		walk_to(Vector3(gate.global_position.x - (4.0 if _go else -3.6), 0, -47.7))


## Analógico numa direção do mundo.
func push(dir: Vector3) -> void:
	var v := dir.rotated(Vector3.UP, -float(gp.camera.yaw))
	hold("move_right", maxf(v.x, 0.0))
	hold("move_left", maxf(-v.x, 0.0))
	hold("move_back", maxf(v.z, 0.0))
	hold("move_forward", maxf(-v.z, 0.0))
