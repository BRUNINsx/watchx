extends TestBase
## Economia: ritmo da progressão, nenhuma compra inútil, ninguém travado.

const RUNS := 41


func _sim(seed_value: int) -> RefCounted:
	var s: RefCounted = (load("res://tests/fakes/economy_sim.gd") as GDScript).new()
	s.call("setup", root.get_node("Catalog"), seed_value)
	return s


func _median(values: Array[float]) -> float:
	values.sort()
	return values[values.size() / 2]


func t_pace() -> bool:
	var truck: Array[float] = []
	var all: Array[float] = []
	for i in RUNS:
		var s := _sim(i + 1)
		s.call("run", 900.0)
		truck.append(s.get("bought_at").get("veículo picape", 999.0))
		all.append(s.get("minutes"))
		if i == 0:
			for line: String in (s.get("log_lines") as Array).filter(func(l: String) -> bool: return l.contains("fase") or l.contains("veículo")):
				print("    ", line)
	var pick := _median(truck)
	var total := _median(all) / 60.0
	check(pick >= 15.0 and pick <= 25.0, "picape em 15-25 min (mediana %.1f, extremos %.1f a %.1f)" % [pick, truck[0], truck[-1]])
	check(total >= 3.0 and total <= 5.0, "tudo da versão 0.1 em 3-5 h (mediana %.2f, extremos %.2f a %.2f)" % [total, all[0] / 60.0, all[-1] / 60.0])
	# Fase nova sempre à vista: sem deserto no meio. O caminhão é o alvo final e
	# demora mais de propósito (com dezenas de melhorias no caminho).
	var level_gap: Array[float] = []
	var truck_gap: Array[float] = []
	for i in RUNS:
		var s := _sim(100 + i)
		s.call("run", 900.0)
		var bought: Dictionary = s.get("bought_at")
		var last := 0.0
		var worst := 0.0
		for what: String in bought:
			if what.begins_with("fase") or what == "veículo picape":
				worst = maxf(worst, bought[what] - last)
				last = bought[what]
		level_gap.append(worst)
		truck_gap.append(bought["veículo caminhao"] - bought["veículo esportivo"])
	var level_wait := _median(level_gap)
	var truck_wait := _median(truck_gap)
	check(level_wait <= 30.0, "maior espera por fase nova: mediana %.0f min" % level_wait)
	check(truck_wait <= 80.0, "do esportivo ao caminhão: mediana %.0f min" % truck_wait)
	return true


func t_never_stuck() -> bool:
	# Jogador que nunca vence e mal pontua, sem um tostão, só com o que é grátis.
	var rewards: GDScript = load("res://src/career/level_rewards.gd")
	var first: Dictionary = root.get_node("Catalog").call("get_def", "levels", "primeiro_tombo")
	check(int(first.price) == 0 and first.vehicle == "compacto", "a primeira fase é grátis e empresta o carro grátis")
	var pay: Dictionary = rewards.call("compute", first, {"stars": 3, "bonus": []}, false, 0, 120, {})
	check(pay.money >= 30, "perder pontuando quase nada ainda paga (%d)" % pay.money)
	var weak := _sim(7)
	weak.set("talent", 0.35)
	weak.call("run", 240.0)
	check(weak.get("bought_at").has("veículo picape"), "jogador fraco chega à picape (%.0f min)" % weak.get("bought_at").get("veículo picape", -1.0))
	# Em todo estado possível de posse, há uma fase própria que paga.
	for def: Dictionary in root.get_node("Catalog").call("all", "levels"):
		var lost: Dictionary = rewards.call("compute", def, {"stars": 3, "bonus": []}, false, 0, int(def.stars[1]) / 4, {})
		check(lost.money > 0, "%s: derrota ruim paga %d" % [def.id, lost.money])
	return true


func t_no_useless_purchase() -> bool:
	var catalog: Node = root.get_node("Catalog")
	var known := ["engine_torque", "grip", "suspension_stiffness", "brake_force", "armor", "mass", "downforce"]
	var ups: Array = catalog.call("all", "upgrades")
	check(ups.size() == 9, "9 tipos de melhoria")
	for up: Dictionary in ups:
		var ok := (up.tiers as Array).size() == 3
		var before := {}
		var price := 0
		for tier: Dictionary in up.tiers:
			var gain := 0.0
			for key: String in tier.mods:
				ok = ok and known.has(key)
				if key != "mass":
					var step := float(tier.mods[key]) / float(before.get(key, 1.0)) - 1.0
					ok = ok and step >= 0.0
					gain = maxf(gain, step)
			# Menos de 8% ninguém sente dirigindo.
			ok = ok and gain >= 0.08 and int(tier.price) > price
			price = int(tier.price)
			before = tier.mods
		check(ok, "%s: cada nível melhora ao menos 8%% e custa mais" % up.id)
	# Cada fase nova paga mais por minuto do que a anterior, mesmo repetindo.
	var rewards: GDScript = load("res://src/career/level_rewards.gd")
	var last := 0.0
	for def: Dictionary in catalog.call("all", "levels"):
		var pay: Dictionary = rewards.call("compute", def, {"stars": 3, "bonus": []}, true, 3, int(def.stars[1]), {})
		var per_min := float(pay.money) / ((minf(float(def.time) * 0.45, 45.0) + 20.0) / 60.0)
		check(per_min > last, "%s rende mais que a anterior (%.0f/min)" % [def.id, per_min])
		last = per_min
	return true
