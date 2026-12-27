extends SceneTree
## Esculpe o cenário fixo e grava pronto em assets/mundo, para o celular não gastar tempo montando nada.
## Uso: godot --headless --path . --script tools/assar.gd
const VERM := Color("b5322c"); const TELHA := Color("3a4653"); const PAREDE := Color("f1e6cf"); const MAD := Color("6d4a34"); const PEDRA := Color("9a948f"); const OURO := Color("e0aa3a")
var rng := RandomNumberGenerator.new()

func t(x: float, y: float, z: float, ry := 0.0, rx := 0.0, rz := 0.0) -> Transform3D: return Malha.em(x, y, z, rx, ry, rz)

func _init() -> void:
	rng.seed = 11
	salvar("arena", arena()); salvar("panos", panos(), false); salvar("portal", tori()); salvar("cidade", cidade()); salvar("longe", longe())
	salvar("cerejeira", cerejeira()); salvar("pinheiro", pinheiro()); salvar("torcedor", torcedor()); salvar("lanterna", lanterna()); salvar("boneco_treino", treino())
	quit()

func salvar(n: String, m: Malha, uv := false) -> void:
	var a: ArrayMesh
	if n == "panos": a = _panos_mesh
	else: a = m.pronta(false)
	print(n, " ", a.surface_get_array_index_len(0) / 3, " triângulos ", ResourceSaver.save(a, "res://assets/mundo/%s.res" % n, ResourceSaver.FLAG_COMPRESS))

## Telhado japonês: quatro águas côncavas, com as pontas viradas para cima.
func telhado(m: Malha, x: Transform3D, lx: float, lz: float, h: float, topo: float, cor := TELHA, ponta := 1.0) -> void:
	var nx := 14 if maxf(lx, lz) > 9.0 else 6; var ny := 5 if maxf(lx, lz) > 9.0 else 2
	for lado in 4:
		var v := PackedVector3Array(); var f := PackedInt32Array(); var c := PackedColorArray()
		var a := lx if lado % 2 == 0 else lz; var b := lz if lado % 2 == 0 else lx
		var giro := Basis(Vector3.UP, lado * PI / 2)
		for j in ny + 1:
			var k := float(j) / ny
			for i in nx + 1:
				var u := (float(i) / nx) * 2.0 - 1.0
				var ma := lerpf(a, a * topo, k); var mb := lerpf(b, b * topo, k)
				var y := h * pow(k, 1.55) + ponta * pow(absf(u), 4.0) * pow(1.0 - k, 2.0)
				v.append(x * (giro * Vector3(u * ma, y, mb))); c.append(cor.lightened(0.10 if i % 2 else 0.0).darkened(0.12 * (1.0 - k)))
		var q := []
		for j in ny: for i in nx:
			var p := j * (nx + 1) + i; f.append_array([p, p + 1, p + nx + 1, p + 1, p + nx + 2, p + nx + 1])
		m._forma(v, f, c, [], true, x * Vector3(0, -30, 0))
		# beiral claro por baixo
		var v2 := PackedVector3Array(); var c2 := PackedColorArray(); var f2 := PackedInt32Array()
		for i in nx + 1:
			var u := (float(i) / nx) * 2.0 - 1.0; var y := ponta * pow(absf(u), 4.0)
			v2.append(x * (giro * Vector3(u * a, y, b))); v2.append(x * (giro * Vector3(u * a, y - 0.45, b * 0.995))); v2.append(x * (giro * Vector3(u * a * 0.72, -0.35, b * 0.72)))
			c2.append_array([OURO.darkened(0.15), MAD, PAREDE.darkened(0.45)])
		for i in nx: for s in 2:
			var p := i * 3 + s; f2.append_array([p, p + 3, p + 1, p + 3, p + 4, p + 1])
		m._forma(v2, f2, c2, [], true, x * Vector3(0, 2, 0))
		var g1: Vector3 = giro * Vector3(a, ponta, b); var pts := []
		for j in 6: var k := j / 5.0; pts.append(x * (giro * Vector3(lerpf(a, a * topo, k), h * pow(k, 1.55) + ponta * pow(1.0 - k, 2.0) + 0.1, lerpf(b, b * topo, k))))
		m.tubo(pts, [0.42, 0.34, 0.3, 0.3, 0.3, 0.34], cor.darkened(0.2), 6)
	if topo < 0.9: m.caixa(Vector3(lx * topo * 2.0 + 1.2, 0.9, lz * topo * 2.0 + 0.7), x * t(0, h + 0.2, 0), cor.darkened(0.2), 0.2)

func arena() -> Malha:
	var m := Malha.new()
	# mureta de pedra e madeira, arquibancada em três degraus e cobertura
	var n := 48
	for i in n:
		var a := TAU * i / n
		var d := Vector3(sin(a), 0, cos(a))
		if d.z > 0.90: continue
		var B := Basis(Vector3.UP, a)
		var L := func(r: float, y: float) -> Transform3D: return Transform3D(B, d * r + Vector3(0, y, 0))
		m.caixa(Vector3(8.4, 1.6, 1.6), L.call(62.4, 0.7), PEDRA, 0.15); m.caixa(Vector3(8.35, 2.6, 0.7), L.call(62.6, 2.6), PAREDE, 0.06); m.caixa(Vector3(8.4, 0.5, 1.5), L.call(62.6, 4.1), MAD.darkened(0.15), 0.2)
		m.caixa(Vector3(8.4, 0.22, 0.75), L.call(62.55, 2.2), VERM, 0.1)
		for k in 3: m.caixa(Vector3(9.2 + k * 0.5, 1.4, 4.2), L.call(66.4 + k * 4.0, 2.2 + k * 2.0), MAD.lightened(0.06 * k), 0.05); m.caixa(Vector3(9.2 + k * 0.5, 2.0 + k * 2.0, 0.5), L.call(64.6 + k * 4.0, 1.0 + k * 1.0), MAD.darkened(0.35), 0.05)
		if i % 2 == 0:
			m.tubo([d * 62.6 + Vector3(0, 0, 0), d * 62.6 + Vector3(0, 6.4, 0)], [0.55, 0.5], VERM, 8); m.caixa(Vector3(1.5, 0.35, 1.5), L.call(62.6, 6.5), OURO, 0.2)
			m.tubo([d * 80 + Vector3(0, 0, 0), d * 80 + Vector3(0, 17, 0)], [0.6, 0.5], VERM.darkened(0.12), 7)
		# cobertura da última fila
		var v := PackedVector3Array(); var c := PackedColorArray(); var f := PackedInt32Array()
		for j in 5:
			var k := j / 4.0; var r := lerpf(72.0, 82.5, k); var y := 14.2 + 3.6 * pow(k, 1.5)
			for q in 5: var g := a + (q / 4.0 - 0.5) * TAU / n * 1.01; v.append(Vector3(sin(g) * r, y, cos(g) * r)); c.append(TELHA.lightened(0.10 if q % 2 else 0.0).darkened(0.12 * (1 - k)))
		for j in 4: for q in 4: var p := j * 5 + q; f.append_array([p, p + 1, p + 5, p + 1, p + 6, p + 5])
		m._forma(v, f, c, [], true, Vector3(0, -40, 0)); 
		var v2 := PackedVector3Array(); for p in v: v2.append(p - Vector3(0, 0.6, 0))
		var c2 := c.duplicate(); for q in c2.size(): c2[q] = PAREDE.darkened(0.45)
		m._forma(v2, f.duplicate(), c2, [], true, Vector3(0, 90, 0)); m.caixa(Vector3(9.6, 0.6, 0.4), L.call(72.0, 13.95), OURO.darkened(0.1), 0.2)
	# tambores taiko dos dois lados da entrada
	for s in [1, -1]:
		var o := Vector3(s * 30, 3.4, 47.5); var B := Basis(Vector3.UP, PI + s * 0.5)
		m.torno([Vector2(2.5, -1.9), Vector2(2.95, -1.2), Vector2(3.1, 0), Vector2(2.95, 1.2), Vector2(2.5, 1.9)], Transform3D(B, o), VERM.darkened(0.1), 18)
		for z in [-1.92, 1.92]: m.torno([Vector2(2.5, z), Vector2(2.52, z + signf(z) * 0.1)], Transform3D(B, o), PAREDE, 18); m.argola(2.52, 0.16, Transform3D(B, o + B * Vector3(0, 0, z)), OURO, TAU, 20, 5)
		for q in [1, -1]: m.tubo([o + B * Vector3(q * 2.2, -3.4, 1.4), o + B * Vector3(q * 1.6, -1.8, 0), o + B * Vector3(q * 2.2, -3.4, -1.4)], [0.32, 0.3, 0.32], MAD, 6)
	# muros do pátio
	for s in [1, -1]:
		for i in 6:
			var z := 64.0 + i * 6.4
			m.caixa(Vector3(1.4, 1.4, 6.3), t(s * 21.6, 0.6, z), PEDRA, 0.12); m.caixa(Vector3(0.7, 3.2, 6.35), t(s * 21.6, 2.8, z), PAREDE, 0.05); m.caixa(Vector3(0.9, 0.3, 6.35), t(s * 21.6, 3.3, z), VERM, 0.1)
			telhado(m, t(s * 21.6, 4.5, z), 1.5, 3.25, 0.9, 0.12, TELHA, 0.0)
	for i in 7: if i != 3: m.caixa(Vector3(6.3, 3.2, 0.7), t((i - 3) * 6.4, 2.8, 100.4), PAREDE, 0.05); m.caixa(Vector3(6.35, 1.4, 1.4), t((i - 3) * 6.4, 0.6, 100.4), PEDRA, 0.12); telhado(m, t((i - 3) * 6.4, 4.5, 100.4), 3.25, 1.5, 0.9, 0.12, TELHA, 0.0)
	# dojô no fundo do pátio
	m.caixa(Vector3(24, 1.6, 12), t(0, 0.4, 107), PEDRA, 0.08); m.caixa(Vector3(19, 7, 8.4), t(0, 4.6, 107.5), PAREDE, 0.02)
	for i in 6: m.tubo([Vector3(-10 + i * 4, 1.1, 101.8), Vector3(-10 + i * 4, 8.2, 101.8)], [0.42, 0.42], VERM, 8)
	for i in 5: m.caixa(Vector3(3.0, 5.2, 0.2), t(-8 + i * 4, 3.9, 103.2), PAREDE.lightened(0.3), 0.05); for q in 3: m.caixa(Vector3(0.14, 5.2, 0.3), t(-9 + i * 4 + q, 3.9, 103.1), MAD, 0.1); m.caixa(Vector3(3.0, 0.14, 0.3), t(-8 + i * 4, 2.4 + q * 1.5, 103.1), MAD, 0.1)
	telhado(m, t(0, 8.2, 107), 14.5, 9.5, 5.5, 0.25, TELHA, 1.6)
	return m

func tori() -> Malha:
	var m := Malha.new()
	for s in [1, -1]:
		m.tubo([Vector3(s * 16.5, -0.5, 61), Vector3(s * 16.3, 1.2, 61), Vector3(s * 16.3, 1.25, 61), Vector3(s * 15.4, 19.5, 61)], [1.9, 1.75, 1.35, 1.12], [Color("2b2628"), Color("2b2628"), VERM, VERM], 14)
		m.caixa(Vector3(1.2, 5.0, 3.2), t(s * 21.5, 1.6, 61), PEDRA, 0.1)
	m.caixa(Vector3(36.5, 1.5, 1.5), t(0, 14.4, 61), VERM, 0.12); m.caixa(Vector3(2.8, 3.2, 1.0), t(0, 16.9, 61), OURO, 0.15); m.caixa(Vector3(2.2, 2.6, 1.2), t(0, 16.9, 61), Color("2b2628"), 0.1)
	for f in [[19.4, 1.5, 1.7, 0.0, VERM], [20.8, 1.1, 2.2, 1.2, Color("2b2628")]]:
		var p := []; var r := []
		for i in 11: var u := i / 5.0 - 1.0; p.append(Vector3(u * (20.5 + f[3]), f[0] + 1.9 * pow(absf(u), 3.0), 61)); r.append(Vector2(f[2] * 0.5, f[1] * 0.6))
		m.tubo(p, r, f[4], 8, [], 0.7, true, Vector3.UP)
	# corda sagrada com papéis em zigue-zague
	var c := []; var rr := []
	for i in 13: var u := i / 6.0 - 1.0; c.append(Vector3(u * 14.6, 12.4 + 1.3 * u * u, 61.0)); rr.append(0.26 + 0.24 * (1.0 - u * u))
	m.tubo(c, rr, Color("e6cf98"), 7)
	for i in 5: for q in 3: m.caixa(Vector3(0.8, 0.8, 0.08), t(-9.6 + i * 4.8 + (0.35 if q % 2 else -0.1), 11.9 - q * 0.7 + 0.2 * absf(i - 2.0), 61.2, 0, 0, 0.12), Color("fffaf0"), 0.05)
	return m

var _panos_mesh: ArrayMesh
func panos() -> Malha:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faixa := func(o: Vector3, lado: Vector3, desce: Vector3, c: Color, c2: Color):
		var n := lado.cross(desce).normalized()
		for j in 6: for i in 2:
			for q in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
				var u: float = (i + q[0]) / 2.0; var v: float = (j + q[1]) / 6.0
				st.set_color(c2 if j == 0 or j == 5 else c); st.set_normal(n); st.set_uv(Vector2(u, v)); st.add_vertex(o + lado * (u - 0.5) + desce * v)
	var cores := [Color("b8262b"), Color("2f6f7a"), Color("e0a02e"), Color("3a4a7a")]
	for i in 24:
		var a := TAU * i / 24; var d := Vector3(sin(a), 0, cos(a))
		if d.z > 0.88: continue
		faixa.call(d * 72.0 + Vector3(0, 13.8, 0), Vector3(cos(a), 0, -sin(a)) * 3.4, Vector3(0, -5.2, 0), cores[i % 4], Color("f3e6c8"))
	for s in [1, -1]: for i in 3: faixa.call(Vector3(s * (24.5 + i * 2.2), 15 - i, 58.0 - i * 3.5), Vector3(s * 0.2, 0, 2.6), Vector3(0, -9, 0), cores[i], Color("f3e6c8"))
	st.index(); _panos_mesh = st.commit(); return null

func torre(m: Malha, o: Vector3, l: float, p: float, andares: int, h: float, base: float, cor: Color, giro := 0.0) -> void:
	var X := Transform3D(Basis(Vector3.UP, giro), o)
	if base > 0: m.tubo([X * Vector3(0, -2, 0), X * Vector3(0, base * 0.5, 0), X * Vector3(0, base, 0)], [Vector2(l * 1.75, p * 1.75), Vector2(l * 1.4, p * 1.4), Vector2(l * 1.25, p * 1.25)], [PEDRA.darkened(0.2), PEDRA, PEDRA.lightened(0.08)], 4 * 4, [], 1.0, true, X.basis.z)
	var y := base
	for i in andares:
		var e := 1.0 - i * (0.62 / andares)
		m.caixa(Vector3(l * 2 * e, h, p * 2 * e), X * t(0, y + h * 0.5, 0), cor, 0.02)
		m.caixa(Vector3(l * 2.04 * e, h * 0.07, p * 2.04 * e), X * t(0, y + h * 0.08, 0), MAD, 0.05); m.caixa(Vector3(l * 2.04 * e, h * 0.05, p * 2.04 * e), X * t(0, y + h * 0.80, 0), MAD, 0.05)
		for s in [1, -1]:
			var nj := maxi(2, int(l * e / 2.6))
			for q in nj: m.caixa(Vector3(l * e / nj * 0.8, h * 0.36, 0.3), X * t((q + 0.5 - nj * 0.5) * l * 2 * e / nj, y + h * 0.50, s * p * e), Color("3a2c2c"), 0.05)
			for q in nj: m.caixa(Vector3(0.3, h * 0.36, p * e / nj * 0.8), X * t(s * l * e, y + h * 0.50, (q + 0.5 - nj * 0.5) * p * 2 * e / nj), Color("3a2c2c"), 0.05)
		y += h
		var ult := i == andares - 1
		telhado(m, X * t(0, y - h * 0.12, 0), l * e * 1.42, p * e * 1.42, h * (0.95 if ult else 0.42), 0.12 if ult else 0.62, TELHA, h * 0.16)
		y += h * 0.16
	for s in [1, -1]: m.tubo([X * Vector3(s * l * 0.12, y + h * 0.62, 0), X * Vector3(s * l * 0.17, y + h * 0.95, 0), X * Vector3(s * l * 0.10, y + h * 1.2, 0)], [h * 0.07, h * 0.06, 0.05], OURO, 7)

func cidade() -> Malha:
	var m := Malha.new()
	torre(m, Vector3(0, 0, -168), 26, 20, 5, 11, 20, PAREDE); torre(m, Vector3(-44, 0, -156), 10, 9, 2, 9, 14, PAREDE); torre(m, Vector3(44, 0, -156), 10, 9, 2, 9, 14, PAREDE)
	for s in [1, -1]: m.caixa(Vector3(30, 12, 3), t(s * 26, 12, -148), PAREDE, 0.03); telhado(m, t(s * 26, 18, -148), 16, 3, 3, 0.2, TELHA, 0.4)
	torre(m, Vector3(-132, 0, -70), 9, 9, 5, 7.5, 3, VERM.lightened(0.05), 0.5)  # pagode
	m.tubo([Vector3(-132, 44, -70), Vector3(-132, 58, -70)], [0.7, 0.1], OURO, 7)
	for i in 5: m.torno([Vector2(1.9 - i * 0.25, 0), Vector2(1.9 - i * 0.25, 0.4)], Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(-132, 47 + i * 1.7, -70)), OURO, 10)
	for c in [[-104, 40, 0.8], [-118, 64, 1.1], [-96, 78, 0.4], [-126, 18, 1.3], [-112, 100, 0.6], [104, 52, -0.7], [118, 78, -1.0], [98, 88, -0.3], [-70, 116, 0.2], [72, 112, -0.2], [-100, -30, 1.4], [-112, -108, 0.9], [86, -118, -0.8], [112, -100, -1.1], [-78, -140, 0.5]]:
		torre(m, Vector3(c[0], 0, c[1]), rng.randf_range(6, 9), rng.randf_range(5, 6.5), 1 if rng.randf() < 0.65 else 2, rng.randf_range(5.5, 7), 1.2, [PAREDE, Color("d9c3a0"), Color("c9a27a")][rng.randi() % 3], c[2])
	# ponte arqueada no lago
	var O := Vector3(122, 0.0, -4); var B := Basis(Vector3.UP, 0.4)
	for i in 15:
		var u := i / 7.0 - 1.0; m.caixa(Vector3(3.2, 0.5, 7), Transform3D(B * Basis(Vector3.BACK, -u * 0.55), O + B * Vector3(u * 21, 6.5 * (1 - u * u), 0)), MAD, 0.1)
		if i % 2 == 0: for s in [1, -1]: m.tubo([O + B * Vector3(u * 21, 6.5 * (1 - u * u) - 1, s * 3.4), O + B * Vector3(u * 21, 6.5 * (1 - u * u) + 3.0, s * 3.4)], [0.3, 0.3], VERM, 6)
	for s in [1, -1]:
		var p := []; for i in 15: var u := i / 7.0 - 1.0; p.append(O + B * Vector3(u * 21, 6.5 * (1 - u * u) + 2.7, s * 3.4))
		var r := []; r.resize(15); r.fill(0.26); m.tubo(p, r, VERM, 6)
	return m

func longe() -> Malha:
	var m := Malha.new(); var g := FastNoiseLite.new(); g.seed = 4; g.frequency = 0.9
	# colinas em três camadas e a montanha nevada
	for k in 3:
		var R: float = [215.0, 300.0, 400.0][k]; var H: float = [22.0, 46.0, 82.0][k]; var cor: Color = [Color("5f8a54"), Color("5a8f7c"), Color("7fa9ad")][k]
		var n := 96; var v := PackedVector3Array(); var c := PackedColorArray(); var f := PackedInt32Array()
		for i in n:
			var a := TAU * i / n; var d := Vector3(sin(a), 0, cos(a)); var h := H * (0.45 + 0.75 * absf(g.get_noise_2d(cos(a) * 3.0 + k * 9.0, sin(a) * 3.0)) * 1.6 + 0.12 * g.get_noise_2d(cos(a) * 11.0, sin(a) * 11.0 + k))
			for j in 4: v.append(d * (R + j * 13.0 * (1 + k * 0.4)) + Vector3(0, -6 + (h + 6) * [0.0, 0.55, 0.88, 1.0][j], 0)); c.append(cor.darkened(0.18 - j * 0.06).lightened(0.06 if (i / 2) % 2 else 0.0))
		for i in n: for j in 3: var p := i * 4 + j; var q := ((i + 1) % n) * 4 + j; f.append_array([p, q, p + 1, q, q + 1, p + 1])
		m._forma(v, f, c, [], true, null)
	# as colinas são vistas de dentro: vira as faces para o centro
	for i in range(0, m.ind.size(), 3):
		var a := m.pos[m.ind[i]]; var q := (m.pos[m.ind[i + 2]] - a).cross(m.pos[m.ind[i + 1]] - a)
		if q.dot(-a) < 0.0: var s := m.ind[i + 1]; m.ind[i + 1] = m.ind[i + 2]; m.ind[i + 2] = s
	for i in m.nor.size(): if m.nor[i].dot(-m.pos[i]) < 0.0: m.nor[i] = -m.nor[i]
	var o := Vector3(210, -8, -470); var az := Color("7d9fb4"); var nv := Color("fbf6ee")
	m.tubo([o, o + Vector3(0, 60, 0), o + Vector3(0, 125, 0), o + Vector3(0, 128, 0), o + Vector3(0, 172, 0), o + Vector3(0, 186, 0), o + Vector3(0, 184, 0)], [235, 150, 80, 78, 38, 26, 16], [az.darkened(0.1), az, az.lightened(0.06), nv, nv, nv, az], 22)
	return m

func _copa(m: Malha, o: Vector3, r: Vector3, baixo: Color, alto: Color, sem: int) -> void:
	var g := FastNoiseLite.new(); g.seed = sem; g.frequency = 1.1
	var v := PackedVector3Array(); var f := PackedInt32Array(); var c := PackedColorArray(); var an := 7; var la := 10
	for i in an + 1:
		var a := PI * i / an
		for j in la:
			var b := TAU * (j + 0.5 * (i % 2)) / la; var d := Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
			v.append(o + d * r * (1.0 + 0.32 * g.get_noise_3dv(d * 1.7))); c.append(baixo.lerp(alto, smoothstep(-0.7, 0.9, d.y)))
	for i in an: for j in la: var p := i * la + j; var q := i * la + (j + 1) % la; f.append_array([p, q, p + la, q, q + la, p + la])
	m._forma(v, f, c, [], true, o)

func cerejeira() -> Malha:
	var m := Malha.new(); var tr := Color("5a3a34"); var b := Color("c9668a"); var a := Color("ffd3de")
	m.tubo([Vector3(0, -0.5, 0), Vector3(0.1, 0.6, 0), Vector3(0.5, 3.2, 0.2), Vector3(0.1, 5.6, 0.3), Vector3(-0.2, 7.6, 0)], [1.25, 0.8, 0.62, 0.5, 0.3], tr, 8)
	for g in [[3.6, 6.8, 1.2, 0.5, 3.2], [-3.4, 7.2, -0.8, 0.1, 5.0], [0.8, 8.0, -3.2, 0.1, 5.4]]: m.tubo([Vector3(g[3], g[4], 0.2), Vector3(g[0] * 0.6, g[1] * 0.85, g[2] * 0.6), Vector3(g[0], g[1], g[2])], [0.42, 0.3, 0.16], tr, 6)
	for q in [[0, 10.2, 0, 3.6, 2.7], [3.8, 8.2, 1.2, 3.0, 2.2], [-3.7, 8.6, -0.8, 3.1, 2.3], [0.9, 8.8, -3.4, 2.8, 2.1], [-0.8, 8.2, 3.3, 2.7, 2.0]]: _copa(m, Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[3]), b, a, int(q[0] * 7 + 40))
	return m

func pinheiro() -> Malha:
	var m := Malha.new(); m.tubo([Vector3(0, -0.5, 0), Vector3(0.4, 4, 0), Vector3(0, 9, 0.2), Vector3(0.1, 14, 0)], [0.8, 0.55, 0.42, 0.15], Color("5c4030"), 7)
	for q in [[1.4, 6.5, 0.6, 3.8, 1.2], [-1.6, 9, -0.6, 3.4, 1.15], [1.0, 11.4, -0.4, 2.7, 1.05], [-0.1, 13.8, 0.2, 1.9, 1.1]]: _copa(m, Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[3]), Color("2c5a40"), Color("6fa65c"), int(q[1] * 3))
	return m

func torcedor() -> Malha:
	var m := Malha.new(); m.tubo([Vector3(0, 0, 0), Vector3(0, 1.4, 0), Vector3(0, 2.5, 0), Vector3(0, 2.75, 0)], [Vector2(0.95, 0.75), Vector2(0.85, 0.65), Vector2(0.72, 0.5), 0.3], Color.WHITE, 8)
	m.esfera(Vector3(0.52, 0.58, 0.54), t(0, 3.25, 0.05), Color("f0c8a0"), 6, 8); m.esfera(Vector3(0.58, 0.5, 0.6), t(0, 3.5, -0.08), Color("4a3030"), 5, 8)
	for s in [1, -1]: m.tubo([Vector3(s * 0.7, 2.3, 0), Vector3(s * 1.05, 2.9, 0.2), Vector3(s * 0.95, 3.9, 0.25)], [0.24, 0.2, 0.16], Color("f4e8d8"), 5)
	return m

func lanterna() -> Malha:
	var m := Malha.new(); m.caixa(Vector3(2.2, 0.7, 2.2), t(0, 0.3, 0), PEDRA.darkened(0.1), 0.15); m.tubo([Vector3(0, 0.6, 0), Vector3(0, 3.2, 0)], [0.55, 0.45], PEDRA, 8); m.caixa(Vector3(1.8, 0.5, 1.8), t(0, 3.4, 0), PEDRA, 0.2)
	m.caixa(Vector3(1.15, 1.1, 1.15), t(0, 4.2, 0), Color("ffe29a"), 0.1)
	for s in [1, -1]: for q in [1, -1]: m.caixa(Vector3(0.25, 1.15, 0.25), t(s * 0.6, 4.2, q * 0.6), PEDRA.darkened(0.15), 0.1)
	telhado(m, t(0, 4.75, 0), 1.5, 1.5, 0.95, 0.1, PEDRA.darkened(0.08), 0.35); m.esfera(Vector3(0.28, 0.36, 0.28), t(0, 6.0, 0), PEDRA, 5, 8)
	return m

func treino() -> Malha:
	var m := Malha.new(); var p := Color("dcbb74"); m.tubo([Vector3(0, 0, 0), Vector3(0, 1.6, 0)], [0.32, 0.26], MAD, 8)
	for s in 4: m.caixa(Vector3(0.35, 0.3, 1.7), t(sin(s * PI / 2) * 0.8, 0.15, cos(s * PI / 2) * 0.8, s * PI / 2), MAD.darkened(0.15), 0.2)
	m.tubo([Vector3(0, 1.4, 0), Vector3(0, 1.8, 0), Vector3(0, 3.0, 0), Vector3(0, 3.9, 0), Vector3(0, 4.1, 0)], [Vector2(0.5, 0.45), Vector2(0.8, 0.65), Vector2(0.95, 0.72), Vector2(0.75, 0.55), 0.3], p, 12)
	m.tubo([Vector3(-2.1, 3.45, 0), Vector3(2.1, 3.45, 0)], [0.24, 0.24], MAD, 7)
	for s in [1, -1]: m.tubo([Vector3(s * 0.8, 3.45, 0), Vector3(s * 1.6, 3.42, 0), Vector3(s * 1.85, 3.42, 0)], [0.42, 0.36, 0.5], p, 8)
	for y in [2.0, 2.75]: m.tubo([Vector3(0, y, 0), Vector3(0, y + 0.18, 0)], [Vector2(0.95, 0.76), Vector2(0.97, 0.77)], VERM, 12)
	for r in [[0.62, "f4ead6"], [0.42, "b8262b"], [0.2, "f4ead6"]]: m.torno([Vector2(r[0], 0.0), Vector2(r[0], 0.05 + (0.62 - r[0]) * 0.12)], t(0, 3.2, 0.68), Color(r[1]), 16)
	m.esfera(Vector3(0.62, 0.68, 0.62), t(0, 4.75, 0), p.lightened(0.12), 8, 12); m.tubo([Vector3(0, 4.98, 0), Vector3(0, 5.05, 0), Vector3(0, 5.75, 0)], [1.45, 1.35, 0.05], p.darkened(0.08), 14)
	for s in [1, -1]: m.caixa(Vector3(0.10, 0.30, 0.08), t(s * 0.22, 4.78, 0.6, 0, 0, 0.7), Color("2a2226"), 0.2); m.caixa(Vector3(0.10, 0.30, 0.08), t(s * 0.22, 4.78, 0.6, 0, 0, -0.7), Color("2a2226"), 0.2)
	return m
