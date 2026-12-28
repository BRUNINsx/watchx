extends TestBase
## A primeira aula do carro e a da moto, com o robô: cada ajuste é um passo.

func t_primeiras_aulas() -> bool:
	for x: Array in [["b_preparar", "B", "hatch_manual"], ["b_preparar", "B", "sedan_auto"], ["a_equipar", "A", "moto_street"]]:
		var a: Variant = load("res://tests/auto_run.gd").new()
		await a.open(self, {"kind": "aula", "lesson": x[0], "cat": x[1], "vehicle": x[2], "map": "pista", "traffic": 0.0, "peds": 0.0, "climate": "dia", "seed": 5})
		var done: bool = await a.run(150.0)
		check(done and a.report.get("result", "") in ["concluida", "aprovado", "ok"], "%s com %s: %s nota %s" % [x[0], x[2], a.report.get("result", "sem fim"), a.report.get("score", "-")])
		if not done:
			print("\n".join(a.trace))
		await a.close()
	return true
