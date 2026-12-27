class_name Cerebro
extends RefCounted
## Decisões dos adversários. Perícia muda a rapidez de reação e a chance de defender.

static func armar(L: Luta, b: Lutador) -> void:
	var x := randf(); var r := 5 if x < 0.12 else (4 if x < 0.3 else (3 if x < 0.5 else (2 if x < 0.7 else (1 if x < 0.87 else 0))))
	b.equipar(Dados.PUNHO if r == 0 and randf() < 0.4 else Dados.POOL[r].pick_random(), randf() < 0.15)
	b.pericia = randf_range(0.25, 0.75) + [-0.22, 0.0, 0.25][Salvo.dif]; b.poder = [0.7, 1.0, 1.15][Salvo.dif]; b.foco = null; b.pensa = L.agora + randf_range(0.5, 2)


static func pensar(L: Luta, b: Lutador, dt: float) -> void:
	var t0 := L.agora; b.mx = 0; b.mz = 0
	if t0 < L.modos.M.go or b.ocupado(): return
	if t0 > b.pensa:
		b.pensa = t0 + randf_range(0.16, 0.42) * (1.5 - b.pericia)
		if b.foco == null or b.foco.morto or b.foco.invis > t0 or Mundo.seguro(b.foco.z) or randf() < 0.03:
			var em_mim := L.F.filter(func(o): return o != b and o.foco == L.P and not o.morto).size(); var melhor: Lutador = null; var bd := 1e9
			for t in L.inimigos(b):
				if t.alvo_treino or t.invis > t0 or t.prot > t0: continue
				var d := b.dist(t) * randf_range(0.7, 1.3) + (500.0 if t.eu and L.modos.nome != "onda" and em_mim >= [1, 2, 3][Salvo.dif] else 0.0)
				if d < bd: bd = d; melhor = t
			b.foco = melhor
		var t := b.foco
		if randf() < 0.25: b.lado = randi_range(-1, 1)
		if t:
			var d := b.dist(t); var R := L.alcance(b); var lado := b.yaw + (PI / 2 if randf() < 0.5 else -PI / 2)
			if b.block:
				if randf() < 0.45: L.defender(b, false)
			elif t.atk_t > t0 - 0.3 and d < 11 and randf() < b.pericia * 0.45: L.defender(b, true)
			elif t.cast and d < 14 and randf() < b.pericia * 0.4: L.esquivar(b, sin(lado), cos(lado))
			elif d < 26 and randf() < 0.16: L.hab.usar(b, randi() % 2 if d < 9 else 0)
			elif d < R and randf() < 0.5 + b.pericia * 0.4: L.atacar(b)
			elif d > 18 and randf() < 0.08: L.esquivar(b, t.x - b.x, t.z - b.z)
			if b.combo > 0 and d < R + 2: b.pensa = minf(b.pensa, t0 + 0.2)
	var t := b.foco
	if t and b.cego < t0:
		var d := b.dist(t); var a := b.ang(t)
		if b.act < t0: b.yaw += clampf(angle_difference(b.yaw, a), -9 * dt, 9 * dt)
		if d > L.alcance(b) * 0.7: b.mx = sin(a); b.mz = cos(a)
		b.mx += sin(a + PI / 2) * b.lado * 0.7; b.mz += cos(a + PI / 2) * b.lado * 0.7
	else:
		if randf() < 0.01: b.vaga = randf() * TAU
		if Vector2(b.x, b.z).length() > 45: b.vaga = atan2(-b.x, -b.z)
		b.mx = sin(b.vaga) * 0.5; b.mz = cos(b.vaga) * 0.5; b.yaw += clampf(angle_difference(b.yaw, b.vaga), -4 * dt, 4 * dt)
