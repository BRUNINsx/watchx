extends TestBase
## A carreira inteira, do perfil zerado à última fase: um robô joga pelas ações
## do InputMap, no mapa de verdade, e compra cada fase com o que ganhou, usando
## só os botões das telas.

const TRIES := 4          ## repetições até juntar o preço da próxima
const ROOFS := [[-5, 48.5], [5.5, 48.5], [11, 48.5], [22, 48.5], [34, 48.5], [48.2, 48.5], [59.5, 50], [58.5, 55], [58.5, 66],
	[54, 70.5], [42.5, 70.5], [29, 70.5], [14.5, 70.5], [-8.5, 70.5]]

var bot: Variant
var game: Node
var profile: Node
var _straight := true
var _brains: Variant               ## fases dos mapas novos (tests/fakes/level_brains.gd)


func t_whole_career_from_zero() -> bool:
	game = root.get_node("Game")
	profile = root.get_node("Profile")
	profile.call("reset")
	bot = (load("res://tests/robot.gd") as GDScript).new(self)
	_brains = (load("res://tests/fakes/level_brains.gd") as GDScript).new(bot)
	var catalog := root.get_node("Catalog")
	# Fase de mapa que ainda não entrou no jogo fica para quando ele entrar.
	var ids: Array = (catalog.call("ids", "levels") as Array).filter(func(id: String) -> bool:
		return catalog.call("has", "maps", catalog.call("get_def", "levels", id).map))
	await game.call("goto_menu", "career")
	for i in ids.size():
		var id: String = ids[i]
		if not await _start_from_menu(id):
			return true
		var next: String = ids[i + 1] if i + 1 < ids.size() else ""
		var price := int(root.get_node("Catalog").call("get_def", "levels", next).get("price", 0)) if next else 0
		if not await _play_until_rich(id, price):
			return true
		var want := "Próximo ensaio" if next or catalog.call("ids", "levels").back() != id else "Menu"
		check(await _press(bot.gp.hud.result, want), "%s: botão '%s' no resultado" % [id, want])
		await _settle()
		check(current_scene.name == "MainMenu", "%s: volta à carreira" % id)
	check(profile.get("data").stats.get("levels_won", 0) >= ids.size(), "estatística conta as vitórias")
	return true


## Na lista: escolhe, compra se preciso e começa.
func _start_from_menu(id: String) -> bool:
	var menu: Variant = current_scene
	var screen: Variant = menu.screen
	(screen._rows[id] as Button).pressed.emit()
	if not profile.call("owns", "levels", id):
		var before: int = profile.call("money")
		await _press(screen, "Liberar")
		await sim(0.2)
		check(profile.call("owns", "levels", id) and int(profile.call("money")) < before, "%s: comprada com o dinheiro ganho" % id)
	check(await _press(menu.screen, "Começar"), "%s: começa pela ficha" % id)
	await _settle()
	var ok: bool = game.call("is_playing") and game.get("session").get("level", "") == id
	check(ok, "%s: a fase abriu" % id)
	return ok


## Joga e repete (pelo botão) até vencer e ter dinheiro para a próxima.
func _play_until_rich(id: String, price: int) -> bool:
	var won := false
	for i in TRIES:
		_straight = true
		bot.attach()
		var before: int = profile.call("money")
		_brains.reset()
		var brain := Callable(_brains, id) if _brains.has(id) else Callable(self, "_" + id)
		var r: Dictionary = await bot.play(brain, 145.0)      # a fase mais longa tem 120 s, mais o pouso
		check(not r.is_empty(), "%s: a tentativa acaba sozinha (%.0f s)" % [id, bot.ended_at])
		if r.is_empty():
			return false
		print("       %s: venceu=%s estrelas=%d pontos=%d dinheiro=%d em %.0f s" % [id, r.won, r.stars, r.score, r.money, bot.ended_at])
		won = won or r.won
		await sim(1.0)
		check(bot.gp.hud.result.visible, "%s: resultado na tela" % id)
		check(int(profile.call("money")) - before == r.money, "%s: o dinheiro entra no perfil" % id)
		if won and int(profile.call("money")) >= price:
			check(profile.get("data").levels[id].stars >= 1, "%s: vencida e com estrela" % id)
			return true
		if i + 1 < TRIES:
			check(await _press(bot.gp.hud.result, "Repetir"), "%s: repetir" % id)
			await sim(0.3)
	check(false, "%s: venceu=%s, mas %d não paga %d depois de %d tentativas" % [id, won, profile.call("money"), price, TRIES])
	return false


func _press(where: Node, text: String) -> bool:
	for b: Node in where.find_children("*", "BaseButton", true, false):
		var label: String = b.get("text") if b is Button else ""
		if label.begins_with(text) and (b as Control).is_visible_in_tree() and not (b as BaseButton).disabled:
			(b as BaseButton).pressed.emit()
			await process_frame
			return true
	return false


func _settle() -> void:
	await process_frame
	while game.get("_busy"):
		await process_frame
	await sim(0.1)


# --- Um jeito simples de jogar cada fase ----------------------------------------------

func _primeiro_tombo(t: float) -> void:
	if bot.gp.player.mode == 6:
		bot.drive_to(Vector3(-80, 0, 44))
	else:
		bot.release()
		bot.hold("interact", 1.0 if t > 0.5 and t < 3.0 else 0.0)


func _escadaria(t: float) -> void:
	var z: float = bot.foot().z
	if bot.gp.player.mode == 0:
		bot.walk_to(Vector3(-39.6, 0, -9))
		bot.hold("jump", float(int(t * 2) % 2) if z > -46 and z < -20 else 0.0)
		bot.hold("ragdoll", 1.0 if z > -44 and t < 12.0 else 0.0)
	elif t > 8.0:
		bot.push(Vector3.BACK)
	else:
		bot.release()


func _boliche(t: float) -> void:
	if bot.gp.player.mode == 6 and t < 12.0:
		bot.drive_to(Vector3(90, 0, -86))
	else:
		bot.release()


func _telhados(_t: float) -> void:
	bot.follow(ROOFS)


func _grande_salto(t: float) -> void:
	if bot.gp.player.mode == 6 and t < 14.0:
		bot.drive_to(Vector3(-20, 0, 124))
	else:
		bot.release()


## Atravessa o muro e a pilha em linha reta, depois caça o que sobrou.
func _demolicao(t: float) -> void:
	var car: Node3D = bot.gp.vehicle
	if bot.gp.mode.runner.goal_time >= 0.0:
		bot.release()
	elif bot.gp.player.mode == 6 and _straight:
		bot.drive_to(Vector3(130, 0, -16))
		_straight = car.global_position.x < 119.0 and t < 14.0
	else:
		bot.wreck("alvo_demolicao")


func _martelos(_t: float) -> void:
	bot.hammers()


func _engavetamento(_t: float) -> void:
	if bot.gp.player.mode == 6:
		bot.drive_to(Vector3(60, 0, 95))
	else:
		bot.release()
