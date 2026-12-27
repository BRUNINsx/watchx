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
var anim := ""; var anim_t := 0.0; var anim_d := 0.0; var susto := -9.0; var passo_fase := 0.0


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
	morto = false; apanhou = -9; hist.clear(); afunda = false; some = false; gira = 0; parado = false; sumiu = false; anim = ""; susto = -9
	if corpo: corpo.mat.set_shader_parameter("tingir", 0.0); corpo.golpe = ""; corpo.rotation = Vector3.ZERO; rag = null
	no.visible = true; no.scale = Vector3.ONE * tam


func equipar(arma: Dictionary, v: bool) -> void:
	a = arma; varia = v; cor = Dados.cor(arma, v)
	if corpo: corpo.armar(arma, v)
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
		no.position = Vector3(x, 0, z); no.rotation = Vector3(-sin(minf(1.0, (t - anim_t) * 4.0) * PI) * 0.35 if anim != "" and t - anim_t < 0.25 else 0.0, yaw, sin(t * 22.0) * 0.12 * maxf(0.0, 1.0 - (t - anim_t) * 1.6)); return
	if fora: return
	var c := corpo; var girando := 0.0
	c.vel = andando; c.rumo = rumo; c.clipe = ""; c.fixa = ""; c.ritmo = 1.0; c.tremer = 0.0
	if anim != "":
		var k := t - anim_t
		if k > anim_d: anim = ""
		else:
			c.fixa = anim
			if anim == "giro": girando = k * 26.0
			if anim == "carga": c.tremer = minf(1.0, k * 3.0)
			if anim in ["dash", "recuo"]: c.vel = 0.0
	if block: c.fixa = "defesa"; c.golpe = ""
	if contra > t: c.fixa = "contra"
	if t - susto < 0.28 and not block: c.clipe = "Hit_Chest" if golpe_id % 2 else "Hit_Head"
	elif tonto > t and y < 0.5: c.clipe = "Reacao_Tontura"
	if y > 1.0 and tonto > t: c.clipe = "Hit_Knockback"; c.ritmo = 0.45
	if caido > t: c.clipe = "Levantar_Costas"; c.ritmo = 2.6 if caido - t < 0.42 else 0.0
	if morto:
		no.visible = true; barreira.visible = false; c.mat.set_shader_parameter("clarao", 0.0)
		if not parado: _mole(dt); return
		c.clipe = "Hit_Head"; c.ritmo = 0.0
	c.atualizar(dt)
	if not morto:
		if invis > t: no.visible = eu and sin(t * 40.0) > -0.2
		else: no.visible = prot <= t or sin(t * 30.0) > -0.6
	no.position = Vector3(x, y, z); no.rotation = Vector3(0, yaw + girando, 0)
	c.mat.set_shader_parameter("clarao", maxf(0.0, 0.55 - (t - apanhou) * 5.0) if not morto else 0.0)
	barreira.visible = block
	if block:
		barreira_m.set_shader_parameter("cor", Color(a.c1) if muro > t else (Color("fff0a0") if t - block_t < 0.2 else Color("6cc8f0")))
		barreira_m.set_shader_parameter("alfa", 0.35 + 0.55 * barra / 40.0); barreira_m.set_shader_parameter("k", maxf(0.0, 0.5 - (t - apanhou) * 4.0))
	if andando > 0.6 and y < 0.1:
		passo_fase += dt * andando
		if passo_fase > 0.27: passo_fase = 0.0; luta.fx.faiscas(pos(0.3), Color("e8d2a0"), 2, 4, 0.5, 0.35, 3); if eu: Som.toca("passo", 0.35)
	if varia and not morto and invis < t and randf() < (0.22 if luta.fx.nivel > 0 else 0.06): luta.fx.faiscas(pos(randf_range(0.5, 4.5)) + Vector3(randf_range(-1.4, 1.4), 0, randf_range(-1.4, 1.4)), Color(a.skin.c2), 1, 1.5, 0.32, 0.8, -5)


## O corpo derrotado cai solto e leva junto a posição do lutador.
func _mole(dt: float) -> void:
	if rag == null:
		no.position = Vector3(x, y, z); no.rotation = Vector3(0, yaw, 0); corpo.rig.rotation.y = 0.0; corpo._rumo = 0.0
		var vel := Vector3(vx, vy, vz); var eixo := Vector3(vz, 0, -vx).normalized()
		rag = Ragdoll.new(corpo, vel, eixo * minf(7.0, vel.length() * 0.16) * randf_range(0.6, 1.2) + Vector3(0, gira * 0.6 + randf_range(-2, 2), 0)); rag.limite = luta.modos.dentro
	rag.passo(dt)
	var c := rag.centro(); x = c.x; z = c.z; y = 0; vx = 0; vz = 0; vy = 0
	if rag.bateu > 0.0 and Vector2(x - luta.P.x, z - luta.P.z).length() < 45.0:
		luta.fx.faiscas(Vector3(x, 0.4, z), Color("d9bd88"), 5, 8, 0.6, 0.5)
		if rag.bateu > 18.0: Som.toca("queda", 0.35 if eu or luta.P.dist(self) < 20 else 0.12)
