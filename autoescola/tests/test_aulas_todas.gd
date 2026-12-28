extends TestBase
## Todas as aulas têm fim e podem ser concluídas. `--parte=1/8` roda um pedaço,
## `--lesson=b_baliza` uma só. Use tools/aulas.sh para rodar tudo em paralelo.

func _opt(n: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % n):
			return a.get_slice("=", 1)
	return def


func t_aulas() -> bool:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/lessons.json"))
	var all: Array = data if data is Array else data.lessons
	var one := _opt("lesson", "")
	var part := _opt("parte", "1/%d" % all.size()).split("/")
	for i in all.size():
		var l: Dictionary = all[i]
		if one != "" and l.id != one or one == "" and i % int(part[1]) != int(part[0]) - 1:
			continue
		var a: Variant = load("res://tests/auto_run.gd").new()
		# A mesma configuração que a tela de aulas monta, com o ponto de partida da aula.
		var cfg: Dictionary = load("res://src/ui/kit/session_setup.gd").lesson(l.cats[0], l, l.vehicles[0])
		cfg.merge({"seed": 5, "traffic": float(_opt("traffic", str(l.traffic))), "peds": float(_opt("peds", str(l.peds)))}, true)
		await a.open(self, cfg)
		a.stuck_after = float(_opt("stuck", "110"))
		var done: bool = await a.run(float(_opt("max", "420")))
		var m: Variant = a.session.mode
		check(done and a.report.get("result", "") == "concluida", "%s: %s nota %s em %.0f s, passo %d/%d" % [l.id, a.report.get("result", "sem fim"), a.report.get("score", "-"), a.session.elapsed, m.index, m.steps.size()])
		if not done or a.report.get("result", "") != "concluida" or one != "":
			print("   ", "\n   ".join(a.trace.slice(-9)))
			var v: Variant = a.session.vehicle
			print("   0s pos=%s vel=%.1f motor=%s caido=%s linha=%s estado=%s" % [v.global_position, v.speed_kmh, v.engine_on, v.fallen, a.course._at if a.course else "-", a.bot.state if a.bot else "-"])
			for r: Dictionary in a.session.law.records.slice(-4):
				print("   %.0fs %s %s %s" % [r.time, r.id, r.title, r.note])
		await a.close()
	return true
