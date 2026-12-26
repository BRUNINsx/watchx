extends TestBase
## Pontuação: tipos, combo, retorno decrescente, dinheiro por modo.

const RULES := "res://src/career/score/score_rules.gd"

var game: Node
var events: Node
var profile: Node
var gp: Node
var score: Node
var labels: Array[String] = []


## Partida de verdade no mapa atual. mode: "free" | "sandbox" | "level".
func _play(mode: String) -> void:
	game = root.get_node("Game")
	events = root.get_node("Events")
	profile = root.get_node("Profile")
	if not events.is_connected("score_event", _on_event):
		events.connect("score_event", _on_event)
	(load("res://tests/fakes/match_stub.gd") as GDScript).call("arena", true)
	match mode:
		"free": await game.call("start_free", "vila_tombo", "compacto")
		"sandbox": await game.call("start_sandbox", "vila_tombo")
	gp = game.get("gameplay")
	(load("res://tests/fakes/match_stub.gd") as GDScript).call("swap", gp)
	score = (load("res://src/career/score_system.gd") as GDScript).call("attach", gp)
	await sim(1.6)     # passa do prazo em que o mapa se acomoda
	labels.clear()


func _on_event(label: String, _points: int) -> void:
	labels.append(label)


func _hit(kind: int, speed: float, pos := Vector3.ZERO, tag := &"", source: Node3D = null, other: Node3D = null) -> void:
	var info: RefCounted = (load("res://src/core/impact.gd") as GDScript).call("make", kind, pos, speed, speed * 100.0, source, other)
	info.set("tag", tag)
	events.emit_signal("impact", info)


func t_rules_by_kind() -> bool:
	var rules: GDScript = load(RULES)
	var impact: GDScript = load("res://src/core/impact.gd")
	var kinds := {"VEHICLE": 0, "BODY": 1, "PROP": 2, "PROP_BREAK": 3, "GLASS": 4, "PART_LOST": 5, "LANDING": 6}
	for k: String in kinds:
		var slow: Dictionary = rules.call("from_impact", impact.call("make", kinds[k], Vector3.ZERO, 7.0, 1.0))
		var fast: Dictionary = rules.call("from_impact", impact.call("make", kinds[k], Vector3.ZERO, 22.0, 1.0))
		check(fast.points >= slow.points and slow.points > 0.0 and fast.label != "", "%s pontua e cresce com a velocidade (%.0f -> %.0f)" % [k, slow.points, fast.points])
	var regions := ["cabeca", "pescoco", "coluna", "quadril", "bracos_e", "antebracos_d", "maos_e", "coxas_d", "pernas_e", "pes_d"]
	for r: String in regions:
		var info: RefCounted = impact.call("make", 1, Vector3.ZERO, 10.0, 1.0)
		info.set("tag", StringName(r))
		check(rules.call("from_impact", info).label != "Ai!", "região %s tem rótulo: %s" % [r, rules.call("from_impact", info).label])
	return true


func t_combo_rises_and_expires() -> bool:
	await _play("free")
	for i in 3:
		_hit(3, 12.0, Vector3(i * 13, 0, 0))
		await sim(0.1)
	check(is_equal_approx(score.get("multiplier"), 1.5), "3 fontes diferentes: x1.5 (deu x%.2f)" % score.get("multiplier"))
	await sim(3.3)
	check(score.get("multiplier") == 1.0, "combo expira sem evento novo")
	check(int(score.get("score")) > 0, "pontos ficam")
	check(is_equal_approx(score.call("metric", &"combo"), 1.5), "melhor combo guardado")
	return true


func t_no_infinite_score() -> bool:
	await _play("free")
	# A mesma batida cinco vezes por segundo durante dez minutos.
	var first := 0
	for i in 3000:
		_hit(0, 15.0, Vector3.ZERO, &"", gp.get("vehicle"))
		if i % 5 == 0:
			await physics_frame
		if i == 0:
			await sim(0.3)
			first = score.get("score")
	await sim(4.0)
	var total: int = score.get("score")
	check(first > 0 and total < first * 4, "repetir a mesma batida satura (%d -> %d)" % [first, total])
	score.set("_clock", float(score.get("_clock")) + 120.0)
	_hit(0, 15.0, Vector3.ZERO, &"", gp.get("vehicle"))
	await sim(0.3)
	check(int(score.get("score")) > total, "a fonte volta a valer depois de descansar")
	return true


func t_damage_never_pays_twice() -> bool:
	await _play("free")
	var car: Node3D = gp.get("vehicle")
	events.emit_signal("vehicle_damaged", car, 0.5)
	await sim(0.3)
	var once: int = score.get("score")
	for i in 20:
		events.emit_signal("vehicle_damaged", car, 1.0)
		events.emit_signal("vehicle_damaged", car, 0.5)
	await sim(0.3)
	check(once > 0 and score.get("score") == once, "consertar e bater de novo não rende (%d) %s" % [once, labels])
	events.emit_signal("body_damaged", &"cabeca", 0.6, true)
	events.emit_signal("body_damaged", &"cabeca", 0.4, true)
	await sim(0.3)
	check(score.call("metric", &"fractures") == 1.0, "o mesmo osso só quebra uma vez")
	near(score.call("metric", &"body_damage"), 60.0, 0.1, "dano por região usa o pior valor")
	return true


func t_stunts_and_chain() -> bool:
	await _play("free")
	var player: Node3D = gp.get("player")
	for id: StringName in [&"vault", &"climb", &"wallrun", &"walljump", &"longjump", &"slide", &"roll", &"hang"]:
		events.emit_signal("stunt", player, id, 5.0)
		player.global_position += Vector3(4, 0, 0)
		await sim(0.4)
	check(score.call("metric", &"parkour_chain") == 8.0, "8 manobras seguidas formam corrente de 8")
	check(labels.any(func(l: String) -> bool: return l.begins_with("Parkour x")), "corrente aparece no HUD: %s" % [labels])
	await sim(4.2)
	events.emit_signal("stunt", player, &"flip", 2.0)
	await sim(0.3)
	check(labels.has("Mortal duplo!"), "mortal duplo tem nome próprio")
	check(score.call("metric", &"parkour_chain") == 8.0, "corrente quebra com o tempo")
	var stranger := Node3D.new()
	root.add_child(stranger)
	var before: int = score.get("score")
	events.emit_signal("stunt", stranger, &"vault", 1.0)
	await sim(0.3)
	check(score.get("score") == before, "manobra de outro personagem não pontua")
	stranger.free()
	return true


func t_vehicle_jump_flip_and_drift() -> bool:
	await _play("free")
	var car: RigidBody3D = gp.get("vehicle")
	car.freeze = true
	# Salto de 30 m com um mortal completo no ar, passo a passo.
	for i in 90:
		var t := i / 89.0
		car.global_transform = Transform3D(Basis(Vector3.RIGHT, t * TAU), Vector3(10, sin(t * PI) * 6.0, -30 * t))
		await physics_frame
	await sim(0.4)
	near(score.call("metric", &"car_jump"), 30.0, 5.0, "distância do salto")
	check(score.call("metric", &"car_flips") == 1.0, "mortal do carro contado uma vez")
	check(labels.any(func(l: String) -> bool: return l.begins_with("Salto de")), "salto pontua: %s" % [labels])
	for i in 60:
		car.global_transform = Transform3D(Basis(Vector3.UP, PI / 4), Vector3(10, 0.0, -30 - i * 0.2))
		car.linear_velocity = Vector3(0, 0, -12)
		await physics_frame
	car.linear_velocity = Vector3.ZERO
	await sim(0.6)
	check(score.call("metric", &"drift") > 7.0, "derrapagem medida: %.1f m" % score.call("metric", &"drift"))
	for i in 30:
		car.global_transform = Transform3D(Basis(Vector3.FORWARD, PI * i / 29.0), Vector3(10, 0.8, -42))
		await physics_frame
	await sim(0.3)
	check(labels.has("Capotou!"), "capotagem pontua")
	return true


func t_throw_distance_and_stats() -> bool:
	await _play("free")
	var player: CharacterBody3D = gp.get("player")
	profile.call("reset")
	player.set("mode", 4)   # RAGDOLL
	for i in 60:
		player.velocity = Vector3(0, 0, -15)
		player.global_position = Vector3(-20, 0.1 + sin(i / 59.0 * PI) * 5.0, -i * 0.25)
		await physics_frame
	player.velocity = Vector3.ZERO
	await sim(1.0)
	near(score.call("metric", &"throw"), 14.75, 1.0, "distância do arremesso")
	check(labels.any(func(l: String) -> bool: return l.begins_with("Arremesso de")), "arremesso pontua: %s" % [labels])
	check(labels.has("Voo livre"), "tempo no ar pontua")
	score.call("bank")
	near(profile.call("stat", "max_throw"), 14.75, 1.0, "recorde de arremesso no perfil")
	return true


func t_money_by_mode() -> bool:
	await _play("free")
	profile.call("reset")
	var before: int = profile.call("money")
	for i in 8:
		_hit(3, 20.0, Vector3(i * 13, 0, 0))
	await sim(0.3)
	check(profile.call("money") == before, "passeio livre não paga durante a tentativa")
	var points: int = score.get("score")
	gp.call("restart")
	var paid := int(profile.call("money")) - before
	check(paid == int(points * 0.02) and paid > 0, "paga ao encerrar: %d pontos -> %d" % [points, paid])
	check(score.get("score") == 0 and score.get("multiplier") == 1.0, "reinício limpa a tentativa")
	gp.call("restart")
	check(profile.call("money") == before + paid, "não paga duas vezes")
	await _play("sandbox")
	before = profile.call("money")
	_hit(3, 20.0)
	await sim(0.3)
	check(int(score.get("score")) > 0, "Sandbox também pontua")
	gp.call("restart")
	check(profile.call("money") == before, "Sandbox não rende dinheiro")
	return true


func t_explosoes_e_carro_voador() -> bool:
	await _play("free")
	var fake: GDScript = load("res://tests/fakes/fake_vehicle.gd")
	var cars: Array[Node3D] = []
	for i in 3:
		var c: Node3D = fake.new()
		c.add_to_group("vehicles")
		gp.get("world").add_child(c)
		c.global_position = Vector3(i * 20, 0.6, 40)
		cars.append(c)
	for c in cars:
		_hit(3, 30.0, c.global_position, &"explosao", c)
		await sim(0.4)
	check(labels.any(func(l: String) -> bool: return l.begins_with("Carro explodiu!")), "carro explodido pontua: %s" % [labels])
	check(labels.has("Reação em cadeia x3"), "cadeia de três")
	near(score.call("metric", &"cars_exploded"), 3, 0, "conta carros explodidos")
	await sim(1.0)
	labels.clear()
	var car: Node3D = cars[0]
	_hit(3, 30.0, car.global_position + Vector3(2, 0, 0), &"explosao")
	var from := car.global_position
	for i in 90:
		var t := i / 89.0
		car.global_position = from + Vector3(-40.0 * t, sin(t * PI) * 9.0, 0)
		await physics_frame
		if i == 45:
			check(score.call("blast_pending"), "no ar, a tentativa espera")
	await sim(0.3)
	check(labels.any(func(l: String) -> bool: return l.begins_with("Carro voador")), "distância do carro pontua: %s" % [labels])
	near(score.call("metric", &"car_flight"), 40.0, 3.0, "mediu o voo")
	check(not score.call("blast_pending"), "pousou, acabou a espera")
	return true
