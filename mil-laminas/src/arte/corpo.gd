class_name Corpo
extends Node3D
## O corpo que aparece na tela: esqueleto com animações gravadas por baixo e os golpes por cima.
## As mãos seguem a trajetória da arma por cinemática inversa, então a lâmina passa onde o golpe acerta.

const ESCALA := 3.0
const DES := preload("res://assets/shaders/desenho.gdshader")
const CON := preload("res://assets/shaders/contorno.gdshader")
static var contorno: ShaderMaterial
static var com_contorno := true

var sk: Skeleton3D
var ap: AnimationPlayer
var pele: MeshInstance3D
var mat: ShaderMaterial
var arma_d: MeshInstance3D
var arma_e: MeshInstance3D
var rig: Node3D
var fam := "punhos"
var pegada := 0.0
var varia := false

# entrada, preenchida a cada quadro por quem controla
var vel := 0.0          ## 0 parado, 1 correndo
var rumo := 0.0         ## ângulo entre andar e olhar
var clipe := ""         ## animação de corpo inteiro (caído, tonto); vazio = luta
var fixa := ""          ## pose de FIXAS
var golpe := ""
var golpe_t := 0.0
var golpe_h := 0.12
var golpe_d := 0.36
var tremer := 0.0
var ritmo := 1.0         ## velocidade do clipe de corpo inteiro
var reiniciar := false
var no_ar := false       ## pernas de quem está pulando
var alvo_olhar = null    ## ponto do mundo que a cabeça acompanha
var cansado := 0.0       ## pouca vida: ofega e se curva
var pende := Vector2.ZERO ## inclinação pedida: x para o lado, y para a frente
var olhos := 1.0; var boca := 0.0; var vento := 0.25
var detalhe := true      ## longe da câmera, não vale a pena marcar cada passo
var pisadas: Array = []  ## [ponto, ângulo, força] dos passos deste quadro

var _cur := {}
var _peso_cima := 1.0
var _passo := 0.0
var _rumo := 0.0
var _tocando := ""
var _r := {}            ## medidas da pose de repouso
var _t := randf() * 9.0
var _g := {}
var _vs := {"tw": 0.0, "tx": 0.0, "h": 0.0}  ## velocidade das molas do tronco
var _sac := Vector3.ZERO; var _sac_v := Vector3.ZERO   ## tranco de quem leva o golpe
var _esm := 0.0; var _esm_v := 0.0      ## achata e estica
var _pen := Vector2.ZERO; var _cabeca := Vector2.ZERO
var _chao := 1.0; var _orig := Vector3.INF; var _bal := Vector3.ZERO; var _bal_v := Vector3.ZERO; var _yaw := 0.0
var _pe := [{"p": Vector3.INF, "y": 0.0, "k": 1.0, "de": Vector3.ZERO, "dy": 0.0, "l": 0.0, "alto": false, "q": 0.0}, {"p": Vector3.INF, "y": 0.0, "k": 1.0, "de": Vector3.ZERO, "dy": 0.0, "l": 0.0, "alto": false, "q": 0.0}]
var _pisca := randf_range(1, 4); var _olhos := 1.0; var _boca := 0.0; var _mat_v := [9.0, 9.0]
var _gesto: Array = []; var _gesto_t := 0.0
var _con: ShaderMaterial


static func material_contorno() -> ShaderMaterial:
	if contorno == null:
		contorno = ShaderMaterial.new(); contorno.shader = CON
	return contorno


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = DES
	if com_contorno: m.next_pass = material_contorno()
	return m


func _init() -> void:
	rig = load("res://assets/anim/esqueleto.scn").instantiate()
	add_child(rig)
	rig.scale = Vector3.ONE * ESCALA
	sk = rig.get_child(0)
	mat = ShaderMaterial.new(); mat.shader = DES; _con = ShaderMaterial.new(); _con.shader = CON
	if com_contorno: mat.next_pass = _con
	pele = MeshInstance3D.new(); pele.material_override = mat; sk.add_child(pele); pele.skeleton = NodePath("..")
	arma_d = MeshInstance3D.new(); arma_e = MeshInstance3D.new()
	for a in [arma_d, arma_e]: a.material_override = mat; sk.add_child(a)
	ap = AnimationPlayer.new(); rig.add_child(ap)
	ap.add_animation_library("", load("res://assets/anim/movimentos.res"))
	ap.root_node = NodePath("..")
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.playback_default_blend_time = 0.16
	for i in sk.get_bone_count(): _r[i] = sk.get_bone_global_rest(i)
	for par in [[8, 9, Vector3.FORWARD], [9, 10, Vector3.FORWARD], [12, 13, Vector3.FORWARD], [13, 14, Vector3.FORWARD], [15, 16, Vector3.BACK], [16, 17, Vector3.BACK], [20, 21, Vector3.BACK], [21, 22, Vector3.BACK]]:
		var a: Transform3D = _r[par[0]]; var b: Transform3D = _r[par[1]]
		_g[par[0]] = _quadro(b.origin - a.origin, par[2]).inverse() * a.basis
	_g[14] = Basis(Vector3.UP.cross(Vector3.BACK), Vector3.UP, Vector3.BACK).inverse()
	for e in [10, 14]:  # base da mão a partir de (fio, arma): dedos em ±X, polegar em +Z
		var dedos := Vector3.RIGHT if e == 10 else Vector3.LEFT
		_g[e] = Basis(dedos.cross(Vector3.BACK), dedos, Vector3.BACK).inverse() * (_r[e] as Transform3D).basis
	_cur = Poses.GUARDA.punhos.duplicate(); _cur.L = Vector3(0.13, 0.08, 0.36); _cur.V = Vector3.UP; _cur.E = Vector3.DOWN; _cur.g = 0.0; _cur.z = 0.0


func vestir(v: Dictionary) -> void:
	pele.mesh = Boneco.malha(v); pele.skin = Boneco.pele_do(sk); var c := Color(v.pele); mat.set_shader_parameter("pele", Vector3(c.r, c.g, c.b))


func armar(a: Dictionary, variacao: bool) -> void:
	fam = a.fam; varia = variacao
	var m := Armas.malha(a, variacao)
	arma_d.mesh = m
	arma_e.mesh = m if fam == "dupla" or fam == "punhos" else null
	pegada = 0.0 if a.shape in Poses.UMA_MAO else float(Poses.PEGADA.get(fam, 0.0))


func desenhar_contorno(sim: bool) -> void: mat.next_pass = _con if sim else null


func atacar(nome: String, d: float, h: float) -> void: golpe = nome; golpe_t = 0.0; golpe_d = d; golpe_h = h; _gesto = []
func gesto(s: Array) -> void: _gesto = s; _gesto_t = 0.0
func ocupado() -> bool: return golpe != "" or fixa != "" or not _gesto.is_empty()
## Tranco de um golpe que vem na direção dir (no mundo): o tronco dobra para esse lado e volta balançando.
func bater(dir: Vector3, forca: float) -> void:
	var l := global_basis.orthonormalized().inverse() * dir.normalized(); _sac_v += Vector3(l.z, randf_range(-0.7, 0.7) + l.x * 0.5, -l.x) * forca * 7.0; _esm_v -= forca * 0.6
func esmagar(q: float) -> void: _esm_v += q
## Tira a inclinação e o achatado antes de o corpo ficar mole.
func aprumar() -> void: rig.transform = Transform3D(Basis.from_scale(Vector3.ONE * ESCALA), Vector3.ZERO); _rumo = 0.0; _pen = Vector2.ZERO; _esm = 0.0; _esm_v = 0.0; _sac = Vector3.ZERO; _sac_v = Vector3.ZERO; _bal = Vector3.ZERO; _bal_v = Vector3.ZERO; mat.set_shader_parameter("balanco", _bal); _con.set_shader_parameter("balanco", _bal)


func atualizar(dt: float) -> void:
	_t += dt
	_animar_base(dt)
	var livre := clipe == ""
	_peso_cima = move_toward(_peso_cima, 1.0 if livre else 0.0, dt * 9.0)
	var alvo := _pose_alvo(dt)
	var q := 1.0 - exp(-(alvo.vel as float) * dt)
	for k in ["tw", "tx", "h"]: # no golpe o tronco vai direto; na volta para a guarda, passa um pouco e assenta
		if golpe != "" or dt <= 0.0: var n := lerpf(_cur[k], alvo[k], q); _vs[k] = clampf((n - _cur[k]) / maxf(dt, 0.001), -9, 9) * 0.5; _cur[k] = n
		else:
			var partes := ceili(dt / 0.02); var h := dt / partes
			for i in partes: _vs[k] += ((alvo[k] - _cur[k]) * 190.0 - _vs[k] * 15.0) * h; _cur[k] += _vs[k] * h
	for k in ["p", "g"]: _cur[k] = lerpf(_cur[k], alvo[k], q)
	_cur.z = lerpf(_cur.z, alvo.get("z", 0.0), q)
	for k in ["R", "L"]: _cur[k] = _girar(_cur[k], alvo[k], q)
	for k in ["W", "V", "E"]: _cur[k] = _dir(_cur[k], alvo[k], q)
	_molas(dt); _chao = move_toward(_chao, 0.0 if no_ar else 1.0, dt * 10.0)
	if _peso_cima > 0.01 or vel < 0.5 or _sac.length_squared() > 0.0004: _ossos(dt)
	else: _armas_soltas()
	_pegadas(); _rosto(dt)


func _animar_base(dt: float) -> void:
	var nome := clipe; var andando := false
	var vz := ritmo if nome != "" else 1.0
	if nome == "":
		if no_ar: nome = "Jump_Loop"
		elif vel > 1.1: nome = "Sprint_Loop"; vz = 1.0 + (vel - 1.1) * 0.8; andando = true
		elif vel > 0.80 or (vel > 0.72 and _tocando == "Corrida_Loop"): nome = "Corrida_Loop"; vz = 0.75 + vel * 0.45; andando = true
		elif vel > 0.50: nome = "Trote_Loop"; vz = 0.62 + vel * 0.65; andando = true
		elif vel > 0.06: nome = "Walk_Loop"; vz = 1.0 + vel * 1.8; andando = true
		else: nome = "Idle_Loop"
		if absf(rumo) > 1.9 and vel > 0.06: vz = -vz
	if nome != _tocando:
		var fase := ap.current_animation_position / maxf(ap.current_animation_length, 0.01) if andando and _tocando in PASSOS and ap.current_animation != "" else -1.0
		_tocando = nome
		ap.play(nome, 0.06 if nome.begins_with("Hit") else 0.18)
		if fase >= 0.0: ap.seek(fase * ap.current_animation_length)  # o pé que estava no chão continua no chão
	elif reiniciar and nome.begins_with("Hit"): ap.seek(0.0)
	reiniciar = false
	# alguns clipes não têm trilha destes ossos: sem isto, o giro do golpe se acumularia a cada quadro
	for i in [0, 2, 11, 14]: sk.reset_bone_pose(i)
	ap.speed_scale = vz
	ap.advance(dt)
	var r := rumo
	if absf(r) > 1.9: r -= signf(r) * PI
	_rumo = lerp_angle(_rumo, r if vel > 0.06 and clipe == "" else 0.0, 1.0 - exp(-12.0 * dt))
	var s := _esm; var e := ESCALA * Vector3(1.0 - s * 0.45, 1.0 + s, 1.0 - s * 0.45)
	rig.basis = Basis(Vector3.RIGHT, _pen.y) * Basis(Vector3.BACK, -_pen.x) * Basis(Vector3.UP, _rumo) * Basis.from_scale(e)


## Interpola a mão em volta do peito, para o movimento sair em arco e não em linha reta.
static func _girar(a: Vector3, b: Vector3, q: float) -> Vector3:
	var la := a.length(); var lb := b.length()
	if la < 0.02 or lb < 0.02: return a.lerp(b, q)
	return _dir(a / la, b / lb, q) * lerpf(la, lb, q)


static func _dir(a: Vector3, b: Vector3, q: float) -> Vector3:
	var d := a.dot(b)
	if d > 0.9995: return b if q > 0.5 else a.lerp(b, q).normalized()
	if d < -0.98: a = (a + Vector3(0.05, 0.3, 0.12)).normalized()
	return a.slerp(b, clampf(q, 0.0, 1.0)).normalized()


func _completa(p: Dictionary, base: Dictionary) -> Dictionary:
	var d := p.duplicate()
	if not d.has("L"):
		d.L = base.get("L", Vector3(0.24, -0.08, 0.20)); d.g = 1.0 if pegada != 0.0 else 0.0
	else: d.g = 0.0
	if not d.has("V"): d.V = base.get("V", Vector3(-0.5, 0.8, 0.3).normalized())
	if not d.has("E"): d.E = _orto(Vector3(0, -1, 0.35), d.W)
	return d


static func _orto(v: Vector3, w: Vector3) -> Vector3:
	var o := v - w * v.dot(w)
	return o.normalized() if o.length_squared() > 1e-4 else w.cross(Vector3.RIGHT).normalized()


func _pose_alvo(dt: float) -> Dictionary:
	var guarda: Dictionary = (Poses.GUARDA2 if varia else Poses.GUARDA)[fam]
	if golpe != "":
		golpe_t += dt
		if golpe_t < golpe_d and Poses.GOLPES.has(golpe):
			var k: Array = Poses.GOLPES[golpe]
			var h := golpe_h; var a: Dictionary; var b: Dictionary; var u: float
			if golpe_t < h * 0.62: a = k[0]; b = k[0]; u = 1.0
			elif golpe_t < h * 1.1: a = k[0]; b = k[1]; u = pow((golpe_t - h * 0.62) / (h * 0.48), 1.4)
			else: a = k[1]; b = k[2]; u = 1.0 - pow(1.0 - minf(1.0, (golpe_t - h * 1.1) / (golpe_d * 0.22)), 2.0)
			var A := _completa(a, guarda); var B := _completa(b, guarda)
			var r := {"vel": 34.0 if golpe_t < h * 0.62 else 80.0}
			for q in ["tw", "tx", "h", "p", "g"]: r[q] = lerpf(A[q], B[q], u)
			r.z = -0.07 if golpe_t < h * 0.62 else (lerpf(-0.07, 0.13, u) if golpe_t < h * 1.1 else lerpf(0.13, 0.06, u))  # o quadril empurra o golpe
			for q in ["R", "L"]: r[q] = _girar(A[q], B[q], u)
			for q in ["W", "V"]: r[q] = _dir(A[q], B[q], u)
			var giro: Vector3 = (k[2].W as Vector3) - (k[0].W as Vector3) if golpe != "thr" else Vector3(0, -1, 0.2)
			if golpe in ["jabR", "jabL", "hook"]: giro = Vector3(0, 0.1, 1)
			if b == k[2]: giro = giro.lerp((k[2].W as Vector3) - (k[1].W as Vector3), u * 0.8) if golpe != "thr" else giro
			r.E = _orto(giro, r.W)
			return r
		if golpe_t >= golpe_d: golpe = ""
	if fixa != "":
		var f := _completa(Poses.FIXAS[fixa], guarda)
		f.vel = 26.0
		if tremer > 0.0: f.R += Vector3(sin(_t * 61.0), cos(_t * 53.0), 0) * 0.012 * tremer
		return f
	if not _gesto.is_empty():
		_gesto_t += dt
		if vel > 0.06 or no_ar or clipe != "" or _gesto_t >= _gesto[-1][0]: _gesto = []
		else:
			var i := 0
			while _gesto[i + 1][0] <= _gesto_t: i += 1
			var A := _completa(_gesto[i][1] if _gesto[i][1] else guarda, guarda); var B := _completa(_gesto[i + 1][1] if _gesto[i + 1][1] else guarda, guarda); var dur: float = _gesto[i + 1][0] - _gesto[i][0]; var u: float = (_gesto_t - _gesto[i][0]) / dur; var r := {"vel": 40.0 if dur < 0.2 else 18.0}
			if dur > 0.2: u = u * u * (3.0 - 2.0 * u)
			for q in ["tw", "tx", "h", "p", "g"]: r[q] = lerpf(A[q], B[q], u)
			for q in ["R", "L"]: r[q] = _girar(A[q], B[q], u)
			for q in ["W", "V", "E"]: r[q] = _dir(A[q], B[q], u)
			return r
	var c = null
	if vel > 0.55 and absf(rumo) < 1.2: c = Poses.CORRENDO.get(fam, Poses.CORRENDO[""])
	var g: Dictionary
	if c != null:
		g = _completa(c, guarda)
		if fam != "dupla": g.g = 0.0; g.solta = 1.0
		g.R += Vector3(0, sin(_t * 12.0) * 0.02, 0); g.tx += cansado * 0.12
	else:
		g = _completa(guarda, guarda)
		var s := sin(_t * (2.1 + cansado * 3.4)); var f := 1.0 + cansado * 2.6
		g.R += Vector3(0, s * 0.010 * f - cansado * 0.05, 0); g.L += Vector3(0, s * 0.008 * f - cansado * 0.04, 0); g.h += s * 0.006 * f - 0.004 - cansado * 0.03; g.tx += s * 0.015 * f + cansado * 0.20
		var o := sin(_t * 1.3); var u := cos(_t * 1.7)
		match fam: # cada família espera do seu jeito
			"punhos": var q := absf(sin(_t * 4.4)); g.h += q * 0.022 - 0.012; g.R += Vector3(o * 0.015, q * 0.02, u * 0.02); g.L += Vector3(-o * 0.015, (1.0 - q) * 0.02, -u * 0.025)
			"curta": g.R += Vector3(o * 0.03, u * 0.02, 0); g.W = (g.W + Vector3(o * 0.16, u * 0.12, 0)).normalized(); g.h += o * 0.008
			"espada", "pesada": g.W = (g.W + Vector3(o * 0.05, s * 0.04, 0)).normalized(); g.R += Vector3(o * 0.006, 0, u * 0.008)
			"haste": g.W = (g.W + Vector3(u * 0.05, o * 0.07, 0)).normalized(); g.R += Vector3(0, 0, o * 0.02)
			"dupla": g.R += Vector3(0, o * 0.022, 0); g.L += Vector3(0, -o * 0.022, 0); g.W = (g.W + Vector3(0, o * 0.10, 0)).normalized(); g.V = (g.V + Vector3(0, -o * 0.10, 0)).normalized()
			"corrente": g.W = (g.W + Vector3(sin(_t * 3.6) * 0.28, 0, cos(_t * 3.6) * 0.28)).normalized(); g.R += Vector3(sin(_t * 3.6) * 0.015, 0, cos(_t * 3.6) * 0.015)
			"exotica": g.W = (g.W + Vector3(o * 0.12, u * 0.08, 0)).normalized(); g.R += Vector3(0, u * 0.02, 0)
	g.vel = 13.0
	return g


static func _quadro(d: Vector3, polo: Vector3) -> Basis:
	d = d.normalized()
	var y := polo - d * polo.dot(d)
	y = y.normalized() if y.length_squared() > 1e-6 else d.cross(Vector3.RIGHT).normalized()
	return Basis(d, y, d.cross(y))


func _rot(i: int, b: Basis) -> void: sk.set_bone_pose_rotation(i, b.orthonormalized().get_rotation_quaternion())


func _ossos(dt: float) -> void:
	var w := _peso_cima
	var desvio := Basis(Vector3.UP, -_rumo)  # do lutador para o esqueleto
	var pel := sk.get_bone_pose(0) * sk.get_bone_pose(1)
	var parado := w * (1.0 - smoothstep(0.05, 0.4, vel)) * _chao; var ant := pel  # ant: só a animação gravada
	if parado > 0.0:
		pel.origin.y += _cur.h * parado
		pel.origin.z += (lerpf(0.0, 0.07, _cur.p) + _cur.z) * parado
		pel.basis = Basis(Vector3.UP, _cur.tw * 0.35 * parado) * pel.basis  # o quadril acompanha o tronco
		var raiz := sk.get_bone_pose(0); sk.set_bone_pose_position(1, raiz.affine_inverse() * pel.origin); _rot(1, raiz.basis.inverse() * pel.basis)
	# coluna: o giro do golpe se divide pelas três vértebras
	var tw: float = _cur.tw * w - _rumo * w; var tx: float = _cur.tx * w
	var g := pel
	var k := 0.0
	for i in [2, 3, 4]:
		k += 1.0 / 3.0
		var pose := sk.get_bone_pose(i)
		ant = ant * pose
		var novo := Basis(desvio * Vector3.RIGHT, (tx + _sac.x) * k) * Basis(desvio * Vector3.BACK, _sac.z * k) * Basis(Vector3.UP, (tw + _sac.y) * k) * ant.basis
		_rot(i, g.basis.inverse() * novo)
		g = Transform3D(novo, g * pose.origin)
	var peito := g
	# a cabeça continua olhando para a frente do lutador
	var pesc := peito * sk.get_bone_pose(5)
	var cab := pesc * sk.get_bone_pose(6)
	var olhar := Basis(Vector3.UP, -_rumo + _cur.tw * 0.12 + _cabeca.x) * Basis(Vector3.RIGHT, tx * 0.18 + _cabeca.y + _sac.x * 0.7) * Basis(Vector3.BACK, _sac.z * 0.6) * (_r[6] as Transform3D).basis
	_rot(6, pesc.basis.inverse() * _mistura(cab.basis, olhar, w * 0.85))
	var P: Vector3 = desvio * Poses.PEITO + Vector3(pel.origin.x, pel.origin.y - 0.9167, 0) * 0.8
	var solta: float = 1.0 if (vel > 0.55 and golpe == "" and fixa == "" and fam != "dupla") else 0.0
	var pr := w * (0.0 if fam == "punhos" and solta > 0.0 else 1.0)
	var W: Vector3 = desvio * _cur.W; var E := _orto(desvio * _cur.E, W)
	var mao := _membro(peito, 11, 12, 13, 14, P + desvio * _cur.R, desvio * Vector3(-0.55, -0.8, -0.3), pr, Basis(E.cross(W), E, W))
	var gd := mao.origin + mao.basis * _local(14)
	var bd := mao.basis * (_g[14] as Basis).inverse()
	arma_d.transform = Transform3D(bd * 1.12, gd)
	var V: Vector3 = desvio * _cur.V; var EV := _orto(desvio * Vector3(0, -0.3, 1), V)
	var lp: Vector3 = P + desvio * _cur.L
	if _cur.g > 0.01:  # mão esquerda no cabo
		lp = lp.lerp(gd + W * pegada - Basis(E.cross(W), E, W) * Vector3(0, 0.06, 0), _cur.g); V = _dir(V, W, _cur.g); EV = _orto(EV.lerp(E, _cur.g), V)
	var me := _membro(peito, 7, 8, 9, 10, lp, desvio * Vector3(0.55, -0.8, -0.3), w * (1.0 - solta), Basis(EV.cross(V), EV, V))
	arma_e.transform = Transform3D(me.basis * (_g[10] as Basis).inverse() * 1.12, me.origin + me.basis * _local(10))
	if parado > 0.01:  # base firme: um pé na frente, o outro atrás
		var p: float = _cur.p
		var fe := Vector3(0.13, 0.104, lerpf(0.22, -0.34, p)); var fd := Vector3(-0.15, 0.104, lerpf(-0.24, 0.36, p))
		var A := _pisar(0, fe, lerpf(0.15, 0.75, p), dt); var B := _pisar(1, fd, lerpf(-0.8, -0.1, p), dt)
		_membro(pel, -1, 15, 16, 17, A[0], Vector3(0.18, 0, 1), parado, A[1])
		_membro(pel, -1, 20, 21, 22, B[0], Vector3(-0.25, 0, 1), parado, B[1])


## O pé fica onde pisou. Quando o corpo se afasta demais, ele levanta e dá um passo até o lugar novo.
func _pisar(i: int, onde: Vector3, ang: float, dt: float) -> Array:
	var q: Dictionary = _pe[i]; var G := sk.global_transform; var esc := G.basis.x.length(); var gy := atan2(G.basis.z.x, G.basis.z.z); var alvo := G * onde; var ay := gy + ang
	if q.p == Vector3.INF or fixa == "giro" or (q.p as Vector3).distance_to(alvo) > 1.5 * esc: q.p = alvo; q.y = ay; q.k = 1.0; q.l = 0.0
	elif q.k >= 1.0:
		var d: float = Vector2(q.p.x - alvo.x, q.p.z - alvo.z).length() / esc; var outro: Dictionary = _pe[1 - i]
		q.q = q.q + dt if d > 0.025 and outro.k >= 1.0 else 0.0
		if (d > 0.09 or q.q > 0.22 + 0.12 * i or absf(angle_difference(q.y, ay)) > 0.45) and (outro.k > 0.55 or d > 0.45): q.k = 0.0; q.q = 0.0; q.de = q.p; q.dy = q.y; q.l = d
	if q.k < 1.0:
		q.k = minf(1.0, q.k + dt / clampf(0.20 - q.l * 0.16, 0.08, 0.20)); var u: float = q.k * q.k * (3.0 - 2.0 * q.k); q.p = (q.de as Vector3).lerp(alvo, u); q.y = lerp_angle(q.dy, ay, u)
		if q.k >= 1.0 and q.l > 0.14 and detalhe: pisadas.append([q.p, q.y, clampf(q.l * 1.4, 0.3, 1.0)])
	var alto := sin(q.k * PI) * clampf(0.03 + float(q.l) * 0.22, 0.03, 0.13) if q.k < 1.0 else 0.0
	var l := G.affine_inverse() * (q.p as Vector3); l.y = onde.y + alto; return [l, Basis(Vector3.UP, float(q.y) - gy) * Basis(Vector3.RIGHT, alto * 3.2)]


const PASSOS := ["Walk_Loop", "Trote_Loop", "Corrida_Loop", "Sprint_Loop"]
## Na corrida, a pegada sai no instante em que a animação encosta o pé no chão.
func _pegadas() -> void:
	if vel < 0.06 or no_ar or not detalhe or clipe != "": return
	for i in 2:
		var q: Dictionary = _pe[i]; var b := sk.get_bone_global_pose(17 + i * 5); var y := b.origin.y
		if y > 0.19: q.alto = true
		elif y < 0.15 and q.alto: q.alto = false; var w := sk.global_transform * b.origin; pisadas.append([w, sk.global_rotation.y, clampf(vel, 0.3, 1.0)])
		if vel > 0.4: q.p = sk.global_transform * Vector3(b.origin.x, 0.104, b.origin.z); q.y = sk.global_rotation.y; q.k = 1.0


## Molas do tranco, do achatado, da inclinação, da cabeça e do que balança no corpo.
func _molas(dt: float) -> void:
	if dt <= 0.0: return
	var n := ceili(dt / 0.02); var h := dt / n
	for i in n:
		_sac_v += (-_sac * 260.0 - _sac_v * 12.0) * h; _sac += _sac_v * h; _esm_v += (-_esm * 330.0 - _esm_v * 17.0) * h; _esm += _esm_v * h
	_sac = _sac.clampf(-0.9, 0.9); _esm = clampf(_esm, -0.22, 0.20); _pen = _pen.lerp(pende, 1.0 - exp(-11.0 * dt))
	var G := global_transform; var yaw := atan2(G.basis.z.x, G.basis.z.z)
	if _orig == Vector3.INF or not is_inside_tree(): _orig = G.origin; _yaw = yaw
	var v := (G.origin - _orig) / dt; var gv := angle_difference(_yaw, yaw) / dt; _orig = G.origin; _yaw = yaw
	if v.length() > 90.0: v = Vector3.ZERO  # foi teletransporte
	var l := G.basis.orthonormalized().inverse() * v / ESCALA; var alvo := Vector3(-l.x * 0.024 - clampf(gv, -14, 14) * 0.012, -l.y * 0.020 + absf(l.z) * 0.006, -l.z * 0.024) + Vector3(_sac_v.z, 0, -_sac_v.x) * 0.02; alvo = Basis(Vector3.UP, -_rumo) * alvo.limit_length(0.20)
	for i in n: _bal_v += ((alvo - _bal) * 120.0 - _bal_v * 9.0) * h; _bal += _bal_v * h
	_bal = _bal.limit_length(0.26)
	for m in [mat, _con]: m.set_shader_parameter("balanco", _bal); m.set_shader_parameter("vento", vento)
	var olhar := Vector2.ZERO
	if alvo_olhar != null:
		var d := G.basis.orthonormalized().inverse() * ((alvo_olhar as Vector3) - (G.origin + G.basis.y * 5.0)); var a := atan2(d.x, d.z)
		if absf(a) < 2.0: olhar = Vector2(clampf(a, -1.0, 1.0) * 0.8, clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -0.45, 0.45))
	else: olhar = Vector2(sin(_t * 0.43) * smoothstep(0.2, 0.7, sin(_t * 0.31)) * 0.55, sin(_t * 0.6) * 0.05)  # sem alvo, olha em volta
	_cabeca = _cabeca.lerp(olhar, 1.0 - exp(-9.0 * dt))


func _rosto(dt: float) -> void:
	_pisca -= dt; var o := olhos
	if _pisca < 0.13: o = minf(o, absf(_pisca - 0.05) / 0.09)
	if _pisca < -0.03: _pisca = randf_range(1.6, 5.0) if randf() > 0.15 else 0.22
	_olhos = move_toward(_olhos, clampf(o, 0, 1), dt * 14.0); _boca = move_toward(_boca, boca, dt * 9.0)
	if absf(_olhos - _mat_v[0]) > 0.02: _mat_v[0] = _olhos; mat.set_shader_parameter("olhos", _olhos); _con.set_shader_parameter("olhos", _olhos)
	if absf(_boca - _mat_v[1]) > 0.02: _mat_v[1] = _boca; mat.set_shader_parameter("boca", _boca)


## Ponto entre os olhos, no mundo.
func olhar_de() -> Vector3: return sk.global_transform * (sk.get_bone_global_pose(6) * sk.get_bone_global_rest(6).affine_inverse() * Vector3(0, 1.690, 0.13))


## Base e ponta da lâmina no mundo, para o rastro.
func lamina(esq := false) -> Array:
	var n := arma_e if esq else arma_d; var x := n.global_transform; if n.mesh == null: return [x * Vector3(0, 0, -0.03), x * Vector3(0, 0, 0.10)]
	var z := n.mesh.get_aabb().end.z; return [x * Vector3(0, 0, z * 0.35), x * Vector3(0, 0, maxf(z, 0.1))]


func _local(i: int) -> Vector3: return (_r[i] as Transform3D).basis.inverse() * Vector3(0.061 if i == 10 else -0.061, -0.012, 0.004)


func _armas_soltas() -> void:
	for par in [[14, arma_d], [10, arma_e]]:
		var m := sk.get_bone_global_pose(par[0])
		(par[1] as MeshInstance3D).transform = Transform3D(m.basis * (_g[par[0]] as Basis).inverse() * 1.12, m.origin + m.basis * _local(par[0]))


static func _mistura(a: Basis, b: Basis, q: float) -> Basis:
	return Basis(a.orthonormalized().get_rotation_quaternion().slerp(b.orthonormalized().get_rotation_quaternion(), clampf(q, 0, 1)))


## Resolve um membro de dois ossos até o alvo e devolve a posição final da mão ou do pé.
func _membro(pai: Transform3D, cla: int, a: int, b: int, c: int, alvo: Vector3, polo: Vector3, peso: float, fim: Basis) -> Transform3D:
	if cla >= 0: pai = pai * sk.get_bone_pose(cla)
	var ga := pai * sk.get_bone_pose(a); var gb := ga * sk.get_bone_pose(b); var gc := gb * sk.get_bone_pose(c)
	if peso < 0.01: return gc
	var la := (gb.origin - ga.origin).length(); var lb := (gc.origin - gb.origin).length()
	if peso < 0.99:
		var meio := gb.origin - (ga.origin + gc.origin) * 0.5
		alvo = gc.origin.lerp(alvo, peso); polo = (meio.normalized() * (1.0 - peso) + polo.normalized() * peso)
	var d := alvo - ga.origin
	var l := clampf(d.length(), absf(la - lb) + 0.02, (la + lb) * 0.995)
	d = d.normalized()
	var x := (la * la - lb * lb + l * l) / (2.0 * l)
	var y := sqrt(maxf(0.0, la * la - x * x))
	var pn := _orto(polo, d)
	var cot := ga.origin + d * x + pn * y
	var pta := ga.origin + d * l
	var ba := _quadro(cot - ga.origin, pn) * (_g[a] as Basis)
	var bb := _quadro(pta - cot, pn) * (_g[b] as Basis)
	var bc: Basis = fim * (_g[c] if _g.has(c) else (_r[c] as Transform3D).basis)
	if peso < 0.99: bc = _mistura(gc.basis, bc, peso)
	_rot(a, pai.basis.inverse() * ba); _rot(b, ba.inverse() * bb); _rot(c, bb.inverse() * bc)
	return Transform3D(bc, pta)
