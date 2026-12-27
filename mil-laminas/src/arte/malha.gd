class_name Malha
extends RefCounted
## Escultor de malhas: junta formas arredondadas e coloridas em uma superfície só, já com pesos de osso.
## Um personagem inteiro vira uma única chamada de desenho, o que mantém o jogo leve no celular.

var pos := PackedVector3Array()
var nor := PackedVector3Array()
var cor := PackedColorArray()
var oss := PackedInt32Array()
var pes := PackedFloat32Array()
var ind := PackedInt32Array()
var osso := 0  ## osso que recebe as próximas formas
var com_ossos := false
var uvs := PackedVector2Array()  ## x: quanto o ponto balança (cabelo, panos); y: parte do rosto
var marca := Callable()        ## recebe a posição e devolve essa marca


## Fecha uma forma: calcula normais (suaves ou facetadas) e vira cada face para fora do centro dado.
func _forma(v: PackedVector3Array, f: PackedInt32Array, c: PackedColorArray, w: Array, suave: bool, centro = null) -> void:
	var n := PackedVector3Array()
	n.resize(v.size())
	var base := pos.size()
	for i in range(0, f.size(), 3):
		var a := v[f[i]]; var b := v[f[i + 1]]; var d := v[f[i + 2]]
		var q := (d - a).cross(b - a)  # horário = frente no Godot
		if q.length_squared() < 1e-14:
			continue
		if centro != null and q.dot((a + b + d) / 3.0 - centro) < 0.0:
			var t := f[i + 1]; f[i + 1] = f[i + 2]; f[i + 2] = t
			q = -q
		if suave:
			n[f[i]] += q; n[f[i + 1]] += q; n[f[i + 2]] += q
			ind.append(base + f[i]); ind.append(base + f[i + 1]); ind.append(base + f[i + 2])
		else:
			q = q.normalized()
			for j in 3:
				var k := f[i + j]
				ind.append(pos.size())
				pos.append(v[k]); nor.append(q); cor.append(c[k])
				_peso(w, k)
	if suave:
		for i in v.size():
			pos.append(v[i]); nor.append(n[i].normalized() if n[i].length_squared() > 1e-16 else Vector3.UP); cor.append(c[i])
			_peso(w, i)


func _peso(w: Array, i: int) -> void:
	if com_ossos: uvs.append(marca.call(pos[-1]) if marca.is_valid() else Vector2.ZERO)
	if w.is_empty():
		oss.append_array([osso, 0, 0, 0]); pes.append_array([1.0, 0.0, 0.0, 0.0])
	else:
		var p: Array = w[i]
		oss.append_array([p[0], p[1], 0, 0]); pes.append_array([1.0 - p[2], p[2], 0.0, 0.0])


## Tubo por pontos. raios: float ou Vector2 (lado, frente); cores: uma ou uma por anel; pesos: [osso a, osso b, quanto de b] por anel.
func tubo(pts: Array, raios: Array, cores, lados := 10, pesos: Array = [], quadrado := 0.0, tampas := true, cima := Vector3.BACK) -> Malha:
	var v := PackedVector3Array(); var f := PackedInt32Array(); var c := PackedColorArray(); var w: Array = []
	var m := pts.size()
	for i in m:
		var d: Vector3 = (pts[mini(i + 1, m - 1)] - pts[maxi(i - 1, 0)])
		d = d.normalized() if d.length_squared() > 1e-12 else Vector3.UP
		var u := cima.cross(d)
		u = u.normalized() if u.length_squared() > 1e-6 else Vector3.RIGHT
		var s := d.cross(u)
		var r: Vector2 = raios[i] if raios[i] is Vector2 else Vector2(raios[i], raios[i])
		var k: Color = cores[i] if cores is Array else cores
		for j in lados:
			var a := TAU * j / lados
			var x := cos(a); var y := sin(a)
			if quadrado > 0.0:  # aproxima a seção de um quadrado de cantos redondos
				var e := 1.0 / maxf(absf(x), absf(y))
				x *= lerpf(1.0, e, quadrado); y *= lerpf(1.0, e, quadrado)
			v.append(pts[i] + u * x * r.x + s * y * r.y); c.append(k)
			if not pesos.is_empty(): w.append(pesos[i])
	for i in m - 1:
		for j in lados:
			var a := i * lados + j; var b := i * lados + (j + 1) % lados
			f.append_array([a, b, a + lados, b, b + lados, a + lados])
	if tampas:
		for p in [0, m - 1]:
			var o := v.size(); v.append(pts[p]); c.append(cores[p] if cores is Array else cores)
			if not pesos.is_empty(): w.append(pesos[p])
			for j in lados:
				f.append_array([o, p * lados + j, p * lados + (j + 1) % lados])
	# a orientação de cada face é conferida contra o eixo do tubo no trecho dela
	for i in range(0, f.size(), 3):
		var g := (v[f[i]] + v[f[i + 1]] + v[f[i + 2]]) / 3.0
		var eixo: Vector3
		if i >= (m - 1) * lados * 6:
			var ini := i < (m - 1) * lados * 6 + lados * 3
			eixo = (pts[1] if ini else pts[m - 2]).lerp(pts[0] if ini else pts[m - 1], 0.5)
		else:
			var h := i / (lados * 6)
			eixo = (pts[h] + pts[h + 1]) * 0.5
		if (v[f[i + 2]] - v[f[i]]).cross(v[f[i + 1]] - v[f[i]]).dot(g - eixo) < 0.0:
			var t := f[i + 1]; f[i + 1] = f[i + 2]; f[i + 2] = t
	_forma(v, f, c, w, true)
	return self


## Caixa de quinas chanfradas: as faces ficam planas e só as quinas pegam luz.
func caixa(tam: Vector3, xf: Transform3D, c: Color, chanfro := 0.18, topo := 1.0) -> Malha:
	var h := tam * 0.5
	if chanfro < 0.07:  # peças grandes de cenário: caixa simples, com um terço dos triângulos
		var v := PackedVector3Array(); var c8 := PackedColorArray()
		for i in 8:
			v.append(xf * (h * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1))); c8.append(c)
		_forma(v, PackedInt32Array([0, 1, 3, 0, 3, 2, 4, 5, 7, 4, 7, 6, 0, 1, 5, 0, 5, 4, 2, 3, 7, 2, 7, 6, 0, 2, 6, 0, 6, 4, 1, 3, 7, 1, 7, 5]), c8, [], false, xf.origin)
		return self
	var k := minf(h.x, minf(h.y, h.z)) * 2.0 * chanfro
	var b := pos.size()
	var cen := xf.origin
	var idx := {}
	for e in 3:
		for s0 in [-1, 1]: for s1 in [-1, 1]: for s2 in [-1, 1]:
			var s := Vector3(s0, s1, s2)
			var p := (h - Vector3(k, k, k)) * s
			p[e] = h[e] * s[e]
			if s1 > 0: p.x *= topo; p.z *= topo
			var n := Vector3.ZERO; n[e] = s[e]
			idx[[e, s0, s1, s2]] = pos.size()
			pos.append(xf * p); nor.append((xf.basis * n).normalized()); cor.append(c); _peso([], 0)
	var face := func(q: Array):
		var a: int = q[0]; var u: int = q[1]; var d: int = q[2]
		var g := (pos[a] + pos[u] + pos[d]) / 3.0
		if (pos[d] - pos[a]).cross(pos[u] - pos[a]).dot(g - cen) < 0.0: ind.append_array([a, d, u])
		else: ind.append_array([a, u, d])
	for e in 3:  # 6 faces
		for s in [-1, 1]:
			var q := []
			for t in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var z := [e, 0, 0, 0]; z[1 + e] = s; z[1 + (e + 1) % 3] = t[0]; z[1 + (e + 2) % 3] = t[1]; q.append(idx[z])
			face.call([q[0], q[1], q[2]]); face.call([q[0], q[2], q[3]])
	for e in 3:  # 12 chanfros
		var a := (e + 1) % 3; var d := (e + 2) % 3
		for s in [-1, 1]: for t in [-1, 1]:
			var q := []
			for l in [-1, 1]:
				var z := [a, 0, 0, 0]; z[1 + a] = s; z[1 + d] = t; z[1 + e] = l; q.append(idx[z])
				z = z.duplicate(); z[0] = d; q.append(idx[z])
			face.call([q[0], q[1], q[2]]); face.call([q[1], q[3], q[2]])
	for s0 in [-1, 1]: for s1 in [-1, 1]: for s2 in [-1, 1]:  # 8 cantos
		face.call([idx[[0, s0, s1, s2]], idx[[1, s0, s1, s2]], idx[[2, s0, s1, s2]]])
	return self


func esfera(r: Vector3, xf: Transform3D, c, aneis := 8, lados := 12) -> Malha:
	var v := PackedVector3Array(); var f := PackedInt32Array(); var k := PackedColorArray()
	for i in aneis + 1:
		var a := PI * i / aneis
		for j in lados:
			var b := TAU * j / lados
			v.append(xf * (Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b)) * r))
			k.append(c if c is Color else (c[0] as Color).lerp(c[1], float(i) / aneis))
	for i in aneis:
		for j in lados:
			var a := i * lados + j; var b := i * lados + (j + 1) % lados
			f.append_array([a, b, a + lados, b, b + lados, a + lados])
	_forma(v, f, k, [], true, xf.origin)
	return self


## Torno ao longo de Z: perfil de (raio, z).
func torno(perfil: Array, xf: Transform3D, cores, lados := 12) -> Malha:
	var pts := []; var rs := []
	for p in perfil:
		pts.append(xf * Vector3(0, 0, p.y)); rs.append(maxf(p.x, 0.0001) * xf.basis.x.length())
	return tubo(pts, rs, cores, lados, [], 0.0, true, xf.basis.y)


func argola(raio: float, grosso: float, xf: Transform3D, c: Color, arco := TAU, n := 18, lados := 6) -> Malha:
	var pts := []; var rs := []
	var inteiro := is_equal_approx(arco, TAU)
	for i in n + 1:
		var a := arco * i / n
		pts.append(xf * (Vector3(cos(a), sin(a), 0) * raio)); rs.append(grosso)
	# anel fechado: usa o eixo do arco como referência, para a seção não torcer
	tubo(pts, rs, c, lados, [], 0.0, not inteiro, xf.basis.z)
	return self


## Lâmina: amostras de [z, y das costas, y do fio, meia espessura]. O fio fica do lado +Y e brilha.
func lamina(am: Array, xf: Transform3D, corpo: Color, fio: Color, sulco := 0.62) -> Malha:
	var n := am.size()
	for lado in [-1.0, 1.0]:
		for faixa in 2:
			var v := PackedVector3Array(); var f := PackedInt32Array(); var c := PackedColorArray()
			for a in am:
				var ym := lerpf(a[1], a[2], sulco)
				if faixa == 0:
					v.append(xf * Vector3(lado * a[3] * 0.8, a[1], a[0])); v.append(xf * Vector3(lado * a[3], ym, a[0]))
				else:
					v.append(xf * Vector3(lado * a[3], ym, a[0])); v.append(xf * Vector3(0, a[2], a[0]))
				var k := corpo if faixa == 0 else fio
				c.append(k); c.append(k)
			for i in n - 1:
				for t in [[i * 2, i * 2 + 1, i * 2 + 2], [i * 2 + 1, i * 2 + 3, i * 2 + 2]]:
					var q := (v[t[2]] - v[t[0]]).cross(v[t[1]] - v[t[0]])
					if q.dot(xf.basis.x * lado) < 0.0: t = [t[0], t[2], t[1]]
					f.append_array(t)
			_forma(v, f, c, [], true)
	var cv := PackedVector3Array(); var cf := PackedInt32Array(); var cc := PackedColorArray()
	for a in am:  # costas
		cv.append(xf * Vector3(-a[3] * 0.8, a[1], a[0])); cv.append(xf * Vector3(a[3] * 0.8, a[1], a[0]))
		cc.append(corpo.darkened(0.25)); cc.append(corpo.darkened(0.25))
	for i in n - 1:
		for t in [[i * 2, i * 2 + 1, i * 2 + 2], [i * 2 + 1, i * 2 + 3, i * 2 + 2]]:
			if (cv[t[2]] - cv[t[0]]).cross(cv[t[1]] - cv[t[0]]).dot(xf.basis.y) > 0.0: t = [t[0], t[2], t[1]]
			cf.append_array(t)
	_forma(cv, cf, cc, [], true)
	return self


## Fita fina com os dois lados, para faixas, laços e panos.
func fita(pts: Array, largura: Vector3, grosso: float, cores, pesos: Array = []) -> Malha:
	var rs := []
	for i in pts.size(): rs.append(Vector2(largura.length() * 0.5, grosso))
	return tubo(pts, rs, cores, 4, pesos, 0.0, true, largura.cross((pts[-1] - pts[0]).normalized()))


func juntar(m: Malha, xf := Transform3D.IDENTITY) -> Malha:
	var b := pos.size()
	for i in m.pos.size():
		pos.append(xf * m.pos[i]); nor.append((xf.basis * m.nor[i]).normalized()); cor.append(m.cor[i]); _peso([], 0)
	for i in m.ind: ind.append(b + i)
	return self


## contorno: guarda na tangente a normal média de cada ponto, para o traço preto não abrir nas quinas.
func pronta(contorno := true) -> ArrayMesh:
	if pos.is_empty(): return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos; a[Mesh.ARRAY_NORMAL] = nor; a[Mesh.ARRAY_COLOR] = cor; a[Mesh.ARRAY_INDEX] = ind
	if contorno:
		var soma := {}
		for i in pos.size():
			var k := pos[i].snappedf(0.0005)
			soma[k] = soma.get(k, Vector3.ZERO) + nor[i]
		var t := PackedFloat32Array()
		t.resize(pos.size() * 4)
		for i in pos.size():
			var s: Vector3 = soma[pos[i].snappedf(0.0005)]
			s = s.normalized() if s.length_squared() > 1e-8 else nor[i]
			t[i * 4] = s.x; t[i * 4 + 1] = s.y; t[i * 4 + 2] = s.z; t[i * 4 + 3] = 1.0
		a[Mesh.ARRAY_TANGENT] = t
	if com_ossos:
		a[Mesh.ARRAY_BONES] = oss; a[Mesh.ARRAY_WEIGHTS] = pes; a[Mesh.ARRAY_TEX_UV] = uvs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func em(x: float, y: float, z: float, rx := 0.0, ry := 0.0, rz := 0.0, e := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(rx, ry, rz)).scaled_local(e), Vector3(x, y, z))
