extends RefCounted
## Um jeito simples de jogar cada fase dos mapas novos, só com as ações do
## InputMap (tests/robot.gd). `brain(t)` roda a cada passo.

const RACHA := [[-148, 59], [-130, 68], [-111, 72], [-91, 70], [-71, 66], [-51, 68], [-33, 75], [-14, 82], [4, 90], [23, 97], [42, 103],
	[62, 104], [82, 101], [102, 97], [121, 91], [139, 83], [152, 69], [158, 49], [160, 30], [156, 10], [154, -10], [151, -30], [144, -48], [134, -66],
	[118, -75], [104, -62], [103, -38], [98, -15], [84, -2.5], [66, -2], [20, -2], [-60, -2], [-145, -2]]

var bot: Variant
var _at := 0


func _init(robot: Variant) -> void:
	bot = robot


func has(id: String) -> bool:
	return has_method(id)


func reset() -> void:
	_at = 0


## Segue pontos [x, z] freando antes de curva fechada.
func _track(path: Array, top: float) -> void:
	if bot.gp.player.mode != 6:
		bot.back_to_car()
		return
	bot.hold("interact", 0.0)
	var car: Node3D = bot.gp.vehicle
	var pos := car.global_position
	while _at < path.size() - 1 and Vector2(path[_at][0] - pos.x, path[_at][1] - pos.z).length() < 9.0:
		_at += 1
	var to := Vector3(path[_at][0], 0, path[_at][1])
	var local := car.global_basis.inverse() * (to - pos)
	var bend := absf(atan2(local.x, -local.z))
	var speed: float = car.linear_velocity.length()
	var limit := lerpf(top, 7.0, clampf(bend * 1.6, 0.0, 1.0))
	bot.drive_to(to, 1.0 if speed < limit else 0.0, 0.7 if speed > limit * 1.25 else 0.0)


func racha_seco(_t: float) -> void:
	_track(RACHA, 21.0)


func canion(t: float) -> void:
	if bot.gp.player.mode == 6 and t < 14.0:
		bot.drive_to(Vector3(110, 0, -55))
	else:
		bot.release()


# A serra ainda não tinha mapa quando isto foi escrito: vai direto às zonas
# combinadas. Se o percurso pedir curva entre elas, trocar por pontos.

## Três barris e depois os carros parados, de pancada em pancada.
func destruicao(_t: float) -> void:
	if not bot.gp.mode.runner.goal_time >= 0.0:
		bot.wreck("alvo_arena")
		return
	for car: Node in bot.tree.get_nodes_in_group("vehicles"):
		if car == bot.gp.vehicle or car.get("exploded") == true:
			car.remove_from_group("presa")
		else:
			car.add_to_group("presa")
	bot.wreck("presa")


func aro_fogo(t: float) -> void:
	var goal := _zones(["arena_pouso"])
	if bot.gp.player.mode == 6 and t < 16.0 and not goal.is_empty():
		bot.drive_to(Vector3(goal[0][0], 0, goal[0][1]))
	else:
		bot.release()


func descida_gelada(_t: float) -> void:
	_track(_zones(["neve_1", "neve_2", "neve_3", "neve_4", "neve_fim"]), 15.0)


func trilha_gelo(_t: float) -> void:
	bot.follow(_zones(["gelo_1", "gelo_2", "gelo_3", "gelo_4", "gelo_5", "gelo_6", "gelo_fim"]))


## Centro [x, z] das zonas, na ordem pedida.
func _zones(ids: Array) -> Array:
	var spots := {}
	for a: Node3D in bot.gp.map.find_children("*", "Area3D", true, false):
		if a.get("zone_id") != null:
			spots[String(a.get("zone_id"))] = [a.global_position.x, a.global_position.z]
	return ids.filter(func(id: String) -> bool: return spots.has(id)).map(func(id: String) -> Array: return spots[id])
