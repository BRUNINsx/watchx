class_name Hud
extends Control
## Botões de toque, barras e avisos durante a luta. É um desenho só, para custar pouco no celular.

signal abrir(tela: String)
const TUT := [["move", "Arraste o dedo no lado esquerdo para andar"], ["hit", "Chegue perto dos bonecos de palha e segure a espada"], ["usedash", "Toque na seta dupla para dar um dash"], ["block", "Segure o escudo para defender. No instante do golpe, vira parry"], ["skill", "Use uma habilidade: botão 1 ou 2"], ["spin", "Toque na estrela do topo para girar sua primeira arma"], ["equip", "Toque na espada do topo e equipe a arma nova"], ["arena", "Agora atravesse o portal vermelho e lute!"]]
var L: Luta
var marg := Vector4(20, 14, 20, 14)  ## recuo por causa do furo da câmera e dos cantos
var _dedo := {}        ## dedo -> o que ele segura
var _joy := Vector2.ZERO; var _joy_c := Vector2.ZERO
var _b := {}           ## botões: nome -> [centro, raio]
var _aviso := {}; var _grande := {}; var _hab := {}; var _escuro := {}; var _feed: Array = []; var _ganho := {}
var _ic := {}
var _vida := 100.0; var _apert := {}
var _barras := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	for n in ["espada", "escudo", "dash", "giro", "pausa", "missao", "arena"]: _ic[n] = Tema.icone(n)
	L.aviso.connect(func(a, b, c): _aviso = {"t": 0.0, "a": a, "b": b, "c": c})
	L.grande.connect(func(t): _grande = {"t": 0.0, "a": t})
	L.habilidade.connect(func(n, c): _hab = {"t": 0.0, "a": n, "c": c})
	L.escurecer.connect(func(c): _escuro = {"t": 0.0, "c": c})
	L.caiu.connect(func(q: Lutador, p: Lutador): if L.modos.nome == "livre": _feed.append({"t": 0.0, "a": p.nome, "b": q.nome, "eu": p.eu or q.eu}); if _feed.size() > 4: _feed.pop_front())
	L.evento.connect(evento); resized.connect(medir); medir()


## o que o tutorial espera e o que conta para missões
func evento(k: String) -> void:
	if k in ["parry", "combo", "dash", "kill", "fin"]: Salvo.ev(k)
	if Salvo.tut < TUT.size() and L.modos.nome in ["livre", "treino"] and (TUT[Salvo.tut][0] == k or (k == "arena" and Salvo.tut > 0)): Salvo.tut = 99 if k == "arena" else Salvo.tut + 1; Salvo.marcar(); Som.toca("ganhou", 0.5)


func ganhou(texto: String, cor: Color, img: Texture2D) -> void: _ganho = {"t": 0.0, "a": texto, "c": cor, "i": img}


func medir() -> void:
	var s := get_viewport_rect().size; var j := DisplayServer.window_get_size(); var a := DisplayServer.get_display_safe_area() if OS.has_feature("mobile") else Rect2i(Vector2i.ZERO, j)
	var e := s.x / maxf(1, j.x); marg = Vector4(maxf(20, a.position.x * e + 8), maxf(14, a.position.y * e + 4), maxf(20, (j.x - a.end.x) * e + 8), maxf(14, (j.y - a.end.y) * e + 6))
	var k := Salvo.bs; var x := s.x - marg.z; var y := s.y - marg.w; _b.clear()
	_b.atk = [Vector2(x - 92 * k, y - 96 * k), 70 * k]
	_b.block = [Vector2(x - 238 * k, y - 62 * k), 47 * k]; _b.dash = [Vector2(x - 220 * k, y - 172 * k), 44 * k]
	_b.h0 = [Vector2(x - 150 * k, y - 262 * k), 47 * k]; _b.h1 = [Vector2(x - 44 * k, y - 236 * k), 47 * k]
	_joy_c = Vector2(marg.x + 150 * k, y - 140 * k)
	if Salvo.left:
		for n in _b: _b[n][0].x = s.x - _b[n][0].x + marg.x - marg.z
		_joy_c.x = s.x - _joy_c.x
	var i := 0
	for n in ["pausa", "espada", "giro"]: _b[n] = [Vector2(s.x - marg.z - 28 - i * 66, marg.y + 28), 28]; i += 1


func soltar() -> void: _dedo.clear(); _apert.clear(); _joy = Vector2.ZERO; L.quer.atk = false; L.quer.block = false


func _input(e: InputEvent) -> void:
	if not visible or L.pausado: return
	if L.cena.ativa and e is InputEventScreenTouch and e.pressed: # na cena só valem pular, pausa e já ir segurando o direcional
		if e.position.distance_to(_pular()) < 70: L.cena.pular(); Som.toca("toque", 0.6)
		elif e.position.distance_to(_b.pausa[0]) < 40: abrir.emit("pausa")
		elif (e.position.x > size.x * 0.55) if Salvo.left else (e.position.x < size.x * 0.45): _tocar(e.index, e.position)
		return
	if e is InputEventScreenTouch:
		if e.pressed: _tocar(e.index, e.position)
		elif _dedo.has(e.index): _soltar_dedo(e.index)
	elif e is InputEventScreenDrag and _dedo.has(e.index):
		var d: Dictionary = _dedo[e.index]
		if d.k == "joy":
			var v: Vector2 = e.position - d.o; var r := 62.0 * Salvo.bs
			if v.length() > r * 1.5: d.o = e.position - v.normalized() * r * 1.5  # a base segue o dedo
			_joy = v.limit_length(r) / r
			if _joy.length() < 0.14: _joy = Vector2.ZERO
		elif d.k in ["cam", "atk", "block"]:
			d.m += e.relative.length()
			if d.k == "cam" or d.m > 16: L.cam.yaw = wrapf(L.cam.yaw - e.relative.x * 0.0062 * Salvo.sens, -PI, PI); L.cam.inclina = clampf(L.cam.inclina + e.relative.y * 0.0035 * Salvo.sens, 0.06, 0.95); L.cam.toque = L.cam._t


func _tocar(i: int, p: Vector2) -> void:
	if _dedo.has(i): # o Android às vezes avisa duas vezes do mesmo toque
		if p.distance_to(_dedo[i].p) < 2: return
		_soltar_dedo(i)
	for n in _b:
		if p.distance_to(_b[n][0]) < _b[n][1] * 1.16 + 4:
			if n in ["pausa", "espada", "giro"]: abrir.emit({"pausa": "pausa", "espada": "arsenal", "giro": "girar_ja"}[n]); Som.toca("toque", 0.6); return
			_dedo[i] = {"k": n, "m": 0.0, "p": p}; _apert[n] = 1.0
			match n:
				"atk": L.quer.atk = true
				"block": L.quer.block = true
				"dash": L.esquivar(L.P, L.mover.x, L.mover.y)
				"h0": L.hab.usar(L.P, 0)
				"h1": L.hab.usar(L.P, 1)
			return
	var s := get_viewport_rect().size
	if (p.x > s.x * 0.55) if Salvo.left else (p.x < s.x * 0.45):
		if not _dedo.values().any(func(d): return d.k == "joy"): _dedo[i] = {"k": "joy", "o": p, "p": p}; return
	_dedo[i] = {"k": "cam", "m": 0.0, "p": p}


func _soltar_dedo(i: int) -> void:
	var k: String = _dedo[i].k; _dedo.erase(i)
	if k == "joy": _joy = Vector2.ZERO
	elif k == "atk": L.quer.atk = false
	elif k == "block": L.quer.block = false


func _process(dt: float) -> void:
	if not visible: return
	var v := _joy
	if OS.has_feature("pc"): # teclado, só para testar no computador
		var t := Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
		if t != Vector2.ZERO: v = t.normalized()
	var a := L.cam.yaw; var f := Vector2(sin(a), cos(a)); var dir := Vector2(-cos(a), sin(a)); L.mover = dir * v.x - f * v.y
	if v.length() > 0.5: evento("move")
	if L.P.z < 56 and L.modos.nome == "livre" and Salvo.tut < 99: evento("arena")
	if L.cena.ativa: queue_redraw(); return  # os avisos esperam a cena acabar
	for q in [_aviso, _grande, _hab, _escuro, _ganho] + _feed: if not q.is_empty(): q.t += dt
	_feed = _feed.filter(func(q): return q.t < 5)
	for n in _apert: _apert[n] = move_toward(_apert[n], 1.0 if _dedo.values().any(func(d): return d.k == n) else 0.0, dt * 7)
	_vida = lerpf(_vida, L.P.vida, 1 - exp(-7 * dt)); queue_redraw()


# ---------- desenho ----------
func _txt(p: Vector2, t: String, tam: int, c: Color, f: Font = Tema.forte, meio := 0, borda := 6) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x; p.x -= w * [0.0, 0.5, 1.0][meio]
	if borda: draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, borda, Color(Tema.TINTA, c.a))
	draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, c)

func _barra(r: Rect2, v: float, c: Color, atras := 0.0) -> void:
	draw_rect(r.grow(2), Color(Tema.TINTA, 0.85)); draw_rect(r, Color("4a2a30"))
	if atras > v: draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(atras, 0, 1), r.size.y)), Color("f7e2c0"))
	var f := Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)); draw_rect(f, c); draw_rect(Rect2(f.position, Vector2(f.size.x, r.size.y * 0.35)), Color(1, 1, 1, 0.22))

func _botao(n: String, c: Color, ic: Texture2D, cd := 0.0, seg := 0.0, apagado := false) -> void:
	var p: Vector2 = _b[n][0]; var q: float = _apert.get(n, 0.0); var r: float = _b[n][1] * (1 - q * 0.07)
	draw_circle(p + Vector2(0, 4), r, Color(0, 0, 0, 0.28), true, -1, true); draw_circle(p, r, Color(Tema.TINTA, 0.78), true, -1, true); draw_circle(p, r * 0.87, Color(c.lightened(q * 0.25), 0.35 if apagado else 0.92), true, -1, true)
	draw_arc(p, r * 0.96, 0, TAU, 40, Color(Tema.OURO, 0.9 if not apagado else 0.35), 2.5, true)
	var l := r * 1.02
	if ic: draw_texture_rect(ic, Rect2(p - Vector2.ONE * l * 0.5, Vector2.ONE * l), false, Color(Tema.PAPEL, 0.35 if apagado or cd > 0 else 1.0))
	if cd > 0:
		var pts := PackedVector2Array([p]); for i in 25: pts.append(p + Vector2.from_angle(-PI / 2 + TAU * cd * i / 24) * r * 0.87)
		if cd > 0.01: draw_colored_polygon(pts, Color(0.05, 0.02, 0.04, 0.55))
		if seg > 0: _txt(p + Vector2(0, r * 0.24), str(ceili(seg)), int(r * 0.7), Color.WHITE, Tema.forte, 1)

func _pular() -> Vector2: return Vector2(size.x - marg.z - 150, marg.y + 30)

## A cena de finalização: faixas de cinema, linhas de velocidade, nome do golpe e contagem.
func _cena(s: Vector2) -> void:
	var C := L.cena; var t := C.t; var e := clampf(t * 7, 0, 1); var h := s.y * 0.095 * e; var c := C.c.lightened(0.15); var m := s * 0.5
	if C.linhas > 0.01:
		var r := RandomNumberGenerator.new(); r.seed = int(t * 18)
		for i in 46:
			var g := TAU * i / 46 + r.randf() * 0.1; var u := Vector2.from_angle(g); var w := r.randf_range(0.006, 0.022); var ini := s.x * r.randf_range(0.27, 0.46); var f := s.x * 0.75
			draw_colored_polygon([m + u * ini, m + Vector2.from_angle(g - w) * f, m + Vector2.from_angle(g + w) * f], Color(1, 1, 1, 0.75 * minf(1, C.linhas)))
	if C.fenda >= 0.0: # o corte que divide a tela
		var a := Vector2(0, s.y * 0.72); var b := Vector2(s.x, s.y * 0.28); var q := a.lerp(b, minf(1, C.fenda * 6)); var w := 3.0 + 46.0 * smoothstep(0.35, 1.0, C.fenda); var n := (b - a).orthogonal().normalized() * w
		draw_colored_polygon([a + n * 0.5, q + n * 0.2, q - n * 0.2, a - n * 0.5], Color.WHITE); draw_line(a + n, q + n * 0.6, Color(c, 0.9), 3, true); draw_line(a - n, q - n * 0.6, Color(c, 0.9), 3, true)
	if C.trinca >= 0.0: # o espaço trincando a partir do soco
		var r := RandomNumberGenerator.new(); r.seed = 9; var o := m + Vector2(40, -10)
		for i in 15:
			var g := TAU * i / 15 + r.randf_range(-0.15, 0.15); var q := o; var l := s.x * 0.62 * minf(1, C.trinca * 1.4) / 7
			for k in 7:
				g += r.randf_range(-0.4, 0.4); var z := q + Vector2.from_angle(g) * l * r.randf_range(0.7, 1.3); draw_line(q, z, Color(C.d.lightened(0.5), 0.6), 9.0 - k, true); draw_line(q, z, Color.WHITE, 4.5 - k * 0.5, true)
				if k % 2: draw_line(z, z + Vector2.from_angle(g + r.randf_range(0.7, 1.5) * (1 if i % 2 else -1)) * l * 0.9, Color.WHITE, 2, true)
				q = z
	if C.clarao > 0.01: draw_rect(Rect2(Vector2.ZERO, s), Color(C.clarao_c, minf(1, C.clarao)))
	draw_rect(Rect2(0, 0, s.x, h), Color("0a060c")); draw_rect(Rect2(0, s.y - h, s.x, h), Color("0a060c"))
	var na_arena := t >= C.queda_t; var k := t - C.titulo_t
	if C.titulo_t >= 0 and k > 0 and (k < 1.15 or na_arena):
		if na_arena: k = t - C.queda_t
		var en := 1.0 - pow(1.0 - clampf(k * 5, 0, 1), 3); var sai := clampf((k - 0.98) * 6, 0, 1) if not na_arena else 0.0; var tam := 46; var w := Tema.titulo.get_string_size(C.nome, 0, -1, tam).x
		while w > s.x * 0.62 and tam > 26: tam -= 2; w = Tema.titulo.get_string_size(C.nome, 0, -1, tam).x
		var x := lerpf(-w - 160, marg.x + 26, en) - sai * (w + 260); var y := s.y - h - 62
		draw_colored_polygon([Vector2(x - 60, y - 34), Vector2(x + w + 62, y - 50), Vector2(x + w + 26, y + 38), Vector2(x - 60, y + 44)], Color(0.05, 0.02, 0.05, 0.86)); draw_colored_polygon([Vector2(x - 60, y + 44), Vector2(x + w + 26, y + 38), Vector2(x + w + 22, y + 46), Vector2(x - 60, y + 54)], c)
		_txt(Vector2(x, y - 22), C.nome_arma, 19, c.lightened(0.25), Tema.forte, 0, 5); _txt(Vector2(x, y + 24), C.nome, tam, Color.WHITE, Tema.titulo, 0, 8)
	if C.golpes > 1 and not na_arena:
		var z := maxf(0, 1 - (t - C.golpe_t) * 8); var x := s.x - marg.z - 40; _txt(Vector2(x, h + 92), str(C.golpes), int(72 + 26 * z), Color.WHITE.lerp(c, z), Tema.titulo, 2, 14); _txt(Vector2(x, h + 122), "golpes", 22, c.lightened(0.3), Tema.forte, 2, 6)
	if t > 0.25: var b := _pular(); draw_style_box(_cx_pular, Rect2(b - Vector2(62, 21), Vector2(124, 42))); _txt(b + Vector2(0, 7), "Pular", 19, Tema.PAPEL, Tema.forte, 1, 0); draw_texture_rect(_ic.pausa, Rect2(_b.pausa[0] - Vector2(15, 15), Vector2(30, 30)), false, Color(1, 1, 1, 0.8))

var _cx_pular := Tema.caixa(Color(0.08, 0.04, 0.07, 0.7), 21, Color(Tema.PAPEL, 0.6), 2)

func _draw() -> void:
	if L.cena.ativa: _cena(size); return
	var P := L.P; var t := L.agora; var s := size; var livre := not P.morto; var M := L.modos.M
	_inimigos(s)
	# dano e vida baixa: bordas vermelhas
	var dor := maxf(clampf(1 - (t - P.apanhou) * 3, 0, 1) * 0.3, clampf((35 - P.vida) / 35, 0, 1) * (0.32 + 0.12 * sin(t * 6)) if livre else 0.0)
	if dor > 0.02: _moldura(s, Color(0.75, 0.05, 0.08, dor), 90)
	if not _escuro.is_empty() and _escuro.t < 0.9: draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.01, 0.05, 0.42 * sin(_escuro.t / 0.9 * PI)))
	# eu
	var x := marg.x; var y := marg.y; var larg := 270.0; var cor := Tema.rar(P.a.rar, true) if P.a.i > 0 else Tema.PAPEL
	_barra(Rect2(x, y + 4, larg, 20), P.vida / 100, Color("e2483d") if P.vida < 35 else Color("5fb04a"), _vida / 100); _txt(Vector2(x + 8, y + 20), str(ceili(maxf(0, P.vida))), 17, Color.WHITE, Tema.forte, 0, 5)
	_barra(Rect2(x, y + 31, larg * 0.62, 8), P.barra / 40, Color("6cc8f0") if P.quebrada < t else Color("8a5a5a"))
	_txt(Vector2(x, y + 64), P.a.skin.name if P.varia else P.a.name, 19, cor)
	var bx := x; for q in [[P.cc_imune > t, "Imune"], [P.renasce > t, "Renascer"], [P.buff("atk") > 0, "Força"], [P.buff("def") > 0, "Guarda"], [P.buff("haste") > 0, "Pressa"], [P.invis > t, "Invisível"], [P.fogo > t, "Queimando"], [P.lento > t, "Lento"], [P.preso > t, "Preso"]]:
		if q[0]: _txt(Vector2(bx, y + 88), q[1], 15, Color("ffd98a")); bx += 26 + Tema.forte.get_string_size(q[1], 0, -1, 15).x
	# botões
	var pr := not P.ocupado()
	_botao("atk", Tema.LACA, _ic.espada, 0, 0, not pr); _botao("block", Color("2f5f78"), _ic.escudo, clampf((P.quebrada - t) / 1.5, 0, 1), P.quebrada - t, not pr); _botao("dash", Color("4c6b3a"), _ic.dash, clampf((P.cd.dash - t) / 2, 0, 1), 0, not pr)
	for i in 2:
		var n := "h%d" % i; var gb: bool = P.a.ab[i].get("gb", false); var falta: float = P.cd[i] - t; _botao(n, (Color("8d3a1c") if gb else Color("5b3b86")) if falta <= 0 else Color("3a2c34"), null, clampf(falta / P.cd_max[i], 0, 1), falta, not pr)
		if falta <= 0: _txt(_b[n][0] + Vector2(0, _b[n][1] * 0.26), str(i + 1), int(_b[n][1] * 0.8), Tema.PAPEL, Tema.titulo, 1, 0)
		_txt(_b[n][0] + Vector2(0, -_b[n][1] - 7), P.a.ab[i].name, 13, Color(Tema.PAPEL, 0.95), Tema.forte, 1, 5)
	var jo := _joy_c; for d in _dedo.values(): if d.k == "joy": jo = d.o
	var jr := 82.0 * Salvo.bs; var ativo := _dedo.values().any(func(d): return d.k == "joy"); draw_circle(jo, jr, Color(Tema.TINTA, 0.38 if ativo else 0.22), true, -1, true); draw_arc(jo, jr, 0, TAU, 48, Color(Tema.PAPEL, 0.55 if ativo else 0.3), 3, true); draw_circle(jo + _joy * jr * 0.72, jr * 0.42, Color(Tema.PAPEL, 0.9 if ativo else 0.5), true, -1, true)
	for n in ["pausa", "espada", "giro"]: draw_circle(_b[n][0], 27, Color(Tema.TINTA, 0.72), true, -1, true); draw_arc(_b[n][0], 26, 0, TAU, 32, Color(Tema.OURO, 0.7), 2, true); draw_texture_rect(_ic[n], Rect2(_b[n][0] - Vector2(15, 15), Vector2(30, 30)), false, Tema.PAPEL)
	if Salvo.auto: draw_arc(_b.giro[0], 31, t * 3, t * 3 + 4, 24, Color("ffd23c"), 3, true)
	_txt(Vector2(s.x - marg.z, marg.y + 84), Tema.milhar(Salvo.coins) + " moedas", 16, Color("f7d480"), Tema.forte, 2)
	# modo
	var cx := s.x * 0.5
	match L.modos.nome:
		"duelo": _txt(Vector2(cx, marg.y + 40), "%d  ×  %d" % [M.me, M.foe], 38, Tema.PAPEL, Tema.titulo, 1, 10); _txt(Vector2(cx - 80, marg.y + 32), "Você", 17, Color("b8e0a8"), Tema.forte, 2); _txt(Vector2(cx + 80, marg.y + 32), M.nome, 17, Color("ffb0a0"))
		"onda": _txt(Vector2(cx, marg.y + 30), "Onda %d" % M.wave, 26, Tema.PAPEL, Tema.titulo, 1, 9); _txt(Vector2(cx, marg.y + 54), "%d restantes" % M.falta if M.falta != 1 else "1 restante", 16, Color("f7d480"), Tema.forte, 1)
		"livre": _txt(Vector2(cx, marg.y + 26), "%d kills" % M.kills + ("   sequência %d" % P.seq if P.seq > 1 else ""), 19, Tema.PAPEL, Tema.forte, 1)
	for f in L.F:
		if f.chefe and not f.fora and not f.morto: _barra(Rect2(cx - 200, marg.y + 72, 400, 14), f.vida / f.vida_max, Color("a03ad0")); _txt(Vector2(cx, marg.y + 108), f.nome, 18, Color("e6c4ff"), Tema.forte, 1)
	var fy := marg.y + 112; for q in _feed: _txt(Vector2(s.x - marg.z, fy), "%s derrotou %s" % [q.a, q.b], 14, Color(Color("ffd98a") if q.eu else Tema.PAPEL, clampf(5 - q.t, 0, 1)), Tema.forte, 2, 4); fy += 21
	# avisos
	if not _aviso.is_empty() and _aviso.t < 2.4:
		var k: float = _aviso.t; var e := clampf(k * 7, 0, 1) * clampf((2.4 - k) * 5, 0, 1); var w := 520.0 * e; var ay := s.y * 0.2
		draw_colored_polygon([Vector2(cx - w * 0.5 - 14, ay), Vector2(cx + w * 0.5 + 14, ay - 6), Vector2(cx + w * 0.5, ay + 74), Vector2(cx - w * 0.5, ay + 78)], Color(_aviso.c, 0.92 * e))
		if e > 0.6: _txt(Vector2(cx, ay + 38), _aviso.a, 30, Color(Color.WHITE, e), Tema.titulo, 1, 8); _txt(Vector2(cx, ay + 64), _aviso.b, 18, Color(Tema.PAPEL, e), Tema.forte, 1)
	if not _grande.is_empty() and _grande.t < 0.95: var k: float = _grande.t; _txt(Vector2(cx, s.y * 0.5), _grande.a, int(100 + 70 * maxf(0, 1 - k * 7)), Color(Color("fff0c0"), clampf((0.95 - k) * 4, 0, 1)), Tema.titulo, 1, 20)
	if not _hab.is_empty() and _hab.t < 1.3: var k: float = _hab.t; _txt(Vector2(cx - 60 * maxf(0, 1 - k * 8), s.y - marg.w - 26), _hab.a, 28, Color(Color(_hab.c).lightened(0.35), clampf((1.3 - k) * 4, 0, 1)), Tema.titulo, 1, 10)
	if not _ganho.is_empty() and _ganho.t < 2.2:
		var a := clampf((2.2 - _ganho.t) * 4, 0, 1) * clampf(_ganho.t * 8, 0, 1); var gx := s.x - marg.z - 250; var gy := marg.y + 206; draw_rect(Rect2(gx, gy, 250, 62), Color(Tema.TINTA, 0.82 * a)); draw_rect(Rect2(gx, gy, 5, 62), Color(_ganho.c, a)); draw_texture_rect(_ganho.i, Rect2(gx + 8, gy + 3, 56, 56), false, Color(1, 1, 1, a)); _txt(Vector2(gx + 70, gy + 38), _ganho.a, 16, Color(Tema.PAPEL, a), Tema.forte, 0, 0)
	if P.morto and L.modos.nome in ["livre", "treino"]: _txt(Vector2(cx, s.y * 0.55), "Voltando ao pátio...", 24, Tema.PAPEL, Tema.forte, 1)
	if Salvo.tut < TUT.size() and livre and L.modos.nome in ["livre", "treino"]:
		var tx: String = TUT[Salvo.tut][1]; var w := Tema.forte.get_string_size(tx, 0, -1, 20).x + 44; var r := Rect2(cx - w / 2, s.y * 0.72, w, 62); draw_style_box(_cx_tut, r); _txt(r.position + Vector2(w / 2, 27), tx, 20, Tema.TEXTO, Tema.forte, 1, 0); _txt(r.position + Vector2(w / 2, 50), "%d de %d" % [Salvo.tut + 1, TUT.size()], 14, Tema.FRACO, Tema.forte, 1, 0)
		var alvo: String = {"hit": "atk", "usedash": "dash", "block": "block", "skill": "h0", "spin": "giro", "equip": "espada"}.get(TUT[Salvo.tut][0], "")
		if alvo: draw_arc(_b[alvo][0], _b[alvo][1] + 10 + 5 * sin(t * 6), 0, TAU, 40, Color("ffe37a"), 5, true)
		elif TUT[Salvo.tut][0] == "move": draw_arc(_joy_c, jr + 10 + 5 * sin(t * 6), 0, TAU, 40, Color("ffe37a"), 5, true)

var _cx_tut := Tema.caixa(Color(Tema.PAPEL, 0.95), 10, Tema.OURO, 2)

func _moldura(s: Vector2, c: Color, w: float) -> void:
	var z := Color(c, 0); var a := [Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]; var b := [Vector2(w, w), Vector2(s.x - w, w), s - Vector2(w, w), Vector2(w, s.y - w)]
	for i in 4: var j := (i + 1) % 4; draw_polygon([a[i], a[j], b[j], b[i]], [c, c, z, z])

func _inimigos(s: Vector2) -> void:
	var alvo := L.mira(L.P)
	for f in L.F:
		if f.eu or f.fora or f.morto or f.invis > L.agora or f.dist(L.P) > 60: continue
		var topo := f.pos(6.4 * f.tam); var atras := L.cam.is_position_behind(topo); var p := L.cam.unproject_position(topo)
		if atras or p.x < 0 or p.x > s.x or p.y < 0 or p.y > s.y:
			if f.alvo_treino or f.foco != L.P: continue  # seta na borda para quem vem atacar
			var d := Vector2(f.x - L.P.x, f.z - L.P.z); var g := angle_difference(L.cam.yaw, atan2(d.x, d.y)); var u := Vector2(-sin(g), -cos(g)); var q := s * 0.5 + Vector2(u.x * s.x * 0.40, u.y * s.y * 0.36); var n := u.orthogonal() * 13
			draw_colored_polygon([q + u * 24, q + n, q - n], Color("ff5a3c", 0.85)); continue
		if f.alvo_treino and f.dist(L.P) > 25: continue
		var w := 72.0; var frac := f.vida / f.vida_max; _barras[f] = lerpf(_barras.get(f, frac), frac, 0.12); if not f.chefe: _barra(Rect2(p.x - w / 2, p.y - 8, w, 7), frac, Color("e2483d"), _barras[f])
		if f.block: _barra(Rect2(p.x - w / 2, p.y + 2, w, 3), f.barra / 40, Color("6cc8f0"))
		if f.dist(L.P) < 34 and not f.alvo_treino and not f.chefe: _txt(p + Vector2(0, -14), f.nome, 14, Tema.PAPEL if f != alvo else Color("ffd98a"), Tema.forte, 1, 4)
		if f == alvo: var b := L.cam.unproject_position(f.pos(0.1)); draw_set_transform(b, 0, Vector2(1, 0.38)); draw_arc(Vector2.ZERO, 1500.0 / maxf(8, L.cam.global_position.distance_to(f.pos())), 0, TAU, 32, Color("ffd23c", 0.8), 4, true); draw_set_transform(Vector2.ZERO)
