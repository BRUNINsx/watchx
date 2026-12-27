class_name Finais
extends RefCounted
## Finalizações: cada arma e cada variação combina peças destas em ordem. São só visuais: não prendem ninguém nem dão invulnerabilidade.

var L: Luta
func _init(l: Luta) -> void: L = l


func finalizar(a: Lutador, t: Lutador) -> void:
	var f: Dictionary = a.a.skin.fin if a.varia else a.a.fin
	if a.eu: L.tremor = 0.8; L.camera_lenta = 0.34; L.habilidade.emit(f.name, a.cor); L.evento.emit("fin")
	if L.fx.nivel == 0 and not a.eu: L.fx.anel(t.x, t.z, 9, a.cor); return
	for k in f.fx: call("_" + k, a, t, a.cor, t.x, t.z)


func _tingir(t: Lutador, c: Color, q := 1.0) -> void: t.corpo.mat.set_shader_parameter("tinta", c); t.corpo.mat.set_shader_parameter("tingir", q)
func _quieto(t: Lutador) -> void: t.vx = 0; t.vz = 0; t.vy = 0; t.y = minf(t.y, 0.1)
func _v(a: Lutador, x := 1.0) -> float: return x if a.eu else x * 0.12
func _abala(a: Lutador, q: float) -> void: if a.eu: L.tremor = q
func _forma(m: Mesh, c: Color, vida: float, fn: Callable, tipo := 0, brilho := 0.3) -> void: L.fx.novo(m, c, vida, fn, tipo, 1.0, brilho)

func _arma(a: Lutador) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var g := Armas.malha(a.a, a.varia); m.mesh = g if g else Efeitos.F.pedra; m.material_override = a.corpo.mat; return m

func _sky(_a, t: Lutador, c: Color, x: float, z: float) -> void: t.vx = 0; t.vz = 0; t.vy = 64; L.fx.pilar(x, z, 3, 44, c, 0.8); L.fx.anel(x, z, 12, c, 0.5)
func _far(a: Lutador, t: Lutador, c: Color, _x, _z) -> void:
	var g := a.ang(t); t.vx = sin(g) * 95; t.vz = cos(g) * 95; t.vy = 24; t.gira = 12; L.fx.linha(t.pos(3), g, 26, c, 1.2, 0.5)
func _spin(_a, t: Lutador, c: Color, x: float, z: float) -> void:
	t.gira = 18; t.vx *= 0.15; t.vz *= 0.15; t.vy = 44
	for i in 7: L.depois(i * 0.07, func(): L.fx.anel(x, z, 3 + i * 0.9, c, 0.6, 0.5 + i * 2))
func _cut(a: Lutador, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t)
	for i in 5: L.depois(i * 0.09, func(): L.fx.corte(Vector3(x, randf_range(2, 4.5), z), randf() * TAU, 9, Color.WHITE if i % 2 else c, randf_range(-1.2, 1.2), 1.0 if i % 2 else -1.0); Som.toca("corte", _v(a, 0.8)))
	L.depois(0.5, func(): L.fx.faiscas(Vector3(x, 3, z), c, 28, 22, 0.7, 0.6); L.fx.estrela(Vector3(x, 3.2, z), c, 8, 0.25); _abala(a, 0.7))
func _sink(_a, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t); t.afunda = true; _forma(Efeitos.F.chao, c, 1.6, func(m: Node3D, k: float, _s): m.position = Vector3(x, 0.24, z); m.scale = Vector3.ONE * (5.5 * sin(k * PI) + 0.01), 5)
func _slam(a: Lutador, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t); var g := atan2(a.x - x, a.z - z); var b := Basis(Vector3.UP, g) * Basis(Vector3.RIGHT, PI / 2)
	L.fx.objeto(_arma(a), 1.3, func(m: Node3D, k: float): var f := minf(1, k * 4.5); m.transform = Transform3D(b * Basis.from_scale(Vector3.ONE * (12.0 if k < 0.8 else 60.0 * (1.001 - k))), Vector3(x, 34 * (1 - f * f) + 13, z)))
	L.depois(0.29, func(): L.fx.anel(x, z, 15, c, 0.6); L.fx.faiscas(Vector3(x, 0.6, z), Color("d9bd88"), 28, 24, 1.0, 0.8); Som.toca("explosao", _v(a)); _abala(a, 1.0))
func _statue(_a, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t); t.parado = true; _tingir(t, c); L.fx.anel(x, z, 7, c, 0.6)
	L.depois(1.7, func(): if t.morto: t.sumiu = true; L.fx.faiscas(Vector3(x, 3, z), c, 36, 16, 0.9, 0.9))
func _freeze(a: Lutador, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t); t.parado = true; _tingir(t, c, 0.85); _forma(Efeitos.F.pedra, c, 0.9, func(m: Node3D, _k, _s): m.position = Vector3(x, 2.8, z); m.scale = Vector3(2.7, 3.7, 2.7); m.rotation.y = 1.0)
	L.depois(0.9, func(): if t.morto: t.sumiu = true; L.fx.faiscas(Vector3(x, 3, z), c, 42, 24, 1.1, 0.8); L.fx.faiscas(Vector3(x, 3, z), Color.WHITE, 14, 20, 0.6, 0.7); Som.toca("gelo", _v(a)); _abala(a, 0.6))
func _fire(a: Lutador, t: Lutador, c: Color, x: float, z: float) -> void:
	Som.toca("fogo", _v(a)); t.some = true; L.fx.pilar(x, z, 2.8, 26, c, 0.9)
	for i in 12: L.depois(i * 0.07, func(): var q := i * 1.9; _forma(Efeitos.F.cone, c if i % 3 else Color("ffe08a"), 0.6, func(m: Node3D, k: float, _s): var r := 2.6 * (1 - k); m.position = Vector3(x + cos(q + k * 3) * r, 1 + k * 11, z + sin(q + k * 3) * r); m.scale = Vector3.ONE * 1.8 * (1.01 - k), 0, 0.7))
func _petals(a: Lutador, t: Lutador, c: Color, x: float, z: float) -> void:
	t.some = true; _quieto(t); L.fx.corte(Vector3(x, 3, z), a.yaw, 11, c)
	for i in 8: L.depois(i * 0.1, func(): var q := i * 0.8; L.fx.faiscas(Vector3(x + cos(q) * 3, 1 + i * 0.9, z + sin(q) * 3), c if i % 3 else Color.WHITE, 9, 8, 0.6, 1.4, 2))
func _beam(_a, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t); t.vy = 14; t.some = true; L.fx.anel(x, z, 13, c, 0.7)
	for i in 3: L.depois(i * 0.16, func(): L.fx.pilar(x, z, 4.5 - i, 60, Color.WHITE if i == 1 else c, 0.7))
func _bolt(a: Lutador, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t)
	for i in 5: L.depois(i * 0.13, func(): L.fx.raio(x + (randf_range(-3, 3) if i else 0.0), z + (randf_range(-3, 3) if i else 0.0), Color.WHITE if i % 2 else c); L.fx.anel(x, z, 5 + i, c, 0.3); Som.toca("raio", _v(a, 0.7)); _abala(a, 0.6))
	L.depois(0.3, func(): if t.morto: _tingir(t, Color("2a2226")))
func _hole(_a, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t); t.some = true; t.gira = 20; var o := Vector3(x, 3.4, z)
	_forma(Efeitos.F.bola, Color("0c0814"), 1.2, func(m: Node3D, k: float, _s): m.position = o; m.scale = Vector3.ONE * (4.4 * sin(k * PI) + 0.01), 0, 0.0)
	for i in 3: _forma(Efeitos.F.chao, c, 1.2, func(m: Node3D, k: float, _s): m.transform = Transform3D(Basis.from_euler(Vector3(0.4 + i * 0.5, k * 9, i)) * Basis.from_scale(Vector3.ONE * ((8 - i) * (1.01 - k))), o), 2)
func _moon(_a, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t); var g := L.cam.yaw; var f := Vector3(sin(g), 0, cos(g)); var d := Vector3(cos(g), 0, -sin(g)); var o := Vector3(x, 0, z)
	_forma(Efeitos.F.placa, c, 1.4, func(m: Node3D, k: float, s: ShaderMaterial): m.position = o + f * 7 + Vector3(0, 9 + k * 3, 0); m.scale = Vector3.ONE * (9 * minf(1, k * 5) + 0.01); s.set_shader_parameter("alfa", minf(1, (1 - k) * 4)), 8, 0.2)
	for i in [-1, 1]: _forma(Efeitos.F.chao, Color.WHITE, 0.7, func(m: Node3D, k: float, _s): m.transform = Transform3D(Basis(Vector3.UP, k * 14).scaled(Vector3.ONE * 4.5), o + d * i * 12 * (1 - k * 2) + Vector3(0, 3.4, 0)), 7)
func _planets(a: Lutador, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t); t.vy = 12; var cs := [Color("e0a860"), c, Color("7ac0e0"), Color.WHITE, c, Color("d86a5a")]
	for i in 6: _forma(Efeitos.F.bola, cs[i], 1.0, func(m: Node3D, k: float, _s): var q := i * TAU / 6 + k * 8; var r := 9 * (1 - k * k); m.position = Vector3(x + cos(q) * r, 4 + sin(q * 2) * r * 0.2, z + sin(q) * r); m.scale = Vector3.ONE * (0.7 + i * 0.16), 0, 0.0)
	L.depois(1.0, func(): t.sumiu = t.morto; L.fx.clarao(Vector3(x, 4, z), Color.WHITE, 14, 0.4); L.fx.faiscas(Vector3(x, 4, z), c, 42, 30, 1.0, 0.8); Som.toca("explosao", _v(a)); _abala(a, 1.0))
func _swords(a: Lutador, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t); t.parado = true; var o := Vector3(x, 0, z)
	for i in 7:
		var q := i * TAU / 7; var d := Vector3(cos(q), 0, sin(q))
		L.fx.objeto(_arma(a), 1.3, func(m: Node3D, k: float): var f := 0.0 if k < 0.35 else minf(1, (k - 0.35) * 6); var p := o + d * (11 - f * 7.5) + Vector3(0, 9 - f * 6, 0); m.transform = Transform3D(Basis.IDENTITY, p).looking_at(o + Vector3(0, 2.5, 0), Vector3.UP, true).scaled_local(Vector3.ONE * (3 * minf(1, k * 6) * minf(1, (1 - k) * 5) + 0.01)))
	L.depois(0.66, func(): L.fx.anel(x, z, 9, c); L.fx.faiscas(Vector3(x, 3, z), c, 26, 18, 0.7); t.parado = false; Som.toca("quebra", _v(a)); _abala(a, 0.6))
func _flock(_a, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t); t.vy = 30; t.some = true
	for i in 16: _forma(Efeitos.F.cone, c if i % 4 else Color.WHITE, 1.5, func(m: Node3D, k: float, _s): var q := i * 0.8 + k * 9; var r := 2 + sin(i) * 1.2 + k * 3; m.transform = Transform3D(Basis.from_euler(Vector3(PI / 2, -q, sin(k * 60 + i) * 0.8)) * Basis.from_scale(Vector3(1.0, 0.8, 0.22)), Vector3(x + cos(q) * r, 1 + k * 24 + (i % 5) * 0.9, z + sin(q) * r)), 0, 0.1)
func _dragon(_a, t: Lutador, c: Color, x: float, z: float) -> void:
	t.vx = 0; t.vz = 0; t.vy = 46
	for i in 20: _forma(Efeitos.F.bola if i else Efeitos.F.cone, Color.WHITE if i % 5 == 4 else c, 1.5, func(m: Node3D, k: float, _s): var u := k * 1.35 - i * 0.022; var q := u * 11; var r := 5 * (1 - u * 0.5); m.visible = u > 0; m.position = Vector3(x + cos(q) * r, u * 30, z + sin(q) * r); m.rotation = Vector3(0, -q, 0.0 if i else -1.0); m.scale = Vector3.ONE * (1.35 - i * 0.05 if i else 2.0), 0, 0.2)
func _wave(a: Lutador, t: Lutador, c: Color, x: float, z: float) -> void:
	var g := atan2(x - a.x, z - a.z); var s := sin(g); var o := cos(g); t.vx = s * 60; t.vz = o * 60; t.vy = 10
	for i in range(-4, 5): _forma(Efeitos.F.cone, c if i % 2 else Color("e8f8ff"), 1.1, func(m: Node3D, k: float, _s): var d := -6 + k * 34; m.position = Vector3(x + s * d + o * i * 1.9, 1.6 * sin(k * PI) + 1, z + o * d - s * i * 1.9); m.rotation = Vector3(0.6, g, 0); m.scale = Vector3(1.9, 2.6 * sin(k * PI) + 0.01, 1.9), 0, 0.2)
func _tent(_a, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t); t.afunda = true
	for i in 6: for j in 6: _forma(Efeitos.F.bola, c, 1.4, func(m: Node3D, k: float, _s): var q := i * TAU / 6 + j * 0.1; var u := sin(k * PI); var r := 5 - j * j * 0.16 * u; m.position = Vector3(x + cos(q) * r, j * 1.3 * u, z + sin(q) * r); m.scale = Vector3.ONE * ((1.4 - j * 0.17) * u + 0.01), 0, 0.0)
func _rocks(a: Lutador, t: Lutador, c: Color, x: float, z: float) -> void:
	t.vx = 0; t.vz = 0; t.vy = 34; _abala(a, 0.8); Som.toca("explosao", _v(a, 0.8))
	for i in 10: _forma(Efeitos.F.cone, c if i % 3 else Color.WHITE, 1.4, func(m: Node3D, k: float, _s): var q := i * 2.4; var r := 1 + i * 0.5; var u := minf(1, k * 9) * minf(1, (1 - k) * 5); m.position = Vector3(x + cos(q) * r, u * 2.2 - 1, z + sin(q) * r); m.rotation = Vector3(sin(q) * 0.35, 0, -cos(q) * 0.35); m.scale = Vector3(0.9, 2.4 * u + 0.01, 0.9), 0, 0.0)
func _giant(a: Lutador, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t); t.afunda = true; var y := a.yaw; var o := a.pos()
	L.fantasma(a, c, 1.2, func(m: Node3D, k: float, s: ShaderMaterial): m.transform = Transform3D(Basis(Vector3.UP, y).scaled(Vector3.ONE * (4 * minf(1, k * 6) + 0.01)), o + Vector3(0, (1 - minf(1, k * 4)) * 14, 0)); s.set_shader_parameter("alfa", 0.7 * minf(1, (1 - k) * 4)))
	L.depois(0.3, func(): L.fx.anel(x, z, 18, c, 0.7); L.fx.faiscas(Vector3(x, 0.5, z), Color("d9bd88"), 32, 26, 1.1, 0.8); Som.toca("explosao", _v(a)); _abala(a, 1.2))
func _clones(a: Lutador, t: Lutador, c: Color, x: float, z: float) -> void:
	_quieto(t); t.parado = true
	for i in 4:
		var q := i * TAU / 4 + 0.5
		L.fantasma(a, c, 1.0, func(m: Node3D, k: float, _s): var r := 8.0 if k < 0.4 else 8 - minf(1, (k - 0.4) * 5) * 14; m.transform = Transform3D(Basis(Vector3.UP, atan2(-cos(q), -sin(q))).scaled(Vector3.ONE * (minf(1, k * 8) * minf(1, (1 - k) * 5) + 0.01)), Vector3(x + cos(q) * r, 0, z + sin(q) * r)))
		L.depois(0.5 + i * 0.06, func(): L.fx.corte(Vector3(x, 2 + i * 0.4, z), q, 8, c, randf_range(-1, 1)); Som.toca("corte", _v(a)))
	L.depois(0.75, func(): t.parado = false; t.vy = 26; L.fx.faiscas(Vector3(x, 3, z), c, 26, 20, 0.7))
func _flag(a: Lutador, _t, c: Color, x: float, z: float) -> void:
	var g := atan2(a.x - x, a.z - z); var b := Malha.new().torno([Vector2(0.2, 0), Vector2(0.18, 13)], Malha.em(0, 0, 0, -PI / 2), Color("5d3b2a"), 8).caixa(Vector3(4, 6.5, 0.14), Malha.em(2.1, 9, 0), c, 0.1).caixa(Vector3(1.8, 1.8, 0.2), Malha.em(2.1, 9.6, 0), Color("fbf1de"), 0.2).pronta()
	var m := MeshInstance3D.new(); m.mesh = b; m.material_override = Corpo.material()
	L.fx.objeto(m, 2.0, func(n: Node3D, k: float): var f := minf(1, k * 7); n.transform = Transform3D(Basis(Vector3.UP, g + sin(k * 14) * 0.06).scaled(Vector3.ONE * (minf(1, (1 - k) * 6) + 0.01)), Vector3(x + cos(g) * 3.2, 22 * (1 - f), z - sin(g) * 3.2)))
	L.depois(0.29, func(): L.fx.anel(x, z, 10, c, 0.5); Som.toca("pancada", _v(a)); _abala(a, 0.6))
func _dark(a: Lutador, t: Lutador, c: Color, _x, _z) -> void: if a.eu or t.eu: L.escurecer.emit(c)
