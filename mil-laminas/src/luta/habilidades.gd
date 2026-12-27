class_name Habilidades
extends RefCounted
## As habilidades são listas de passos (ver data/armas.json) executados em sequência: golpe, avanço, área, projétil, puxão...

var L: Luta
var projs: Array[Dictionary] = []
var zonas: Array[Dictionary] = []
var _tok := 0
const SEM_DANO := ["buff", "counter", "rewind", "rebirth"]


func _init(l: Luta) -> void: L = l


func limpar() -> void:
	for p in projs: p.m.queue_free()
	projs.clear(); zonas.clear()


func usar(f: Lutador, i: int) -> bool:
	if not f.livre() or f.cd[i] > L.agora: return false
	L.defender(f, false)
	var ab: Dictionary = f.a.ab[i]; var base := 26.0 if i else 18.0; var t := L.mira(f)
	if t: f.virar(t)
	f.invis = 0; f.cd_max[i] = 15.0 if i else 8.0; f.cd[i] = L.agora + f.cd_max[i]; f.golpe_id += 1
	if f.eu: L.habilidade.emit(ab.name, f.cor); L.chute = 0.6; L.evento.emit("skill"); Som.vibra(15)
	elif t and t.eu: L.dizer(f, ab.name, Color("ffe0a0"))
	var com := maxi(1, ab.steps.filter(func(s): return not s.k in SEM_DANO).size())
	_tok += 1; var tok := _tok; f.cast = tok
	var em := 0.5 if ab.get("gb") else 0.16
	L.fx.clarao(f.pos(3), f.cor, 6.0, 0.25)
	if ab.get("gb"):  # quebra-defesa sempre avisa antes
		L.fx.novo(Efeitos.F.placa, Color("ff2a1a"), 0.5, func(m: Node3D, k: float, s: ShaderMaterial): m.position = f.pos(3.2); m.scale = Vector3.ONE * (7 * (1 - k) + 1.2); s.set_shader_parameter("alfa", 0.4 + k * 0.6), 3, 1.0, 0.3)
		L.dizer(f, "!", Color("ff3a20"), true); f.tocar("carga", 0.5); Som.toca("carga", 0.9 if f.eu or (t and t.eu) else 0.15)
	for s in ab.steps:
		L.depois(em, func(): if f.cast == tok and not f.morto: passo_hab(f, s, base / com, tok))
		em += _dura(s)
	L.depois(em + 0.12, func(): if f.cast == tok: f.cast = 0)
	return true


static func _dura(s: Dictionary) -> float:
	var n: float = s.get("n", 1)
	match s.k:
		"strike": return s.get("dl", 0.5 if s.get("slow") else 0.0) + n * 0.13 + 0.1
		"dash": return n * 0.24 + 0.04
		"leap": return 0.6
		"aoe": return minf(1.0, s.get("dl", 0.15)) + 0.15
		"tp": return n * 0.24
		"goto", "hook": return 0.32
		"buff", "rewind", "rebirth", "counter": return 0.06
	return 0.25


static func _opc(s: Dictionary, dmg: float) -> Dictionary:
	var o := {"dmg": dmg, "skill": true}
	for k in ["gb", "st", "root", "up", "kb", "sl", "dot", "down", "blind", "heal", "low"]: if s.has(k): o[k] = s[k]
	return o


## Em sequências, só o último golpe carrega o efeito completo.
static func _parte(o: Dictionary, i: int, n: int) -> Dictionary:
	var r := o.duplicate()
	if i < n - 1:
		for k in ["up", "down", "root", "heal", "blind"]: r.erase(k)
		var kb: float = o.get("kb", 0.0); r.kb = kb / 2 if kb < 0 else 0.0; r.st = 0.2
	elif not r.get("st"): r.st = 0.0 if o.get("up") or o.get("down") or o.get("root") else 0.3
	return r


func passo_hab(f: Lutador, s: Dictionary, dmg: float, tok: int) -> void:
	var t := L.mira(f); var n := int(s.get("n", 1)); var c := f.cor; var fx := L.fx; var vol := 1.0 if f.eu else 0.2
	var ok := func() -> bool: return f.cast == tok and not f.morto
	var dirv := Vector2(sin(f.yaw), cos(f.yaw)); var mv: Array = Poses.COMBO[f.a.fam]
	if s.get("big"): dmg = s.big / Dados.RAR[f.a.rar].mult
	var o := _opc(s, dmg / n)
	var adiante := func(d: float) -> Vector2: return Vector2(f.x, f.z) + dirv * d
	match s.k:
		"strike":
			var dl: float = s.get("dl", 0.5 if s.get("slow") else 0.0); var r: float = s.get("r", L.alcance(f) + 1.5); var ang := deg_to_rad(s.get("ang", 120.0))
			if dl > 0: f.tocar("carga", dl); var p: Vector2 = adiante.call(r / 2); fx.aviso(p.x, p.y, r / 2 + 1, dl)
			for i in n:
				L.depois(dl + i * 0.13, func():
					if not ok.call(): return
					if t and dl == 0: f.virar(t)
					if t and f.dist(t) > 4 and f.dist(t) < 18: f.vx += dirv.x * 14; f.vz += dirv.y * 14
					var g: String = "upper" if s.get("up") else ("chop" if s.get("gb") or dl > 0 else ("thr" if r > 13 else mv[i % 3]))
					f.tocar(g, 0.3, 0.05); L.rastro(f, g, r, c); Som.toca("vento", vol)
					if r > 13: fx.linha(f.pos(3), f.yaw, r, c, 0.6)
					if s.get("gb") or s.get("big"): var p: Vector2 = adiante.call(r * 0.6); fx.anel(p.x, p.y, 7, c); fx.faiscas(Vector3(p.x, 0.5, p.y), Color("c9a970"), 12, 14, 0.8, 0.6); Som.toca("explosao", vol * 0.7)
					L.cone(f, r, ang, _parte(o, i, n)))
		"dash":
			var tras: bool = s.d < 0; var sp := 0.12 if s.get("fast") else 0.2; var dd := absf(s.d)
			for i in n:
				L.depois(i * 0.24, func():
					if not ok.call(): return
					var t2 := L.mira(f)
					if t2 and not tras: f.virar(t2)
					var a := f.yaw + (PI if tras else 0.0); f.dash_t = L.agora + sp; f.dash_v = Vector2(sin(a), cos(a)) * dd / sp
					if tras: f.inv = L.agora + 0.2; f.dash_o = null
					else: f.dash_hits = {}; f.dash_o = _parte(o, i, n)
					f.tocar("recuo" if tras else ("giro" if s.get("spin") else "dash"), sp + 0.1); Som.toca("dash", vol)
					if fx.nivel > 0: L.fantasma(f, c, 0.3)
					if s.get("dot"):
						for q in 5: L.depois(q * sp / 5, func(): var p := f.pos(); fx.novo(Efeitos.F.cone, c, 0.9, func(m: Node3D, k: float, _s): m.position = p + Vector3(0, 1.2, 0); m.scale = Vector3(1.2, 1.6, 1.2) * (1.01 - k), 0, 0.8, 0.6)))
		"aoe":
			var dl: float = s.get("dl", 0.15); var r: float = s.r; var p: Vector2 = adiante.call(s.get("fw", 0.0))
			f.tocar("carga" if dl > 0.5 else ("giro" if n > 1 else "chop"), dl + n * 0.14, dl); fx.aviso(p.x, p.y, r, dl, Color("f03020") if dl > 0.4 else c)
			L.depois(dl, func():
				if not ok.call(): return
				if n > 1: f.tocar("giro", n * 0.14)
				for i in n:
					L.depois(i * 0.14, func():
						if f.morto: return
						fx.anel(p.x, p.y, r, c); if n > 1: fx.corte(Vector3(p.x, f.y + 3, p.y), i * 2.1, r, c, 0, 1)
						fx.faiscas(Vector3(p.x, 0.6, p.y), c, 10, r * 1.6, 0.7, 0.5); Som.toca("vento" if i else "explosao", vol)
						if r > 10 and f.eu: L.tremor = 0.5
						L.circulo(f, p.x, p.y, r, _parte(o, i, n))))
		"at":
			var p := Vector2(t.x, t.z) if t and f.dist(t) < 42 else adiante.call(14.0) as Vector2; var r: float = s.r; var dl: float = s.get("dl", 0.4)
			f.tocar("conjura", 0.45); fx.aviso(p.x, p.y, r, dl)
			for i in n:
				L.depois(dl + i * 0.14, func():
					if f.morto: return
					var q := p + (Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)) * r if n > 1 else Vector2.ZERO)
					fx.pilar(q.x, q.y, 1.3 if n > 1 else r * 0.55, 26, c); fx.anel(q.x, q.y, 4.0 if n > 1 else r, c); fx.faiscas(Vector3(q.x, 1, q.y), c, 10, 14, 0.7); Som.toca("raio", vol * 0.8)
					L.circulo(f, p.x, p.y, r, _parte(o, i, n)))
		"proj", "wave":
			f.tocar("chop" if s.k == "wave" else "thr", 0.34, 0.05); Som.toca("explosao" if s.k == "wave" else "vento", vol * 0.9)
			if s.k == "wave" and f.eu: L.tremor = maxf(L.tremor, 0.4)
			var oo := o.duplicate(); if s.k == "wave": oo.area = true
			if not oo.get("st"): oo.st = 0.0 if o.get("root") or o.get("up") or o.get("down") else 0.3
			for i in n: atirar(f, s, f.yaw + ((float(i) / (n - 1) - 0.5) * s.get("spread", 0.6) if n > 1 else (0.35 if s.get("curve") else 0.0)), oo, t, c)
		"beam":
			f.tocar("thr", 0.55, 0.05); fx.linha(f.pos(3), f.yaw, s.d, c, 2.0, 0.45); fx.linha(f.pos(3), f.yaw, s.d, Color.WHITE, 0.9, 0.35); Som.toca("raio", vol)
			if f.eu: L.tremor = 0.7
			var oo := o.duplicate(); oo.proj = true; oo.st = 0.4
			for e in L.inimigos(f):
				var d := Vector2(e.x - f.x, e.z - f.z); var al := d.dot(dirv)
				if al > 0 and al < s.d and absf(d.cross(dirv)) < 3.4: L.acertar(f, e, oo)
		"hook", "goto":
			var alc: float = s.d; f.tocar("thr", 0.34, 0.05); fx.linha(f.pos(3), f.yaw, f.dist(t) if t and f.dist(t) < alc else alc, c, 0.35)
			if t and f.dist(t) < alc + 1:
				L.depois(0.1, func():
					if not ok.call() or not L.pode(f, t): return
					var a := f.ang(t); var v := Vector2(sin(a), cos(a))
					if s.k == "goto":
						f.dash_t = L.agora + 0.16; f.dash_o = null; f.dash_v = v * maxf(0, f.dist(t) - 4) / 0.16; f.tocar("dash", 0.2)
						L.depois(0.16, func(): if ok.call(): fx.anel(f.x, f.z, 8, c); f.tocar("chop", 0.3, 0.04); var oo := o.duplicate(); oo.st = 0.5; L.circulo(f, f.x, f.z, 7, oo))
					else:
						var hp := t.vida; var oo := o.duplicate(); oo.proj = true; oo.st = 0.0 if o.get("root") else 0.5; L.acertar(f, t, oo)
						if t.vida < hp and not t.morto and not t.alvo_treino: t.dash_t = L.agora + 0.18; t.dash_o = null; t.dash_v = -v * maxf(0, f.dist(t) - 4.5) / 0.18)
		"tp":
			for i in n:
				L.depois(i * 0.24, func():
					if not ok.call(): return
					var q := L.mira(f); fx.faiscas(f.pos(3), c, 14, 9, 0.7, 0.5, 0); if fx.nivel > 0: L.fantasma(f, c, 0.35)
					if q and f.dist(q) < 32:
						var a := q.yaw + PI + (randf_range(-1.2, 1.2) if n > 1 else 0.0); var p := Vector2(q.x + sin(a) * 4, q.z + cos(a) * 4)
						if L.modos.dentro(p.x, p.y) and (q.alvo_treino or not Mundo.seguro(p.y)): f.x = p.x; f.z = p.y
						f.virar(q)
					else: var p: Vector2 = adiante.call(10.0); if L.modos.dentro(p.x, p.y): f.x = p.x; f.z = p.y
					fx.faiscas(f.pos(3), c, 14, 9, 0.7, 0.5, 0); f.tocar("slR", 0.3, 0.08); Som.toca("dash", vol)
					L.depois(0.1, func(): if ok.call(): L.rastro(f, "slR", 9, c); L.cone(f, 9, 2.6, _parte(o, i, n))))
		"zone":
			var q: Lutador = t if s.get("at") and t and f.dist(t) < 40 else f; var dl: float = s.get("dl", 0.3); var p := Vector2(q.x, q.z); var r: float = s.r
			f.tocar("conjura", 0.45); fx.aviso(p.x, p.y, r, dl)
			L.depois(dl, func():
				if f.morto: return
				var zo := _opc(s, dmg / 6); zo.st = 0.0
				zonas.append({"f": f, "p": p, "r": r, "fim": L.agora + 3, "prox": L.agora, "o": zo, "puxa": s.get("pull", 0)}); Som.toca("fogo", vol)
				fx.novo(Efeitos.F.chao, c, 3, func(m: Node3D, k: float, sm: ShaderMaterial): m.position = Vector3(p.x, 0.24, p.y); m.scale = Vector3.ONE * r; sm.set_shader_parameter("alfa", 0.85 * minf(1, (1 - k) * 5)), 5)
				if s.get("pull"): fx.novo(Efeitos.F.bola, Color("140a20") if s.get("gb") else c, 3, func(m: Node3D, k: float, _s): m.position = Vector3(p.x, 4, p.y); m.scale = Vector3.ONE * (3.0 if s.get("gb") else 1.5) * minf(1, (1 - k) * 6), 0, 1.0, 0.0 if s.get("gb") else 0.4))
		"leap":
			var d := clampf(f.dist(t) - 1, 0, 28) if t else 14.0; var p: Vector2 = adiante.call(d); var r: float = s.r
			f.salto = {"t": L.agora, "d": 0.55, "x0": f.x, "z0": f.z, "x1": p.x, "z1": p.y, "h": 18.0 if s.get("hi") else 10.0}; fx.aviso(p.x, p.y, r, 0.55); f.tocar("salto", 0.55); Som.toca("dash", vol)
			L.depois(0.55, func():
				f.salto = null
				if not ok.call(): return
				f.y = 0; f.tocar("chop", 0.35, 0.02); L.rastro(f, "chop", 9, c); fx.anel(f.x, f.z, r, c); fx.faiscas(f.pos(0.5), Color("d9bd88"), 18, 16, 0.8); Som.toca("explosao", vol)
				if f.eu: L.tremor = 0.6
				var oo := o.duplicate(); oo.st = 0.0 if o.get("root") else 0.5; L.circulo(f, f.x, f.z, r, oo))
		"buff":
			var d: float = s.get("t", s.get("wall", 2.0))
			if s.get("invis"): f.invis = L.agora + s.invis
			if s.get("wall"): f.muro = L.agora + s.wall
			if s.get("rage"): f.furia = 0
			f.buffs = f.buffs.filter(func(b): return b.t > L.agora); f.buffs.append({"t": L.agora + d, "atk": s.get("atk", 0.0), "def": s.get("def", 0.0), "haste": s.get("haste", 0.0), "rage": s.get("rage", 0.0)})
			fx.anel(f.x, f.z, 6, c); f.tocar("conjura", 0.3); Som.toca("ganhou", vol * 0.6)
			fx.novo(Efeitos.F.chao, c, d, func(m: Node3D, k: float, sm: ShaderMaterial): m.position = f.pos(0.3); m.scale = Vector3.ONE * 2.6; sm.set_shader_parameter("alfa", 0.0 if f.invis > L.agora or f.morto else 0.8 * minf(1, (1 - k) * 4)), 5)
		"counter":
			f.cast = 0; f.contra = L.agora + 3; f.cd_max[1] = 12.0; f.cd[1] = L.agora + 15; var T := f.contra; Som.toca("bloqueio", vol)
			L.depois(3, func(): if f.contra == T: f.contra = 0; f.cd_max[1] = 12.0; f.cd[1] = L.agora + 12)
		"rewind":
			fx.faiscas(f.pos(3), c, 14, 9, 0.7); if fx.nivel > 0: L.fantasma(f, c, 0.5)
			if not f.hist.is_empty(): var h := f.hist[0]; if L.modos.dentro(h.x, h.y) and Mundo.seguro(h.y) == Mundo.seguro(f.z): f.x = h.x; f.z = h.y
			fx.faiscas(f.pos(3), c, 14, 9, 0.7); f.virar(t)
		"rebirth":
			f.renasce = L.agora + 5; f.tocar("conjura", 0.4)
			fx.novo(Efeitos.F.chao, c, 5, func(m: Node3D, _k, sm: ShaderMaterial): m.position = f.pos(0.3); m.scale = Vector3.ONE * 3.4; sm.set_shader_parameter("alfa", 0.9 if f.renasce > L.agora else 0.0), 5)


func atirar(f: Lutador, s: Dictionary, yaw: float, o: Dictionary, t: Lutador, c: Color) -> void:
	var onda: bool = s.k == "wave"; var z: float = s.get("z", 4.0 if onda else 1.0); var m := MeshInstance3D.new(); var F := Efeitos.F; var forma := "bola"
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if s.get("w") and Armas.malha(f.a, f.varia): m.mesh = Armas.malha(f.a, f.varia); m.material_override = f.corpo.mat; m.scale = Vector3.ONE * 3 * s.get("z", 1.0); forma = "arma"
	elif s.get("log") or s.get("rock"): m.mesh = F.tora if s.get("log") else F.pedra; m.material_override = Corpo.material(); m.scale = Vector3.ONE * (1.6 if onda else z); forma = "tora" if s.get("log") else "pedra"
	else:
		var sm := ShaderMaterial.new(); sm.shader = load("res://assets/shaders/efeito.gdshader"); sm.set_shader_parameter("cor", c); m.material_override = sm
		if s.get("clone"): m.material_override = null; m.add_child(L.congelar(f, sm)); forma = "clone"
		elif s.get("cres"): m.mesh = F.chao; sm.set_shader_parameter("tipo", 7); m.scale = Vector3.ONE * (z + 1.2); forma = "lua"
		elif s.get("tor") or onda: m.mesh = F.cone; m.scale = Vector3.ONE * (1.6 if onda else z); forma = "torre" if s.get("tor") else "onda"
		else: m.mesh = F.bola; m.scale = Vector3.ONE * z * 0.9; sm.set_shader_parameter("brilho", 0.6)
	L.add_child(m)
	projs.append({"f": f, "s": s, "o": o, "m": m, "forma": forma, "yaw": yaw, "sp": s.get("sp", 48.0 if onda else 62.0), "x": f.x + sin(yaw) * 2.5, "z": f.z + cos(yaw) * 2.5, "falta": s.get("d", 26.0 if s.get("ret") else 46.0), "r": z if onda else 1.6 + z * 0.8, "t": t if s.get("home") else null, "ja": {}, "bn": s.get("bn", 0), "c": c, "volta": false, "onda": onda, "gira": 0.0})


func passo(dt: float) -> void:
	for i in range(projs.size() - 1, -1, -1):
		var p := projs[i]; var s: Dictionary = p.s; var f: Lutador = p.f
		if p.t and not p.t.morto: p.yaw += clampf(angle_difference(p.yaw, atan2(p.t.x - p.x, p.t.z - p.z)), -4.5 * dt, 4.5 * dt)
		if p.volta: p.yaw = atan2(f.x - p.x, f.z - p.z)
		elif s.get("curve"): p.yaw -= 1.1 * dt
		p.x += sin(p.yaw) * p.sp * dt; p.z += cos(p.yaw) * p.sp * dt; p.falta -= p.sp * dt; p.gira += dt
		var m: MeshInstance3D = p.m; var e := m.scale; var b := Basis(Vector3.UP, p.yaw); var y := 3.2
		match p.forma:
			"arma": b = b * Basis(Vector3.RIGHT, p.gira * 18)
			"pedra": b = b * Basis(Vector3.RIGHT, p.gira * 6)
			"tora": b = b * Basis(Vector3.RIGHT, p.gira * 8); y = 1.6
			"torre": b = Basis(Vector3.UP, p.gira * 20) * Basis(Vector3.RIGHT, PI); e = Vector3(e.x, e.x * 1.6, e.z); y = 3.4
			"clone": y = 0.0; e = Vector3.ONE
			"onda": y = 1.4
		m.transform = Transform3D(b * Basis.from_scale(e if p.forma != "torre" else Vector3(e.x, minf(e.y, 3.0), e.z)), Vector3(p.x, y, p.z))
		if randf() < (0.6 if L.fx.nivel > 0 else 0.2): L.fx.faiscas(Vector3(p.x + randf_range(-1, 1) * (p.r * 0.7 if p.onda else 0.4), 0.8 if p.onda else 3.0, p.z), p.c, 1, 9.0 if p.onda else 3.0, 1.1 if p.onda else 0.6, 0.4, 20.0 if p.onda else 4.0)
		var fim: bool = not L.modos.dentro(p.x, p.z) or f.morto
		for t in L.inimigos(f):
			if p.ja.has(t) or Vector2(t.x - p.x, t.z - p.z).length() >= p.r + 1 or t.y >= 9: continue
			var o: Dictionary = p.o.duplicate(); o.proj = not p.onda; o.src = Vector2(p.x - sin(p.yaw), p.z - cos(p.yaw))
			if not L.acertar(f, t, o): continue
			p.ja[t] = 1
			if p.bn > 0:  # ricochete procura o próximo
				p.bn -= 1; p.o.dmg *= 0.5; p.falta = 26; var q: Lutador = null; var bd := 28.0
				for w in L.inimigos(f): if not p.ja.has(w) and w.dist(t) < bd: bd = w.dist(t); q = w
				if q: p.t = q; p.yaw = atan2(q.x - p.x, q.z - p.z)
				else: fim = true
			elif not p.onda and not s.get("ret") and not s.get("pierce") and not s.get("tor"): fim = true
		if s.get("ret") and not p.volta and (p.falta < 0 or fim) and not f.morto: p.volta = true; p.falta = 90; fim = false; p.o.dmg *= 0.5; p.ja = {}
		if p.volta and Vector2(f.x - p.x, f.z - p.z).length() < 3: fim = true
		if fim or p.falta < 0: m.queue_free(); projs.remove_at(i)
	for i in range(zonas.size() - 1, -1, -1):
		var Z := zonas[i]
		if Z.fim < L.agora or Z.f.morto: zonas.remove_at(i); continue
		if Z.puxa:
			for t in L.inimigos(Z.f):
				var d := Vector2(Z.p.x - t.x, Z.p.y - t.z); var l := d.length()
				if not t.alvo_treino and l < Z.r and l > 1.5 and t.dash_t < L.agora and t.prot < L.agora: L.andar(t, d.x / l * 11 * dt, d.y / l * 11 * dt)
		if L.agora >= Z.prox: Z.prox = L.agora + 0.5; L.circulo(Z.f, Z.p.x, Z.p.y, Z.r, Z.o); L.fx.faiscas(Vector3(Z.p.x, 0.5, Z.p.y), Z.f.cor, 6, Z.r, 0.6, 0.6, -3)
