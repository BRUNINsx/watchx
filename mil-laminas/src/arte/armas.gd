class_name Armas
extends RefCounted
## As 41 formas de arma. A mão fica na origem, a arma cresce para +Z e o fio olha para +Y (medidas em metros).

static var _guardadas := {}


static func malha(a: Dictionary, variacao: bool) -> ArrayMesh:
	var k: String = a.id + ("*" if variacao else "")
	if not _guardadas.has(k):
		var s: Dictionary = a.skin if variacao else a
		var m := Malha.new()
		var f := Armas.new()
		if a.shape != "none": f.call("_" + a.shape, m, Color(s.c1), Color(s.c2))
		_guardadas[k] = m.pronta()
	return _guardadas[k]


const OURO := Color("dba63c")
const MADEIRA := Color("6b452a")
const ESCURO := Color("2a2226")

func _t(x: float, y: float, z: float, rx := 0.0, ry := 0.0, rz := 0.0, e := Vector3.ONE) -> Transform3D: return Malha.em(x, y, z, rx, ry, rz, e)

func _cabo(m: Malha, c: Color, de: float, ate: float, r := 0.018, fita := true) -> void:
	m.torno([Vector2(r, de), Vector2(r, ate)], Transform3D.IDENTITY, c, 9)
	if fita:
		var n := int((ate - de) / 0.035)
		for i in n: m.torno([Vector2(r + 0.0025, de + 0.012 + i * 0.035), Vector2(r + 0.0025, de + 0.024 + i * 0.035)], Transform3D.IDENTITY, c.lightened(0.28), 9)

func _haste(m: Malha, c: Color, de: float, ate: float, r := 0.019) -> void:
	m.torno([Vector2(r * 0.9, de), Vector2(r, de + 0.05), Vector2(r, ate)], Transform3D.IDENTITY, c, 9)

func _anel(m: Malha, c: Color, z: float, r: float, h := 0.02) -> void:
	m.torno([Vector2(r * 0.92, z - h * 0.5), Vector2(r, z - h * 0.3), Vector2(r, z + h * 0.3), Vector2(r * 0.92, z + h * 0.5)], Transform3D.IDENTITY, c, 12)

## Fio dos dois lados: duas lâminas espelhadas.
func _dupla(m: Malha, am: Array, x: Transform3D, c: Color, fio: Color, sulco := 0.62) -> void:
	m.lamina(am, x, c, fio, sulco)
	m.lamina(am, x * Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO), c, fio, sulco)

func _fio(c: Color, d: Color) -> Color: return c.lightened(0.5) if c.get_luminance() < 0.75 else (d if d.get_luminance() < 0.9 else Color.WHITE)

func _staff(m: Malha, a: Color, c: Color) -> void:
	_haste(m, a, -0.75, 1.05, 0.024)
	for z in [-0.72, 1.0]:
		m.torno([Vector2(0.026, z - 0.07), Vector2(0.034, z - 0.05), Vector2(0.034, z + 0.05), Vector2(0.026, z + 0.07)], Transform3D.IDENTITY, c, 10)
	_anel(m, c.darkened(0.2), 0.30, 0.029); _anel(m, c.darkened(0.2), -0.30, 0.029)

func _triple(m: Malha, a: Color, c: Color) -> void:
	for i in 3:
		m.torno([Vector2(0.02, -0.55 + i * 0.52), Vector2(0.025, -0.53 + i * 0.52), Vector2(0.025, -0.14 + i * 0.52), Vector2(0.02, -0.12 + i * 0.52)], Transform3D.IDENTITY, a, 10)
		_anel(m, c, -0.17 + i * 0.52, 0.029, 0.03); _anel(m, c, -0.50 + i * 0.52, 0.029, 0.03)
		if i < 2: for q in 3: m.argola(0.017, 0.005, _t(0, 0, -0.09 + q * 0.03 + i * 0.52, 0, PI / 2 * (q % 2), 0), c.darkened(0.25), TAU, 8, 4)

func _knife(m: Malha, a: Color, c: Color) -> void:
	_cabo(m, c, -0.09, 0.075, 0.017)
	m.caixa(Vector3(0.03, 0.095, 0.018), _t(0, 0, 0.083), OURO, 0.3)
	m.lamina([[0.09, -0.018, 0.024, 0.006], [0.25, -0.018, 0.026, 0.006], [0.36, -0.016, 0.018, 0.005], [0.43, -0.014, -0.012, 0.002]], Transform3D.IDENTITY, a, _fio(a, c))

func _katana(m: Malha, a: Color, c: Color) -> void:
	_cabo(m, c, -0.21, 0.085, 0.018); _anel(m, OURO, -0.21, 0.021); _anel(m, OURO, 0.092, 0.022)
	m.torno([Vector2(0.046, 0.099), Vector2(0.050, 0.102), Vector2(0.050, 0.108), Vector2(0.046, 0.111)], Transform3D.IDENTITY, OURO, 14)
	var am := []
	for i in 11:
		var t := i / 10.0; var y := -0.075 * t * t
		am.append([0.11 + t * 0.90, y - 0.015, y + (0.021 if i < 9 else (0.012 if i == 9 else -0.013)), 0.0065 * (1.0 - 0.45 * t)])
	m.lamina(am, Transform3D.IDENTITY, a, _fio(a, c), 0.45)

func _sword(m: Malha, a: Color, c: Color) -> void:
	_cabo(m, c, -0.13, 0.09, 0.019); m.esfera(Vector3(0.03, 0.03, 0.028), _t(0, 0, -0.15), OURO, 6, 10)
	m.tubo([Vector3(0, -0.135, 0.125), Vector3(0, -0.07, 0.105), Vector3(0, 0.07, 0.105), Vector3(0, 0.135, 0.125)], [0.013, 0.017, 0.017, 0.013], OURO, 8)
	m.esfera(Vector3(0.022, 0.022, 0.022), _t(0, 0, 0.105), c.lightened(0.2), 6, 8)
	_dupla(m, [[0.12, 0, 0.037, 0.009], [0.70, 0, 0.032, 0.008], [0.86, 0, 0.024, 0.006], [0.97, 0, 0.0, 0.001]], Transform3D.IDENTITY, a, _fio(a, c), 0.5)

func _great(m: Malha, a: Color, c: Color) -> void:
	_cabo(m, c, -0.30, 0.10, 0.021); m.esfera(Vector3(0.036, 0.036, 0.034), _t(0, 0, -0.32), OURO, 6, 10)
	for i in [1, -1]: m.tubo([Vector3(0, 0, 0.12), Vector3(0, i * 0.10, 0.125), Vector3(0, i * 0.18, 0.165), Vector3(0, i * 0.21, 0.23)], [0.026, 0.021, 0.018, 0.003], OURO, 8)
	_dupla(m, [[0.13, 0, 0.050, 0.013], [0.28, 0, 0.062, 0.013], [1.02, 0, 0.056, 0.011], [1.18, 0, 0.042, 0.008], [1.33, 0, 0.0, 0.001]], Transform3D.IDENTITY, a, _fio(a, c), 0.45)
	for x in [1, -1]: m.fita([Vector3(x * 0.013, 0, 0.17), Vector3(x * 0.013, 0, 0.6), Vector3(x * 0.011, 0, 0.98)], Vector3(0, 0.022, 0), 0.002, c)
	m.esfera(Vector3(0.028, 0.03, 0.03), _t(0, 0, 0.125), c.lightened(0.15), 6, 10)

func _rapier(m: Malha, a: Color, c: Color) -> void:
	_cabo(m, ESCURO, -0.13, 0.05, 0.015); m.esfera(Vector3(0.022, 0.022, 0.022), _t(0, 0, -0.145), c, 6, 8)
	m.torno([Vector2(0.075, 0.035), Vector2(0.065, 0.06), Vector2(0.035, 0.085), Vector2(0.012, 0.095)], Transform3D.IDENTITY, c, 14)
	m.argola(0.07, 0.006, _t(0, 0.0, -0.02, 0, PI / 2, 0), c, PI, 10, 5)
	_dupla(m, [[0.09, 0, 0.013, 0.007], [0.9, 0, 0.008, 0.005], [1.02, 0, 0.0, 0.001]], Transform3D.IDENTITY, a, _fio(a, c), 0.4)

func _scimitar(m: Malha, a: Color, c: Color) -> void:
	_cabo(m, c.darkened(0.3), -0.13, 0.08, 0.018); m.esfera(Vector3(0.024, 0.034, 0.024), _t(0, 0.012, -0.14), OURO, 6, 8)
	m.tubo([Vector3(0, 0.10, 0.08), Vector3(0, 0, 0.095), Vector3(0, -0.09, 0.12)], [0.008, 0.016, 0.008], OURO, 8)
	var am := []
	for i in 10:
		var t := i / 9.0; var y := -0.21 * t * t; var l := lerpf(0.022, 0.045, sin(t * 2.2)) if i < 9 else 0.0
		am.append([0.10 + t * 0.76, y - (0.018 + 0.016 * sin(t * 2.6)) * (1.0 if i < 9 else 0.1), y + l, 0.007 * (1.0 - 0.5 * t)])
	m.lamina(am, Transform3D.IDENTITY, a, _fio(a, c), 0.6)

func _clock(m: Malha, a: Color, c: Color) -> void:
	_sword(m, a, c)
	for x in [1, -1]:
		var x0 := _t(x * 0.012, 0, 0.17, 0, x * PI / 2, 0)
		m.torno([Vector2(0.075, 0), Vector2(0.075, 0.016), Vector2(0.066, 0.02)], x0, OURO, 18); m.torno([Vector2(0.062, 0.019), Vector2(0.062, 0.022)], x0, Color("fdf4dc"), 18)
		m.caixa(Vector3(0.006, 0.05, 0.006), x0 * _t(0, 0.022, 0.025), ESCURO); m.caixa(Vector3(0.036, 0.007, 0.006), x0 * _t(0.016, 0, 0.025), ESCURO)
		for i in 12: m.esfera(Vector3(0.004, 0.004, 0.003), x0 * _t(cos(i * TAU / 12) * 0.052, sin(i * TAU / 12) * 0.052, 0.023), c, 3, 5)

func _machado(m: Malha, a: Color, c: Color, z: float, s: float, x := Transform3D.IDENTITY) -> void:
	# meia-lua: a lâmina corre no arco e as costas voltam ao cabo
	var am := []
	for i in 9:
		var t := (i / 8.0 - 0.5) * 2.0
		am.append([z + t * 0.155 * s, (0.02 + 0.055 * t * t) * s, (0.205 - 0.055 * t * t) * s, 0.016 * s * (1.0 - 0.55 * absf(t))])
	m.lamina(am, x, a, _fio(a, c), 0.68)

func _axe(m: Malha, a: Color, c: Color) -> void:
	_haste(m, MADEIRA, -0.30, 0.80, 0.02); _cabo(m, c.darkened(0.2), -0.26, -0.02, 0.0215); _anel(m, c, 0.54, 0.028, 0.03); _anel(m, c, 0.76, 0.028, 0.03)
	_machado(m, a, c, 0.65, 1.15)
	m.tubo([Vector3(0, 0, 0.65), Vector3(0, -0.06, 0.65), Vector3(0, -0.13, 0.635)], [Vector2(0.03, 0.045), Vector2(0.024, 0.03), 0.002], a.darkened(0.15), 8, [], 0.3)

func _hammer(m: Malha, a: Color, c: Color) -> void:
	_haste(m, MADEIRA, -0.32, 0.78, 0.022); _cabo(m, c.darkened(0.25), -0.28, -0.02, 0.0235)
	m.caixa(Vector3(0.17, 0.27, 0.18), _t(0, 0, 0.72), a, 0.2)
	for i in [1, -1]: m.caixa(Vector3(0.20, 0.09, 0.21), _t(0, i * 0.165, 0.72), a.lightened(0.1), 0.22); m.caixa(Vector3(0.178, 0.03, 0.188), _t(0, i * 0.095, 0.72), c, 0.2)
	for x in [1, -1]: m.esfera(Vector3(0.018, 0.045, 0.045), _t(x * 0.085, 0, 0.72), c, 6, 10)

func _club(m: Malha, a: Color, c: Color) -> void:
	m.torno([Vector2(0.026, -0.16), Vector2(0.021, -0.13), Vector2(0.021, 0.12), Vector2(0.045, 0.34), Vector2(0.078, 0.60), Vector2(0.082, 0.72), Vector2(0.055, 0.79), Vector2(0.01, 0.80)], Transform3D.IDENTITY, a, 12)
	_cabo(m, c.darkened(0.2), -0.12, 0.10, 0.022); _anel(m, c, 0.42, 0.062, 0.035); _anel(m, c, 0.68, 0.088, 0.035)

func _spiked(m: Malha, a: Color, c: Color) -> void:
	_club(m, a, c)
	for i in 15:
		var t := i * 2.4; var z := 0.46 + (i % 5) * 0.062; var r := 0.05 + z * 0.045
		m.tubo([Vector3(cos(t) * r, sin(t) * r, z), Vector3(cos(t) * (r + 0.075), sin(t) * (r + 0.075), z + 0.01)], [0.018, 0.001], c.lightened(0.1), 6)

func _pan(m: Malha, a: Color, c: Color) -> void:
	_cabo(m, c, -0.14, 0.24, 0.017, false); m.argola(0.02, 0.006, _t(0, 0, -0.155, 0, PI / 2, 0), a, TAU, 10, 5)
	var x := _t(-0.02, 0, 0.42, 0, PI / 2, 0)
	m.torno([Vector2(0.155, 0.0), Vector2(0.165, 0.005), Vector2(0.19, 0.05), Vector2(0.178, 0.052), Vector2(0.155, 0.014), Vector2(0.01, 0.012)], x, [a, a, a.lightened(0.15), a.lightened(0.15), a.darkened(0.45), a.darkened(0.45)], 22)

func _shovel(m: Malha, a: Color, c: Color) -> void:
	_haste(m, c, -0.45, 0.78); m.tubo([Vector3(0, -0.07, -0.47), Vector3(0, 0, -0.45), Vector3(0, 0.07, -0.47)], [0.018, 0.02, 0.018], c.darkened(0.2), 8)
	_anel(m, a.darkened(0.2), 0.74, 0.027, 0.09)
	_dupla(m, [[0.78, 0, 0.03, 0.02], [0.82, 0, 0.115, 0.014], [1.02, 0, 0.115, 0.010], [1.12, 0, 0.075, 0.007], [1.18, 0, 0.0, 0.002]], Transform3D.IDENTITY, a, _fio(a, a), 0.8)

func _tongs(m: Malha, a: Color, c: Color) -> void:
	for i in [1, -1]:
		m.tubo([Vector3(0, i * 0.045, -0.20), Vector3(0, i * 0.03, 0.1), Vector3(0, 0, 0.30), Vector3(0, -i * 0.085, 0.46), Vector3(0, -i * 0.06, 0.60), Vector3(0, -i * 0.012, 0.66)], [0.012, 0.014, 0.018, 0.018, 0.02, 0.014], [a, a, a, a, c, c], 8)
	m.torno([Vector2(0.026, -0.03), Vector2(0.026, 0.03)], _t(0, 0, 0.30, 0, PI / 2, 0), c.lightened(0.2), 10)

func _paddle(m: Malha, a: Color, c: Color) -> void:
	_haste(m, a, -0.45, 0.78); _cabo(m, c, -0.4, -0.2, 0.021, false); m.caixa(Vector3(0.03, 0.12, 0.035), _t(0, 0, -0.46), a.darkened(0.15), 0.35)
	m.tubo([Vector3(0, 0, 0.70), Vector3(0, 0, 0.82), Vector3(0, 0, 0.90), Vector3(0, 0, 0.92), Vector3(0, 0, 1.18), Vector3(0, 0, 1.25)], [Vector2(0.02, 0.02), Vector2(0.075, 0.016), Vector2(0.098, 0.014), Vector2(0.10, 0.014), Vector2(0.10, 0.011), Vector2(0.06, 0.008)], [a, a, a, c, c, c.lightened(0.15)], 12, [], 0.35, true, Vector3.RIGHT)

func _broom(m: Malha, a: Color, c: Color) -> void:
	_haste(m, a, -0.55, 0.70, 0.017); m.torno([Vector2(0.03, 0.66), Vector2(0.055, 0.74), Vector2(0.095, 0.92), Vector2(0.115, 1.08), Vector2(0.10, 1.09)], Transform3D.IDENTITY, [c.darkened(0.15), c, c, c.lightened(0.12), c.darkened(0.3)], 12)
	_anel(m, Color("b8262b"), 0.73, 0.06, 0.025); _anel(m, Color("b8262b"), 0.80, 0.078, 0.02)
	for i in 9: var t := i * TAU / 9; m.tubo([Vector3(cos(t) * 0.09, sin(t) * 0.09, 0.95), Vector3(cos(t) * 0.13, sin(t) * 0.13, 1.15)], [0.02, 0.002], c, 5)

func _umbrella(m: Malha, a: Color, c: Color) -> void:
	_haste(m, ESCURO, -0.18, 0.92, 0.012); _cabo(m, c, -0.17, 0.05, 0.016)
	m.torno([Vector2(0.115, 0.30), Vector2(0.125, 0.31), Vector2(0.105, 0.45), Vector2(0.103, 0.47), Vector2(0.075, 0.62), Vector2(0.073, 0.63), Vector2(0.02, 0.86), Vector2(0.006, 0.90)], Transform3D.IDENTITY, [a.darkened(0.4), a, a, c, c, a, a, a], 16)
	for i in 8: var t := i * TAU / 8; m.tubo([Vector3(cos(t) * 0.126, sin(t) * 0.126, 0.30), Vector3(cos(t) * 0.02, sin(t) * 0.02, 0.87)], [0.005, 0.004], ESCURO, 4)

func _bricks(m: Malha, a: Color, c: Color) -> void:
	m.caixa(Vector3(0.115, 0.125, 0.27), _t(0, 0.02, 0.05), a, 0.12); m.caixa(Vector3(0.118, 0.018, 0.273), _t(0, 0.02, 0.05), c, 0.1)
	for z in [-0.03, 0.12]: m.caixa(Vector3(0.05, 0.128, 0.05), _t(0, 0.02, z + 0.005), a.darkened(0.25), 0.2)

func _shield(m: Malha, a: Color, c: Color) -> void:
	m.tubo([Vector3(0.03, 0.10, -0.30), Vector3(0.05, 0.10, -0.24), Vector3(0.06, 0.10, 0.1), Vector3(0.05, 0.10, 0.44), Vector3(0.03, 0.10, 0.50)], [Vector2(0.16, 0.02), Vector2(0.235, 0.024), Vector2(0.25, 0.03), Vector2(0.235, 0.024), Vector2(0.16, 0.02)], [c, a, a, a, c], 14, [], 0.6, true, Vector3.RIGHT)
	for y in [-0.08, 0.28]: m.caixa(Vector3(0.02, 0.03, 0.72), _t(0.085, y, 0.1), c, 0.3)
	for z in [-0.12, 0.32]: m.caixa(Vector3(0.02, 0.46, 0.035), _t(0.085, 0.10, z), c, 0.3)
	m.esfera(Vector3(0.04, 0.075, 0.075), _t(0.09, 0.10, 0.1), OURO, 8, 14)

func _round(m: Malha, a: Color, c: Color) -> void:
	var x := _t(0.03, 0.02, 0.05, 0, PI / 2, 0)
	m.torno([Vector2(0.30, 0.0), Vector2(0.31, 0.012), Vector2(0.30, 0.03), Vector2(0.262, 0.036), Vector2(0.26, 0.036), Vector2(0.18, 0.055), Vector2(0.178, 0.055), Vector2(0.09, 0.066)], x, [c.darkened(0.3), c, c, c, a, a, c, c], 24)
	m.esfera(Vector3(0.06, 0.06, 0.035), x * _t(0, 0, 0.068), OURO, 8, 14)
	for i in 8: m.esfera(Vector3(0.014, 0.014, 0.01), x * _t(cos(i * TAU / 8) * 0.28, sin(i * TAU / 8) * 0.28, 0.034), OURO, 4, 6)

func _gauntlet(m: Malha, a: Color, c: Color) -> void:
	# cobre o punho: +Y aponta para os nós dos dedos
	m.caixa(Vector3(0.125, 0.155, 0.135), _t(0, 0.0, 0.0), a, 0.28); m.caixa(Vector3(0.135, 0.035, 0.145), _t(0, -0.085, 0), c, 0.3)
	for z in 4: m.caixa(Vector3(0.06, 0.045, 0.028), _t(0, 0.085, -0.048 + z * 0.032), c, 0.35)
	m.torno([Vector2(0.066, 0.0), Vector2(0.085, 0.10), Vector2(0.078, 0.11)], _t(0, -0.09, 0, PI / 2, 0, 0), a.darkened(0.12), 12)

func _claws(m: Malha, a: Color, c: Color) -> void:
	m.caixa(Vector3(0.11, 0.10, 0.125), _t(0, -0.01, 0), c, 0.28)
	for i in 4:
		var z := -0.05 + i * 0.034
		m.tubo([Vector3(0, 0.03, z), Vector3(0.03, 0.17, z * 1.3), Vector3(0.022, 0.31, z * 1.5), Vector3(-0.02, 0.43, z * 1.6)], [Vector2(0.014, 0.01), Vector2(0.015, 0.009), Vector2(0.011, 0.006), 0.001], a, 6)

func _nunchaku(m: Malha, a: Color, c: Color) -> void:
	m.torno([Vector2(0.017, -0.12), Vector2(0.022, -0.10), Vector2(0.022, 0.18), Vector2(0.018, 0.20)], Transform3D.IDENTITY, a, 10); _anel(m, c, 0.17, 0.026, 0.03)
	for i in 6: m.argola(0.014, 0.004, _t(0, 0.012 * i, 0.215 + i * 0.022, 0.5, PI / 2 * (i % 2), 0), c, TAU, 8, 4)
	var x := _t(0, 0.09, 0.35, -0.75); m.torno([Vector2(0.018, 0), Vector2(0.022, 0.02), Vector2(0.022, 0.30), Vector2(0.017, 0.32)], x, a, 10)
	m.torno([Vector2(0.026, 0.01), Vector2(0.026, 0.045)], x, c, 10)

func _tonfa(m: Malha, a: Color, c: Color) -> void:
	_cabo(m, c, -0.06, 0.07, 0.017); m.caixa(Vector3(0.045, 0.60, 0.045), _t(0, -0.10, 0.09), a, 0.3)
	for y in [0.18, -0.38]: m.caixa(Vector3(0.052, 0.03, 0.052), _t(0, y, 0.09), c, 0.3)

func _sickle(m: Malha, a: Color, c: Color) -> void:
	_cabo(m, c, -0.13, 0.36, 0.018, false); _cabo(m, c.darkened(0.3), -0.1, 0.1, 0.0195); _anel(m, OURO, 0.36, 0.024, 0.03)
	_foice(m, a, c, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.36)), 0.34, 0.05)

## Lâmina de foice: sai da ponta do cabo e curva para +Y, com o fio do lado de dentro.
func _foice(m: Malha, a: Color, c: Color, x: Transform3D, comp: float, larg: float) -> void:
	for lado in [1.0, -1.0]:
		var v := PackedVector3Array(); var f := PackedInt32Array(); var k := PackedColorArray(); var n := 11
		for i in n:
			var t := i / (n - 1.0); var ang := t * 1.55
			var o := Vector3(0, sin(ang) * comp, 0.02 + (cos(ang) - 1.0) * comp * 0.62 + 0.10 * comp * sin(t * PI))
			var nn := Vector3(0, sin(ang), cos(ang)); var l := larg * (1.0 - t * t) + 0.001
			v.append(x * (o + nn * l * 0.5 + Vector3(lado * 0.004, 0, 0))); v.append(x * (o - nn * l * 0.05 + Vector3(lado * 0.007 * (1.0 - t * 0.8), 0, 0))); v.append(x * (o - nn * l * 0.55))
			k.append_array([a.darkened(0.15), a, _fio(a, c)])
		for i in n - 1:
			for j in 2:
				for t in [[i * 3 + j, i * 3 + j + 1, i * 3 + j + 3], [i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3]]:
					if (v[t[2]] - v[t[0]]).cross(v[t[1]] - v[t[0]]).x * lado < 0.0: t = [t[0], t[2], t[1]]
					f.append_array(t)
		m._forma(v, f, k, [], true)

func _scythe(m: Malha, a: Color, c: Color) -> void:
	_haste(m, c, -0.75, 1.02, 0.02)
	for z in [-0.7, -0.25, 0.25, 0.7]: _anel(m, a.lightened(0.2), z, 0.026)
	m.esfera(Vector3(0.045, 0.05, 0.05), _t(0, 0, 1.02), OURO, 8, 10); _foice(m, a, c, Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.02)), 0.72, 0.125)
	m.tubo([Vector3(0, 0, 1.02), Vector3(0, -0.10, 1.06), Vector3(0, -0.17, 1.13)], [0.025, 0.018, 0.001], a, 6)

func _whip(m: Malha, a: Color, c: Color) -> void:
	_cabo(m, a, -0.13, 0.11, 0.019); var p := []; var r := []; var k := []
	for i in 20: var t := i / 19.0; p.append(Vector3(sin(i * 0.8) * 0.035, 0.02 + 0.42 * t * t, 0.11 + t * 0.85)); r.append(lerpf(0.017, 0.004, t)); k.append(c if i % 2 else c.darkened(0.25))
	m.tubo(p, r, k, 7)

func _bola(m: Malha, a: Color, c: Color, o: Vector3, r: float) -> void:
	m.esfera(Vector3(r, r, r), _t(o.x, o.y, o.z), a, 8, 12)
	for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(1, -1, 1), Vector3(-1, -1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)]:
		var n: Vector3 = d.normalized(); m.tubo([o + n * r * 0.85, o + n * r * 1.75], [r * 0.27, 0.001], c, 6)

func _flail(m: Malha, a: Color, c: Color) -> void:
	_haste(m, MADEIRA, -0.18, 0.42, 0.02); _cabo(m, c.darkened(0.2), -0.15, 0.08, 0.0215); _anel(m, a, 0.42, 0.027, 0.05)
	for i in 7: m.argola(0.019, 0.006, _t(0, 0.012 * i, 0.46 + i * 0.028, 0.35, PI / 2 * (i % 2), 0), a, TAU, 8, 4)
	_bola(m, a, c.lightened(0.1), Vector3(0, 0.11, 0.76), 0.095)

func _chain(m: Malha, a: Color, c: Color) -> void:
	for i in 24: m.argola(0.026, 0.0075, _t(sin(i * 0.7) * 0.02, 0.0009 * i * i, -0.08 + i * 0.038, 0.2, PI / 2 * (i % 2), 0), a if i % 2 else c, TAU, 9, 4)
	_dupla(m, [[0.0, 0, 0.012, 0.01], [0.05, 0, 0.05, 0.014], [0.20, 0, 0.0, 0.001]], _t(0, 0.50, 0.83, -0.5), a.lightened(0.15), Color.WHITE)

func _anchor(m: Malha, a: Color, c: Color) -> void:
	_haste(m, a, -0.35, 0.95, 0.032); m.argola(0.07, 0.016, _t(0, 0, -0.42, 0, PI / 2, 0), c, TAU, 16, 6)
	m.tubo([Vector3(0, -0.24, -0.20), Vector3(0, 0.24, -0.20)], [0.026, 0.026], c, 9); for i in [1, -1]: m.esfera(Vector3(0.038, 0.038, 0.038), _t(0, i * 0.25, -0.20), c, 6, 8)
	for i in [1, -1]:
		m.tubo([Vector3(0, 0, 0.95), Vector3(0, i * 0.17, 0.92), Vector3(0, i * 0.31, 0.78), Vector3(0, i * 0.37, 0.60)], [0.05, 0.043, 0.036, 0.026], a, 9)
		_dupla(m, [[0.0, 0, 0.0, 0.004], [0.03, 0, 0.085, 0.022], [0.17, 0, 0.0, 0.004]], _t(0, i * 0.375, 0.63, 0.12 * i + PI), a.lightened(0.12), c)
	for i in 5: m.argola(0.036, 0.009, _t(0, 0, -0.52 - i * 0.05, 0, PI / 2 * (i % 2), 0), c.darkened(0.1), TAU, 8, 4)

func _fan(m: Malha, a: Color, c: Color) -> void:
	for i in 9:
		var g := (i - 4) * 0.21; var x := Transform3D(Basis(Vector3.RIGHT, -g), Vector3((i % 2) * 0.004, 0, 0))
		m.lamina([[0.02, -0.006, 0.006, 0.003], [0.18, -0.022, 0.022, 0.003], [0.40, -0.046, 0.046, 0.003], [0.45, -0.02, 0.02, 0.002]], x, a if i % 2 else c, (a if i % 2 else c).lightened(0.25), 0.7)
	m.torno([Vector2(0.02, -0.015), Vector2(0.02, 0.018)], _t(0, 0, 0.01, 0, PI / 2, 0), OURO, 10); _cabo(m, ESCURO, -0.08, 0.02, 0.013)

func _ponta(m: Malha, a: Color, c: Color, z: float) -> void:
	_anel(m, OURO, z - 0.02, 0.028, 0.05); _dupla(m, [[z, 0, 0.018, 0.014], [z + 0.07, 0, 0.052, 0.013], [z + 0.20, 0, 0.034, 0.009], [z + 0.33, 0, 0.0, 0.001]], Transform3D.IDENTITY, a, _fio(a, c), 0.45)

func _spear(m: Malha, a: Color, c: Color) -> void:
	_haste(m, c, -0.80, 1.05); _ponta(m, a, c, 1.05); m.torno([Vector2(0.02, 0.90), Vector2(0.05, 0.94), Vector2(0.022, 1.02)], Transform3D.IDENTITY, Color("b8262b"), 10)
	for i in 6: m.tubo([Vector3(cos(i) * 0.03, sin(i) * 0.03, 0.96), Vector3(cos(i) * 0.055, sin(i) * 0.055, 0.84)], [0.014, 0.001], Color("b8262b"), 5)
	_anel(m, OURO, -0.80, 0.026, 0.05)

func _lance(m: Malha, a: Color, c: Color) -> void:
	_cabo(m, c.darkened(0.2), -0.42, 0.06, 0.024); m.torno([Vector2(0.10, 0.06), Vector2(0.125, 0.07), Vector2(0.075, 0.17)], Transform3D.IDENTITY, c, 16)
	m.torno([Vector2(0.072, 0.15), Vector2(0.050, 0.65), Vector2(0.022, 1.30), Vector2(0.001, 1.45)], Transform3D.IDENTITY, a, 14)
	var p := []; var r := []
	for i in 40: var t := i / 39.0; p.append(Vector3(cos(t * 22) , sin(t * 22), 0) * lerpf(0.069, 0.026, t) + Vector3(0, 0, 0.18 + t * 1.05)); r.append(0.007)
	m.tubo(p, r, c, 5)

func _halberd(m: Malha, a: Color, c: Color) -> void:
	_haste(m, c, -0.80, 1.05); _ponta(m, a, c, 1.02); _machado(m, a, c, 0.88, 1.15)
	m.tubo([Vector3(0, 0, 0.88), Vector3(0, -0.09, 0.88), Vector3(0, -0.17, 0.82)], [0.025, 0.02, 0.001], a, 7); _anel(m, OURO, 0.70, 0.027, 0.04); _anel(m, OURO, -0.80, 0.026, 0.05)

func _trident(m: Malha, a: Color, c: Color) -> void:
	_haste(m, c, -0.78, 0.92); _anel(m, OURO, 0.88, 0.03, 0.06); _ponta(m, a, c, 0.98)
	for i in [1, -1]:
		m.tubo([Vector3(0, 0, 0.93), Vector3(0, i * 0.10, 0.95), Vector3(0, i * 0.145, 1.03), Vector3(0, i * 0.14, 1.12)], [0.022, 0.02, 0.018, 0.015], a, 8)
		_dupla(m, [[0, 0, 0.012, 0.01], [0.04, 0, 0.034, 0.009], [0.19, 0, 0.0, 0.001]], _t(0, i * 0.14, 1.10), a, _fio(a, c))
	m.esfera(Vector3(0.026, 0.026, 0.026), _t(0, 0, -0.80), a, 6, 8)

func _chakram(m: Malha, a: Color, c: Color) -> void:
	var x := _t(0, 0.0, 0.0, 0, PI / 2, 0); m.argola(0.25, 0.02, x, a, TAU, 28, 6); m.argola(0.215, 0.009, x, c, TAU, 28, 5)
	for i in 10:
		var t := i * TAU / 10
		if absf(sin(t / 2)) > 0.25: m.tubo([Vector3(0, cos(t) * 0.255, sin(t) * 0.255), Vector3(0, cos(t + 0.15) * 0.36, sin(t + 0.15) * 0.36)], [Vector2(0.035, 0.010), 0.001], a.lightened(0.2), 5)
	m.tubo([Vector3(0, -0.215, 0), Vector3(0, 0.215, 0)], [0.013, 0.013], c.darkened(0.2), 8)

func _cleaver(m: Malha, a: Color, c: Color) -> void:
	_cabo(m, c, -0.14, 0.09, 0.02); _anel(m, OURO, 0.09, 0.026)
	m.lamina([[0.10, -0.03, 0.05, 0.010], [0.13, -0.035, 0.125, 0.010], [0.30, -0.045, 0.16, 0.009], [0.48, -0.05, 0.15, 0.008], [0.51, -0.04, 0.135, 0.004]], Transform3D.IDENTITY, a, _fio(a, c), 0.74)
	for x in [1, -1]: m.torno([Vector2(0.022, 0.0), Vector2(0.022, 0.012)], _t(0, 0.0, 0.43, 0, x * PI / 2, 0), ESCURO, 10)

func _bow(m: Malha, a: Color, c: Color) -> void:
	_cabo(m, c, -0.09, 0.09, 0.021)
	for i in [1, -1]:
		m.tubo([Vector3(0, 0, i * 0.08), Vector3(0, 0.07, i * 0.26), Vector3(0, 0.05, i * 0.48), Vector3(0, -0.09, i * 0.70), Vector3(0, -0.10, i * 0.78)], [0.022, 0.022, 0.018, 0.012, 0.007], a, 8)
		m.lamina([[0.10, 0.03, 0.075, 0.006], [0.30, 0.075, 0.155, 0.006], [0.50, 0.04, 0.11, 0.005], [0.66, -0.06, -0.04, 0.002]], Transform3D(Basis.from_scale(Vector3(1, 1, i)), Vector3.ZERO), a.lightened(0.12), _fio(a, c))
	m.tubo([Vector3(0, -0.10, -0.77), Vector3(0, -0.10, 0.77)], [0.0035, 0.0035], Color.WHITE, 4)
