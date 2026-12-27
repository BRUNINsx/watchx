class_name Cena
extends Node3D
## Cena de finalização, no estilo dos jogos de luta de anime. A luta para, os dois vão para um palco à parte e a arma faz o seu espetáculo:
## abertura (close e nome), sequência (coreografia da família), ato (o final próprio de cada arma, em atos.gd) e a queda, de volta à arena.
## Tudo é uma linha do tempo: em() marca um instante, faz() um movimento e plano() uma câmera. Posições em relação ao palco: quem ataca começa em -X.

const P0 := Vector3(600, 0, 0)
## [como chega, golpe, tempo até bater, forte]
const PASSOS := {
	"punhos": [["perto", "jabR", 0.24, 0], ["perto", "jabL", 0.11, 0], ["perto", "jabR", 0.10, 0], ["perto", "jabL", 0.10, 0], ["perto", "jabR", 0.10, 0], ["perto", "jabL", 0.10, 0], ["perto", "hook", 0.30, 1]],
	"punhos2": [["some", "jabR", 0.28, 0], ["some", "hook", 0.25, 0], ["some", "jabL", 0.22, 0], ["some", "jabR", 0.20, 0], ["perto", "dbl", 0.32, 1]],
	"curta": [["passa", "slR", 0.28, 0], ["passa", "slL", 0.22, 0], ["passa", "slR", 0.20, 0], ["passa", "slL", 0.18, 0], ["some", "upper", 0.30, 1]],
	"curta2": [["perto", "thr", 0.26, 0], ["perto", "thr", 0.13, 0], ["some", "slL", 0.26, 0], ["passa", "slR", 0.22, 0], ["passa", "chop", 0.30, 1]],
	"espada": [["passa", "slR", 0.34, 0], ["perto", "slL", 0.28, 0], ["perto", "slR", 0.24, 0], ["salta", "chop", 0.50, 1]],
	"espada2": [["some", "upper", 0.32, 0], ["some", "slR", 0.26, 0], ["passa", "slL", 0.24, 0], ["passa", "chop", 0.32, 1]],
	"pesada": [["perto", "slR", 0.48, 1], ["perto", "slL", 0.42, 1], ["salta", "chop", 0.58, 1]],
	"pesada2": [["salta", "chop", 0.56, 1], ["perto", "upper", 0.44, 1], ["gira", "slR", 0.46, 1]],
	"haste": [["perto", "thr", 0.28, 0], ["perto", "thr", 0.13, 0], ["perto", "thr", 0.12, 0], ["perto", "thr", 0.12, 0], ["gira", "slR", 0.42, 1]],
	"haste2": [["gira", "slL", 0.40, 0], ["passa", "thr", 0.28, 0], ["perto", "thr", 0.20, 0], ["salta", "thr", 0.50, 1]],
	"dupla": [["gira", "dbl", 0.32, 0], ["perto", "slR", 0.18, 0], ["perto", "jabL", 0.13, 0], ["perto", "slR", 0.13, 0], ["passa", "dbl", 0.28, 1]],
	"dupla2": [["passa", "dbl", 0.30, 0], ["some", "slR", 0.24, 0], ["passa", "dbl", 0.22, 0], ["gira", "dbl", 0.40, 1]],
	"corrente": [["puxa", "slR", 0.36, 0], ["perto", "slL", 0.26, 0], ["puxa", "slR", 0.34, 0], ["perto", "chop", 0.34, 1]],
	"corrente2": [["gira", "slR", 0.40, 0], ["puxa", "chop", 0.36, 0], ["puxa", "slL", 0.30, 0], ["salta", "upper", 0.46, 1]],
	"exotica": [["voa", "thr", 0.36, 0], ["voa", "slL", 0.26, 0], ["voa", "slR", 0.24, 0], ["perto", "slL", 0.34, 1]],
	"exotica2": [["perto", "thr", 0.28, 0], ["voa", "slR", 0.30, 0], ["some", "slL", 0.26, 0], ["voa", "chop", 0.34, 1]],
}
const FINAL := ["Pose_Heroi", "Pose_Bracos_Cruzados", "Gesto_Vitoria", "Pose_Heroi", "Gesto_Reverencia"]

var L: Luta
var ativa := false
var t := 0.0
var a: Lutador; var v: Lutador        ## quem finaliza e quem cai
var c: Color; var d: Color            ## cor viva da arma e a segunda cor
var nome := ""; var nome_arma := ""; var ato := ""; var rapida := false
var base := P0
var pa := Vector3.ZERO; var pv := Vector3.ZERO; var ya := 0.0; var yv := 0.0
var clipe_a := ""; var fixa_a := ""; var vel_a := 0.0; var ritmo_a := 1.0; var rot_a := Vector3.ZERO
var clipe_v := ""; var ritmo_v := 1.0; var modo := "pe"; var giro := Vector3.ZERO; var rag: Ragdoll
var rng := RandomNumberGenerator.new()
# o que o HUD desenha
var golpes := 0; var clarao := 0.0; var clarao_c := Color.WHITE; var linhas := 0.0; var titulo_t := -9.0; var susto_v := -9.0
var olhar := 0.0  ## a faixa que mostra só os olhos, de 0 (nada) a 1 (aberta)
var _soco := 0.0  ## a câmera aproxima de repente no impacto e volta
var _brasas := 0.0
var fenda := -1.0; var trinca := -1.0; var golpe_t := -9.0
var fim_t := 0.0; var queda_t := 1e9; var ato_t := 0.0
var _fila: Array[Dictionary] = []; var _trilhas: Array[Dictionary] = []; var _planos: Array[Dictionary] = []
var _pausa := 0.0; var _tremor := 0.0
var _palco: Node3D; var _pecas: Node3D
var _md: ShaderMaterial; var _mc: ShaderMaterial; var _mat: ShaderMaterial
var _tinta := {}; var _fundo := [0, Color.WHITE, Color.BLACK]
var _atos := Atos.new()


func _init(l: Luta) -> void:
	L = l; _atos.S = self; _palco = Node3D.new(); _palco.position = P0; _palco.visible = false; add_child(_palco); _pecas = Node3D.new(); _palco.add_child(_pecas)
	var g: Texture2D = load("res://assets/tex/grao.png"); var sh: Shader = load("res://assets/shaders/cenario.gdshader")
	var e := SphereMesh.new(); e.radius = 44; e.height = 88; e.radial_segments = 32; e.rings = 16; var p := PlaneMesh.new(); p.size = Vector2(88, 88)
	_md = ShaderMaterial.new(); _mc = ShaderMaterial.new()
	for q in [[e, _md], [p, _mc]]:
		var m := MeshInstance3D.new(); m.mesh = q[0]; q[1].shader = sh; q[1].set_shader_parameter("grao", g); m.material_override = q[1]; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _palco.add_child(m)
	_mc.set_shader_parameter("chao", true)


func pode(quem: Lutador, alvo: Lutador, o: Dictionary) -> bool:
	return Salvo.cenas != 2 and not ativa and L.modos.nome != "menu" and quem.corpo != null and alvo.corpo != null and not quem.morto and not quem.fora and quem != alvo and (quem.eu or (alvo.eu and o.get("skill", false)))


func comecar(quem: Lutador, alvo: Lutador, curta: bool) -> void:
	ativa = true; t = 0.0; a = quem; v = alvo; rapida = curta; base = P0; olhar = 0.0; _soco = 0.0; golpes = 0; clarao = 0.0; linhas = 0.0; fenda = -1.0; trinca = -1.0; golpe_t = -9.0; _pausa = 0.0; _tremor = 0.0; queda_t = 1e9; _tinta.clear(); _limpa_linha()
	var f: Dictionary = a.a.skin.fin if a.varia else a.a.fin; nome = f.name; nome_arma = a.a.skin.name if a.varia else a.a.name; rng.seed = a.a.i * 2 + int(a.varia) + 77
	c = a.cor; d = Color(a.a.skin.c1) if a.varia else Color(a.a.c2)
	if c.get_luminance() < 0.12: c = c.lightened(0.35)
	if absf(d.get_luminance() - c.get_luminance()) < 0.12: d = d.lightened(0.5) if d.get_luminance() < 0.5 else d.darkened(0.5)
	L.fx.limpar(); L.camera_lenta = 0; L.pausa_golpe = 0; L.tremor = 0; L.chute = 0
	for q in [a, v]: q.barreira.visible = false; q.no.visible = true; q.corpo.golpe = ""; q.corpo.rumo = 0.0; q.corpo.tremer = 0.0; q.corpo.mat.set_shader_parameter("clarao", 0.0); q.rag = null
	rag = null; modo = "pe"; giro = Vector3.ZERO; clipe_v = "Reacao_Tontura"; ritmo_v = 1.0; clipe_a = ""; fixa_a = ""; vel_a = 0.0; ritmo_a = 1.0; rot_a = Vector3.ZERO
	marcas(); L.mundo.palco(true); _palco.visible = true
	var r: PackedStringArray = Atos.LISTA[a.a.id][int(a.varia)].split("|"); ato = r[0]
	fundo(0.0, 0); Som.toca("tensao", 0.9); clarao = 1.0; clarao_c = Color.WHITE
	var i := 0.0
	if rapida: titulo_t = 0.0; plano(0.0, 0.5, Vector3(-1.4, 4.2, 4.2), Vector3(0.6, 4.0, 5.6), "A", 50, 42, 0.12); i = 0.42; fixa_a = "carga"; aura(0.0)
	else: i = _olhares(_sequencia(_abertura()))
	em(i, func(): marcas(); clipe_a = ""; fixa_a = ""; vel_a = 0.0; linhas = 0.0)
	fundo(i, int(r[3]) if r.size() > 3 else 1)
	ato_t = i; fim_t = _atos.call("_" + r[0], i, r[1] if r.size() > 1 else "", int(r[2]) if r.size() > 2 else 0)
	em(fim_t, func(): _queda(1.35))


## Volta os dois às marcas do palco.
func marcas(dist := 3.0) -> void:
	pa = Vector3(-dist, 0, 0); pv = Vector3(dist, 0, 0); ya = PI / 2; yv = -PI / 2; rot_a = Vector3.ZERO
	if modo != "pe": em_pe()

func _limpa_linha() -> void: _fila.clear(); _trilhas.clear(); _planos.clear()


# ---------- linha do tempo ----------
func em(q: float, f: Callable) -> void:
	var i := _fila.size()
	while i > 0 and _fila[i - 1].t > q: i -= 1
	_fila.insert(i, {"t": q, "f": f})
func faz(q: float, dur: float, f: Callable) -> void: _trilhas.append({"t": q, "d": maxf(dur, 0.001), "f": f})
## alvo: Vector3, ou "A", "V", "M" (meio dos dois); com segue, a câmera anda junto com ele.
func plano(q: float, dur: float, p0: Vector3, p1: Vector3, alvo, f0 := 46.0, f1 := 42.0, rol := 0.0, segue := false, alto := 3.4) -> void:
	var i := _planos.size()
	while i > 0 and _planos[i - 1].t > q: i -= 1
	_planos.insert(i, {"t": q, "d": maxf(dur, 0.001), "p0": p0, "p1": p1, "al": alvo, "f0": f0, "f1": f1, "r": rol, "s": segue, "h": alto})

## Antes do golpe final: os olhos de quem ataca numa faixa cortada, um brilho, e o susto de quem vai receber.
func _olhares(i: float) -> float:
	var lado := 1.0 if rng.randf() < 0.5 else -1.0; var d1 := 0.62; var d2 := 0.36
	em(i, func(): marcas(); clipe_a = ""; clipe_v = ""; fixa_a = "contra"; vel_a = 0.0; a.corpo.golpe = ""; linhas = 0.0; Som.toca("tensao", 0.7, 1.25)); fundo(i, 0)
	faz(i, d1, func(k: float): olhar = clampf(k * 7, 0, 1) * clampf((1 - k) * 9, 0, 1))
	plano(i, d1, Vector3(1.75, 0.05, 0.62 * lado), Vector3(1.55, 0.02, 0.40 * lado), "OA", 30, 25, 0.10 * lado)
	em(i + 0.24, func(): var o := a.corpo.olhar_de(); L.fx.estrela(o + Vector3(0.25, 0.0, 0.12 * lado), Color.WHITE, 0.15 * a.tam, 0.26); Som.toca("parry", 0.45, 1.5))
	i += d1; em(i, func(): susto_v = t + d2; linhas = 0.8); plano(i, d2, Vector3(2.7, 0.15, 0.9 * lado), Vector3(2.0, 0.05, 0.7 * lado), "OV", 46, 40, -0.12 * lado)
	return i + d2


## Labareda de energia em volta de quem carrega o golpe.
func labareda(q: float, dur: float, tam := 1.0) -> void:
	var m := MeshInstance3D.new(); var g := QuadMesh.new(); g.size = Vector2(10.5, 11.0) * tam; g.center_offset = Vector3(0, 5.2 * tam, 0); m.mesh = g; var s := ShaderMaterial.new(); s.shader = load("res://assets/shaders/chama.gdshader"); m.material_override = s; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.set_shader_parameter("grao", load("res://assets/tex/grao.png")); s.set_shader_parameter("c1", c.darkened(0.12)); s.set_shader_parameter("c2", c.lightened(0.25)); s.set_shader_parameter("c3", c.lightened(0.7)); s.set_shader_parameter("oca", 1.0); s.set_shader_parameter("forca", 0.0); _pecas.add_child(m)
	faz(q, dur, func(k: float): m.position = pa + Vector3(0, -0.2, 0); m.scale = Vector3.ONE * a.tam * (0.8 + 0.2 * minf(1.0, k * 5)); s.set_shader_parameter("forca", minf(1.0, k * 6) * minf(1.0, (1 - k) * 5) * (0.0 if not a.no.visible else 1.0))); tira(q + dur + 0.02, m)


func ritmo() -> float: return 0.05 if _pausa > 0 else 1.0


func passo(dt: float) -> void:
	t += dt; _pausa -= dt / ritmo(); _tremor = maxf(0, _tremor - dt * 2.6); clarao = maxf(0, clarao - dt * 4.0)
	while ativa and not _fila.is_empty() and _fila[0].t <= t: (_fila.pop_front().f as Callable).call()
	if not ativa: return
	var i := 0
	while i < _trilhas.size():
		var q := _trilhas[i]
		if t < q.t: i += 1; continue
		var k := minf(1.0, (t - q.t) / q.d); q.f.call(k)
		if k >= 1.0: _trilhas.remove_at(i)
		else: i += 1
	_atores(dt); _soco = maxf(0.0, _soco - dt * 5.0); _brasas -= dt
	if base == P0 and _brasas < 0.0 and L.fx.nivel > 0: _brasas = 0.07; L.fx.faiscas(P0 + Vector3(randf_range(-11, 11), randf_range(0.2, 3), randf_range(-9, 6)), c.lightened(0.4), 1, 3.0, 0.20, 1.3, -5, Vector3(0.8, 0.5, 0))  # fagulhas soltas no ar
	for m in [_md, _mc]: m.set_shader_parameter("t", t)
	_mc.set_shader_parameter("pa", P0 + pa if a.no.visible else Vector3(0, 99, 0)); _mc.set_shader_parameter("pb", P0 + pv if v.no.visible else Vector3(0, 99, 0))


func _atores(dt: float) -> void:
	var q := a.corpo; q.vel = vel_a; q.rumo = 0.0; q.clipe = clipe_a; q.fixa = fixa_a; q.ritmo = ritmo_a; q.tremer = 1.0 if fixa_a == "carga" else 0.0; _expressao(q); q.atualizar(dt); q.pisadas.clear()
	a.no.position = base + pa; a.no.rotation = Vector3(rot_a.x, ya + rot_a.y, rot_a.z)
	if base != P0: v.posar(dt); return
	if modo == "pe": q = v.corpo; q.vel = 0.0; q.rumo = 0.0; q.fixa = ""; q.clipe = clipe_v; q.ritmo = ritmo_v; q.alvo_olhar = base + pa + Vector3(0, 4.6, 0); q.olhos = 1.0 if t < susto_v else (0.15 if t - golpe_t < 0.25 else 0.8); q.boca = 0.9 if t < susto_v else (0.7 if t - golpe_t < 0.3 else 0.25); q.tremer = 0.5 if t < susto_v else 0.0; q.vento = 1.0; q.pende = Vector2.ZERO; q.no_ar = false; q.atualizar(dt); q.pisadas.clear(); v.no.position = base + pv; v.no.rotation = Vector3(0, yv, 0); return
	v.corpo.olhos = 0.0 if t > ato_t else 0.2; v.corpo.boca = 0.5; v.corpo._rosto(dt)
	rag.ancora = base + pv if modo == "puxa" else null; rag.giro = giro; rag.passo(dt)
	if modo == "mole": pv = rag.centro() - base


## Quem ataca carrega de olhos cerrados, grita no golpe e tem cabelo e roupa ao vento.
func _expressao(q: Corpo) -> void:
	a._rastros(1.0 / 60.0, 0.0)
	q.cansado = 0.0; q.no_ar = pa.y > 0.9 and clipe_a == ""; q.pende = Vector2(0, 0.10) if vel_a > 0.5 else Vector2.ZERO; q.detalhe = false
	q.alvo_olhar = base + pv + Vector3(0, 4.2 if modo == "pe" else 0.0, 0) if base == P0 else null
	q.vento = 2.4 if fixa_a in ["carga", "conjura"] else 1.1; q.olhos = 0.62 if fixa_a == "carga" else (0.8 if base == P0 else 1.0)
	q.boca = 0.95 if q.golpe != "" or fixa_a == "conjura" else (0.45 if base != P0 and clipe_a == "Gesto_Vitoria" else 0.0)


# ---------- os dois corpos ----------
func em_pe() -> void: modo = "pe"; rag = null; giro = Vector3.ZERO
## O corpo fica mole e pendurado em pv, que o ato move como quiser.
func pendura(g := Vector3.ZERO) -> void:
	if rag == null: rag = Ragdoll.new(v.corpo, Vector3.ZERO, Vector3.ZERO, false); pv = rag.centro() - base
	modo = "puxa"; giro = g
func solta(vel := Vector3.ZERO, g := Vector3.ZERO) -> void:
	pendura(); modo = "mole"
	for i in rag.v.size(): rag.v[i] = vel + g.cross(rag.p[i] - rag.centro())
	rag.dormindo = false
## Leva o corpo pendurado até um ponto.
func leva(q: float, dur: float, ate: Vector3, curva := 1.0, arco := 0.0, g := Vector3.ZERO) -> void:
	var de := [Vector3.ZERO, false]
	faz(q, dur, func(k: float):
		if not de[1]: pendura(g); de[0] = pv; de[1] = true
		pv = (de[0] as Vector3).lerp(ate, ease(k, curva)) + Vector3(0, sin(k * PI) * arco, 0))
func anda(q: float, dur: float, ate: Vector3, curva := 1.0, arco := 0.0) -> void:
	var de := [Vector3.ZERO, false]
	faz(q, dur, func(k: float):
		if not de[1]: de[0] = pa; de[1] = true
		pa = (de[0] as Vector3).lerp(ate, ease(k, curva)) + Vector3(0, sin(k * PI) * arco, 0))
func tinge(quem: Lutador, cor: Color, q := 1.0) -> void: _tinta[quem] = [cor, q]; quem.corpo.mat.set_shader_parameter("tinta", cor); quem.corpo.mat.set_shader_parameter("tingir", q)
func _volta_cor() -> void:
	for quem in [a, v]: var q: Array = _tinta.get(quem, [Color.WHITE, 0.0]); quem.corpo.mat.set_shader_parameter("tinta", q[0]); quem.corpo.mat.set_shader_parameter("tingir", q[1])
func olha() -> void: ya = atan2(pv.x - pa.x, pv.z - pa.z); if modo == "pe": yv = ya + PI
func some(q: float, onde: Vector3) -> void:
	em(q, func(): vulto(); a.no.visible = false; Som.toca("dash", 0.8))
	em(q + 0.09, func(): pa = onde; a.no.visible = true; olha(); vulto(0.3))
func vulto(vida := 0.35) -> void: if L.fx.nivel > 0 and a.no.visible and a.no.is_inside_tree(): L.fantasma(a, c, vida)


# ---------- golpes e impacto ----------
func golpe(q: float, g: String, forte := false, dano := true) -> void:
	em(q - 0.12, func(): clipe_a = ""; fixa_a = ""; vel_a = 0.0; a.corpo.atacar(g, 0.5 if forte else 0.34, 0.12); Som.toca("vento", 0.8))
	em(q, func(): L.rastro_em(base + pa + Vector3(0, 3.3, 0), ya, g, 9.5 if forte else 7.0, c); if dano: acerto(forte))

func acerto(forte := false) -> void:
	golpes += 1; golpe_t = t; var o := base + pv + Vector3(0, 3.2 if modo == "pe" else 0.0, 0)
	L.fx.estrela(o + Vector3(0, 0, 1.2), Color("ffd873") if forte else c.lerp(Color.WHITE, 0.5), 5.5 if forte else 3.0, 0.16); L.fx.faiscas(o, c, 16 if forte else 7, 20, 0.6, 0.45)
	Som.toca("pancada" if forte else ("golpe" if a.a.fam in ["punhos", "pesada"] else "corte"), 1.0 if forte else 0.75); Som.vibra(45 if forte else 14); _pausa = 0.07 if forte else 0.03; treme(0.6 if forte else 0.25); _soco = maxf(_soco, 1.0 if forte else 0.35)
	var rumo := ((pv - pa) * Vector3(1, 0, 1)).normalized(); L.fx.faiscas(o, Color.WHITE, 8 if forte else 3, 30, 0.35, 0.3, 6.0, rumo)
	if forte: L.fx.marcas.por(Marcas.RACHA, base + Vector3(pv.x, 0, pv.z), rng.randf() * 6, Vector2.ONE * 5.0, 2.4, L.fx.agora, Color(c.lightened(0.3), 0.9), true); L.fx.poeira(base + Vector3(pv.x, 0.4, pv.z), 8, 1.5, c.lerp(Color("cfc4c8"), 0.72))
	if modo == "pe": v.corpo.bater(rumo, 2.0 if forte else 1.0)
	if modo == "pe": clipe_v = "Hit_Head" if golpes % 2 else "Hit_Chest"; v.corpo.reiniciar = true; pv += (pv - pa).normalized() * Vector3(0.25, 0, 0.25)

func treme(q: float) -> void: _tremor = maxf(_tremor, q)

## Quadros de impacto: por um instante tudo vira silhueta, primeiro em branco e depois em preto.
func impacto(q: float, som := "impacto", cor := Color.WHITE) -> void:
	em(q, func(): _silhueta(cor, Color("120a14")); treme(1.0); _soco = 1.6; L.fx.marcas.por(Marcas.RACHA, base + Vector3(pv.x, 0, pv.z), rng.randf() * 6, Vector2.ONE * 8.0, 3.0, L.fx.agora, Color(c.lightened(0.35), 0.95), true); _pausa = 0.0; Som.toca(som); Som.vibra(90); golpes += 1; golpe_t = t)
	em(q + 0.07, func(): _silhueta(Color("120a14"), Color.WHITE))
	em(q + 0.13, func(): _volta_cor(); _pinta(); clarao = 0.9; clarao_c = cor)
func _silhueta(f: Color, q: Color) -> void:
	for m in [_md, _mc]: m.set_shader_parameter("tipo", 10); m.set_shader_parameter("cor", f)
	for quem in [a, v]: quem.corpo.mat.set_shader_parameter("tinta", q); quem.corpo.mat.set_shader_parameter("tingir", 1.0)

func fundo(q: float, tipo: int, c1 = null, c2 = null) -> void:
	var x: Color = c1 if c1 != null else c; var y: Color = c2 if c2 != null else Color("0d0a1c").lerp(Color(d, 1), 0.14)
	em(q, func(): _fundo = [tipo, x, y]; _pinta())
func _pinta() -> void:
	for m in [_md, _mc]: m.set_shader_parameter("tipo", _fundo[0]); m.set_shader_parameter("cor", _fundo[1]); m.set_shader_parameter("cor2", _fundo[2])

func aura(q: float, dur := 0.9) -> void:
	em(q, func(): L.fx.anel(base.x + pa.x, base.z + pa.z, 7, c, 0.6); L.fx.pilar(base.x + pa.x, base.z + pa.z, 2.4, 22, c, 0.7); Som.toca("carga", 0.9))
	labareda(q, dur + 0.25)
	for i in 9: # pedrinhas que saem do chão com a força
		var g := i * TAU / 9 + rng.randf() * 0.5; var r := rng.randf_range(2.2, 5.0); var e := rng.randf_range(0.14, 0.42); var h := rng.randf_range(1.6, 5.2); var m := peca("pedra", Color("6a5a58"), Color("4a3c42"))
		faz(q + i * 0.03, dur + 0.25, func(k: float): m.position = pa + Vector3(cos(g) * r, h * ease(k, 0.55) - 0.3, sin(g) * r); m.rotation = Vector3(k * 3, g + k * 2, k); m.scale = Vector3.ONE * e * sin(minf(1.0, k * 1.02) * PI) ** 0.4)
		tira(q + dur + 0.3 + i * 0.03, m)
	for i in int(dur * 9): em(q + i * 0.11, func(): L.fx.faiscas(base + pa + Vector3(randf_range(-2, 2), 0.3, randf_range(-2, 2)), c if i % 3 else Color.WHITE, 3, 3, 0.55, 0.7, -14))


# ---------- objetos de cena ----------
func peca(n: String, c1 = null, c2 = null) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = Efeitos.F[n] if Efeitos.F.has(n) else Pecas.pega(n, c1 if c1 != null else c, c2 if c2 != null else d)
	if _mat == null: _mat = Corpo.material()
	_mat.next_pass = Corpo.material_contorno() if Corpo.com_contorno else null; m.material_override = _mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.scale = Vector3.ONE * 0.001; _pecas.add_child(m); return m
func copia_arma() -> MeshInstance3D:
	var g := Armas.malha(a.a, a.varia); if g == null: return peca("pedra")
	var m := peca("pedra"); m.mesh = g; return m
## A peça vira luz pura (fantasma, água, fogo).
func de_luz(m: MeshInstance3D, cor: Color, alfa := 0.85, brilho := 0.35, tipo := 0) -> MeshInstance3D:
	var s := ShaderMaterial.new(); s.shader = load("res://assets/shaders/efeito.gdshader"); s.set_shader_parameter("cor", cor); s.set_shader_parameter("alfa", alfa); s.set_shader_parameter("brilho", brilho); s.set_shader_parameter("tipo", tipo); m.material_override = s; return m
func tira(q: float, m: Node3D) -> void: em(q, func(): if is_instance_valid(m): m.hide())  # some agora; quem ainda mexe nela não quebra. Tudo é liberado no fim da cena


# ---------- partes ----------
func _abertura() -> float:
	var q := rng.randi() % 5; var e := a.tam; titulo_t = 0.12; linhas = 0.0; fixa_a = ["carga", "conjura", "contra", "carga", "conjura"][q] if q != 0 or a.a.fam == "punhos" else "carga"; aura(0.05)
	var x := -3.0
	match q:
		0: plano(0, 1.1, Vector3(x + 3.6, 4.0 * e, 2.2), Vector3(x + 2.5, 4.4 * e, 1.3), Vector3(x, 4.5 * e, 0), 46, 38, 0.10)
		1: plano(0, 0.55, Vector3(x + 2.6, 0.7, 2.2), Vector3(x + 2.6, 2.6 * e, 2.8), Vector3(x, 3.2 * e, 0), 52, 52, -0.15); plano(0.55, 0.6, Vector3(x + 2.2, 4.9 * e, 1.0), Vector3(x + 1.8, 4.9 * e, 0.7), Vector3(x, 4.6 * e, 0), 34, 30, 0.08)
		2: plano(0, 1.1, Vector3(6.4, 5.6, 4.6), Vector3(5.2, 5.0, 3.4), Vector3(x + 0.8, 3.9 * e, 0), 42, 34)
		3: plano(0, 0.45, Vector3(x + 1.6, 4.7 * e, 2.0), Vector3(x + 1.5, 4.7 * e, 1.9), Vector3(x, 4.6 * e, 0), 26, 24, 0.2); plano(0.45, 0.7, Vector3(x + 3.0, 3.0 * e, 4.0), Vector3(x + 4.5, 2.6 * e, 6.6), Vector3(x, 3.2 * e, 0), 46, 46, -0.1)
		4: plano(0, 1.1, Vector3(x - 1.0, 12.0, 4.5), Vector3(x + 3.4, 4.0, 4.2), Vector3(x, 3.9 * e, 0), 50, 46, 0.25)
	return 1.1


func _sequencia(i: float) -> float:
	var l: Array = PASSOS[a.a.fam + ("2" if a.varia else "")].duplicate(); var ult: Array = l.pop_back()
	if a.a.fam != "punhos": for q in (a.a.i as int) % l.size(): l.push_back(l.pop_front())  # armas da mesma família começam por golpes diferentes
	l.push_back(ult); em(i, func(): linhas = 0.55); fundo(i, 0); var lado := 1.0; var alc := 2.7 * (a.tam + v.tam) * 0.5
	if a.a.fam in ["haste", "pesada", "corrente"]: alc += 0.7
	var n := l.size(); var ini := i
	for j in n:
		var p: Array = l[j]; var g: String = p[1]; var h: float = p[2] + (0.05 if j == 0 else 0.0); var forte: bool = p[3] == 1; var q := i + h; var ang := rng.randf_range(0.6, 2.6) * lado
		match p[0]:
			"perto":
				em(i, func(): vel_a = 1.0; olha())
				faz(i, h * 0.55, func(k: float): var dir := (pa - pv) * Vector3(1, 0, 1); dir = dir.normalized() if dir.length() > 0.1 else Vector3.LEFT; pa = (pa * Vector3(1, 0, 1)).lerp(pv * Vector3(1, 0, 1) + dir * alc, k); olha())
				golpe(q, g, forte)
			"some": some(i, Vector3.ZERO); em(i + 0.09, func(): pa = pv * Vector3(1, 0, 1) + Vector3(sin(ang), 0, cos(ang)) * alc; olha()); golpe(q, g, forte)
			"passa":
				em(i, func(): olha(); fixa_a = "dash")
				em(q - 0.06, func(): vulto(0.4); Som.toca("dash", 0.7))
				golpe(q, g, forte)
				em(q - 0.05, func(): var de := pa; var dir := ((pv - pa) * Vector3(1, 0, 1)).normalized(); var ate := pv * Vector3(1, 0, 1) + dir * (alc + 0.8); faz(q - 0.05, 0.11, func(k: float): pa = de.lerp(ate, k)); L.fx.linha(base + pa + Vector3(0, 3.2, 0), ya, de.distance_to(ate) + 3, Color.WHITE, 0.22, 0.25))
				em(q + 0.10, func(): olha())
			"salta":
				em(i, func(): olha(); fixa_a = "salto"; vulto())
				faz(i, h, func(k: float): var dir := ((pa - pv) * Vector3(1, 0, 1)).normalized(); pa = (pa * Vector3(1, 0, 1)).lerp(pv * Vector3(1, 0, 1) + dir * alc, k) + Vector3(0, sin(k * PI) * 7.5, 0))
				golpe(q, g, true); em(q, func(): L.fx.anel(base.x + pv.x, base.z + pv.z, 10, c, 0.5); L.fx.faiscas(base + pv, Color("d9bd88"), 14, 16, 0.9, 0.6))
			"gira":
				em(i, func(): olha(); fixa_a = "giro"; Som.toca("vento"))
				faz(i, h, func(k: float): rot_a.y = k * TAU * 1.5; var dir := ((pa - pv) * Vector3(1, 0, 1)).normalized(); pa = (pa * Vector3(1, 0, 1)).lerp(pv * Vector3(1, 0, 1) + dir * alc, k))
				em(q - 0.12, func(): rot_a.y = 0.0; olha()); golpe(q, g, forte)
				for m in 2: em(i + h * (0.35 + m * 0.3), func(): L.fx.corte(base + pa + Vector3(0, 3.2, 0), rot_a.y + ya, 8, c, 0.0, 1))
			"puxa":
				em(i, func(): olha(); var g0 := pa; pa = pv + (g0 - pv).normalized() * Vector3(1, 0, 1) * 8.5; a.corpo.atacar("thr", 0.3, 0.08))
				em(i + h * 0.35, func(): Som.toca("corte"); var m := (base + pa + Vector3(0, 3.6, 0)); L.fx.linha(m, ya, pa.distance_to(pv), c, 0.35, h))
				em(i + h * 0.45, func(): var de := pv; var ate := pa + (pv - pa).normalized() * alc; faz(i + h * 0.45, h * 0.5, func(k: float): pv = de.lerp(ate, k * k)))
				golpe(q, g, forte)
			"voa":
				em(i, func(): var g0 := (pa - pv) * Vector3(1, 0, 1); pa = pv + g0.normalized() * 6.5; olha(); a.corpo.atacar("thr", 0.3, 0.06); Som.toca("vento"))
				em(i + 0.05, func():
					var m := copia_arma(); var de := pa + Vector3(0, 3.6, 0); var alvo := pv + Vector3(0, 3.2, 0); var fora := alvo + (alvo - de) * 0.9 + Vector3(0, 1.5, sin(ang) * 7)
					faz(i + 0.05, h - 0.05, func(k: float): m.position = de.lerp(alvo, k); m.rotation = Vector3(0, k * 22, PI / 2); m.scale = Vector3.ONE * 3.4)
					faz(q, 0.3, func(k: float): m.position = alvo.lerp(fora, k).lerp(pa + Vector3(0, 3.6, 0), k * k); m.rotation = Vector3(0, k * 22, PI / 2)); tira(q + 0.3, m))
				em(q, func(): acerto(forte))
		if j == 0 or h > 0.17: _camera_seq(i if j else i, h + 0.2, lado, forte)
		lado = -lado if h > 0.17 else lado; i = q + 0.02
	return i + 0.22 + 0.0 * ini


func _camera_seq(i: float, h: float, lado: float, forte: bool) -> void:
	match rng.randi() % 6:
		0: plano(i, h, Vector3(-1, 3.6, 9.5), Vector3(1, 3.4, 8.2), "M", 48, 44, 0.06 * lado)
		1: plano(i, h, Vector3(-5.5 * lado, 5.4, 6.5), Vector3(-2.5 * lado, 4.6, 7.0), "M", 50, 44, 0.12 * lado)
		2: plano(i, h, Vector3(4.0 * lado, 1.0, 7.0), Vector3(3.0 * lado, 0.9, 6.0), "M", 54, 50, -0.14 * lado, true)
		3: plano(i, h, Vector3(1.0, 11.0, 7.0), Vector3(-1.0, 9.0, 6.5), "M", 50, 46, 0.1 * lado)
		4: plano(i, h, Vector3(3.5 * lado, 4.0, 5.4), Vector3(4.2 * lado, 3.6, 4.6), "V", 46, 40 if forte else 44, 0.1 * lado, true)
		5: plano(i, h, Vector3(-7.5, 3.0, 5.0), Vector3(-6.0, 3.0, 6.0), "M", 50, 46, -0.08)


## De volta à arena: o corpo cai mole atrás de quem venceu.
func _queda(dur: float) -> void:
	_trilhas.clear(); _planos.clear(); L.fx.limpar(); _tinta.clear(); _volta_cor(); em_pe(); linhas = 0.0; olhar = 0.0; fenda = -1.0; trinca = -1.0; clarao = 1.0; clarao_c = Color.WHITE; queda_t = t
	for m in _pecas.get_children(): m.queue_free()
	_palco.visible = false; L.mundo.palco(false); base = Vector3.ZERO; a.no.visible = true; a.no.scale = Vector3.ONE * a.tam; v.no.visible = true; v.no.scale = Vector3.ONE * v.tam
	var g := a.ang(v) if a.dist(v) > 0.5 else a.yaw; var de := Vector3(sin(g), 0, cos(g)); var lado := Vector3(cos(g), 0, -sin(g)) * (1.0 if rng.randf() < 0.5 else -1.0)
	if not L.modos.dentro(a.x - de.x * 9, a.z - de.z * 9): lado = lado * -1.0 if not L.modos.dentro(a.x + lado.x * 8, a.z + lado.z * 8) else lado
	for q in [8.5, 6.5, 4.5]:
		if L.modos.dentro(a.x + de.x * q, a.z + de.z * q): v.x = a.x + de.x * q; v.z = a.z + de.z * q; break
	pa = a.pos(-a.y); a.y = 0.0; ya = g + PI; rot_a = Vector3.ZERO; vel_a = 0.0; fixa_a = ""; a.corpo.golpe = ""; clipe_a = FINAL[(a.a.i as int + int(a.varia)) % FINAL.size()]; ritmo_a = 1.0
	if clipe_a.begins_with("Gesto"): ritmo_a = 1.5
	v.parado = false; v.yaw = g; v.y = 15.0; v.vy = -26.0; v.vx = de.x * 9 + lado.x * 4; v.vz = de.z * 9 + lado.z * 4; v.gira = rng.randf_range(-6, 6); v.rag = null
	v.corpo.fixa = ""; v.corpo.clipe = "Hit_Knockback"; v.corpo.ritmo = 1.0; v.corpo.reiniciar = true; v.corpo.atualizar(0.05)
	var o := pa - de * 6.2 + lado * 2.6
	var oo := Vector2(o.x, o.z)
	if v.z < 58 and oo.length() > 58: oo = oo.normalized() * 58; o.x = oo.x; o.z = oo.y
	if Vector2(o.x - pa.x, o.z - pa.z).length() < 3.0: o = pa + lado * 5.0 - de * 2.0
	plano(t, dur, o + Vector3(0, 2.4, 0), o + lado * 1.9 + de * 0.6 + Vector3(0, 1.8, 0), pa + de * 1.6 - lado * 0.7 + Vector3(0, 3.6 * a.tam, 0), 52, 47, 0.05)
	em(t + 0.42, func(): var p := v.pos(); L.fx.anel(p.x, p.z, 14, c, 0.7); L.fx.pilar(p.x, p.z, 3.4, 40, c, 0.7); L.fx.faiscas(p + Vector3(0, 0.6, 0), Color("d9bd88"), 26, 24, 1.0, 0.8); L.fx.faiscas(p + Vector3(0, 2, 0), c, 22, 26, 0.8, 0.8); treme(0.8); Som.toca("queda"); Som.toca("torcida", 0.7); L.mundo.festa = 1; L.mundo.confete(p); L.fx.poeira(p + Vector3(0, 0.4, 0), 14, 1.6); L.fx.marcas.por(Marcas.RACHA, p, rng.randf() * 6, Vector2.ONE * 5.5, 12.0, L.fx.agora); Som.vibra(60))
	fim_t = t + dur; em(fim_t, terminar)


func pular() -> void:
	if not ativa or t < 0.25: return
	_fila.clear()
	if t < queda_t: _queda(0.7)
	else: terminar()


func terminar() -> void:
	if not ativa: return
	var na_arena := base != P0; ativa = false; _limpa_linha(); _tinta.clear(); _volta_cor(); L.fx.nivel = L.fx.nivel; rag = null
	for m in _pecas.get_children(): m.queue_free()
	_palco.visible = false; L.mundo.palco(false); clarao = 0.0; linhas = 0.0; olhar = 0.0
	for r in a.rastros: (r as Rastro)._l.clear(); (r as Rastro)._m.clear_surfaces()
	for q in [a, v]: q.corpo.clipe = ""; q.corpo.fixa = ""; q.corpo.golpe = ""; q.no.visible = true; q.no.scale = Vector3.ONE * q.tam; q.no.rotation = Vector3(0, q.yaw, 0)
	if not na_arena: v.rag = null; a.no.position = a.pos(); v.no.position = v.pos(); return
	if a.dist(v) > 0.5: a.yaw = a.ang(v)
	a.vx = 0; a.vz = 0; a.vy = 0; a.anim = ""; a.inv = L.agora + 0.9; a.desviou = a.cd.dash; a.apanhou = minf(a.apanhou, L.agora - 1); L.cam.cortar()


func camera(real: float) -> void:
	if _planos.is_empty(): return
	var p := _planos[0]
	for q in _planos: if q.t <= t: p = q
	var k := clampf((t - p.t) / p.d, 0, 1); k = 1.0 - (1.0 - k) * (1.0 - k)
	var al: Vector3
	if p.al is Vector3: al = p.al
	elif p.al in ["OA", "OV"]: al = (a if p.al == "OA" else v).corpo.olhar_de() - base
	else:
		var perto := smoothstep(8.0, 5.4, ((p.p0 as Vector3) - Vector3(0, p.h, 0)).length()) if p.al == "A" and p.h == 3.4 else 0.0 # no close, mira no rosto
		var h := Vector3(0, p.h + 0.85 * perto, 0); var alto := h * v.tam if modo == "pe" else Vector3.ZERO
		al = pa + h * a.tam if p.al == "A" else (pv + alto if p.al == "V" else (pa + h + pv + (h if modo == "pe" else Vector3.ZERO)) * 0.5)
	var o: Vector3 = (p.p0 as Vector3).lerp(p.p1, k)
	if p.al is String and (p.al as String).begins_with("O"): o = al + Basis(Vector3.UP, (ya if p.al == "OA" else yv) - PI / 2) * o * (a.tam if p.al == "OA" else v.tam)
	elif p.s: o += al * Vector3(1, 0 if p.al == "M" else 1, 1) - (Vector3(0, p.h, 0) if p.al != "M" else Vector3.ZERO)
	elif p.al is String and p.al == "A": o += pa * Vector3(1, 1, 1)
	var s := _tremor * _tremor; var w := Time.get_ticks_msec() * 0.001; o.y = maxf(o.y, 0.5); al += Vector3(sin(w * 1.3) * 0.05, sin(w * 1.9) * 0.04, 0) # câmera na mão
	if base == P0 and Vector2(o.x, o.z).length() > 38: var r := Vector2(o.x, o.z).normalized() * 38; o.x = r.x; o.z = r.y
	al += Vector3(sin(w * 71), cos(w * 83), sin(w * 97)) * s * 0.9; var dir := (al - o)
	if dir.length() < 0.3: dir = Vector3.FORWARD
	dir = dir.normalized(); var cima := Vector3.UP if absf(dir.y) < 0.97 else Vector3.RIGHT
	L.cam.global_transform = Transform3D(Basis.looking_at(dir, cima) * Basis(Vector3.BACK, p.r * (0.6 + 0.4 * k)), base + o); L.cam.fov = lerpf(p.f0, p.f1, k) - 7.0 * _soco * _soco * (0.0 if p.al is String and (p.al as String).begins_with("O") else 0.5) + 0.0 * real
