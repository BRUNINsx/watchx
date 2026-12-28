extends TestBase
## Trânsito na cidade: regra de cruzamento, nenhuma batida entre NPCs, nada trava.

func _spot() -> Vector3:
	return RoadNet.load_map("cidade").spots["exame_1"].origin


func _seed() -> int:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			return int(a.get_slice("=", 1))
	return 7


func t_regras_e_batidas() -> bool:
	var r: Variant = load("res://tests/traffic_rig.gd").new()
	await r.open(self, "cidade", _spot(), 1.0, -1.0, _seed())
	print("  carros: ", r.traffic.count(), " alvo ", r.traffic.target())
	var t0 := Time.get_ticks_msec()
	await r.run(300.0)
	print("  %.2f ms por passo; %.1f km rodados; %d freadas fortes; maior espera %.0f s (%s)" % [(Time.get_ticks_msec() - t0) / 18000.0, r.travelled / 1000.0, r.hard, r.longest, r.stuck])
	check(r.traffic.count() >= int(r.traffic.target() * 0.8), "a rua fica povoada (%d)" % r.traffic.count())
	check(r.traffic.count() <= r.traffic.target(), "a contagem respeita a densidade")
	check(r.hits.is_empty(), "zero batidas entre NPCs %s" % str(r.hits.slice(0, 5)))
	check(r.red.is_empty(), "ninguém avança o vermelho %s" % str(r.red.slice(0, 4)))
	check(r.ran_stop.is_empty(), "todos param no Pare %s" % str(r.ran_stop.slice(0, 4)))
	check(r.travelled / 300.0 / maxf(r.traffic.target(), 1) > 1.8, "o trânsito anda (média %.1f m/s)" % (r.travelled / 300.0 / r.traffic.target()))
	check(r.longest < 100.0, "ninguém fica travado (%.0f s)" % r.longest)
	check(r.hard < 60, "freadas acima de 3,2 m/s² são exceção (%d)" % r.hard)
	await r.close()
	return true


func t_densidade() -> bool:
	for level: float in [0.0, 0.4]:
		var r: Variant = load("res://tests/traffic_rig.gd").new()
		await r.open(self, "cidade", _spot(), level)
		var g: StringName = &"J12A"
		var seen := {}
		await r.run(45.0, func(_dt: float) -> void: seen[r.session.net.light(g)] = true)
		check(r.traffic.count() == 0 if level == 0.0 else absi(r.traffic.count() - r.traffic.target()) <= 3, "densidade %.1f: %d carros" % [level, r.traffic.count()])
		check(seen.has(&"green") and seen.has(&"yellow") and seen.has(&"red"), "semáforo faz o ciclo com densidade %.1f" % level)
		await r.close()
	return true
