class_name Pecas
extends RefCounted
## Bichos e objetos que só aparecem nas cenas de finalização. Todos olham para +Z e são montados na hora do primeiro uso.

static var _g := {}

static func pega(n: String, c := Color.WHITE, d := Color.BLACK) -> ArrayMesh:
	var k := "%s%s%s" % [n, c.to_html(), d.to_html()]
	if not _g.has(k):
		if _g.size() > 40: _g.clear()
		_g[k] = (Pecas.new().call("_" + n, Malha.new(), c, d) as Malha).pronta()
	return _g[k]

static func _e(x := 0.0, y := 0.0, z := 0.0, rx := 0.0, ry := 0.0, rz := 0.0) -> Transform3D: return Malha.em(x, y, z, rx, ry, rz)
func _olhos(m: Malha, x: float, y: float, z: float, r: float, c: Color) -> void: for i in [-1, 1]: m.esfera(Vector3(r * 0.6, r * 0.45, r), _e(i * x, y, z, 0, 0, i * 0.5), c, 4, 6)

func _dragao(m: Malha, c: Color, d: Color) -> Malha:
	m.tubo([Vector3(0, 0.1, -1.3), Vector3(0, 0.35, -0.4), Vector3(0, 0.3, 0.6), Vector3(0, 0.1, 1.5), Vector3(0, 0.05, 2.1)], [Vector2(0.75, 0.7), Vector2(0.95, 0.75), Vector2(0.62, 0.5), Vector2(0.5, 0.32), Vector2(0.28, 0.2)], c, 10)
	m.tubo([Vector3(0, -0.45, -0.6), Vector3(0, -0.75, 0.6), Vector3(0, -0.95, 1.7)], [Vector2(0.6, 0.25), Vector2(0.42, 0.18), Vector2(0.18, 0.1)], c.darkened(0.2), 8)
	for i in [-1, 1]:
		m.tubo([Vector3(i * 0.4, 0.8, -0.5), Vector3(i * 0.75, 1.5, -1.2), Vector3(i * 0.7, 2.1, -2.2)], [0.16, 0.11, 0.02], d, 6); m.tubo([Vector3(i * 0.62, 1.2, -0.95), Vector3(i * 1.15, 1.5, -1.0)], [0.08, 0.01], d, 5)
		m.tubo([Vector3(i * 0.3, 0.1, 1.9), Vector3(i * 1.2, 0.5, 1.7), Vector3(i * 2.0, 0.0, 0.6), Vector3(i * 2.3, 0.5, -0.8)], [0.06, 0.05, 0.035, 0.01], d, 5)
		for k in 3: m.torno([Vector2(0.09, 0), Vector2(0, 0.35)], _e(i * (0.42 - k * 0.1), -0.05 - k * 0.02, 0.9 + k * 0.45, PI / 2), Color.WHITE, 5); m.torno([Vector2(0.3, 0), Vector2(0.0, 1.5)], _e(i * 0.75, 0.4 - k * 0.45, -0.7, 0.4 - k * 0.3, PI - i * 0.45), d, 5)
	_olhos(m, 0.6, 0.62, 0.25, 0.26, Color("ffe14a")); return m
func _escama(m: Malha, c: Color, d: Color) -> Malha: return m.torno([Vector2(0.55, -0.7), Vector2(0.8, 0.0), Vector2(0.7, 0.7)], _e(), c, 9).torno([Vector2(0.24, 0), Vector2(0.0, 0.8)], _e(0, 0.7, 0, -PI / 2 - 0.5), d, 4)
func _passaro(m: Malha, c: Color, d: Color) -> Malha:
	m.torno([Vector2(0.03, -0.9), Vector2(0.24, -0.3), Vector2(0.28, 0.2), Vector2(0.16, 0.6), Vector2(0.18, 0.8), Vector2(0.03, 1.0)], _e(), c, 8); m.torno([Vector2(0.08, 0), Vector2(0, 0.35)], _e(0, -0.02, 0.92, 0.25), d, 5)
	for i in [-1, 1]:
		for k in 6: var q := k / 5.0; m.fita([Vector3(i * 0.15, 0.05, 0.25 - q * 0.25), Vector3(i * (1.3 - q * 0.25), 0.55, 0.45 - q * 0.75), Vector3(i * (2.7 - q * 1.35), 0.85 - q * 0.2, 0.1 - q * 1.5)], Vector3(0.0, 0.0, 0.42), 0.03, [c, c, d])
		m.fita([Vector3(i * 0.05, 0, -0.7), Vector3(i * 0.35, 0.05, -1.5), Vector3(i * 0.5, 0.2, -2.4)], Vector3(0.24, 0, 0), 0.02, [c, c, d])
	return m
func _peixe(m: Malha, c: Color, d: Color) -> Malha:
	m.tubo([Vector3(0, 0, -0.9), Vector3(0, 0, -0.3), Vector3(0, 0, 0.3), Vector3(0, 0, 0.9)], [Vector2(0.05, 0.1), Vector2(0.16, 0.36), Vector2(0.18, 0.4), Vector2(0.04, 0.08)], c, 8)
	for i in [-1, 1]: m.fita([Vector3(0, 0, -0.8), Vector3(0, i * 0.5, -1.4)], Vector3(0, 0, 0.3), 0.02, d)
	m.fita([Vector3(0, 0.35, 0.3), Vector3(0, 0.7, -0.2)], Vector3(0, 0, 0.5), 0.02, d); _olhos(m, 0.14, 0.08, 0.6, 0.09, Color.WHITE); return m
func _lobo(m: Malha, c: Color, d: Color) -> Malha:
	m.tubo([Vector3(0, 0, -1.3), Vector3(0, 0.05, -0.5), Vector3(0, 0.12, 0.6), Vector3(0, 0.45, 1.2)], [Vector2(0.22, 0.25), Vector2(0.32, 0.38), Vector2(0.42, 0.52), Vector2(0.3, 0.34)], c, 9)
	m.torno([Vector2(0.36, 0), Vector2(0.34, 0.4), Vector2(0.16, 0.75), Vector2(0.12, 1.15)], _e(0, 0.65, 1.15, 0.12), c, 8); m.torno([Vector2(0.14, 0), Vector2(0.06, 0.7)], _e(0, 0.36, 1.45, 0.5), c.darkened(0.25), 6)
	for i in [-1, 1]:
		m.torno([Vector2(0.14, 0), Vector2(0, 0.45)], _e(i * 0.22, 0.95, 1.2, -PI / 2 - 0.2), d, 4)
		m.tubo([Vector3(i * 0.25, -0.1, 0.8), Vector3(i * 0.28, -0.75, 1.3), Vector3(i * 0.28, -0.95, 2.0)], [0.16, 0.1, 0.09], c, 6); m.tubo([Vector3(i * 0.2, -0.1, -1.0), Vector3(i * 0.24, -0.6, -1.7), Vector3(i * 0.24, -1.1, -2.1)], [0.18, 0.1, 0.08], c, 6)
	m.tubo([Vector3(0, 0.1, -1.2), Vector3(0, 0.45, -1.9), Vector3(0, 0.4, -2.7)], [0.1, 0.24, 0.02], d, 7); _olhos(m, 0.2, 0.82, 1.62, 0.1, Color("fff2a0")); return m
func _raposa(m: Malha, c: Color, d: Color) -> Malha:
	m.esfera(Vector3(1.5, 1.25, 1.4), _e(0, 0.3, 0), c, 8, 12); m.torno([Vector2(1.05, 0), Vector2(0.55, 1.2), Vector2(0.28, 2.2), Vector2(0.05, 2.4)], _e(0, 0.15, 0.7, 0.08), c, 10)
	for i in [-1, 1]: m.torno([Vector2(0.55, 0), Vector2(0.0, 2.1)], _e(i * 0.85, 1.1, -0.2, -PI / 2, i * 0.0, 0).rotated_local(Vector3.UP, i * 0.25), c, 4); m.esfera(Vector3(0.5, 0.6, 0.6), _e(i * 1.2, -0.1, 0.4), d, 5, 7); for k in 3: m.torno([Vector2(0.13, 0), Vector2(0, 0.5)], _e(i * (0.62 - k * 0.14), -0.35, 1.3 + k * 0.5, PI / 2), Color.WHITE, 5)
	m.esfera(Vector3(0.22, 0.18, 0.2), _e(0, 0.12, 3.05), d.darkened(0.7), 5, 7); _olhos(m, 0.8, 0.75, 1.0, 0.4, Color("fff2a0")); return m
func _queixo(m: Malha, c: Color, d: Color) -> Malha:
	m.tubo([Vector3(0, -0.1, -0.2), Vector3(0, -0.2, 1.2), Vector3(0, -0.1, 2.5)], [Vector2(1.0, 0.3), Vector2(0.55, 0.22), Vector2(0.15, 0.1)], d, 8)
	for i in [-1, 1]: for k in 3: m.torno([Vector2(0.11, 0), Vector2(0, 0.45)], _e(i * (0.6 - k * 0.15), 0.0, 1.0 + k * 0.5, -PI / 2), Color.WHITE, 5)
	return m
func _navio(m: Malha, c: Color, d: Color) -> Malha:
	m.tubo([Vector3(0, 1.6, -7), Vector3(0, 0.6, -5), Vector3(0, 0.2, 0), Vector3(0, 0.6, 4.5), Vector3(0, 2.0, 7.5)], [Vector2(1.6, 1.4), Vector2(2.4, 1.8), Vector2(2.7, 1.9), Vector2(1.7, 1.7), Vector2(0.1, 0.4)], c, 10, [], 0.4, true, Vector3.UP)
	m.caixa(Vector3(4.2, 0.3, 11), _e(0, 2.0, -0.5), d, 0.1); m.caixa(Vector3(3.8, 1.8, 2.8), _e(0, 3.0, -5.6), c, 0.12); m.tubo([Vector3(0, 2.0, 6.5), Vector3(0, 3.6, 10.5)], [0.18, 0.05], d, 6)
	for z in [-2.5, 2.2]:
		m.tubo([Vector3(0, 1.5, z), Vector3(0, 11.0, z)], [0.24, 0.14], d, 7)
		for k in 2: m.tubo([Vector3(0, 4.0 + k * 3.4, z + 0.2), Vector3(0, 5.4 + k * 3.2, z + 0.9), Vector3(0, 6.8 + k * 3.0, z + 0.2)], [Vector2(2.9 - k * 0.6, 0.06), Vector2(3.0 - k * 0.6, 0.08), Vector2(2.6 - k * 0.6, 0.06)], Color("dfe8ea"), 8)
	_olhos(m, 1.2, 1.2, 5.8, 0.5, Color("ffe36a")); return m
func _tentaculo(m: Malha, c: Color, d: Color) -> Malha:
	var p := []; var r := []
	for i in 13: var k := i / 12.0; p.append(Vector3(0, 9.5 * k - 0.5, -2.6 * sin(k * 2.4) + 5.2 * k * k * k)); r.append(0.85 * (1 - k) + 0.07)
	m.tubo(p, r, c, 9)
	for i in range(1, 11): m.esfera(Vector3.ONE * (r[i] * 0.42), _e(0, p[i].y, p[i].z + r[i] * 0.85), d, 4, 6)
	return m
func _mao(m: Malha, c: Color, _d) -> Malha:
	m.tubo([Vector3(0, -2.5, 0), Vector3(0, 0, 0), Vector3(0, 0.8, 0.05), Vector3(0, 1.5, 0.1)], [Vector2(0.34, 0.3), Vector2(0.4, 0.3), Vector2(0.68, 0.3), Vector2(0.62, 0.26)], c, 9)
	for i in 4: var x := -0.48 + i * 0.32; m.tubo([Vector3(x, 1.4, 0.1), Vector3(x * 1.35, 2.3, 0.3), Vector3(x * 1.4, 2.9, 1.0)], [0.17, 0.15, 0.06], c, 6)
	m.tubo([Vector3(0.55, 0.6, 0.1), Vector3(1.1, 1.2, 0.5), Vector3(1.1, 1.7, 1.1)], [0.2, 0.16, 0.07], c, 6); return m
func _lapide(m: Malha, _c, d: Color) -> Malha:
	var p := Color("8f8c93"); m.caixa(Vector3(5, 0.8, 2.6), _e(0, 0.4, 0), p.darkened(0.25), 0.12); m.caixa(Vector3(3.6, 5, 0.9), _e(0, 3.2, 0), p, 0.1); m.torno([Vector2(1.8, -0.45), Vector2(1.8, 0.45)], _e(0, 5.7, 0), p, 16)
	m.caixa(Vector3(0.45, 2.8, 0.2), _e(0, 4.1, 0.45), d, 0.2); m.caixa(Vector3(1.7, 0.45, 0.2), _e(0, 4.6, 0.45), d, 0.2); return m
func _tambor(m: Malha, c: Color, _d) -> Malha: return m.torno([Vector2(1.7, -1.4), Vector2(2.2, -0.6), Vector2(2.2, 0.6), Vector2(1.7, 1.4)], _e(), Color("8a2a24"), 16).torno([Vector2(1.6, 1.35), Vector2(1.6, 1.46)], _e(), Color("f3e6c8"), 16).argola(1.72, 0.14, _e(0, 0, 1.38), c).torno([Vector2(0.5, 1.45), Vector2(0.5, 1.5)], _e(), Color("241318"), 12)
func _relogio(m: Malha, c: Color, d: Color) -> Malha:
	m.argola(6, 0.32, _e(), c, TAU, 36); m.argola(4.4, 0.10, _e(), c, TAU, 30)
	for i in 12: var a := i * TAU / 12; m.caixa(Vector3(0.34, 1.3 if i % 3 == 0 else 0.7, 0.2), _e(sin(a) * 5.2, cos(a) * 5.2, 0, 0, 0, -a), d if i % 3 else c, 0.1)
	return m
func _ponteiro(m: Malha, c: Color, _d) -> Malha: return m.tubo([Vector3(0, -0.8, 0.2), Vector3(0, 2.8, 0.2), Vector3(0, 4.6, 0.2)], [Vector2(0.14, 0.08), Vector2(0.30, 0.08), Vector2(0.02, 0.04)], c, 6).esfera(Vector3.ONE * 0.4, _e(0, 0, 0.2), c, 6, 8)
func _asa(m: Malha, c: Color, d: Color) -> Malha:
	for k in 9: var q := k / 8.0; var a := 1.25 - q * 1.75; var l := 5.6 - absf(q - 0.35) * 3.4; m.fita([Vector3(0.1, 0, 0), Vector3(cos(a) * l * 0.55, sin(a) * l * 0.55 + 0.5, -0.25), Vector3(cos(a - 0.12) * l, sin(a - 0.12) * l, -0.5)], Vector3(0.62, 0, 0).rotated(Vector3.BACK, a + PI / 2), 0.03, [c, c, d])
	return m
func _costela(m: Malha, c: Color, _d) -> Malha: return m.tubo([Vector3(0, -0.5, 0), Vector3(0, 2.4, -0.9), Vector3(0, 4.8, -0.4), Vector3(0, 6.2, 1.2), Vector3(0, 6.4, 2.6)], [0.42, 0.36, 0.3, 0.22, 0.02], c, 7)
func _bambu(m: Malha, c: Color, d: Color) -> Malha:
	for i in 6: m.torno([Vector2(0.34, 0.04), Vector2(0.30, 0.8), Vector2(0.34, 1.56)], _e(0, i * 1.6, 0, -PI / 2), c, 8); m.torno([Vector2(0.38, -0.05), Vector2(0.38, 0.05)], _e(0, i * 1.6, 0, -PI / 2), d, 8)
	m.torno([Vector2(0.32, 0), Vector2(0, 1.2)], _e(0, 9.6, 0, -PI / 2), d, 8); return m
func _coroa(m: Malha, c: Color, d: Color) -> Malha:
	m.argola(2.2, 0.3, _e(0, 0, 0, PI / 2), c, TAU, 24)
	for i in 8: var a := i * TAU / 8; m.torno([Vector2(0.42, 0), Vector2(0, 1.9)], _e(cos(a) * 2.2, 0.1, sin(a) * 2.2, -PI / 2), c, 4); m.esfera(Vector3.ONE * 0.24, _e(cos(a) * 2.35, 0.2, sin(a) * 2.35), d, 5, 6)
	return m
func _cristal(m: Malha, c: Color, d: Color) -> Malha: return m.torno([Vector2(0.55, -0.4), Vector2(0.8, 1.6), Vector2(0.0, 4.2)], _e(0, 0, 0, -PI / 2), [c.darkened(0.15), c, d], 6)
func _talisma(m: Malha, c: Color, _d) -> Malha: return m.caixa(Vector3(0.9, 2.0, 0.05), _e(), Color("fbf4df"), 0.08).caixa(Vector3(0.14, 1.4, 0.09), _e(), c, 0.1).caixa(Vector3(0.6, 0.14, 0.09), _e(0, 0.45, 0), c, 0.1).caixa(Vector3(0.5, 0.14, 0.09), _e(0, 0.0, 0), c, 0.1).caixa(Vector3(0.62, 0.14, 0.09), _e(0, -0.45, 0), c, 0.1)
func _alma(m: Malha, c: Color, _d) -> Malha: _olhos(m, 0.2, 0.1, 0.5, 0.14, Color.WHITE); return m.torno([Vector2(0.02, -2.2), Vector2(0.25, -1.0), Vector2(0.5, 0.1), Vector2(0.36, 0.5), Vector2(0.02, 0.62)], _e(), c, 9)
func _onda(m: Malha, c: Color, d: Color) -> Malha:
	var pf := [[-5.0, 0.0], [-3.0, 1.6], [-1.2, 4.2], [0.6, 6.6], [2.6, 7.4], [3.9, 6.4], [3.6, 5.4], [2.4, 5.7], [1.5, 4.6], [1.4, 2.6], [2.4, 0.0]]
	var v := PackedVector3Array(); var f := PackedInt32Array(); var k := PackedColorArray(); var nx := 14
	for i in nx + 1: for j in pf.size(): var x := (i / float(nx) - 0.5) * 24; var h := 1.0 - 0.45 * pow(absf(x) / 12, 2) + 0.05 * sin(i * 2.1); v.append(Vector3(x, pf[j][1] * h, pf[j][0] + 0.4 * sin(i * 1.3))); k.append(d if j in [4, 5, 6] else c.lerp(d, 0.25 * (j % 2)))
	for i in nx: for j in pf.size() - 1: var a := i * pf.size() + j; f.append_array([a, a + 1, a + pf.size(), a + 1, a + pf.size() + 1, a + pf.size()])
	m._forma(v, f, k, [], true)
	for i in 13: m.esfera(Vector3(0.7, 0.5, 0.6), _e(-11 + i * 1.85, 6.0 - pow(absf(i - 6) / 6.0, 2) * 2.6, 3.8), Color.WHITE, 4, 6)
	return m
func _espelho(m: Malha, c: Color, d: Color) -> Malha: return m.caixa(Vector3(2.6, 6.2, 0.12), _e(0, 3.4, 0), d, 0.1).caixa(Vector3(3.0, 6.6, 0.08), _e(0, 3.4, -0.06), c, 0.1).fita([Vector3(-0.9, 1.6, 0.1), Vector3(0.7, 5.6, 0.1)], Vector3(0.4, 0, 0), 0.02, Color.WHITE)
func _coluna(m: Malha, c: Color, d: Color) -> Malha:
	for i in 5: m.caixa(Vector3(5.2 - i * 0.35, 3.4, 5.2 - i * 0.35), _e(sin(i * 2.0) * 0.3, i * 3.2 - 12, cos(i * 3.0) * 0.3, 0, i * 0.5), c.darkened(0.08 * (i % 2)), 0.14)
	m.caixa(Vector3(4.6, 0.7, 4.6), _e(0, 2.2, 0, 0, 0.3), d, 0.14); return m
func _cauda(m: Malha, c: Color, d: Color) -> Malha: return m.tubo([Vector3(0, 0, 0), Vector3(0, 1.6, -1.8), Vector3(0, 4.2, -2.2), Vector3(0, 7.0, -0.8), Vector3(0, 8.8, 1.8), Vector3(0, 9.4, 3.8)], [0.2, 0.5, 0.75, 0.8, 0.5, 0.03], [c, c, c, c, d, d], 9)
