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

var _cur := {}
var _peso_cima := 1.0
var _passo := 0.0
var _rumo := 0.0
var _tocando := ""
var _r := {}            ## medidas da pose de repouso
var _t := randf() * 9.0
var _g := {}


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
	mat = material()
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
	_cur = Poses.GUARDA.punhos.duplicate(); _cur.L = Vector3(0.13, 0.08, 0.36); _cur.V = Vector3.UP; _cur.E = Vector3.DOWN; _cur.g = 0.0


func vestir(v: Dictionary) -> void:
	pele.mesh = Boneco.malha(v); pele.skin = Boneco.pele_do(sk)


func armar(a: Dictionary, variacao: bool) -> void:
	fam = a.fam; varia = variacao
	var m := Armas.malha(a, variacao)
	arma_d.mesh = m
	arma_e.mesh = m if fam == "dupla" or fam == "punhos" else null
	pegada = 0.0 if a.shape in Poses.UMA_MAO else float(Poses.PEGADA.get(fam, 0.0))


func desenhar_contorno(sim: bool) -> void: mat.next_pass = material_contorno() if sim else null


func atacar(nome: String, d: float, h: float) -> void: golpe = nome; golpe_t = 0.0; golpe_d = d; golpe_h = h


func atualizar(dt: float) -> void:
	_t += dt
	_animar_base(dt)
	var livre := clipe == ""
	_peso_cima = move_toward(_peso_cima, 1.0 if livre else 0.0, dt * 9.0)
	var alvo := _pose_alvo(dt)
	var q := 1.0 - exp(-(alvo.vel as float) * dt)
	for k in ["tw", "tx", "h", "p", "g"]: _cur[k] = lerpf(_cur[k], alvo[k], q)
	for k in ["R", "L"]: _cur[k] = _girar(_cur[k], alvo[k], q)
	for k in ["W", "V", "E"]: _cur[k] = _dir(_cur[k], alvo[k], q)
	if _peso_cima > 0.01 or vel < 0.5: _ossos()
	else: _armas_soltas()


func _animar_base(dt: float) -> void:
	var nome := clipe
	var vz := ritmo if nome != "" else 1.0
	if nome == "":
		if vel > 0.55: nome = "Corrida_Loop"; vz = 0.75 + vel * 0.45
		elif vel > 0.06: nome = "Walk_Loop"; vz = 1.0 + vel * 1.8
		else: nome = "Idle_Loop"
		if absf(rumo) > 1.9 and vel > 0.06: vz = -vz
	if nome != _tocando:
		_tocando = nome
		ap.play(nome, 0.06 if nome.begins_with("Hit") else 0.16)
	elif reiniciar and nome.begins_with("Hit"): ap.seek(0.0)
	reiniciar = false
	# alguns clipes não têm trilha destes ossos: sem isto, o giro do golpe se acumularia a cada quadro
	for i in [0, 2, 11, 14]: sk.reset_bone_pose(i)
	ap.speed_scale = vz
	ap.advance(dt)
	var r := rumo
	if absf(r) > 1.9: r -= signf(r) * PI
	_rumo = lerp_angle(_rumo, r if vel > 0.06 and clipe == "" else 0.0, 1.0 - exp(-12.0 * dt))
	rig.rotation.y = _rumo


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
	var c = null
	if vel > 0.55 and absf(rumo) < 1.2: c = Poses.CORRENDO.get(fam, Poses.CORRENDO[""])
	var g: Dictionary
	if c != null:
		g = _completa(c, guarda)
		if fam != "dupla": g.g = 0.0; g.solta = 1.0
		g.R += Vector3(0, sin(_t * 12.0) * 0.02, 0)
	else:
		g = _completa(guarda, guarda)
		var s := sin(_t * 2.1)
		g.R += Vector3(0, s * 0.010, 0); g.L += Vector3(0, s * 0.008, 0); g.h += s * 0.006 - 0.004; g.tx += s * 0.015
	g.vel = 13.0
	return g


static func _quadro(d: Vector3, polo: Vector3) -> Basis:
	d = d.normalized()
	var y := polo - d * polo.dot(d)
	y = y.normalized() if y.length_squared() > 1e-6 else d.cross(Vector3.RIGHT).normalized()
	return Basis(d, y, d.cross(y))


func _rot(i: int, b: Basis) -> void: sk.set_bone_pose_rotation(i, b.orthonormalized().get_rotation_quaternion())


func _ossos() -> void:
	var w := _peso_cima
	var desvio := Basis(Vector3.UP, -_rumo)  # do lutador para o esqueleto
	var pel := sk.get_bone_pose(0) * sk.get_bone_pose(1)
	var parado := w * (1.0 - smoothstep(0.05, 0.4, vel))
	if parado > 0.0:
		pel.origin.y += _cur.h * parado
		pel.origin.z += lerpf(0.0, 0.07, _cur.p) * parado
		sk.set_bone_pose_position(1, sk.get_bone_pose(0).affine_inverse() * pel.origin)
	# coluna: o giro do golpe se divide pelas três vértebras
	var tw: float = _cur.tw * w - _rumo * w; var tx: float = _cur.tx * w
	var ant := pel       # só a animação gravada
	var g := pel
	var k := 0.0
	for i in [2, 3, 4]:
		k += 1.0 / 3.0
		var pose := sk.get_bone_pose(i)
		ant = ant * pose
		var novo := Basis(desvio * Vector3.RIGHT, tx * k) * Basis(Vector3.UP, tw * k) * ant.basis
		_rot(i, g.basis.inverse() * novo)
		g = Transform3D(novo, g * pose.origin)
	var peito := g
	# a cabeça continua olhando para a frente do lutador
	var pesc := peito * sk.get_bone_pose(5)
	var cab := pesc * sk.get_bone_pose(6)
	var olhar := Basis(Vector3.UP, -_rumo + _cur.tw * 0.12) * Basis(Vector3.RIGHT, tx * 0.18) * (_r[6] as Transform3D).basis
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
		_membro(pel, -1, 15, 16, 17, fe, Vector3(0.18, 0, 1), parado, Basis(Vector3.UP, lerpf(0.15, 0.75, p)))
		_membro(pel, -1, 20, 21, 22, fd, Vector3(-0.25, 0, 1), parado, Basis(Vector3.UP, lerpf(-0.8, -0.1, p)))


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
