extends TestBase
## Fases: cada tipo de objetivo ganha e perde, estrelas, recompensa única,
## fim automático e reinício limpo.

var game: Node
var events: Node
var profile: Node
var gp: Node
var runner: Node
var score: Node
var results: Array[Dictionary] = []


func _open(level := "primeiro_tombo") -> void:
	game = root.get_node("Game")
	events = root.get_node("Events")
	profile = root.get_node("Profile")
	if not events.is_connected("level_finished", _on_finished):
		events.connect("level_finished", _on_finished)
	await game.call("start_level", level)
	gp = game.get("gameplay")
	runner = gp.get("mode").get("runner")
	score = gp.get("mode").get("score")
	(load("res://tests/fakes/match_stub.gd") as GDScript).call("swap", gp)
	results.clear()


func _on_finished(result: Dictionary) -> void:
	results.append(result)


## Fase de mentira com um objetivo principal.
func _level(objective: Dictionary, extra := {}) -> void:
	score.call("begin")
	gp.get("player").set("mode", 0)
	var def := {"objectives": [objective], "stars": [0, 1000, 5000], "reward": 1000, "end": "goal", "time": 30}
	def.merge(extra, true)
	runner.call("begin", "teste", def)


func _zone(id: String) -> Area3D:
	var z: Area3D = (load("res://src/world/zone_trigger.gd") as GDScript).new()
	z.set("zone_id", StringName(id))
	gp.add_child(z)
	return z


func _target(group: String, pos: Vector3) -> RigidBody3D:
	var p: RigidBody3D = (load("res://src/world/prop.gd") as GDScript).new()
	p.freeze = true
	p.add_to_group(group)
	gp.get("world").add_child(p)
	p.global_position = pos
	return p


## Joga a fase com e sem a ação e confere vitória e derrota.
func _win_and_lose(kind: String, objective: Dictionary, action: Callable, extra := {}) -> void:
	_level(objective, extra)
	await sim(0.4)
	runner.call("finish_now")
	check(results.size() == 1 and not results[0].won and results[0].stars == 0, "%s: sem cumprir, perde" % kind)
	results.clear()
	_level(objective, extra)
	await sim(0.2)
	await action.call()
	await sim(1.8)
	if runner.get("running"):
		runner.call("finish_now")
	check(results.size() == 1 and results[0].won and results[0].objectives[0].done, "%s: cumprindo, vence" % kind)
	results.clear()


func t_metric_objectives() -> bool:
	await _open()
	var player: Node3D = gp.get("player")
	await _win_and_lose("score", {"type": "score", "target": 100}, func() -> void: score.call("award", "x", "Teste", 200.0))
	await _win_and_lose("combo", {"type": "combo", "target": 1.5}, func() -> void:
		for i in 3:
			score.call("award", "k%d" % i, "Teste", 100.0))
	await _win_and_lose("body_damage", {"type": "body_damage", "target": 120}, func() -> void:
		events.emit_signal("body_damaged", &"cabeca", 0.7, false)
		events.emit_signal("body_damaged", &"pernas_e", 0.6, false))
	await _win_and_lose("fractures", {"type": "fractures", "target": 2}, func() -> void:
		events.emit_signal("body_damaged", &"cabeca", 1.0, true)
		events.emit_signal("body_damaged", &"pernas_e", 1.0, true))
	await _win_and_lose("distance car", {"type": "distance", "of": "car", "target": 20}, func() -> void: score.call("metric_max", &"car_jump", 22.0))
	await _win_and_lose("distance body", {"type": "distance", "of": "body", "target": 20}, func() -> void: score.call("metric_max", &"throw", 22.0))
	await _win_and_lose("metric", {"type": "metric", "metric": "speed", "target": 90}, func() -> void: score.call("metric_max", &"speed", 95.0))
	await _win_and_lose("hit", {"type": "hit", "speed": 8}, func() -> void:
		var info: RefCounted = (load("res://src/core/impact.gd") as GDScript).call("make", 0, Vector3.ZERO, 12.0, 100.0, gp.get("vehicle"))
		events.emit_signal("impact", info))
	await _win_and_lose("enter", {"type": "enter"}, func() -> void: player.set("mode", 6))
	return true


func t_zone_objectives() -> bool:
	await _open()
	var a := _zone("za")
	var b := _zone("zb")
	var player: Node3D = gp.get("player")
	await _win_and_lose("zone", {"type": "zone", "zone": "za"}, func() -> void: a.emit_signal("body_entered", player))
	await _win_and_lose("zones", {"type": "zones", "zones": ["za", "zb"]}, func() -> void:
		a.emit_signal("body_entered", player)
		b.emit_signal("body_entered", player))
	_level({"type": "zones", "zones": ["za", "zb"]})
	b.emit_signal("body_entered", player)
	a.emit_signal("body_entered", player)
	await sim(0.3)
	check(is_equal_approx(runner.get("objectives")[0].progress, 0.5), "fora de ordem não conta")
	_level({"type": "zone", "zone": "za", "who": "foot"})
	a.emit_signal("body_entered", gp.get("vehicle"))
	await sim(0.2)
	check(not runner.get("objectives")[0].done, "zona só a pé ignora o carro")
	check((a.get("entered") as Signal).get_connections().size() == 1, "tentativas antigas soltaram a zona")
	return true


func t_target_objectives() -> bool:
	await _open()
	var made: Array[RigidBody3D] = []
	for i in 4:
		made.append(_target("alvo_teste", Vector3(i * 3, 1, 20)))
	await _win_and_lose("targets knock", {"type": "targets", "group": "alvo_teste", "action": "knock", "count": 2}, func() -> void:
		made[0].global_basis = Basis(Vector3.RIGHT, 1.2)
		made[1].global_position += Vector3(3, 0, 0))
	await _win_and_lose("targets break", {"type": "targets", "group": "alvo_teste", "action": "break", "count": 0}, func() -> void:
		for p: RigidBody3D in made:
			p.queue_free())
	return true


func t_passive_objectives() -> bool:
	await _open()
	var quick := [{"type": "score", "target": 100}, {"type": "time_limit", "seconds": 1.0, "optional": true, "bonus": 50}]
	_level({}, {"objectives": quick})
	score.call("award", "x", "Teste", 200.0)
	await sim(2.0)
	check(results.size() == 1 and results[0].objectives[1].done, "tempo: dentro do limite cumpre")
	results.clear()
	_level({}, {"objectives": quick})
	await sim(1.3)
	score.call("award", "x", "Teste", 200.0)
	await sim(2.0)
	check(results.size() == 1 and results[0].won and not results[0].objectives[1].done, "tempo: atrasado vence sem o extra")
	results.clear()

	var careful := [{"type": "score", "target": 100}, {"type": "survive", "max_falls": 0}]
	_level({}, {"objectives": careful})
	score.call("award", "x", "Teste", 200.0)
	await sim(2.0)
	check(results.size() == 1 and results[0].won, "sobreviver: sem cair vence")
	results.clear()
	_level({}, {"objectives": careful})
	gp.get("player").set("mode", 4)
	await sim(0.4)
	check(results.size() == 1 and not results[0].won, "sobreviver: cair encerra a fase na hora")
	results.clear()
	_level({"type": "survive", "max_falls": 0, "seconds": 1.0})
	await sim(2.6)
	check(results.size() == 1 and results[0].won, "resistir por tempo vence")
	results.clear()

	for id: String in ["compacto", "caminhao"]:
		_level({}, {"objectives": [{"type": "score", "target": 100}, {"type": "vehicle", "vehicle": id, "optional": true}]})
		score.call("award", "x", "Teste", 200.0)
		await sim(2.0)
		check(results.size() == 1 and results[0].objectives[1].done == (id == "compacto"), "veículo certo: %s" % id)
		results.clear()
	return true


func t_secret_is_hidden_until_found() -> bool:
	await _open()
	var lists: Array = []
	var watch := func(l: Array) -> void: lists.append(l)
	events.connect("objectives_changed", watch)
	var defs := [{"type": "score", "target": 100000}, {"type": "metric", "id": "s", "metric": "speed", "target": 90, "label": "Segredo", "secret": true, "bonus": 70}]
	_level({}, {"objectives": defs})
	await sim(0.3)
	check(lists.back()[1].label == "???", "secreto aparece como ???")
	score.call("metric_max", &"speed", 99.0)
	await sim(0.4)
	check(lists.back()[1].label == "Segredo" and lists.back()[1].done, "revela ao cumprir")
	runner.call("finish_now")
	check(not results[0].won and profile.get("data").levels.teste.secret, "vale mesmo perdendo a fase")
	events.disconnect("objectives_changed", watch)
	return true


func t_stars_and_reward_once() -> bool:
	await _open()
	profile.call("reset")
	var defs := [{"type": "score", "target": 100}, {"type": "metric", "id": "v", "metric": "speed", "target": 90, "optional": true, "bonus": 70}]
	var paid: Array[int] = []
	for points: float in [200.0, 200.0, 6000.0, 6000.0]:
		_level({}, {"objectives": defs})
		score.call("award", "x", "Teste", points)
		score.call("metric_max", &"speed", 99.0)
		var before: int = profile.call("money")
		await sim(2.0)
		paid.append(int(profile.call("money")) - before)
		check(results.back().money == paid.back(), "resultado informa o que pagou (%d)" % paid.back())
	check(results[0].stars == 1 and results[2].stars == 3, "estrelas pela pontuação")
	check(results[0].medal == "prata" and results[2].medal == "ouro", "medalhas")
	check(paid[0] == 1000 + 20 + 70, "1ª vitória: estrela + extra + desempenho")
	check(paid[1] == 250 + 20, "repetir paga só a taxa de repetição")
	check(paid[2] == 500 + 750 + 500, "2ª e 3ª estrelas pagam uma vez, sem repetir a 1ª")
	check(paid[3] == 250 + 500, "depois de tudo, volta à repetição")
	check(results[0].new_best and not results[1].new_best, "recorde só quando supera")
	var record: Dictionary = profile.get("data").levels.teste
	check(record.stars == 3 and record.plays == 4 and record.best == results[2].score, "perfil guarda estrelas, recorde e tentativas")
	return true


func t_ends_by_itself() -> bool:
	var stub: GDScript = load("res://tests/fakes/match_stub.gd")
	stub.call("arena", true)
	await _open()
	stub.call("arena", false)
	_level({"type": "score", "target": 1000000}, {"end": "rest", "time": 60})
	await sim(4.0)
	check(runner.get("running"), "parado sem ter feito nada: não encerra")
	score.call("award", "x", "Teste", 200.0)
	await sim(1.0)
	gp.get("player").set("velocity", Vector3(3, 0, 0))
	await sim(3.0)
	check(runner.get("running"), "em movimento: continua")
	gp.get("player").set("velocity", Vector3.ZERO)
	await sim(2.8)
	check(runner.get("running"), "principais por cumprir: dá tempo de levantar e tentar de novo")
	await sim(3.5)
	check(results.size() == 1 and not results[0].won, "tudo quieto por 6 s sem cumprir: encerra")
	results.clear()
	_level({"type": "score", "target": 100}, {"end": "rest", "time": 60})
	score.call("award", "x", "Teste", 200.0)
	await sim(3.4)
	check(results.size() == 1 and results[0].won, "cumpriu e tudo quieto por 2,5 s: encerra")
	results.clear()
	_level({"type": "score", "target": 1000000}, {"time": 2})
	await sim(2.2)
	check(results.size() == 1 and not results[0].won, "tempo esgotado encerra")
	return true


func t_restart_is_clean() -> bool:
	await _open("engavetamento")
	var world: Node = gp.get("world")
	gp.call("restart")       # daqui em diante só há corpos de verdade
	await sim(0.2)
	var nodes := world.get_child_count()
	score.call("award", "x", "Teste", 200.0)
	await sim(0.5)
	check(int(score.get("score")) > 0, "pontuou")
	gp.call("restart")
	await sim(0.2)
	nodes = world.get_child_count()
	for i in 5:
		gp.call("restart")
		await sim(0.2)
	check(world.get_child_count() == nodes, "reiniciar 5 vezes não acumula nós (%d -> %d)" % [nodes, world.get_child_count()])
	check(score.get("score") == 0 and score.get("active") and runner.get("running"), "pontuação zerada e fase valendo")
	check(float(runner.get("time")) < 0.5, "relógio zerado")
	runner.call("finish_now")
	check(not score.get("active"), "depois do fim nada pontua")
	gp.call("restart")
	check(score.get("active") and runner.get("running"), "reiniciar depois do resultado funciona")
	return true


func t_level_data() -> bool:
	var catalog: Node = root.get_node("Catalog")
	var types: Dictionary = (load("res://src/career/objectives/objective.gd") as GDScript).get_script_constant_map().SCRIPTS
	var next: GDScript = load("res://src/career/level_result.gd")
	var levels: Array = catalog.call("all", "levels")
	check(levels.size() == 14, "14 fases")
	var last_price := -1
	for def: Dictionary in levels:
		var ok := def.has_all(["name", "desc", "map", "spawn", "reward", "stars", "objectives", "difficulty"])
		ok = ok and int(def.price) > last_price and (def.stars as Array).size() == 3 and def.stars[1] < def.stars[2]
		last_price = int(def.price)
		var mains := 0
		var extras := 0
		var secrets := 0
		var ids := {}
		for o: Dictionary in def.objectives:
			ok = ok and types.has(o.type) and String(o.get("label", "")) != ""
			ids[o.get("id", o.type)] = true
			if o.get("secret", false):
				secrets += 1
			elif o.get("optional", false):
				extras += 1
			else:
				mains += 1
		ok = ok and mains >= 1 and extras == 2 and secrets == 1 and ids.size() == (def.objectives as Array).size()
		check(ok, "%s bem formada (%d principais)" % [def.id, mains])
	check(next.call("next_level", "primeiro_tombo") == "escadaria" and next.call("next_level", "trilha_gelo") == "", "próxima fase em ordem")
	return true


## Cada nome que a fase pede existe no mapa. Fase de mapa que ainda não chegou
## só é listada: o teste passa a valer sozinho quando o mapa entrar.
func t_fases_cabem_nos_mapas() -> bool:
	if current_scene:
		current_scene.free()      # a partida do teste anterior não pode bater nestes mapas
	var catalog: Node = root.get_node("Catalog")
	var maps := {}
	for def: Dictionary in catalog.call("all", "levels"):
		var scene := String((catalog.call("get_def", "maps", def.map) as Dictionary).get("scene", ""))
		if scene == "" or not ResourceLoader.exists(scene):
			print("    aguardando o mapa '%s': fase %s" % [def.map, def.id])
			continue
		if not maps.has(def.map):
			var map: Node = (load(scene) as PackedScene).instantiate()
			root.add_child(map)
			await sim(0.2)
			var zones := {}
			for a: Node in map.find_children("*", "Area3D", true, false):
				if a.get("zone_id") != null:
					zones[String(a.get("zone_id"))] = true
			var spots := {}
			for m: Node in map.find_children("*", "Marker3D", true, false):
				for g: StringName in m.get_groups():
					spots[String(g)] = int(spots.get(String(g), 0)) + 1
			var targets := {}
			for def2: Dictionary in catalog.call("all", "levels"):
				for o: Dictionary in def2.objectives:
					if o.type == "targets":
						targets[o.group] = get_nodes_in_group(o.group).filter(func(n: Node) -> bool: return map.is_ancestor_of(n)).size()
			maps[def.map] = [zones, spots, targets]
			map.free()
		var have: Array = maps[def.map]
		var missing: Array[String] = []
		if not have[1].has("spawn_" + String(def.spawn)):
			missing.append("spawn_" + String(def.spawn))
		if def.has("traffic") and not have[1].has("spawn_transito"):
			missing.append("spawn_transito")
		for o: Dictionary in def.objectives:
			for z: String in o.get("zones", [o.zone] if o.has("zone") else []):
				if not have[0].has(z):
					missing.append(z)
			if o.type == "targets" and int(have[2].get(o.group, 0)) < maxi(int(o.count), 1):
				missing.append("%s (%d)" % [o.group, have[2].get(o.group, 0)])
		check(missing.is_empty(), "%s: nomes no mapa %s %s" % [def.id, def.map, missing])
	return true
