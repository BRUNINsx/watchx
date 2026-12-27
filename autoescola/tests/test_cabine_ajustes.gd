extends TestBase
## Banco e espelhos: a conta tem de bater com a óptica de verdade.

func _state(height := 1.7, moto := false) -> Variant:
	var s: Variant = load("res://src/cabin/cabin_state.gd").new()
	s.setup({}, Vector3(1.72, 1.49, 3.95) if not moto else Vector3(0.8, 1.1, 2.0), moto)
	s.height = height
	return s


func t_ajuste_serve_para_qualquer_altura() -> bool:
	for h: float in [1.5, 1.62, 1.7, 1.85, 2.0]:
		for moto: bool in [false, true]:
			var s: Variant = _state(h, moto)
			s.fit()
			var worst := 0.0
			for id: String in s.face_ids():
				worst = maxf(worst, s.mirror_error(id))
			check(s.seat_ok() and worst < 0.02, "%.2f m, %s: banco e espelhos certos (erro %.1f graus)" % [h, "moto" if moto else "carro", rad_to_deg(worst)])
	return true


func t_reflexo_aponta_para_tras() -> bool:
	var s: Variant = _state()
	s.fit()
	# Um ponto 20 m atrás, na faixa da esquerda, tem de aparecer no espelho esquerdo.
	var f: Transform3D = s.face("l")
	var p := Vector3(-3.4, 1.0, 22.0)
	var n := f.basis.z
	var mirrored := p - 2.0 * (p - f.origin).dot(n) * n
	var t: float = (f.origin - s.eye()).dot(n) / (mirrored - s.eye()).dot(n)
	var hit: Vector3 = f.affine_inverse() * (s.eye() + (mirrored - s.eye()) * t)
	check(t > 0.0 and absf(hit.x) < 0.12 and absf(hit.y) < 0.09, "carro na faixa ao lado aparece no espelho esquerdo (%s)" % str(hit))
	return true


func t_mexer_no_banco_desajusta_o_espelho() -> bool:
	var s: Variant = _state()
	s.fit()
	s.slide = 0.12
	s.recline = 0.4
	check(not s.seat_ok() and not s.mirrors_ok(), "banco para trás: banco errado e espelhos precisam de novo ajuste")
	check(s.seat_hint().begins_with("Longe"), "dica do banco: " + s.seat_hint())
	return true


func t_dica_do_espelho_leva_ao_acerto() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for k in 12:
		var s: Variant = _state(1.5 + k * 0.04)
		s.disturb(rng)
		check(not s.seat_ok() and not s.mirrors_ok(), "desajuste inicial precisa de ação")
		s.slide = s.ideal_slide()
		s.recline = 0.12
		for id: String in s.face_ids():
			var steps := 0
			while not s.mirror_ok(id) and steps < 400:
				var tip: String = s.mirror_hint(id)
				var by := Vector2.ZERO
				if "direita" in tip: by.x = -0.005
				elif "esquerda" in tip: by.x = 0.005
				elif "Abaixe" in tip: by.y = 0.005
				else: by.y = -0.005
				s.turn_mirror(id, by)
				steps += 1
			if not s.mirror_ok(id):
				check(false, "seguir a dica não acerta o espelho %s: %s" % [id, s.mirror_hint(id)])
	return true


func t_salva_e_volta() -> bool:
	var s: Variant = _state()
	s.fit()
	s.turn_mirror("l", Vector2(0.03, -0.02))
	var t: Variant = _state()
	t.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	check(t.eye().distance_to(s.eye()) < 0.001 and t.sight("l").angle_to(s.sight("l")) < 0.001, "ajustes salvos voltam iguais")
	return true
