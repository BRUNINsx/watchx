class_name LevelResult
extends RefCounted
## Fecha uma tentativa: decide vitória, estrelas e medalha, atualiza o perfil,
## paga e devolve o resultado do contrato (`Events.level_finished`).


static func settle(runner: LevelRunner) -> Dictionary:
	var def := runner.def
	var points := runner.score.score
	var won := true
	var bonuses := {}
	var rows: Array[Dictionary] = []
	var optional_total := 0
	var optional_done := 0
	for o: Objective in runner.objectives:
		if o.is_main() and not o.done:
			won = false
	var record := _record(runner.level_id)
	for o: Objective in runner.objectives:
		# Secreto é descoberta: vale mesmo sem vencer. Secundário só com vitória.
		if o.secret:
			if o.done:
				bonuses[o.id] = o.bonus
				record["secret"] = true
		elif o.optional:
			optional_total += 1
			if o.done and won:
				optional_done += 1
				bonuses[o.id] = o.bonus
		if not o.secret or o.done:
			rows.append({"label": o.text(), "done": o.done, "optional": o.optional, "secret": o.secret})
	var stars := LevelRewards.stars_for(def, won, points)
	var medal := LevelRewards.medal_for(won, stars, optional_total, optional_done)
	var pay := LevelRewards.compute(def, record, won, stars, points, bonuses)
	var new_best := points > int(record.best)
	record["plays"] = int(record.plays) + 1
	record["best"] = maxi(int(record.best), points)
	record["stars"] = maxi(int(record.stars), stars)
	record["bonus"] = (record.get("bonus", []) as Array) + pay.paid
	if LevelRewards.MEDALS.find(medal) > LevelRewards.MEDALS.find(String(record.get("medal", ""))):
		record["medal"] = medal
	Profile.add_stat("attempts", 1)
	if won:
		Profile.add_stat("levels_won", 1)
	Profile.add_money(pay.money)
	Profile.mark_dirty()
	return {
		"level": runner.level_id, "won": won, "score": points, "stars": stars, "objectives": rows,
		"money": pay.money, "best": record.best, "new_best": new_best, "next_level": next_level(runner.level_id),
		"medal": medal, "money_lines": pay.lines, "star_scores": def.get("stars", []),
		"time": runner.time, "best_combo": runner.score.metric(&"combo"),
	}


## Próxima da lista, mesmo que ainda precise ser comprada. "" na última.
static func next_level(id: String) -> String:
	var ids := Catalog.ids("levels")
	var i := ids.find(id)
	return ids[i + 1] if i >= 0 and i + 1 < ids.size() else ""


static func _record(id: String) -> Dictionary:
	return (Profile.data.levels as Dictionary).get_or_add(id, {"best": 0, "stars": 0, "plays": 0, "secret": false})
