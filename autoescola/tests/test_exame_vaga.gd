extends TestBase
## Estacionamento final de cada percurso de exame, começando perto da vaga.
## `--cat=A` roda uma categoria só.

const VEHICLE := {"ACC": "ciclomotor", "A": "moto_street", "B": "hatch_manual", "C": "caminhao_toco", "D": "onibus_urbano", "E": "carreta"}
const FROM := 55.0


func t_vagas() -> bool:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--cat="):
			only = arg.substr(6)
	var Auto: GDScript = load("res://tests/auto_run.gd")
	for cat: String in VEHICLE:
		if only != "" and cat != only:
			continue
		for r in 6:
			var a: Variant = Auto.new()
			await a.open(self, {"kind": "exame", "cat": cat, "map": "cidade", "vehicle": VEHICLE[cat], "route": "%s:%d" % [cat, r], "traffic": 0.0, "peds": 0.0, "climate": "dia", "seed": 7})
			var m: Variant = a.session.mode
			if r > 0 and a.session.route().get("via", []) == _first.get(cat):
				await a.close()
				break
			if r == 0:
				_first[cat] = a.session.route().get("via", [])
			await _one(a, m, "%s rota %s" % [cat, a.session.route().get("name", str(r))])
			await a.close()
	return true

var _first := {}


func _one(a: Variant, m: Variant, what: String) -> void:
	var v: Variant = a.session.vehicle
	a.dialogs.clear()
	m.answer("inicio", "pronto")
	a.session.driver.prepare_all()
	var net: Variant = a.session.net
	var at: Dictionary = net.locate(m.spot.pos, Basis(Vector3.UP, float(m.spot.yaw)) * Vector3.FORWARD)
	if at.is_empty():
		check(false, what + ": vaga longe de qualquer faixa")
		return
	# Volta pelo trajeto do exame até FROM metros antes da vaga.
	var path: Array = m.guide.path
	var i: int = path.find(at.lane.id)
	if i < 0:
		check(false, what + ": a vaga não fica na faixa final do percurso")
		return
	var s: float = float(at.s) - FROM
	while s < 0.0 and i > 0:
		i -= 1
		s += net.lanes[path[i]].length
	var l: Variant = net.lanes[path[i]]
	s = maxf(s, 1.0)
	v.place(Transform3D(Basis.looking_at(l.dir(s)), l.point(s) + Vector3.UP * 0.05))
	await sim(0.4)
	v.start_engine()
	v.handbrake = 0.0
	m.phase = 3
	var fine: bool = await a.run(75.0)
	var c: Variant = load("res://src/law/parking_check.gd").at_spot(v, m.spot)
	var local: Vector3 = Transform3D(Basis(Vector3.UP, float(m.spot.yaw)), m.spot.pos).affine_inverse() * v.global_position
	check(fine and c.ids.is_empty(), "%s (%s %.1fx%.1f): %s em %.0f s, faltas %s, posição %.2v, ângulo %.0f" % [what, m.spot.kind, m.spot.len, m.spot.width, "estacionou" if fine else "NÃO TERMINOU", a.session.elapsed, str(c.ids), local, c.angle])
