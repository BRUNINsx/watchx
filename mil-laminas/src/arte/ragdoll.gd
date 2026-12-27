class_name Ragdoll
extends RefCounted
## Corpo mole de quem foi derrotado: treze pontos ligados por distâncias fixas, com chão, atrito e juntas que só dobram para o lado certo.
## Também solta a arma da mão. Para de calcular quando tudo assenta.

const OSSO := [15, 20, 8, 12, 6, 9, 10, 13, 14, 16, 17, 21, 22]  # ponto -> osso
enum {QE, QD, OE, OD, CAB, CE, ME, CD, MD, JE, PE, JD, PD}
const RAIO := [0.13, 0.13, 0.12, 0.12, 0.15, 0.06, 0.05, 0.06, 0.05, 0.075, 0.06, 0.075, 0.06]
const LIGA := [[QE, QD], [OE, OD], [QE, OE], [QD, OD], [QE, OD], [QD, OE], [CAB, OE], [CAB, OD], [OE, CE], [CE, ME], [OD, CD], [CD, MD], [QE, JE], [JE, PE], [QD, JD], [JD, PD]]
## [a, b, fração mínima, fração máxima] da distância no corpo esticado
const FAIXA := [[CAB, QE, 0.80, 1.06], [CAB, QD, 0.80, 1.06], [QE, PE, 0.42, 1.0], [QD, PD, 0.42, 1.0], [OE, ME, 0.35, 1.0], [OD, MD, 0.35, 1.0], [JE, JD, 0.7, 4.6], [PE, PD, 0.9, 6.0]]

var corpo: Corpo
var p := PackedVector3Array()
var v := PackedVector3Array()
var dormindo := false
var bateu := 0.0      ## força da última batida no chão, para som e poeira
var limite := Callable()
var ancora = null      ## ponto que segura o tronco no ar (cenas de finalização)
var giro := Vector3.ZERO
var _e := 3.0         ## metros do esqueleto -> mundo
var _d := PackedFloat32Array()
var _f: Array = []
var _calmo := 0.0
var _solo := 0.0       ## tempo deitado: as juntas vão relaxando para o corpo não tremer
var _varas: Array = []  ## armas soltas: {n, a, b, va, vb, z0, z1, l, e}


func _init(c: Corpo, vel: Vector3, gira: Vector3, larga := true) -> void:
	corpo = c
	var g := c.sk.global_transform; _e = g.basis.x.length(); var meio := Vector3.ZERO
	for i in OSSO.size(): p.append(g * c.sk.get_bone_global_pose(OSSO[i]).origin)
	p[CAB] += g.basis.y * 0.12
	var fundo := 0.0; for i in p.size(): fundo = maxf(fundo, RAIO[i] * _e - p[i].y)
	for i in p.size(): p[i].y += fundo  # quem nasce enterrado sobe inteiro, sem ser cuspido pelo chão
	for q in p: meio += q / p.size()
	for q in p: v.append(vel + gira.cross(q - meio) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 2.5)
	var r := []
	for i in OSSO.size(): r.append((c._r[OSSO[i]] as Transform3D).origin + (Vector3(0, 0.12, 0) if i == CAB else Vector3.ZERO))
	for l in LIGA: _d.append((r[l[0]] as Vector3).distance_to(r[l[1]]) * _e)
	for q in FAIXA:
		var m: float = (r[q[0]] as Vector3).distance_to(r[q[1]]) * _e
		if q[0] == OE or q[0] == OD: m = 0.547 * _e
		_f.append([m * q[2], m * q[3]])
	if larga and c.fam != "punhos":
		for n in [c.arma_d, c.arma_e]:
			if n.mesh == null: continue
			var cx: AABB = n.mesh.get_aabb(); var x: Transform3D = n.global_transform; var z0 := cx.position.z; var z1 := maxf(cx.end.z, z0 + 0.25)
			var a := x * Vector3(0, 0, z0); var b := x * Vector3(0, 0, z1); var solta := vel * 0.8 + Vector3(randf_range(-7, 7), randf_range(9, 16), randf_range(-7, 7)); var tor := Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
			_varas.append({"n": n, "a": a, "b": b, "va": solta + tor, "vb": solta - tor, "z0": z0, "z1": z1, "l": a.distance_to(b), "e": x.basis.y.normalized(), "s": x.basis.x.length()})


func centro() -> Vector3: return (p[QE] + p[QD]) * 0.5
func mover(d: Vector3) -> void:
	for i in p.size(): p[i] += d
	for q in _varas: q.a += d; q.b += d
func empurrar(de: Vector3, raio: float, forca: Vector3) -> void:
	for i in p.size():
		if Vector2(p[i].x - de.x, p[i].z - de.z).length() < raio and p[i].y < de.y + 5: v[i] += forca; dormindo = false; _calmo = 0.0; _solo = minf(_solo, 0.4)


func passo(dt: float) -> void:
	bateu = 0.0; if ancora != null: dormindo = false
	if not dormindo and dt > 0.0:
		var n := ceili(dt / 0.0168)
		for i in n: _sub(dt / n)
	_ossos()


func _sub(dt: float) -> void:
	var ant := p.duplicate(); var n := p.size(); var ar := exp(-0.35 * dt)
	for i in n: v[i].y -= 62.0 * dt; v[i] *= ar; p[i] += v[i] * dt
	if ancora != null:
		var m := (p[QE] + p[QD] + p[OE] + p[OD]) * 0.25; var r := Basis(giro.normalized(), giro.length() * dt) if giro != Vector3.ZERO else Basis.IDENTITY
		for i in 5: p[i] = m + r * (p[i] - m) + ((ancora as Vector3) - m) * 0.7
	var F := _frente()
	for it in 6:
		for k in LIGA.size():
			var a: int = LIGA[k][0]; var b: int = LIGA[k][1]; var d := p[b] - p[a]; var l := d.length()
			if l > 0.0001: d *= (l - _d[k]) / l * 0.5; p[a] += d; p[b] -= d
		for k in FAIXA.size() if _solo < 1.4 else 0:
			var a: int = FAIXA[k][0]; var b: int = FAIXA[k][1]; var d := p[b] - p[a]; var l := d.length(); var c := clampf(l, _f[k][0], _f[k][1])
			if l > 0.0001 and c != l: d *= (l - c) / l * 0.5; p[a] += d; p[b] -= d
		if it % 2 == 0 and _solo < 1.4:
			_dobra(QE, JE, PE, F); _dobra(QD, JD, PD, F); _dobra(OE, CE, ME, -F); _dobra(OD, CD, MD, -F)
			for j in [[QE, JE], [QD, JD]]:  # a coxa não passa muito para trás
				var s := (p[j[1]] - p[j[0]]).dot(F) + 0.12 * _e
				if s < 0.0: p[j[1]] -= F * s * 0.5; p[j[0]] += F * s * 0.5
			var qm := centro(); var eixo := (p[OE] + p[OD]) * 0.5 - qm; var c2 := maxf(eixo.length_squared(), 0.01)
			for i in [CE, ME, CD, MD, JE, JD, PE, PD]:  # membros não atravessam o tronco
				var u := (p[i] - qm).dot(eixo) / c2
				if u < 0.12 or u > 1.0: continue
				var o := p[i] - qm - eixo * u; var l := o.length(); var r := 0.15 * _e
				if l < r and l > 0.001: p[i] += o * ((r - l) / l)
		for i in n: p[i].y = maxf(p[i].y, RAIO[i] * _e)
	var maior := 0.0; var qm2 := centro(); var longe := Vector2(qm2.x, qm2.z).length() > 48.0
	var parede := []
	if longe and limite.is_valid(): # quem bate na mureta para nela, e o resto do corpo se ajeita em volta
		for i in n: if not limite.call(p[i].x, p[i].z): var k := 1.0 if limite.call(ant[i].x, ant[i].z) else 0.985; p[i].x = ant[i].x * k; p[i].z = ant[i].z * k; parede.append(i)
		for it in 4 if not parede.is_empty() else 0:
			for k in LIGA.size():
				var x: int = LIGA[k][0]; var y: int = LIGA[k][1]; var d := p[y] - p[x]; var l := d.length()
				if l > 0.0001: d *= (l - _d[k]) / l; var px := parede.has(x); var py := parede.has(y); p[x] += d * (0.0 if px else (1.0 if py else 0.5)); p[y] -= d * (0.0 if py else (1.0 if px else 0.5))
			for i in n: p[i].y = maxf(p[i].y, RAIO[i] * _e)
	for i in n:
		var q := (p[i] - ant[i]) / dt
		if p[i].y <= RAIO[i] * _e + 0.01:
			var caiu := -v[i].y
			if caiu > 11.0 and i <= CAB: bateu = maxf(bateu, caiu); q.y = maxf(q.y, caiu * 0.24)
			var at := exp(-(9.0 if i <= CAB else 6.0) * dt); q.x *= at; q.z *= at
		if parede.has(i): q.x *= -0.3; q.z *= -0.3
		v[i] = q.limit_length(130.0); maior = maxf(maior, v[i].length())
	for q in _varas: maior = maxf(maior, _vara(q, dt))
	_solo = _solo + dt if ancora == null and maxf(qm2.y, maxf(p[OE].y, p[OD].y)) < 0.4 * _e else 0.0
	if _solo > 0.5: var freio := exp(-_solo * 5.0 * dt); for i in n: v[i].x *= freio; v[i].z *= freio
	_calmo = _calmo + dt if maior < 1.6 else 0.0
	dormindo = _calmo > 0.45 or _solo > 2.6


func _frente() -> Vector3:
	var x := p[QE] - p[QD] + p[OE] - p[OD]; var y := p[OE] + p[OD] - p[QE] - p[QD]
	var f := x.cross(y); return f.normalized() if f.length_squared() > 1e-6 else Vector3.BACK


## Joelhos e cotovelos só dobram para um lado.
func _dobra(a: int, m: int, b: int, para: Vector3) -> void:
	var s := (p[m] - (p[a] + p[b]) * 0.5).dot(para)
	if s < 0.0: p[m] -= para * s * 0.5; p[a] += para * s * 0.25; p[b] += para * s * 0.25


func _vara(q: Dictionary, dt: float) -> float:
	var a0: Vector3 = q.a; var b0: Vector3 = q.b
	q.va.y -= 62.0 * dt; q.vb.y -= 62.0 * dt; q.a += q.va * dt; q.b += q.vb * dt
	for i in 3:
		var d: Vector3 = q.b - q.a; var l := maxf(d.length(), 0.001); d *= (l - q.l) / l * 0.5; q.a += d; q.b -= d
		q.a.y = maxf(q.a.y, 0.16); q.b.y = maxf(q.b.y, 0.16)
	var m := 0.0
	for k in ["a", "b"]:
		var ant: Vector3 = a0 if k == "a" else b0; var vel: Vector3 = (q[k] - ant) / dt; var velho: Vector3 = q["v" + k]
		if q[k].y < 0.18:
			if velho.y < -9.0: vel.y = -velho.y * 0.3
			var at := exp(-7.0 * dt); vel.x *= at; vel.z *= at
		if Vector2(q[k].x, q[k].z).length() > 48.0 and limite.is_valid() and not limite.call(q[k].x, q[k].z): q[k].x = ant.x; q[k].z = ant.z; vel.x *= -0.3; vel.z *= -0.3
		q["v" + k] = vel; m = maxf(m, vel.length())
	return m


# ---------- dos pontos para os ossos ----------
func _base(x: Vector3, y: Vector3) -> Basis:
	y = y.normalized(); x = Corpo._orto(x, y); return Basis(x, y, x.cross(y))


func _ossos() -> void:
	var sk := corpo.sk; var R := corpo._r; var inv := sk.global_transform.affine_inverse(); var q := PackedVector3Array()
	for i in p: q.append(inv * i)
	sk.reset_bone_poses()
	var mq := (q[QE] + q[QD]) * 0.5; var mo := (q[OE] + q[OD]) * 0.5; var cima := mo - mq
	var bp := _base(q[QE] - q[QD], cima); var bc := _base(q[OE] - q[OD], cima)
	var pel: Transform3D = Transform3D(bp * (R[1] as Transform3D).basis, mq + bp * ((R[1] as Transform3D).origin - (R[15].origin + R[20].origin) * 0.5))
	var raiz := sk.get_bone_pose(0); sk.set_bone_pose_position(1, raiz.affine_inverse() * pel.origin); corpo._rot(1, raiz.basis.inverse() * pel.basis)
	var g := pel
	for i in [2, 3, 4]:
		var b := Corpo._mistura(bp, bc, (i - 1) / 3.0) * (R[i] as Transform3D).basis; corpo._rot(i, g.basis.inverse() * b); g = Transform3D(b, g * sk.get_bone_pose(i).origin)
	var bh := _base(bc.x, q[CAB] - mo + cima.normalized() * 0.05); var bn := Corpo._mistura(bc, bh, 0.5) * (R[5] as Transform3D).basis; corpo._rot(5, g.basis.inverse() * bn); corpo._rot(6, bn.inverse() * bh * (R[6] as Transform3D).basis)
	for m in [[7, 8, 9, OE, CE, ME, -1.0], [11, 12, 13, OD, CD, MD, -1.0], [-1, 15, 16, QE, JE, PE, 1.0], [-1, 20, 21, QD, JD, PD, 1.0]]:
		var pai := pel if m[0] < 0 else g * sk.get_bone_pose(m[0]); var polo: Vector3 = q[m[4]] - (q[m[3]] + q[m[5]]) * 0.5 + (bp if m[0] < 0 else bc).z * 0.05 * m[6]
		var ba := Corpo._quadro(q[m[4]] - q[m[3]], polo) * (corpo._g[m[1]] as Basis); var bb := Corpo._quadro(q[m[5]] - q[m[4]], polo) * (corpo._g[m[2]] as Basis)
		corpo._rot(m[1], pai.basis.inverse() * ba); corpo._rot(m[2], ba.inverse() * bb)
	if _varas.is_empty(): corpo._armas_soltas(); return
	for w in _varas:
		var W: Vector3 = (w.b - w.a).normalized(); var E := Corpo._orto(w.e, W); w.e = E
		var b := Basis(E.cross(W), E, W).scaled_local(Vector3.ONE * w.s); (w.n as MeshInstance3D).global_transform = Transform3D(b, w.a - W * w.z0 * w.s)
