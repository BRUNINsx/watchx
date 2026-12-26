extends TestBase
## As fases dos mapas novos, jogadas pelo robô no mapa de verdade. Fase cujo
## mapa ainda não existe é só listada.

const NEW_FROM := 8          ## as oito primeiras são da Vila (test_playthrough)
const TRIES := 3


func t_fases_novas_dao_para_vencer() -> bool:
	var catalog: Node = root.get_node("Catalog")
	var bot: Variant = (load("res://tests/robot.gd") as GDScript).new(self)
	var brains: Variant = (load("res://tests/fakes/level_brains.gd") as GDScript).new(bot)
	var ids: Array = catalog.call("ids", "levels")
	for i in range(NEW_FROM, ids.size()):
		var id: String = ids[i]
		var only := OS.get_environment("FASE")
		if only != "" and only != id:
			continue
		if not catalog.call("has", "maps", catalog.call("get_def", "levels", id).map):
			print("    aguardando mapa: ", id)
			continue
		if not brains.has(id):
			check(false, "%s: sem robô" % id)
			continue
		bot.trace = only != ""
		var won := false
		for k in TRIES:
			brains.reset()
			await bot.open(id)
			var r: Dictionary = await bot.play(Callable(brains, id), 190.0)
			check(not r.is_empty(), "%s: a tentativa acaba sozinha (%.0f s)" % [id, bot.ended_at])
			if r.is_empty():
				break
			var extras: Array = (r.objectives as Array).filter(func(o: Dictionary) -> bool: return o.done).map(func(o: Dictionary) -> String: return o.label)
			print("       %s: venceu=%s estrelas=%d pontos=%d dinheiro=%d em %.0f s %s" % [id, r.won, r.stars, r.score, r.money, bot.ended_at, extras])
			print("       ", bot.gp.mode.score.metrics)
			won = won or r.won
			if won:
				break
		check(won, "%s: o robô vence em até %d tentativas" % [id, TRIES])
	return true
