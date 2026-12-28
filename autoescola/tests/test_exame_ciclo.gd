extends TestBase
## Um candidato que dirige certo tem de ser aprovado, em cada categoria, com
## trânsito e pedestres ligados. `--cat=B` roda uma só.

const VEHICLE := {"ACC": "ciclomotor", "A": "moto_street", "B": "hatch_manual", "C": "caminhao_toco", "D": "onibus_urbano", "E": "carreta"}

func _arg(n: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % n):
			return a.get_slice("=", 1)
	return def


func t_exames() -> bool:
	var Auto: GDScript = load("res://tests/auto_run.gd")
	var only := _arg("cat", "")
	for cat: String in VEHICLE:
		if only != "" and cat != only:
			continue
		var a: Variant = Auto.new()
		await a.open(self, {"kind": "exame", "cat": cat, "map": "cidade", "vehicle": _arg("vehicle", VEHICLE[cat]),
			"route": "%s:%s" % [cat, _arg("route", "0")], "traffic": float(_arg("traffic", "0.5")), "peds": float(_arg("peds", "0.5")), "climate": "dia", "seed": 7})
		var ended: bool = await a.run(float(_arg("max", "900")))
		var r: Dictionary = a.report
		var v: Variant = a.session.vehicle
		print("[%s] %s %s pontos=%s km=%.2f t=%.0f" % [cat, "fim" if ended else "NÃO TERMINOU", r.get("result", "-"), r.get("points", "-"), a.session.meters / 1000.0, a.session.elapsed])
		for i: Dictionary in a.session.law.records:
			print("   %.0fs %s %s %s" % [i.time, i.id, i.title, i.note])
		var pk: Dictionary = a.session.mode.parking
		if not pk.get("ids", []).is_empty():
			print("   VAGA ", pk)
		if not ended:
			var m: Variant = a.session.mode
			print("   fase=%d faixa=%s prog=%.2f resta=%.0f vel=%.1f pos=%s estado=%s marcha=%d motor=%s fm=%.1f" % [m.phase, str(a.session.law.lane.id) if a.session.law.lane else "fora", m.guide.progress(), m.guide.remaining, v.speed_kmh, str(v.global_position), a.bot.state if a.bot else "", v.gear, str(v.engine_on), v.handbrake])
			for u in a.session.users.near(v.global_position, 25.0, a.session.users.player):
				var rel: Vector3 = u.pos - v.global_position
				print("   perto %s v=%.1f lado %.1f frente %.1f faixa_ped %d atravessa=%s espera=%s fx %d" % [u.kind, u.speed(), rel.dot(v.global_basis.x), rel.dot(-v.global_basis.z), u.crosswalk, u.crossing, u.waiting, u.lane])
		for t: String in a.trace.filter(func(t: String) -> bool: return t.contains(" GUIA ")).slice(0, 12):
			print("   ", t)
		if _arg("falta", "") != "":
			print("   ", "\n   ".join(a.trace.filter(func(t: String) -> bool: return t.contains("FALTA %s" % _arg("falta", "")))))
		print("   ", "\n   ".join(a.trace.filter(func(t: String) -> bool: return not t.contains("antes")).slice(-8)))
		check(ended and r.get("result", "") == "aprovado", "categoria %s: exame aprovado dirigindo certo" % cat)
		await a.close()
	return true
