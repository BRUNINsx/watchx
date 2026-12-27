class_name Luta
extends Node3D
## A luta: golpes, defesa, movimento e tempo. Distâncias em unidades do jogo (um lutador tem cerca de 5,3 de altura).
## Não usa a física do Godot: as regras são contas simples, iguais em qualquer celular.

signal caiu(quem: Lutador, por: Lutador)
signal aviso(titulo: String, texto: String, cor: Color)
signal grande(texto: String)
signal habilidade(nome: String, cor: Color)
signal evento(nome: String)       ## para missões e tutorial
signal escurecer(cor: Color)
signal fim(res: Dictionary)

var agora := 10.0
var fx: Efeitos
var mundo: Mundo
var cam: Camera
var F: Array[Lutador] = []
var P: Lutador
var modos: Modos
var hab: Habilidades
var fin: Finais
var cena: Cena
var pausado := false
var robo := false   ## nos testes e nas fotos, um robô joga no lugar do jogador
var pausa_golpe := 0.0   ## congela a imagem por um instante no impacto
var camera_lenta := 0.0
var tremor := 0.0; var chute := 0.0
var quer := {"atk": false, "block": false}
var mover := Vector2.ZERO  ## direção do jogador, já no mundo
var lenco: Cachecol
var _timers: Array[Dictionary] = []
var _cast := 0


func _ready() -> void:
	mundo = Mundo.new(); add_child(mundo); fx = Efeitos.new(); add_child(fx); cam = Camera.new(); cam.luta = self; add_child(cam); fx.camera = cam
	hab = Habilidades.new(self); fin = Finais.new(self); modos = Modos.new(self); cena = Cena.new(self); add_child(cena)
	P = Lutador.new(self, "p"); F.append(P); lenco = Cachecol.new(P); add_child(lenco); P.equipar(Dados.POR_ID[Salvo.eq], Salvo.w[Salvo.eq].get("s", false))
	for i in 3:
		var d := Lutador.new(self, "d"); F.append(d); d.x = -11.0 + i * 11.0; d.z = 91; d.yaw = PI; d.equipar(Dados.PUNHO, false)
	for i in 7: F.append(Lutador.new(self, "b"))
	modos.comecar("menu")


func depois(d: float, fn: Callable) -> void: _timers.append({"t": agora + d, "f": fn})
func limpar() -> void: fx.marcas.limpar(); cena.terminar(); _timers.clear(); hab.limpar(); fx.limpar()


func _process(real: float) -> void:
	real = minf(real, 0.05)
	if pausado: return
	if cena.ativa: # a luta espera a finalização acabar
		var q := real * cena.ritmo(); cena.passo(q); fx.passo(q); lenco.passo(q, Boneco.DETALHE[Salvo.look.trim]); mundo.vivo(real, P.pos())
		if cena.ativa: cena.camera(real)
		else: cam.seguir(real)
		return
	pausa_golpe -= real; camera_lenta -= real; chute = maxf(0, chute - real * 3.5); tremor = maxf(0, tremor - real * 2.4)
	var dt := real * (0.08 if pausa_golpe > 0 else (0.35 if camera_lenta > 0 else 1.0))
	quadro(dt); fx.passo(dt); lenco.passo(dt, Boneco.DETALHE[Salvo.look.trim]); mundo.vivo(real, P.pos()); cam.seguir(real)


func quadro(dt: float) -> void:
	if cena.ativa: cena.passo(dt); return
	agora += dt
	var i := 0
	while i < _timers.size():
		if _timers[i].t <= agora: var q: Callable = _timers[i].f; _timers.remove_at(i); q.call()
		else: i += 1
	if modos.nome != "menu" and agora >= modos.M.go:
		P.mx = mover.x; P.mz = mover.y
		if quer.atk: atacar(P)
		if quer.block and not P.block: defender(P, true)
		elif not quer.block and P.block and P.muro < agora: defender(P, false)
	else: P.mx = 0; P.mz = 0
	for f in F:
		if f.fora: continue
		if f.tipo == "b" or (f.eu and robo): Cerebro.pensar(self, f, dt)
		_mexer(f, dt)
	for k in F.size():
		for j in range(k + 1, F.size()):
			var a := F[k]; var b := F[j]
			if a.morto or b.morto or absf(a.y - b.y) > 3: continue
			var d := a.dist(b)
			if d < 2.6 and d > 0.01:
				var q := (2.6 - d) / d / 2; var dx := (a.x - b.x) * q; var dz := (a.z - b.z) * q
				if not a.alvo_treino: andar(a, dx, dz)
				if not b.alvo_treino: andar(b, -dx, -dz)
	for c in F:  # quem passa por cima de um corpo caído empurra ele
		if c.rag == null or c.fora: continue
		for f in F:
			if f.morto or f.alvo_treino or f.y > 2.0 or (f.andando < 0.1 and f.dash_t < agora) or f.dist(c) > 5.0: continue
			var v := Vector3(f.x - f.ant.x, 0, f.z - f.ant.y) / maxf(dt, 0.001); c.rag.empurrar(f.pos(), 1.5, (v * 0.25).limit_length(12.0) + Vector3(0, 1.5, 0))
	for f in F: f.ant = Vector2(f.x, f.z)
	hab.passo(dt)


# ---------- quem acerta quem ----------
func pode(a: Lutador, t: Lutador) -> bool: return t != a and not t.morto and not a.alvo_treino and (t.alvo_treino or (not Mundo.seguro(t.z) and not Mundo.seguro(a.z)))
func inimigos(a: Lutador) -> Array[Lutador]: return F.filter(func(t): return pode(a, t))

func perto(a: Lutador, maxi_d := 45.0, frente := 0.0) -> Lutador:
	var b: Lutador = null; var bd := maxi_d
	for t in F:
		if not pode(a, t) or t.invis > agora: continue
		var d := a.dist(t)
		if d > maxi_d: continue
		if frente > 0: d += absf(angle_difference(a.yaw, a.ang(t))) * frente
		if d < bd: bd = d; b = t
	return b

func mira(f: Lutador) -> Lutador:
	if f.eu: return perto(f, 22.0 if Mundo.seguro(f.z) else 40.0, 7.0)
	return f.foco if f.foco and not f.foco.morto else perto(f)


## Controle (atordoar, prender, lançar): 3 s somados em 6 s dão 2 s de imunidade e um empurrão em volta.
func controlar(t: Lutador, seg: float) -> bool:
	if t.cc_imune > agora: return false
	if t.chefe: seg *= 0.5
	t.cc = t.cc.filter(func(c): return c.t > agora - 6); t.cc.append({"t": agora, "s": seg})
	var soma := 0.0
	for c in t.cc: soma += c.s
	if soma > 3.0:
		t.cc.clear(); t.cc_imune = agora + 2; t.tonto = 0; t.preso = 0; t.caido = 0; t.cast = 0; fx.anel(t.x, t.z, 9, Color("fff6d8"))
		for o in F: if o != t and not o.alvo_treino and not o.morto and o.dist(t) < 11: empurrar(o, t.x, t.z, 34)
		dizer(t, "Imune!", Color.WHITE); return false
	return true

func empurrar(t: Lutador, x: float, z: float, v: float) -> void:
	var a := atan2(t.x - x, t.z - z); t.vx += sin(a) * v; t.vz += cos(a) * v

func atordoar(t: Lutador, s: float) -> bool:
	if t.buff("def") < 0.7 and controlar(t, s): t.tonto = maxf(t.tonto, agora + s); t.cast = 0; t.contra = 0; t.block = false; t.dash_t = minf(t.dash_t, agora); return true
	return false

func dizer(t: Lutador, s: String, c: Color, g := false) -> void: fx.numero(t.pos(6.2), s, c, g)


## o: dmg, melee, proj, area, gb, st, root, up, kb, sl, dot, down, blind, heal, low, skill, raw, src
func acertar(a: Lutador, t: Lutador, o: Dictionary) -> bool:
	if not pode(a, t): return false
	if t.inv > agora and t.eu and t.desviou != t.cd.dash: t.desviou = t.cd.dash; dizer(t, "Desviou!", Color("b8f0ff")); evento.emit("dash")
	if t.prot > agora or t.inv > agora: return false
	var frente := absf(angle_difference(t.yaw, t.ang(a))) < 1.35; var org: Vector2 = o.get("src", Vector2(a.x, a.z)); var eu := a.eu or t.eu
	if t.contra > agora and not o.get("gb") and not o.get("area"):
		if o.get("proj"): dizer(t, "Anulado", Color("ffd98a")); Som.toca("bloqueio"); return true
		if a.dist(t) <= 10:
			t.contra = 0; t.cd_max[1] = 15.0; t.cd[1] = agora + 15; t.virar(a); t.tocar("slL", 0.4, 0.06); fx.corte(t.pos(3), t.yaw, 10, Color("ffe9a0"), 0.2, -1); dizer(t, "Contra-golpe!", Color("ffd98a"), true); Som.toca("parry")
			acertar(t, a, {"dmg": 15 + o.dmg * 0.5, "raw": true, "kb": 26, "st": 0.7, "skill": true, "gb": true}); return true
	if t.block and not o.get("gb") and (frente or t.muro > agora):
		var meio := (a.pos(3.4) + t.pos(3.4)) * 0.5
		if agora - t.block_t < 0.2 and not o.get("area") and t.sem_parry < agora:
			t.aparou = true
			if t.eu: modos.M.parry += 1; evento.emit("parry"); Som.vibra(60); chute = 1
			fx.estrela(meio, Color("fff0a0"), 6.5, 0.24); fx.faiscas(meio, Color("ffe37a"), 16, 20, 0.45); fx.anel(meio.x, meio.z, 7, Color("fff0a0"), 0.3, meio.y); var pr := (a.pos() - t.pos()).normalized(); if a.corpo: a.corpo.bater(pr, 1.6)
			if t.corpo: t.corpo.bater(-pr, 0.5)
			dizer(t, "Parry!", Color("fff3b0"), true); Som.toca("parry", 1.0 if eu else 0.25)
			if not o.get("proj"): atordoar(a, 1); empurrar(a, t.x, t.z, 12)
			if eu: pausa_golpe = 0.07; tremor = 0.35
			return true
		t.barra -= o.dmg; t.apanhou = agora; Som.toca("bloqueio", 1.0 if eu else 0.2); fx.faiscas(meio, Color("9fe0ff"), 6, 10, 0.35, 0.3); var rb := (t.pos() - a.pos()).normalized(); t.corpo.bater(rb, 0.6 + o.dmg * 0.04)  # a defesa segura, mas o corpo sente
		for i in 2: if t.y < 0.5 and o.dmg > 7: fx.marcas.por(Marcas.RISCO, t.pos() + Vector3(cos(t.yaw), 0, -sin(t.yaw)) * (0.7 - i * 1.4) + rb * 0.8, atan2(rb.x, rb.z), Vector2(0.28, 1.3), 6.0, fx.agora)
		if t.barra <= 0: t.barra = 0; t.block = false; t.quebrada = agora + 1.5; atordoar(t, 1.5); dizer(t, "Defesa quebrada!", Color("ff7a5c"), true); fx.faiscas(t.pos(3), Color("7fd0f0"), 22, 18, 0.7); t.corpo.bater(rb, 1.8); Som.toca("quebra", 1.0 if eu else 0.25)
		return true
	if t.muro > agora and o.get("proj"): Som.toca("bloqueio", 0.6); return true
	var d: float = o.dmg
	if not o.get("raw"):
		var at := a.buff("atk"); d *= Dados.RAR[a.a.rar].mult * (at if at > 0 else 1.0) * (1.0 + 0.3 * clampf(a.furia / 40.0, 0, 1) if a.buff("rage") > 0 else 1.0)
	if o.get("low") and t.vida < 40: d *= 1.3
	if t.eu: d *= a.poder
	d *= 1.0 - t.buff("def")
	if t.buff("rage") > 0: t.furia += d
	if a.eu: modos.M.dmg += d
	t.vida -= d; t.apanhou = agora; t.golpe_id += 1
	var forte := d > 12; var rumo := Vector3(t.x - org.x, 0.0, t.z - org.y); rumo = rumo.normalized() if rumo.length() > 0.1 else Vector3(sin(a.yaw), 0, cos(a.yaw)); t.golpe_de = Vector2(a.x, a.z)
	if t.corpo: t.corpo.bater(rumo, 1.5 if forte else 0.8)
	if a.corpo and o.get("melee"): a.corpo.bater(-rumo, 0.25)  # a pancada também volta para quem bateu
	if forte and t.y < 1.0: fx.poeira(t.pos(0.3), 6, 1.0)
	if eu: cam.impacto(rumo * (0.55 if forte else 0.22) * (1.0 if a.eu else -1.0)); if a.eu: evento.emit("acerto")
	if eu: dizer(t, str(roundi(d)), Color("ff8a70") if t.eu else (Color("ffd23c") if o.get("skill") else Color.WHITE), o.get("skill", false))
	Som.toca("pancada" if forte else ("golpe" if a.a.fam in ["punhos", "pesada"] else "corte"), 1.0 if eu else 0.16)
	fx.faiscas(t.pos(3), a.cor, 14 if forte else 6, 16, 0.5, 0.4, 26.0, rumo); fx.faiscas(t.pos(3.2), Color.WHITE, 3, 26, 0.28, 0.25, 8.0, rumo)
	if fx.nivel > 0 or eu: var dd := cam.global_position - t.pos(3.2); fx.estrela(t.pos(3.2) + dd.normalized() * 1.6, Color("ffd873") if forte else a.cor.lerp(Color.WHITE, 0.4), 3.6 if forte else 2.1)
	if t.eu: Som.vibra(45 if forte else 20)
	elif a.eu: Som.vibra(24 if forte else 9)
	if eu: pausa_golpe = maxf(pausa_golpe, 0.075 if forte else 0.05); tremor = maxf(tremor, 0.55 if forte else 0.2)
	if o.get("heal"): a.vida = minf(a.vida_max, a.vida + o.heal)
	var kb: float = o.get("kb", 0.0)
	if kb != 0 and not t.alvo_treino: empurrar(t, a.x if kb < 0 else org.x, a.z if kb < 0 else org.y, kb)
	if o.get("dot") and not t.alvo_treino: t.fogo = agora + 3; t.fogo_t = agora + 0.5; t.fogo_de = a; t.fogo_cor = a.cor
	var sl: float = o.get("sl", 0.0)
	if sl > 0: t.lento_f = 0.5 if sl > 1 else 0.55; t.lento = agora + (sl if sl > 1 else 1.2)
	if o.get("blind") and not t.alvo_treino: t.cego = agora + 1
	if t.vida <= 0: matar(a, t, o); return true
	t.tocar("susto", 0.25)
	if o.get("up") and t.buff("def") < 0.7 and controlar(t, 0.8): t.vy = 32; t.y = maxf(t.y, 0.1); t.tonto = maxf(t.tonto, agora + 0.8); t.cast = 0; t.block = false; t.contra = 0
	elif o.get("down") and t.buff("def") < 0.7 and controlar(t, 0.9):
		t.caido = agora + 0.9; t.tonto = 0; t.cast = 0; t.block = false; t.contra = 0
		depois(0.9, func(): if not t.morto: t.prot = maxf(t.prot, agora + 0.4))
	elif o.get("st"): atordoar(t, o.st)
	if o.get("root") and t.cc_imune < agora and t.preso < agora and controlar(t, o.root): t.preso = agora + o.root; fx.novo(Efeitos.F.chao, a.cor, o.root, func(m: Node3D, _k, _s): m.position = Vector3(t.x, 0.3, t.z); m.scale = Vector3.ONE * 3, 5)
	if t.y > 0.5 and o.get("melee"): t.vy = maxf(t.vy, 9)
	return true


func matar(a: Lutador, t: Lutador, o: Dictionary) -> void:
	if t.alvo_treino: t.vida = 100; dizer(t, "Treino: 100", Color("d9b878")); return
	if t.renasce > agora:
		t.renasce = 0; t.vida = 25; t.prot = agora + 1; t.fogo = 0; fx.pilar(t.x, t.z, 4, 24, Color("ff9a3c"), 0.8); fx.anel(t.x, t.z, 12, Color("ffcf5c")); Som.toca("raro"); dizer(t, "Renasceu!", Color("ffcf5c"), true); return
	t.morto = true; t.cast = 0; t.block = false; t.vida = 0; t.morto_t = agora; t.contra = 0; t.fogo = 0; t.golpe_id += 1; mundo.festa = 1; t.corpo.reiniciar = true
	var g := atan2(t.x - a.x, t.z - a.z); t.vx = sin(g) * 22; t.vz = cos(g) * 22; t.vy = 18; t.y = maxf(0.1, t.y)
	var eu := a.eu or t.eu; Som.toca("queda", 1.0 if eu else 0.2)
	if eu: Som.toca("torcida", 0.5)
	fx.faiscas(t.pos(3), a.cor, 24, 20, 0.7, 0.8, 26.0, Vector3(sin(g), 0.4, cos(g))); mundo.confete(t.pos(3)); if eu: cam.fechar(0.9)
	depois(0.7, func(): if not a.morto and not a.fora and a.corpo and a.andando < 0.1: a.encenar(["Reacao_Comemoracao", "Gesto_Vitoria", "Pose_Heroi"].pick_random(), 1.7, 1.2))
	if o.get("skill") and a.eu: evento.emit("fin")
	modos.derrotou(a, t); caiu.emit(t, a); modos.caiu(t)
	# com habilidade vem a cena inteira; com golpe comum, só o ato final
	if cena.pode(a, t, o): cena.comecar(a, t, not o.get("skill", false) or t.eu or Salvo.cenas == 1)
	elif o.get("skill"): fin.finalizar(a, t)


# ---------- ações ----------
func alcance(f: Lutador) -> float: return Poses.alcance(f.a.fam) + (3.0 if f.chefe else 0.0)

func cone(f: Lutador, r: float, ang: float, o: Dictionary) -> int:
	var n := 0; o = o.duplicate(); o.melee = true
	for t in inimigos(f):
		var d := f.dist(t)
		if d < r + 1 and absf(t.y - f.y) < 9 and (d < 2.5 or absf(angle_difference(f.yaw, f.ang(t))) < ang / 2 + 0.2) and acertar(f, t, o): n += 1
	return n

func circulo(f: Lutador, x: float, z: float, r: float, o: Dictionary) -> int:
	var n := 0; o = o.duplicate(); o.area = true; o.src = Vector2(x, z)
	for t in inimigos(f): if Vector2(t.x - x, t.z - z).length() < r + 1 and t.y < 14 and acertar(f, t, o): n += 1
	return n

func atacar(f: Lutador) -> void:
	if not f.livre() or f.block: return
	if agora - f.combo_t > 1.1: f.combo = 0
	var i := f.combo; var h := 0.72 if f.buff("haste") > 0 else 1.0; var mv: String = (Poses.COMBO2 if f.varia else Poses.COMBO)[f.a.fam][i]; var t := mira(f)
	if t and f.dist(t) < 16:
		f.virar(t); var d := f.dist(t)
		if d > 4: var v := minf(26, d * 3); f.vx += sin(f.yaw) * v; f.vz += cos(f.yaw) * v
		if t.y > 2 and d < 9: f.vy = maxf(f.vy, 15); f.y = maxf(f.y, 0.1)
	f.atk_t = agora; f.act = agora + 0.34 * h; f.combo_t = agora + 0.34 * h; f.combo = i + 1; f.invis = 0; f.golpe_id += 1
	f.tocar(mv, 0.42 * h, 0.12 * h); Som.toca("vento", 0.8 if f.eu else 0.1); var tok := f.golpe_id
	depois(0.12 * h, func():
		if f.ocupado() or f.golpe_id != tok: return
		rastro(f, mv, alcance(f), f.cor); _no_chao(f, mv, i == 3)
		var n := cone(f, alcance(f), 2, {"dmg": 9.0, "down": 1, "kb": 20.0} if i == 3 else {"dmg": 5.0, "st": 0.42, "kb": 5.0})
		if n and f.eu: evento.emit("hit"); if i == 3: evento.emit("combo"))
	if i == 3: f.combo = 0; f.act = agora + 1

## O que o golpe deixa no chão: corte de lâmina, rachadura e poeira do pé que empurra.
func _no_chao(f: Lutador, mv: String, ultimo: bool) -> void:
	if f.y > 1.0 or (fx.nivel == 0 and not f.eu): return
	var fr := Vector3(sin(f.yaw), 0, cos(f.yaw)); var pe := f.pos(0.2) - fr * 0.9
	if mv in ["chop", "upper"] and f.z < 58:
		var q := f.pos() + fr * (3.6 if f.a.fam != "punhos" else 2.8)
		if f.a.fam in ["punhos", "pesada"]: fx.marcas.por(Marcas.RACHA, q, randf() * 6, Vector2.ONE * (3.4 if ultimo else 2.2), 10.0, fx.agora)
		else: fx.marcas.por(Marcas.CORTE, q, f.yaw + randf_range(-0.15, 0.15), Vector2(0.30, 2.6), 9.0, fx.agora)
		fx.poeira(q + Vector3(0, 0.3, 0), 5 if ultimo else 3, 0.8)
	elif ultimo: fx.poeira(pe, 4, 0.7)
	elif f.eu: fx.poeira(pe, 1, 0.5)


## o brilho do corte acompanha o sentido do golpe
func rastro(f: Lutador, mv: String, r: float, c: Color) -> void: rastro_em(f.pos(3.3), f.yaw, mv, r, c)
func rastro_em(p: Vector3, yaw: float, mv: String, r: float, c: Color) -> void:
	match mv:
		"slR": fx.corte(p, yaw, r, c, 0.18, 1)
		"slL": fx.corte(p, yaw, r, c, -0.15, -1)
		"chop": fx.corte(p, yaw, r, c, PI / 2, 1)
		"upper": fx.corte(p, yaw, r, c, PI / 2, -1)
		"dbl": fx.corte(p, yaw, r, c, 0.7, 1); fx.corte(p, yaw, r, c, -0.7, -1)
		"hook": fx.corte(p, yaw, r * 0.8, c, 0.05, 1)
		_: fx.linha(p + Vector3(0, 0.3, 0), yaw, r, c, 0.55, 0.18)

func defender(f: Lutador, sim: bool) -> void:
	if sim:
		if f.block or f.ocupado() or f.cast or f.contra > agora or f.quebrada > agora: return
		if f.act > agora and f.combo == 0: return
		f.block = true; f.block_t = agora; f.aparou = false; f.invis = 0; f.golpe_id += 1
		if f.eu: evento.emit("block")
	elif f.block:
		f.block = false
		if not f.aparou: f.sem_parry = agora + 1

func esquivar(f: Lutador, dx: float, dz: float) -> bool:
	if f.ocupado() or f.preso > agora or f.cast or f.cd.dash > agora or f.dash_t > agora or (f.act > agora and f.combo == 0 and f.combo_t > agora): return false
	var a := atan2(dx, dz) if Vector2(dx, dz).length() > 0.1 else f.yaw + PI
	defender(f, false); f.cd.dash = agora + 2; f.dash_t = agora + 0.2; f.inv = agora + 0.15; f.dash_v = Vector2(sin(a), cos(a)) * 68; f.dash_o = null; f.act = agora; f.golpe_id += 1
	f.tocar("recuo" if absf(angle_difference(a, f.yaw)) > 2 else "dash", 0.25); Som.toca("dash", 0.9 if f.eu else 0.12)
	if f.eu: chute = 0.7; Som.vibra(12); evento.emit("usedash")
	if fx.nivel > 0:
		for i in 3: depois(i * 0.05, func(): fantasma(f, Color("ff6a4a") if f.eu else Color("fff4dc"), 0.28))
	fx.poeira(f.pos(0.3), 7, 1.0); f.dash_fim = agora
	if f.y < 0.5: for i in 2: fx.marcas.por(Marcas.RISCO, f.pos() + Vector3(cos(a), 0, -sin(a)) * (0.6 - i * 1.2) + Vector3(sin(a), 0, cos(a)) * 1.6, a, Vector2(0.32, 2.1), 6.0, fx.agora)
	depois(0.2, func(): if not f.morto and f.y < 0.5: fx.poeira(f.pos(0.3), 4, 0.8); fx.marcas.por(Marcas.RISCO, f.pos(), a, Vector2(0.5, 1.2), 6.0, fx.agora))
	return true

## Cópia congelada do lutador, usada no rastro do dash, nos clones e no gigante.
func fantasma(f: Lutador, c: Color, vida: float, passo = null) -> Node3D:
	var m := ShaderMaterial.new(); m.shader = load("res://assets/shaders/efeito.gdshader"); m.set_shader_parameter("cor", c); m.set_shader_parameter("brilho", 0.45)
	var n := congelar(f, m)
	var base := f.no.global_transform
	return fx.objeto(n, vida, func(q: Node3D, k: float):
		m.set_shader_parameter("alfa", 0.62 * (1.0 - k) if passo == null else 0.75)
		if passo == null: q.transform = base
		else: passo.call(q, k, m))

## Repete o esqueleto na pose de agora, sem animação: bem mais barato que recalcular a malha.
func congelar(f: Lutador, m: Material) -> Node3D:
	var n := Node3D.new(); n.transform = f.corpo.rig.transform; var sk := f.corpo.sk.duplicate(0); n.add_child(sk)
	for i in sk.get_children(): if i is MeshInstance3D: i.material_override = m; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fora := Node3D.new(); fora.add_child(n); return fora


# ---------- movimento ----------
func andar(f: Lutador, dx: float, dz: float) -> void:
	if modos.dentro(f.x + dx, f.z + dz): f.x += dx; f.z += dz
	elif modos.dentro(f.x + dx, f.z): f.x += dx
	elif modos.dentro(f.x, f.z + dz): f.z += dz

func _mexer(f: Lutador, dt: float) -> void:
	f.andando = 0
	if f.morto and not f.parado: f.posar(dt); return
	if f.fogo > agora and agora > f.fogo_t and not f.morto:
		f.fogo_t = agora + 0.5; f.vida -= 1; f.apanhou = agora; fx.faiscas(f.pos(3), f.fogo_cor, 4, 6, 0.5, 0.5, -4)
		if f.vida <= 0: matar(f.fogo_de, f, {"skill": true})
	if not f.morto:
		if agora - f.apanhou > 2.5 and not f.block: f.barra = minf(40, f.barra + 14 * dt)
		if Mundo.seguro(f.z) and not f.alvo_treino: f.vida = minf(f.vida_max, f.vida + 40 * dt)
		elif agora - f.apanhou > 6 and not f.chefe: f.vida = minf(f.vida_max, f.vida + (100 if f.alvo_treino else 5) * dt)
		if f.muro > agora: f.block = true; f.barra = maxf(f.barra, 25); f.era_muro = true
		elif f.era_muro: f.era_muro = false; f.block = false
		if not f.ocupado() and f.preso < agora and f.dash_t < agora and f.salto == null and (f.mx != 0 or f.mz != 0):
			var l := Vector2(f.mx, f.mz).length()
			var v := 17 * minf(1, l) * (0.42 if f.block else 1.0) * (0.35 if f.contra > agora else 1.0) * (f.lento_f if f.lento > agora else 1.0) * (0.35 if f.act > agora else 1.0) * (0.3 if f.cast else 1.0) * (1.2 if f.buff("haste") > 0 else 1.0)
			f.andando = v / 17; andar(f, f.mx / l * v * dt, f.mz / l * v * dt)
			var g := atan2(f.mx, f.mz)
			if f.eu and f.act < agora and not f.block and not f.cast and f.contra < agora: f.yaw += clampf(angle_difference(f.yaw, g), -14 * dt, 14 * dt)
			f.rumo = angle_difference(f.yaw, g)
	if f.dash_t > agora:
		andar(f, f.dash_v.x * dt, f.dash_v.y * dt)
		if f.dash_o != null:
			for t in inimigos(f): if not f.dash_hits.has(t) and f.dist(t) < 5: f.dash_hits[t] = 1; fx.corte(f.pos(3.2), f.yaw, 7, f.cor, randf_range(-0.5, 0.5), 1); var o: Dictionary = f.dash_o.duplicate(); o.melee = true; acertar(f, t, o)
	else: f.dash_o = null
	if f.salto != null:
		var s: Dictionary = f.salto; var k := clampf((agora - s.t) / s.d, 0, 1); var nx := lerpf(s.x0, s.x1, k); var nz := lerpf(s.z0, s.z1, k)
		if modos.dentro(nx, nz): f.x = nx; f.z = nz
		f.y = sin(k * PI) * s.h; f.vy = 0
		if k >= 1: f.salto = null
	elif f.y > 0 or f.vy > 0:
		f.vy -= 72 * dt; f.y += f.vy * dt
		if f.y <= 0:
			if f.vy < -20 and not f.alvo_treino: fx.poeira(f.pos(0.4), 9, 1.2); if f.eu: cam.impacto(Vector3(0, f.vy * 0.03, 0))
			f.y = 0; f.vy = 0
	if f.alvo_treino: f.vx = 0; f.vz = 0
	else: andar(f, f.vx * dt, f.vz * dt)
	var q := exp(-6.5 * dt); f.vx *= q; f.vz *= q
	if f.tipo == "b" and f.z > 56 and not f.morto: f.z = 56
	f.hist_t -= dt
	if f.hist_t < 0:
		f.hist_t = 0.1; f.hist.append(Vector2(f.x, f.z))
		if f.hist.size() > 20: f.hist.remove_at(0)
	if f.block and f.eu:
		var t := mira(f)
		if t and f.dist(t) < 26: f.yaw += clampf(angle_difference(f.yaw, f.ang(t)), -10 * dt, 10 * dt)
	f.posar(dt)
