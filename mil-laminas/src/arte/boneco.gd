class_name Boneco
extends RefCounted
## Esculpe o corpo do lutador na pose T do esqueleto e prende cada parte ao osso certo.

const PELE := ["e9b78c", "f6d2b0", "cf9064", "ad7349", "8f5a3a", "5f3b29"]
const ROUPA := ["efe6d2", "b8262b", "2b6673", "34457a", "5f4186", "3c6338", "cf7f25", "2b2732"]
const DETALHE := ["b8262b", "eab02e", "2c89a2", "f1e7d2", "74a94a", "cc6a9a", "2b2732"]
const CALCA := ["2b374a", "2b2732", "57382b", "e9dfc8", "551f2f", "37564a"]
const CABELO := ["241a1c", "4a2c20", "7a4a28", "d9b26a", "e8e4dc", "6a2430"]
const CHAPEUS := ["Samurai", "Palha", "Kabuto", "Cavaleiro", "Raposa", "Ninja"]
const NOMES := {"root": 0, "pelvis": 1, "s1": 2, "s2": 3, "s3": 4, "neck": 5, "head": 6, "ua_l": 8, "la_l": 9, "h_l": 10, "ua_r": 12, "la_r": 13, "h_r": 14, "th_l": 15, "ca_l": 16, "ft_l": 17, "ba_l": 18, "th_r": 20, "ca_r": 21, "ft_r": 22, "ba_r": 23}

static var _guardadas := {}
static var _pele: Skin


static func malha(v: Dictionary) -> ArrayMesh:
	var k := str(v)
	if not _guardadas.has(k):
		if _guardadas.size() > 48: _guardadas.clear()
		_guardadas[k] = _esculpir(v)
	return _guardadas[k]


static func pele_do(s: Skeleton3D) -> Skin:
	if _pele == null: _pele = s.create_skin_from_rest_transforms()
	return _pele


static func _esculpir(v: Dictionary) -> ArrayMesh:
	var m := Malha.new(); m.com_ossos = true
	var pele := Color(v.pele); var roupa := Color(v.roupa); var det := Color(v.detalhe); var calca := Color(v.calca)
	var cab := Color(v.get("cabelo", CABELO[0])); var ch: int = v.chapeu
	var N := NOMES
	var osc := roupa.darkened(0.22); var ouro := Color("e2ac3a"); var branco := Color("f5ecd9"); var couro := Color("4a2f26")
	var placa := Color("8e2a2c") if ch == 2 else Color("aeb8c2")
	var arm := ch == 2 or ch == 3
	# --- tronco: quimono com a cintura marcada ---
	m.tubo([Vector3(0, 0.86, -0.012), Vector3(0, 0.95, -0.012), Vector3(0, 1.05, 0), Vector3(0, 1.17, 0.004), Vector3(0, 1.30, 0.0), Vector3(0, 1.41, -0.012), Vector3(0, 1.475, -0.02)],
		[Vector2(0.165, 0.128), Vector2(0.162, 0.125), Vector2(0.140, 0.108), Vector2(0.158, 0.118), Vector2(0.196, 0.135), Vector2(0.178, 0.115), Vector2(0.075, 0.068)], roupa, 16,
		[[N.pelvis, N.s1, 0.0], [N.pelvis, N.s1, 0.2], [N.s1, N.s2, 0.2], [N.s2, N.s3, 0.3], [N.s3, N.s2, 0.15], [N.s3, N.neck, 0.0], [N.s3, N.neck, 0.3]], 0.22)
	# pescoço
	m.tubo([Vector3(0, 1.44, -0.015), Vector3(0, 1.60, 0.0)], [0.056, 0.05], pele.darkened(0.08), 10, [[N.s3, N.neck, 0.5], [N.head, N.neck, 0.4]])
	# gola em V, com a faixa branca por dentro
	for i in [1, -1]:
		m.osso = N.s3
		var w3 := [[N.s3, N.neck, 0.2], [N.s3, N.neck, 0.0], [N.s3, N.s2, 0.1], [N.s3, N.s2, 0.6], [N.s2, N.s1, 0.4]]
		m.fita([Vector3(i * 0.052, 1.485, -0.055), Vector3(i * 0.083, 1.452, 0.045), Vector3(i * 0.058, 1.36, 0.128), Vector3(i * 0.002, 1.24, 0.143), Vector3(-i * 0.055, 1.12, 0.122)], Vector3(0.05, 0.02 * i, 0), 0.012, det, w3)
		m.fita([Vector3(i * 0.045, 1.492, -0.045), Vector3(i * 0.066, 1.462, 0.04), Vector3(i * 0.034, 1.36, 0.124), Vector3(0, 1.28, 0.134), Vector3(0, 1.27, 0.130)], Vector3(0.035, 0.012 * i, 0), 0.008, branco, w3)
	# faixa da cintura e nó atrás
	m.tubo([Vector3(0, 1.005, -0.002), Vector3(0, 1.02, 0), Vector3(0, 1.10, 0.002), Vector3(0, 1.115, 0.002)], [Vector2(0.140, 0.11), Vector2(0.158, 0.126), Vector2(0.156, 0.124), Vector2(0.14, 0.11)], det, 16, [[N.s1, N.pelvis, 0.4], [N.s1, N.pelvis, 0.3], [N.s1, N.s2, 0.2], [N.s1, N.s2, 0.3]], 0.22)
	m.tubo([Vector3(0, 1.054, 0), Vector3(0, 1.066, 0)], [Vector2(0.163, 0.131), Vector2(0.163, 0.131)], ouro, 16, [[N.s1, N.s2, 0.0], [N.s1, N.s2, 0.1]], 0.22)
	m.osso = N.s1
	m.caixa(Vector3(0.07, 0.06, 0.05), Malha.em(0, 1.06, -0.145), det.darkened(0.12), 0.3)
	for i in [1, -1]:
		m.esfera(Vector3(0.062, 0.036, 0.026), Malha.em(i * 0.068, 1.072, -0.15, 0, 0, i * 0.35), det, 6, 8)
		m.marca = func(q: Vector3): return Vector2(pow(clampf((1.05 - q.y) / 0.25, 0, 1), 1.5), 0)
		m.fita([Vector3(i * 0.015, 1.05, -0.155), Vector3(i * 0.045, 0.94, -0.175), Vector3(i * 0.06, 0.80, -0.17)], Vector3(0.06, 0, 0), 0.007, [det, det, ouro], [[N.s1, N.pelvis, 0.3], [N.pelvis, N.s1, 0.0], [N.pelvis, N.th_l if i > 0 else N.th_r, 0.35]])
	m.marca = Callable()
	# --- pernas: hakama larga, faixa branca na canela e sandália ---
	for i in [1, -1]:
		var th: int = N.th_l if i > 0 else N.th_r; var ca: int = N.ca_l if i > 0 else N.ca_r; var ft: int = N.ft_l if i > 0 else N.ft_r; var ba: int = N.ba_l if i > 0 else N.ba_r
		var x: float = i * 0.089
		m.marca = func(q: Vector3): return Vector2(pow(clampf((0.62 - q.y) / 0.34, 0, 1), 2.0) * 0.34, 0)
		m.tubo([Vector3(x * 0.75, 0.96, -0.005), Vector3(x * 0.95, 0.86, 0), Vector3(x * 1.08, 0.70, 0.002), Vector3(x * 1.12, 0.56, 0.004), Vector3(x * 1.12, 0.45, -0.002), Vector3(x * 1.14, 0.30, -0.012), Vector3(x * 1.14, 0.285, -0.012)],
			[Vector2(0.092, 0.118), Vector2(0.100, 0.124), Vector2(0.100, 0.116), Vector2(0.103, 0.114), Vector2(0.112, 0.120), Vector2(0.126, 0.134), Vector2(0.075, 0.085)], [calca, calca, calca, calca, calca, calca.lightened(0.08), calca.darkened(0.5)], 14,
			[[N.pelvis, th, 0.35], [th, N.pelvis, 0.25], [th, ca, 0.0], [th, ca, 0.4], [ca, th, 0.2], [ca, th, 0.0], [ca, th, 0.0]], 0.15)
		m.marca = Callable()
		m.tubo([Vector3(x, 0.36, -0.012), Vector3(x, 0.24, -0.022), Vector3(x, 0.11, -0.03)], [0.056, 0.053, 0.042], [branco, branco, branco.darkened(0.08)], 10, [[ca, ft, 0.0], [ca, ft, 0.0], [ft, ca, 0.5]])
		m.osso = ca
		for q in 2: m.tubo([Vector3(x, 0.265 - q * 0.075, -0.022), Vector3(x, 0.25 - q * 0.075, -0.022)], [0.0575 - q * 0.004, 0.0575 - q * 0.004], det, 10)
		m.osso = ft
		m.tubo([Vector3(x, 0.045, -0.085), Vector3(x, 0.052, -0.05), Vector3(x, 0.055, 0.03), Vector3(x, 0.046, 0.10)], [Vector2(0.03, 0.03), Vector2(0.045, 0.045), Vector2(0.046, 0.042), Vector2(0.05, 0.032)], branco, 10, [], 0.25, true, Vector3.UP)
		m.caixa(Vector3(0.112, 0.026, 0.235), Malha.em(x, 0.014, 0.0), couro, 0.35)
		m.tubo([Vector3(x - 0.05, 0.05, 0.045), Vector3(x, 0.10, 0.03), Vector3(x + 0.05, 0.05, 0.045)], [0.011, 0.012, 0.011], det, 6)
		m.osso = ba
		m.esfera(Vector3(0.052, 0.033, 0.055), Malha.em(x, 0.044, 0.125), branco, 6, 10)
		m.caixa(Vector3(0.112, 0.026, 0.11), Malha.em(x, 0.014, 0.135), couro, 0.35)
	# --- braços: manga de quimono, antebraço com braçadeira e punho fechado ---
	for i in [1, -1]:
		var ua: int = N.ua_l if i > 0 else N.ua_r; var la: int = N.la_l if i > 0 else N.la_r; var ha: int = N.h_l if i > 0 else N.h_r
		var y := 1.441; var z := -0.0665
		m.marca = func(q: Vector3): return Vector2(pow(clampf((absf(q.x) - 0.34) / 0.12, 0, 1), 2.0) * 0.2 * (1.0 if q.y < y else 0.4), 0)
		m.osso = ua; m.esfera(Vector3(0.080, 0.084, 0.086), Malha.em(i * 0.188, y - 0.004, z + 0.004), roupa, 8, 12)
		m.tubo([Vector3(i * 0.150, y - 0.010, z + 0.010), Vector3(i * 0.19, y, z + 0.008), Vector3(i * 0.26, y - 0.002, z), Vector3(i * 0.36, y - 0.006, z), Vector3(i * 0.452, y - 0.012, z), Vector3(i * 0.462, y - 0.012, z), Vector3(i * 0.455, y - 0.01, z)],
			[Vector2(0.055, 0.058), Vector2(0.076, 0.079), Vector2(0.073, 0.075), Vector2(0.079, 0.083), Vector2(0.097, 0.10), Vector2(0.097, 0.10), Vector2(0.05, 0.05)], [roupa, roupa, roupa, roupa, roupa, det, osc.darkened(0.4)], 12,
			[[ua, N.s3, 0.30], [ua, N.s3, 0.10], [ua, la, 0.0], [ua, la, 0.0], [ua, la, 0.12], [ua, la, 0.12], [ua, la, 0.12]], 0.1, true, Vector3.UP)
		m.marca = Callable()
		m.tubo([Vector3(i * 0.40, y, z), Vector3(i * 0.47, y, z), Vector3(i * 0.54, y, z), Vector3(i * 0.74, y, z)], [0.044, 0.046, 0.047, 0.034], pele, 10, [[ua, la, 0.0], [ua, la, 0.5], [la, ua, 0.0], [la, ha, 0.2]])
		m.osso = la
		m.tubo([Vector3(i * 0.545, y, z), Vector3(i * 0.56, y, z), Vector3(i * 0.69, y, z), Vector3(i * 0.705, y, z)], [0.044, 0.056, 0.047, 0.036], placa if arm else det, 10)
		for q in 2: m.tubo([Vector3(i * (0.585 + q * 0.06), y, z), Vector3(i * (0.597 + q * 0.06), y, z)], [0.0575 - q * 0.004, 0.0575 - q * 0.004], ouro if arm else branco, 10)
		# o punho fecha em torno do eixo +Z, por onde passa o cabo da arma
		m.osso = ha
		m.caixa(Vector3(0.088, 0.078, 0.098), Malha.em(i * 0.795, y - 0.010, z + 0.004), pele, 0.32)
		m.caixa(Vector3(0.055, 0.055, 0.094), Malha.em(i * 0.822, y - 0.036, z + 0.004), pele.darkened(0.05), 0.34)
		m.tubo([Vector3(i * 0.765, y - 0.005, z + 0.045), Vector3(i * 0.80, y - 0.030, z + 0.066), Vector3(i * 0.822, y - 0.052, z + 0.05)], [0.018, 0.019, 0.015], pele, 7)
		if arm:
			m.osso = ua
			for q in 3:
				m.caixa(Vector3(0.085, 0.022, 0.185 - q * 0.008), Malha.em(i * (0.205 + q * 0.062), y + 0.083 - q * 0.012, z, 0, 0, -i * (0.28 + q * 0.03)), placa if q % 2 == 0 else det, 0.3)
				m.caixa(Vector3(0.012, 0.026, 0.187 - q * 0.008), Malha.em(i * (0.243 + q * 0.062), y + 0.072 - q * 0.012, z, 0, 0, -i * 0.28), ouro, 0.3)
	if arm:
		m.osso = N.s3
		m.tubo([Vector3(0, 1.18, 0.012), Vector3(0, 1.20, 0.012), Vector3(0, 1.31, 0.012), Vector3(0, 1.40, 0.004), Vector3(0, 1.415, 0.0)], [Vector2(0.15, 0.12), Vector2(0.172, 0.136), Vector2(0.205, 0.150), Vector2(0.170, 0.125), Vector2(0.14, 0.10)], placa, 16, [], 0.22)
		m.tubo([Vector3(0, 1.245, 0.012), Vector3(0, 1.262, 0.012)], [Vector2(0.194, 0.149), Vector2(0.198, 0.151)], ouro, 16, [], 0.22)
		for i in 5:
			var a := (i - 2) * 0.62
			m.osso = N.pelvis if absf(a) < 0.3 else (N.th_l if a > 0 else N.th_r)
			for q in 2: m.caixa(Vector3(0.095, 0.085, 0.02), Malha.em(sin(a) * (0.168 + q * 0.012), 0.955 - q * 0.075, cos(a) * (0.138 + q * 0.012) - 0.005, -0.12, a, 0), placa if q == 0 else det, 0.3)
	else:  # pano da frente, bainha na cintura
		m.marca = func(q: Vector3): return Vector2(pow(clampf((1.0 - q.y) / 0.29, 0, 1), 1.5) * 0.7, 0)
		m.fita([Vector3(0, 1.02, 0.128), Vector3(0, 0.90, 0.142), Vector3(0, 0.74, 0.150), Vector3(0, 0.71, 0.150)], Vector3(0.125, 0, 0), 0.008, [roupa, roupa, roupa, det], [[N.s1, N.pelvis, 0.5], [N.pelvis, N.s1, 0.0], [N.pelvis, N.s1, 0.0], [N.pelvis, N.s1, 0.0]])
		m.marca = Callable()
		m.osso = N.pelvis
		m.tubo([Vector3(0.172, 1.07, 0.20), Vector3(0.182, 0.99, -0.05), Vector3(0.19, 0.86, -0.36)], [Vector2(0.017, 0.024), Vector2(0.018, 0.025), Vector2(0.014, 0.02)], [couro, Color("332228"), Color("332228")], 8)
		m.tubo([Vector3(0.1715, 1.074, 0.215), Vector3(0.172, 1.07, 0.195)], [0.028, 0.028], ouro, 8)
	_cabeca(m, v, pele, roupa, det, cab, ouro, placa)
	return m.pronta()


static func _cabeca(m: Malha, v: Dictionary, pele: Color, roupa: Color, det: Color, cab: Color, ouro: Color, placa: Color) -> void:
	# cabeça um pouco maior que a real: no celular é ela que dá a leitura do personagem
	m.osso = NOMES.head
	var ch: int = v.chapeu; var esc := Color("1c1418"); var marfim := Color("f8f0e0")
	var o := Vector3(0, 1.70, 0.022)
	var P := func(x: float, y: float, z: float) -> Vector3: return o + Vector3(x, y, z)
	m.tubo([P.call(0, -0.146, 0.052), P.call(0, -0.132, 0.045), P.call(0, -0.095, 0.022), P.call(0, -0.04, 0.004), P.call(0, 0.03, -0.004), P.call(0, 0.095, -0.01), P.call(0, 0.145, -0.014), P.call(0, 0.163, -0.014)],
		[Vector2(0.018, 0.016), Vector2(0.046, 0.045), Vector2(0.092, 0.092), Vector2(0.121, 0.124), Vector2(0.131, 0.138), Vector2(0.120, 0.130), Vector2(0.075, 0.085), Vector2(0.02, 0.02)], pele, 18)
	for i in [1, -1]:
		m.esfera(Vector3(0.016, 0.034, 0.024), Malha.em(i * 0.130, o.y - 0.022, o.z - 0.008, 0, i * 0.3, 0), pele.darkened(0.05), 6, 8)
	if ch != 4:
		m.esfera(Vector3(0.011, 0.014, 0.014), Malha.em(0, o.y - 0.052, o.z + 0.128), pele.darkened(0.06), 5, 8)
		for i in [1, -1]:
			var b := Basis.from_euler(Vector3(-0.04, i * 0.36, 0))
			var e := Vector3(i * 0.050, o.y - 0.012, o.z + 0.1185)
			m.marca = func(q: Vector3): return Vector2(0, 1.5 + clampf((q - e).dot(b.y) / 0.031, -1, 1) * 0.5)  # 1 a 2: olho, de baixo para cima
			m.esfera(Vector3(0.031, 0.031, 0.008), Transform3D(b, e), Color("ffffff"), 6, 12)
			m.esfera(Vector3(0.0165, 0.025, 0.007), Transform3D(b, e + b * Vector3(-i * 0.006, -0.002, 0.0045)), Color(v.get("olho", "5a3420")), 6, 10)
			m.esfera(Vector3(0.009, 0.014, 0.005), Transform3D(b, e + b * Vector3(-i * 0.006, -0.004, 0.0085)), esc, 5, 8)
			m.esfera(Vector3(0.0055, 0.0065, 0.004), Transform3D(b, e + b * Vector3(-i * 0.006 + 0.005, 0.009, 0.0105)), Color("ffffff"), 4, 6)
			m.marca = func(_q): return Vector2(0, 5)
			m.tubo([e + b * Vector3(-0.033, 0.017 + i * 0.004, 0.003), e + b * Vector3(0, 0.030, 0.007), e + b * Vector3(0.033, 0.017 - i * 0.004, 0.003)], [0.004, 0.0065, 0.004], esc, 5)
			m.marca = Callable()
			m.tubo([e + b * Vector3(-i * 0.032, 0.040, 0.006), e + b * Vector3(i * 0.004, 0.055, 0.007), e + b * Vector3(i * 0.036, 0.053, 0.0)], [0.0055, 0.0085, 0.004], cab.darkened(0.2), 5)
		m.marca = func(q: Vector3): return Vector2(0, 3.5 + clampf((q.y - o.y + 0.097) / 0.020, -1, 1) * 0.5)  # 3 a 4: boca
		m.esfera(Vector3(0.023, 0.020, 0.010), Malha.em(0, o.y - 0.097, o.z + 0.099, 0.25), pele, 8, 12)
		m.marca = func(_q): return Vector2(0, 6)
		m.tubo([P.call(-0.019, -0.092, 0.104), P.call(0, -0.095, 0.110), P.call(0.021, -0.089, 0.103)], [0.003, 0.0048, 0.003], Color("6e2c2c"), 5)
		m.marca = Callable()
	var mecha := func(a: Vector3, b: Vector3, c: Vector3, r: float):  # mecha de cabelo pontuda e curva
		m.marca = func(q: Vector3): return Vector2(pow(clampf((q - o - a).dot(c - a) / (c - a).length_squared(), 0, 1), 2.0) * 0.28, 0)
		m.tubo([o + a, o + a.lerp(b, 0.5) * 1.02, o + b, o + c], [Vector2(r, r * 0.6), Vector2(r * 1.05, r * 0.62), Vector2(r * 0.72, r * 0.45), 0.001], cab, 6)
		m.marca = Callable()
	var touca := func(baixo: float):
		m.tubo([P.call(0, baixo, -0.045), P.call(0, 0.0, -0.030), P.call(0, 0.07, -0.022), P.call(0, 0.13, -0.018), P.call(0, 0.172, -0.02), P.call(0, 0.186, -0.02)], [Vector2(0.105, 0.095), Vector2(0.139, 0.128), Vector2(0.141, 0.139), Vector2(0.117, 0.122), Vector2(0.065, 0.07), Vector2(0.01, 0.01)], cab, 16)
	if ch == 0 or ch == 4:
		touca.call(-0.10)
		if ch == 0:
			for q in [[-0.095, 0.02], [-0.05, 0.05], [0.0, 0.04], [0.055, 0.052], [0.10, 0.018]]:
				mecha.call(Vector3(q[0] * 0.75, 0.135, 0.085), Vector3(q[0] * 1.12, 0.085, 0.137 - absf(q[0]) * 0.25), Vector3(q[0] * 1.28 + 0.012, q[1], 0.142 - absf(q[0]) * 0.35), 0.034)
			for i in [1, -1]: mecha.call(Vector3(i * 0.125, 0.07, 0.04), Vector3(i * 0.140, -0.02, 0.055), Vector3(i * 0.122, -0.10, 0.075), 0.024)
			# rabo de cavalo alto
			m.tubo([P.call(0, 0.155, -0.085), P.call(0, 0.20, -0.115), P.call(0, 0.215, -0.125)], [0.03, 0.028, 0.03], det, 8)
			m.marca = func(q: Vector3): return Vector2(pow(clampf((q.distance_to(P.call(0, 0.20, -0.115)) - 0.03) / 0.24, 0, 1), 1.4), 0)
			m.tubo([P.call(0, 0.195, -0.115), P.call(0, 0.27, -0.165), P.call(0.01, 0.235, -0.25), P.call(0.015, 0.12, -0.285), P.call(0.0, 0.0, -0.265)], [0.022, 0.05, 0.052, 0.036, 0.002], cab, 9)
			for i in [1, -1]: m.tubo([P.call(i * 0.01, 0.20, -0.11), P.call(i * 0.05, 0.28, -0.15), P.call(i * 0.085, 0.24, -0.22)], [0.018, 0.026, 0.001], cab, 6)
			m.marca = Callable()
			_faixa(m, o, det, 0.052)
		else:  # máscara de raposa
			for i in [1, -1]: mecha.call(Vector3(i * 0.125, 0.05, 0.0), Vector3(i * 0.145, -0.05, 0.0), Vector3(i * 0.13, -0.17, 0.02), 0.032)
			m.tubo([P.call(0, -0.150, 0.075), P.call(0, -0.115, 0.075), P.call(0, -0.05, 0.062), P.call(0, 0.03, 0.055), P.call(0, 0.095, 0.05), P.call(0, 0.12, 0.05)], [Vector2(0.02, 0.05), Vector2(0.066, 0.075), Vector2(0.112, 0.092), Vector2(0.126, 0.100), Vector2(0.10, 0.09), Vector2(0.04, 0.05)], marfim, 16)
			m.tubo([P.call(0, -0.055, 0.135), P.call(0, -0.068, 0.185), P.call(0, -0.072, 0.215)], [Vector2(0.052, 0.042), Vector2(0.030, 0.025), 0.012], marfim, 10)
			m.esfera(Vector3(0.015, 0.011, 0.011), Malha.em(0, o.y - 0.068, o.z + 0.219), esc, 5, 8)
			for i in [1, -1]:
				m.tubo([P.call(i * 0.080, 0.075, 0.075), P.call(i * 0.100, 0.155, 0.060), P.call(i * 0.112, 0.235, 0.04)], [Vector2(0.04, 0.022), Vector2(0.032, 0.018), 0.002], marfim, 8)
				m.tubo([P.call(i * 0.084, 0.095, 0.096), P.call(i * 0.100, 0.155, 0.079), P.call(i * 0.109, 0.20, 0.06)], [0.016, 0.012, 0.002], det, 6)
				m.tubo([P.call(i * 0.022, -0.012, 0.158), P.call(i * 0.055, 0.006, 0.147), P.call(i * 0.092, 0.030, 0.112)], [0.004, 0.012, 0.003], esc, 6)
				m.tubo([P.call(i * 0.030, 0.038, 0.153), P.call(i * 0.062, 0.056, 0.138), P.call(i * 0.088, 0.075, 0.110)], [0.003, 0.010, 0.002], det, 6)
				m.tubo([P.call(i * 0.060, -0.070, 0.138), P.call(i * 0.090, -0.058, 0.115), P.call(i * 0.108, -0.045, 0.085)], [0.003, 0.0065, 0.002], det, 5)
			m.esfera(Vector3(0.012, 0.02, 0.006), Malha.em(0, o.y + 0.055, o.z + 0.155), det, 5, 8)
	elif ch == 1:  # chapéu de palha
		touca.call(-0.09)
		for q in [-0.09, -0.03, 0.045, 0.1]: mecha.call(Vector3(q * 0.8, 0.10, 0.11), Vector3(q * 1.1, 0.06, 0.138 - absf(q) * 0.25), Vector3(q * 1.25, 0.012, 0.137 - absf(q) * 0.3), 0.03)
		var palha := Color("dfba70")
		m.tubo([P.call(0, 0.068, -0.01), P.call(0, 0.082, -0.01), P.call(0, 0.135, -0.01), P.call(0, 0.20, -0.01), P.call(0, 0.262, -0.01), P.call(0, 0.275, -0.01)], [0.29, 0.325, 0.245, 0.150, 0.045, 0.008], [palha.darkened(0.35), palha.darkened(0.12), palha, palha.lightened(0.06), palha.lightened(0.12), palha], 22)
		m.tubo([P.call(0, 0.156, -0.01), P.call(0, 0.178, -0.01)], [0.222, 0.188], det, 22)
		for i in [1, -1]: m.tubo([P.call(i * 0.135, 0.09, 0.02), P.call(i * 0.125, -0.06, 0.045), P.call(i * 0.03, -0.155, 0.075)], [0.006, 0.006, 0.006], det, 5)
	elif ch == 2:  # kabuto
		m.tubo([P.call(0, 0.040, -0.02), P.call(0, 0.055, -0.02), P.call(0, 0.12, -0.02), P.call(0, 0.175, -0.02), P.call(0, 0.205, -0.02), P.call(0, 0.215, -0.02)], [Vector2(0.15, 0.16), Vector2(0.163, 0.172), Vector2(0.150, 0.158), Vector2(0.100, 0.108), Vector2(0.03, 0.03), 0.02], placa, 16)
		for i in 7:
			var a := i * PI / 7 + 0.1
			m.tubo([P.call(cos(a) * 0.163, 0.06, -0.02 + sin(a) * 0.172), P.call(cos(a) * 0.130, 0.152, -0.02 + sin(a) * 0.137), P.call(0, 0.212, -0.02)], [0.0055, 0.0055, 0.004], ouro, 5)
		m.caixa(Vector3(0.25, 0.016, 0.075), Malha.em(0, o.y + 0.062, o.z + 0.165, 0.32), placa.darkened(0.15), 0.3)
		for q in 4:
			var pts := []; var rr := []
			for j in 13:
				var a := lerpf(-0.35, PI + 0.35, j / 12.0) + PI
				pts.append(P.call(cos(a) * (0.165 + q * 0.018), 0.028 - q * 0.037, -0.02 + sin(a) * (0.165 + q * 0.018))); rr.append(Vector2(0.021, 0.007))
			m.tubo(pts, rr, placa if q % 2 == 0 else det, 6, [], 0.0, true, Vector3(0, 0.3, 1))
		for i in [1, -1]: m.tubo([P.call(i * 0.015, 0.10, 0.158), P.call(i * 0.085, 0.165, 0.172), P.call(i * 0.125, 0.265, 0.165), P.call(i * 0.110, 0.37, 0.15)], [Vector2(0.016, 0.006), Vector2(0.021, 0.007), Vector2(0.016, 0.006), 0.002], ouro, 6)
		m.esfera(Vector3(0.026, 0.026, 0.012), Malha.em(0, o.y + 0.105, o.z + 0.160), ouro, 6, 10)
		m.tubo([P.call(0, -0.155, 0.05), P.call(0, -0.10, 0.045), P.call(0, -0.062, 0.035)], [Vector2(0.05, 0.07), Vector2(0.10, 0.098), Vector2(0.112, 0.105)], placa.darkened(0.25), 14)
		for i in [1, -1]: m.tubo([P.call(i * 0.012, -0.072, 0.140), P.call(i * 0.05, -0.062, 0.138), P.call(i * 0.075, -0.085, 0.112)], [0.006, 0.009, 0.001], Color("efe8da"), 5)
	elif ch == 3:  # elmo de cavaleiro
		m.tubo([P.call(0, -0.165, 0.0), P.call(0, -0.15, 0.0), P.call(0, -0.05, 0.004), P.call(0, 0.05, 0.0), P.call(0, 0.13, -0.008), P.call(0, 0.185, -0.012), P.call(0, 0.20, -0.012)], [Vector2(0.095, 0.105), Vector2(0.125, 0.14), Vector2(0.144, 0.158), Vector2(0.150, 0.162), Vector2(0.122, 0.135), Vector2(0.05, 0.055), 0.01], placa, 18)
		m.tubo([P.call(-0.112, 0.012, 0.112), P.call(-0.05, 0.004, 0.157), P.call(0, 0.0, 0.168), P.call(0.05, 0.004, 0.157), P.call(0.112, 0.012, 0.112)], [0.006, 0.013, 0.013, 0.013, 0.006], esc, 6)
		for i in [1, -1]: m.esfera(Vector3(0.013, 0.007, 0.006), Malha.em(i * 0.045, o.y + 0.005, o.z + 0.170), Color("ffd66a"), 4, 8)
		m.tubo([P.call(0, 0.19, -0.02), P.call(0, 0.10, 0.145), P.call(0, -0.02, 0.172), P.call(0, -0.14, 0.142)], [0.009, 0.010, 0.012, 0.007], ouro, 6)
		for q in 4: for i in [1, -1]: m.esfera(Vector3(0.0055, 0.0055, 0.005), Malha.em(i * (0.03 + q % 2 * 0.022), o.y - 0.052 - q * 0.020, o.z + 0.155 - q * 0.006), esc, 4, 6)
		m.marca = func(q: Vector3): return Vector2(pow(clampf((0.0 - q.z) / 0.24, 0, 1), 1.5) * 0.8, 0)
		m.tubo([P.call(0, 0.19, 0.03), P.call(0, 0.265, 0.0), P.call(0, 0.285, -0.10), P.call(0, 0.20, -0.21), P.call(0, 0.03, -0.25)], [Vector2(0.014, 0.02), Vector2(0.022, 0.045), Vector2(0.026, 0.055), Vector2(0.022, 0.045), 0.002], det, 8)
		m.marca = Callable()
	elif ch == 5:  # capuz de ninja
		m.tubo([P.call(0, -0.17, 0.0), P.call(0, -0.12, 0.012), P.call(0, -0.05, 0.004), P.call(0, -0.043, 0.002)], [Vector2(0.075, 0.08), Vector2(0.107, 0.122), Vector2(0.134, 0.144), Vector2(0.115, 0.12)], roupa, 16)
		m.tubo([P.call(0, 0.032, -0.012), P.call(0, 0.04, -0.012), P.call(0, 0.11, -0.016), P.call(0, 0.165, -0.018), P.call(0, 0.185, -0.018)], [Vector2(0.125, 0.13), Vector2(0.146, 0.156), Vector2(0.132, 0.144), Vector2(0.075, 0.082), 0.01], roupa, 16)
		m.tubo([P.call(0, -0.13, -0.07), P.call(0, 0.0, -0.055), P.call(0, 0.08, -0.05)], [Vector2(0.09, 0.075), Vector2(0.138, 0.105), Vector2(0.13, 0.11)], roupa, 14)
		_faixa(m, o + Vector3(0, 0.012, 0.004), det, 0.055, 1.05)
		m.caixa(Vector3(0.13, 0.044, 0.014), Malha.em(0, o.y + 0.069, o.z + 0.152, -0.12), Color("c4ced6"), 0.3)
		for i in [1, -1]: m.esfera(Vector3(0.004, 0.004, 0.004), Malha.em(i * 0.052, o.y + 0.069, o.z + 0.161), esc, 4, 6)


static func _faixa(m: Malha, o: Vector3, det: Color, y: float, e := 1.0) -> void:
	m.tubo([o + Vector3(0, y - 0.004, -0.012), o + Vector3(0, y, -0.012), o + Vector3(0, y + 0.028, -0.014), o + Vector3(0, y + 0.032, -0.014)], [Vector2(0.13, 0.135) * e, Vector2(0.144, 0.153) * e, Vector2(0.142, 0.151) * e, Vector2(0.12, 0.13) * e], det, 18)
	m.marca = func(q: Vector3): return Vector2(pow(clampf((o.y + y + 0.01 - q.y) / 0.18, 0, 1), 1.3), 0)
	for i in [1, -1]: m.fita([o + Vector3(0, y + 0.015, -0.160 * e), o + Vector3(i * 0.05, y - 0.06, -0.20), o + Vector3(i * 0.065, y - 0.17, -0.205)], Vector3(0.036, 0.0, 0.01 * i), 0.004, det)
	m.marca = Callable()


static func sorteado() -> Dictionary:
	return {"pele": PELE.pick_random(), "roupa": ROUPA.pick_random(), "detalhe": DETALHE.pick_random(), "calca": CALCA.pick_random(), "chapeu": randi() % 6, "cabelo": CABELO.pick_random(), "olho": ["5a3420", "2f5a8a", "3f7a4a", "7a3a8a"].pick_random()}
