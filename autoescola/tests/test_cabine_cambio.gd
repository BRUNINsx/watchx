extends TestBase
## Alavanca em H: as paredes existem e toda marcha é alcançável com o dedo.

func _gate(gears: int, auto := false) -> Variant:
	var g: Variant = load("res://src/cabin/gear_gate.gd").new()
	g.setup(gears, auto)
	return g


func t_toda_marcha_alcancavel() -> bool:
	for n: int in [4, 5, 6, 8]:
		for want in range(-1, n + 1):
			if want == 0:
				continue
			var g: Variant = _gate(n)
			var goal: Vector2 = g.seat_of(want)
			for i in 40:
				g.push(Vector2(clampf(goal.x - g.pos.x, -0.1, 0.1), 0))
			for i in 40:
				g.push(Vector2(0, signf(goal.y) * 0.1))
			if g.gear() != want:
				check(false, "câmbio de %d marchas: %d não entra (parou em %d)" % [n, want, g.gear()])
		check(true, "câmbio de %d marchas: todas entram, inclusive a ré" % n)
	return true


func t_paredes_do_h() -> bool:
	var g: Variant = _gate(5)
	g.pos = g.seat_of(1)
	g.push(Vector2(1.5, 0))
	check(g.gear() == 1, "engatado em primeira não atravessa para o lado")
	g.push(Vector2(0, 1.0))
	check(g.gear() == 0, "puxar da primeira passa pelo ponto morto")
	return true


func t_automatico() -> bool:
	var g: Variant = _gate(6, true)
	var seen := []
	for s: StringName in [&"P", &"R", &"N", &"D"]:
		g.pos.y = g.selector_y(s)
		seen.append(g.selector())
	check(seen == [&"P", &"R", &"N", &"D"], "posições do automático: %s" % str(seen))
	return true
