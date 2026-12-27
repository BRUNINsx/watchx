class_name Lutador
extends RefCounted
## Estado de um lutador. As regras ficam em luta.gd; aqui, o que ele é e como aparece.

const NOMES := ["Hana", "Kenji", "Rurik", "Aiko", "Bento", "Isolda", "Takeo", "Mira", "Osric", "Yumi", "Dario", "Sora", "Elric", "Nami", "Gael", "Ren", "Tomé", "Freya", "Haru", "Caio"]
var luta: Luta
var tipo: String
var eu: bool
var alvo_treino: bool
var no: Node3D
var corpo: Corpo
var barreira: MeshInstance3D
var barreira_m: ShaderMaterial
var nome := ""
var a: Dictionary  ## arma
var varia := false
var cor := Color.WHITE
var vida_max := 100.0
var tam := 1.0
var x := 0.0; var y := 0.0; var z := 0.0; var yaw := 0.0
var vida := 100.0; var barra := 40.0
var vx := 0.0; var vz := 0.0; var vy := 0.0
var mx := 0.0; var mz := 0.0; var andando := 0.0; var rumo := 0.0
var tonto := 0.0; var preso := 0.0; var caido := 0.0; var lento := 0.0; var lento_f := 1.0; var cego := 0.0; var invis := 0.0
var fogo := 0.0; var fogo_t := 0.0; var fogo_de: Lutador; var fogo_cor := Color.WHITE
var inv := 0.0; var prot := 0.0
var block := false; var block_t := -9.0; var sem_parry := 0.0; var aparou := false; var quebrada := 0.0; var muro := 0.0; var era_muro := false
var combo := 0; var combo_t := 0.0; var act := 0.0; var atk_t := -9.0; var golpe_id := 0
var cast := 0; var contra := 0.0; var renasce := 0.0
var dash_t := 0.0; var dash_v := Vector2.ZERO; var dash_hits := {}; var dash_o = null; var desviou := -1.0
var cc: Array = []; var cc_imune := 0.0
var buffs: Array = []; var furia := 0.0
var salto = null
var morto := false; var morto_t := 0.0; var fora := false; var apanhou := -9.0
var ant := Vector2.ZERO
var hist: PackedVector2Array = []; var hist_t := 0.0
var cd := {0: 0.0, 1: 0.0, "dash": 0.0}; var cd_max := {0: 8.0, 1: 15.0, "dash": 2.0}
var seq := 0
# derrota: o corpo fica mole até renascer; parado segura a pose (gelo, estátua) antes de soltar
var rag: Ragdoll
var afunda := false; var some := false; var gira := 0.0; var parado := false; var sumiu := false
# robô
var foco: Lutador; var pensa := 0.0; var pericia := 0.5; var poder := 1.0; var lado := 0; var vaga := 0.0; var chefe := false
# animação
var anim := ""; var anim_t := 0.0; var anim_d := 0.0; var susto := -9.0; var gesto := ""; var gesto_fim := 0.0; var gesto_r := 1.0; var ocioso := 0.0; var chegou := -9.0; var dash_fim := -9.0
var golpe_de := Vector2.INF; var chegada := false
var bolha: MeshInstance3D
var rastros: Array = []; var roda: Node3D
var _yaw := 0.0; var _alto := 0.0; var _caiu_t := -9.0; var _bateu := false; var _pousou := true


func _init(l: Luta, t: String) -> void:
	luta = l; tipo = t; eu = t == "p"; alvo_treino = t == "d"
	if alvo_treino:
		no = Node3D.new(); var m := MeshInstance3D.new(); m.mesh = load("res://assets/mundo/boneco_treino.res"); m.material_override = Corpo.material(); no.add_child(m); nome = "Boneco"
	else:
		corpo = Corpo.new(); no = corpo
		corpo.vestir(Salvo.visual() if eu else Boneco.sorteado()); nome = "Você" if eu else NOMES.pick_random()
		barreira = MeshInstance3D.new(); barreira.mesh = _casca(); barreira_m = ShaderMaterial.new(); barreira_m.shader = load("res://assets/shaders/efeito.gdshader"); barreira_m.set_shader_parameter("tipo", 9); barreira.material_override = barreira_m; barreira.visible = false; barreira.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; no.add_child(barreira)
	l.add_child(no)


static var _casca_m: ArrayMesh
static func _casca() -> ArrayMesh:
	if _casca_m == null:
		var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 12:
			for q in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
				var u: float = (i + q[0]) / 12.0; var g := (u - 0.5) * 2.0
				s.set_uv(Vector2(u, q[1])); s.set_normal(Vector3(sin(g), 0, cos(g))); s.add_vertex(Vector3(sin(g) * 2.7, 0.3 + q[1] * 5.2, cos(g) * 2.7))
		_casca_m = s.commit()
	return _casca_m


func zerar() -> void:
	vida = vida_max; barra = 40; vx = 0; vz = 0; vy = 0; y = 0; mx = 0; mz = 0
	tonto = 0; preso = 0; caido = 0; lento = 0; cego = 0; invis = 0; fogo = 0; inv = 0; prot = 0; block = false; block_t = -9; sem_parry = 0; quebrada = 0; muro = 0; era_muro = false
	combo = 0; combo_t = 0; act = 0; atk_t = -9; golpe_id += 1; cast = 0; contra = 0; renasce = 0; dash_t = 0; dash_o = null; cc.clear(); cc_imune = 0; buffs.clear(); salto = null
	morto = false; apanhou = -9; hist.clear(); afunda = false; some = false; gira = 0; parado = false; sumiu = false; anim = ""; susto = -9; gesto = ""; chegou = -9; dash_fim = -9; _alto = 0; _caiu_t = -9; ocioso = luta.agora + randf_range(2, 6)
	_some_estrelas()
	if corpo: corpo.mat.set_shader_parameter("tingir", 0.0); corpo.golpe = ""; corpo._gesto = []; corpo.cansado = 0.0; corpo.rotation = Vector3.ZERO; corpo.aprumar(); rag = null
	no.visible = true; no.scale = Vector3.ONE * tam


func equipar(arma: Dictionary, v: bool) -> void:
	a = arma; varia = v; cor = Dados.cor(arma, v)
	if corpo: corpo.armar(arma, v)
	if eu: corpo.gesto(Poses.SAQUE); if luta.agora > 0.5 and a.fam != "punhos": Som.toca("saque", 0.45); luta.fx.estrela(pos(3.4), cor.lerp(Color.WHITE, 0.4), 2.4, 0.2); luta.fx.faiscas(pos(3.2), cor, 8, 9, 0.4, 0.5, 6)
	var t := luta.agora
	cd = {0: maxf(cd[0], t + 1), 1: maxf(cd[1], t + 1), "dash": cd["dash"]}; cd_max = {0: 8.0, 1: 15.0, "dash": 2.0}


func ocupado() -> bool: return morto or tonto > luta.agora or caido > luta.agora
func livre() -> bool: var t := luta.agora; return not ocupado() and cast == 0 and act < t and contra < t and dash_t < t
func buff(k: String) -> float:
	var v := 0.0
	for b in buffs: if b.t > luta.agora: v = maxf(v, b.get(k, 0.0))
	return v
func pos(h := 0.0) -> Vector3: return Vector3(x, y + h, z)
func dist(o: Lutador) -> float: return Vector2(x - o.x, z - o.z).length()
func ang(o: Lutador) -> float: return atan2(o.x - x, o.z - z)
func virar(o: Lutador) -> void: if o: yaw = ang(o)


func tocar(n: String, d: float, h := -1.0) -> void:
	if corpo == null: anim = n; anim_t = luta.agora; anim_d = d; return
	if Poses.GOLPES.has(n): corpo.atacar(n, d, d * 0.35 if h < 0 else h); anim = ""
	elif n == "susto": susto = luta.agora; corpo.reiniciar = true
	else: anim = n; anim_t = luta.agora; anim_d = d; corpo.golpe = ""


func posar(dt: float) -> void:
	var t := luta.agora
	if alvo_treino:
		var k := t - anim_t; var q := exp(-k * 3.2) * sin(k * 17.0) if anim != "" and k < 2.0 else 0.0
		no.position = Vector3(x, 0, z); no.rotation = Vector3(-q * 0.34, yaw, q * 0.10); no.scale = Vector3(1, 1.0 - absf(q) * 0.05, 1) * tam; return
	if fora: return
	var c := corpo; var girando := 0.0; var P := luta.P; var longe := 0.0 if eu else dist(P); var gritando := false
	c.vel = andando; c.rumo = rumo; c.clipe = ""; c.fixa = ""; c.ritmo = 1.0; c.tremer = 0.0; c.vento = 0.25; c.olhos = 1.0; c.boca = 0.0; c.pende = Vector2.ZERO; c.detalhe = longe < 34.0
	c.cansado = move_toward(c.cansado, clampf((38.0 - vida / vida_max * 100.0) / 30.0, 0, 1) if not morto else 0.0, dt * 0.7)
	c.no_ar = y > 0.7 or salto != null
	if anim != "":
		var k := t - anim_t
		if k > anim_d: anim = ""
		else:
			c.fixa = anim
			if anim == "giro": girando = k * 26.0; c.vento = 1.6
			if anim == "carga": c.tremer = minf(1.0, k * 3.0); c.vento = 1.5; c.olhos = 0.62
			if anim == "conjura": c.vento = 1.8; gritando = true
			if anim in ["dash", "recuo"]: c.vel = 0.0
	if dash_t > t or t - dash_fim < 0.10: # no dash o corpo todo deita para o lado em que vai
		var g := angle_difference(yaw, atan2(dash_v.x, dash_v.y)); c.pende = Vector2(sin(g) * 0.42, cos(g) * 0.24); c.vento = 1.2; dash_fim = maxf(dash_fim, minf(t, dash_t))
	elif andando > 0.3: var gv := angle_difference(_yaw, yaw) / maxf(dt, 0.001); c.pende = Vector2(clampf(gv * 0.045, -0.22, 0.22) + sin(rumo) * 0.07 * andando, (0.05 + 0.05 * andando) * cos(rumo))
	_yaw = yaw
	if block: c.fixa = "defesa"; c.golpe = ""; c.olhos = 0.7
	if contra > t: c.fixa = "contra"; c.olhos = 0.55
	if c.golpe != "": c.olhos = 0.78; gritando = gritando or cast != 0 or combo == 0
	if t - susto < 0.28 and not block: c.clipe = "Hit_Chest" if golpe_id % 2 else "Hit_Head"
	elif tonto > t and y < 0.5: c.clipe = "Reacao_Tontura"
	if t - apanhou < 0.3: c.olhos = 0.1; c.boca = 0.55
	elif tonto > t: c.olhos = 0.45; c.boca = 0.3
	elif gritando: c.boca = 0.85
	elif c.cansado > 0.4: c.boca = 0.22 + 0.16 * sin(t * 5.5)
	if y > 1.0 and tonto > t: c.clipe = "Hit_Knockback"; c.ritmo = 0.45
	if caido > t: # é jogado para trás, bate no chão, fica e levanta
		if t - _caiu_t > 3.0: _caiu_t = t; _bateu = false
		var k := t - _caiu_t; c.olhos = 0.15
		if k < 0.17: c.clipe = "Hit_Knockback"; c.ritmo = 2.6
		else:
			c.clipe = "Levantar_Costas"; c.ritmo = 2.6 if caido - t < 0.42 else 0.0
			if not _bateu: _bateu = true; c.esmagar(-2.4); luta.fx.poeira(pos(0.3), 7, 1.1); luta.fx.marcas.por(Marcas.RACHA, pos(), randf() * 6, Vector2(2.6, 2.6), 9.0, luta.fx.agora)
	else: _caiu_t = -9.0
	# chegada, gestos e floreios: qualquer ação interrompe
	var queda := 0.0
	if t - chegou < 0.62 and not morto:
		var k := t - chegou; queda = pow(maxf(0.0, 1.0 - k / 0.13), 1.4) * 14.0
		if k < 0.13 or andando < 0.1 and livre() and c.golpe == "": c.clipe = "Pouso_Pesado" if k >= 0.11 else "Jump_Loop"; c.ritmo = 1.25; c.vento = 1.4
		if k >= 0.13 and not _pousou: _pousou = true; c.esmagar(-3.0); luta.fx.poeira(pos(0.3), 12, 1.4); luta.fx.anel(x, z, 6, Color("fff0d0"), 0.35); luta.fx.marcas.por(Marcas.RACHA, pos(), randf() * 6, Vector2(3.4, 3.4), 10.0, luta.fx.agora); if eu or longe < 25: Som.toca("queda", 0.25)
	if gesto != "":
		if t > gesto_fim or morto or andando > 0.1 or block or c.golpe != "" or anim != "" or cast or ocupado() or dash_t > t or t - apanhou < 0.3: gesto = ""
		elif c.clipe == "": c.clipe = gesto; c.ritmo = gesto_r; c.boca = 0.5 if gesto in ["Gesto_Vitoria", "Reacao_Comemoracao", "Gesto_Provocacao"] else 0.0
	if morto or andando > 0.06 or block or cast or c.ocupado() or c.clipe != "" or c.fixa != "" or t - apanhou < 3.0: ocioso = t + randf_range(2.5, 6.0)
	elif t > ocioso and longe < 45: _a_toa()
	# para onde olha
	var m := luta.mira(self) if eu else foco; c.alvo_olhar = null
	if luta.modos.nome == "menu" and eu: c.alvo_olhar = luta.cam.global_position if sin(t * 0.5) > -0.55 else null
	elif m and not m.fora and dist(m) < 32: c.alvo_olhar = m.pos(4.6 * m.tam) if not m.morto else m.pos(1.0)
	var altura := y + queda
	no.position = Vector3(x, altura, z); no.rotation = Vector3(0, yaw + girando, 0)
	if morto:
		no.visible = true; barreira.visible = false; c.mat.set_shader_parameter("clarao", 0.0); _some_estrelas()
		c.olhos = 0.0; c.boca = 0.3; c._rosto(dt)
		if not parado: _mole(dt); return
		c.clipe = "Hit_Head"; c.ritmo = 0.0
	if luta.pausa_golpe > 0.0 and t - apanhou < 0.12: no.position += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.16  # congela tremendo, como nos animes
	c.atualizar(dt)
	if _alto > 2.0 and y <= 0.0 and not morto: c.esmagar(-minf(4.0, 1.4 + _alto * 0.12)); c._vs.h -= 1.6; luta.fx.poeira(pos(0.3), 6, 0.9)
	_alto = maxf(_alto, y) if y > 0.0 else 0.0
	if not morto:
		if invis > t: no.visible = eu and sin(t * 40.0) > -0.2
		else: no.visible = prot <= t or t - chegou < 0.7 or sin(t * 30.0) > -0.6
	c.mat.set_shader_parameter("clarao", maxf(0.0, 0.55 - (t - apanhou) * 5.0) if not morto else 0.0)
	barreira.visible = block
	if block:
		barreira_m.set_shader_parameter("cor", Color(a.c1) if muro > t else (Color("fff0a0") if t - block_t < 0.2 else Color("6cc8f0")))
		barreira_m.set_shader_parameter("alfa", 0.35 + 0.55 * barra / 40.0); barreira_m.set_shader_parameter("k", maxf(0.0, 0.5 - (t - apanhou) * 4.0))
		barreira.scale = Vector3.ONE * (1.0 + 0.10 * maxf(0.0, 1.0 - (t - apanhou) * 7.0) - 0.35 * maxf(0.0, 1.0 - (t - block_t) * 9.0))
	_rastros(dt, longe)
	for q in c.pisadas: _pisou(q)
	c.pisadas.clear()
	_estrelas(dt, t); _bolha()
	if c.cansado > 0.5 and longe < 25 and not morto and randf() < dt * 2.2: luta.fx.faiscas(pos(5.0 * tam) + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)), Color("bfe8ff"), 1, 3, 0.22, 0.6, 16)  # suor
	if varia and not morto and invis < t and randf() < (0.22 if luta.fx.nivel > 0 else 0.06): luta.fx.faiscas(pos(randf_range(0.5, 4.5)) + Vector3(randf_range(-1.4, 1.4), 0, randf_range(-1.4, 1.4)), Color(a.skin.c2), 1, 1.5, 0.32, 0.8, -5)
	if a.rar >= 4 and longe < 30 and not morto and invis < t and randf() < dt * (0.5 + a.rar * 0.12): var l := c.lamina(); luta.fx.estrela((l[0] as Vector3).lerp(l[1], randf()), cor.lerp(Color.WHITE, 0.6), 0.75, 0.22)  # arma rara cintila


## Interpreta uma animação de corpo inteiro enquanto ninguém mexe com ele.
func encenar(n: String, dur: float, r := 1.0) -> void: gesto = n; gesto_fim = luta.agora + dur; gesto_r = r; if corpo: corpo._gesto = []


func _a_toa() -> void:
	var menu := luta.modos.nome == "menu"; ocioso = luta.agora + randf_range(6.0, 11.0)
	if menu and randf() < 0.45: encenar(["Pose_Heroi", "Pose_Bracos_Cruzados", "Gesto_Provocacao", "Danca_Samba", "Gesto_Reverencia"].pick_random(), 3.0); return
	if not eu and foco and not foco.morto and dist(foco) > 16 and randf() < 0.3: encenar("Gesto_Provocacao", 1.9, 1.3); return
	corpo.gesto((Poses.FLOREIO[a.fam] as Array).pick_random())


func _pisou(q: Array) -> void:
	var p: Vector3 = q[0]; var fx := luta.fx; var e := 0.42 * tam; if y > 0.4: return
	if p.z < 58 or fx.nivel > 1: fx.marcas.por(Marcas.PE, p, q[1], Vector2(e * 0.62, e), 7.0, fx.agora, Color(0.32, 0.19, 0.10, 0.5 if p.z < 58 else 0.16))
	if q[2] > 0.55 and p.z < 60: fx.poeira(p + Vector3(0, 0.1, 0), 2, 0.55 * float(q[2]))
	if eu: Som.toca("passo", 0.18 + 0.2 * float(q[2]))


func _rastros(dt: float, longe: float) -> void:
	if rastros.is_empty():
		for e in [false, true]: var r := Rastro.new(self, e); luta.add_child(r); rastros.append(r)
	var c := corpo; var bate := c.golpe != "" and c.golpe_t > c.golpe_h * 0.55 and c.golpe_t < c.golpe_h + 0.16; var liga := (bate or anim == "giro" or (anim == "dash" and dash_o != null)) and longe < 45 and (luta.fx.nivel > 0 or eu) and not morto and invis < luta.agora
	(rastros[0] as Rastro).passo(dt, liga, cor); (rastros[1] as Rastro).passo(dt, liga and (a.fam in ["dupla", "punhos"]), cor)


## Sem sombra de verdade (gráfico leve), uma mancha redonda no chão mostra onde a pessoa está.
func _bolha() -> void:
	var quer := luta.fx.nivel == 0
	if bolha == null:
		if not quer: return
		bolha = MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(3.4, 3.4); bolha.mesh = p; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(0.12, 0.05, 0.10, 0.5); var g := Gradient.new(); g.set_color(0, Color.WHITE); g.set_color(1, Color(1, 1, 1, 0)); g.set_offset(0, 0.45); var tx := GradientTexture2D.new(); tx.gradient = g; tx.fill = GradientTexture2D.FILL_RADIAL; tx.fill_from = Vector2(0.5, 0.5); tx.fill_to = Vector2(1.0, 0.5); tx.width = 64; tx.height = 64; m.albedo_texture = tx; bolha.material_override = m; bolha.top_level = true; bolha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; no.add_child(bolha)
	bolha.visible = quer and no.visible; bolha.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * tam * clampf(1.0 - y * 0.04, 0.4, 1.0)), Vector3(x, 0.13, z))


## Estrelinhas girando em volta da cabeça de quem está tonto.
func _estrelas(dt: float, t: float) -> void:
	if tonto - t < 0.15 or y > 1.0 or caido > t: _some_estrelas(); return
	if roda == null:
		if tonto - t < 0.55: return
		roda = Node3D.new(); no.add_child(roda)
		for i in 4:
			var m := MeshInstance3D.new(); m.mesh = Efeitos.F.placa; var s := ShaderMaterial.new(); s.shader = load("res://assets/shaders/efeito.gdshader"); s.set_shader_parameter("tipo", 3); s.set_shader_parameter("cor", Color("ffd84a") if i % 2 else Color("fff4c0")); s.set_shader_parameter("brilho", 0.2); m.material_override = s; m.scale = Vector3.ONE * 0.42; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; roda.add_child(m)
	roda.visible = no.visible; roda.position = Vector3(0, 6.0, 0.2); roda.rotation = Vector3(0.14, roda.rotation.y + dt * 5.0, 0.1)
	for i in 4: var q := i * TAU / 4; (roda.get_child(i) as Node3D).position = Vector3(cos(q) * 0.95, sin(t * 6.0 + i * 2) * 0.12, sin(q) * 0.95)
func _some_estrelas() -> void: if roda: roda.queue_free(); roda = null


## O corpo derrotado cai solto e leva junto a posição do lutador.
func _mole(dt: float) -> void:
	if rag == null:
		no.position = Vector3(x, y, z); no.rotation = Vector3(0, yaw, 0); corpo.aprumar()
		var vel := Vector3(vx, vy, vz); var eixo := Vector3(vz, 0, -vx).normalized()
		rag = Ragdoll.new(corpo, vel, eixo * minf(7.0, vel.length() * 0.16) * randf_range(0.6, 1.2) + Vector3(0, gira * 0.6 + randf_range(-2, 2), 0)); rag.limite = luta.modos.dentro
	rag.passo(dt)
	var c := rag.centro(); x = c.x; z = c.z; y = 0; vx = 0; vz = 0; vy = 0
	if rag.bateu > 0.0 and Vector2(x - luta.P.x, z - luta.P.z).length() < 45.0:
		luta.fx.poeira(Vector3(x, 0.4, z), 6, minf(1.4, rag.bateu * 0.05))
		if rag.bateu > 16.0: luta.fx.marcas.por(Marcas.RACHA, Vector3(x, 0, z), randf() * 6, Vector2(3, 3), 9.0, luta.fx.agora)
		if rag.bateu > 18.0: Som.toca("queda", 0.35 if eu or luta.P.dist(self) < 20 else 0.12)
