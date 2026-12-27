class_name Efeitos
extends Node3D
## Brilhos, ondas, faíscas e números de dano. Cada efeito é uma malha simples com uma função que o move até sumir.

const N := 420
var nivel := 2
var agora := 0.0
var camera: Camera3D
var _lista: Array[Dictionary] = []
var _mm: MultiMesh
var _mf: ShaderMaterial
var _i := 0
var _num: Array[Label3D] = []
var _nj := 0
var marcas: Marcas
var _pm: MultiMesh; var _pmat: ShaderMaterial; var _pi := 0
const NP := 90
static var _sh: Shader
static var F := {}


func _ready() -> void:
	_sh = load("res://assets/shaders/efeito.gdshader")
	if F.is_empty():
		var p := PlaneMesh.new(); p.size = Vector2(2, 2); F.chao = p
		var q := QuadMesh.new(); q.size = Vector2(2, 2); F.placa = q
		var c := CylinderMesh.new(); c.top_radius = 1; c.bottom_radius = 1; c.height = 1; c.cap_top = false; c.cap_bottom = false; c.radial_segments = 14; c.rings = 0; F.tubo = c
		var b := SphereMesh.new(); b.radius = 1; b.height = 2; b.radial_segments = 14; b.rings = 7; F.bola = b
		F.cone = Malha.new().torno([Vector2(1, -1.2), Vector2(0.0, 1.2)], Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO), Color.WHITE, 6).pronta(false)
		var pe := Color("a29a90"); F.pedra = Malha.new().esfera(Vector3.ONE, Transform3D.IDENTITY, pe, 3, 6).pronta()
		F.tora = Malha.new().torno([Vector2(0.9, -2), Vector2(1, -1.9), Vector2(1, 1.9), Vector2(0.9, 2)], Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO), Color("8a5a30"), 10).pronta()
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_colors = true; _mm.use_custom_data = true
	var l := ArrayMesh.new(); var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 1, 0), Vector3(0.42, 0, 0), Vector3(0, -1, 0), Vector3(-0.42, 0, 0)]); a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3]); l.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_mm.mesh = l; _mm.instance_count = N
	for i in N: _mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, -99, 0))); _mm.set_instance_custom_data(i, Color(0, 0, 0, -99))
	_mf = ShaderMaterial.new(); _mf.shader = load("res://assets/shaders/faiscas.gdshader")
	var m := MultiMeshInstance3D.new(); m.multimesh = _mm; m.material_override = _mf; m.custom_aabb = AABB(Vector3(-900, -50, -900), Vector3(1800, 300, 1800)); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
	marcas = Marcas.new(); add_child(marcas)
	_pm = MultiMesh.new(); _pm.transform_format = MultiMesh.TRANSFORM_3D; _pm.use_colors = true; _pm.use_custom_data = true; _pm.mesh = F.placa; _pm.instance_count = NP; _pmat = ShaderMaterial.new(); _pmat.shader = load("res://assets/shaders/poeira.gdshader")
	for i in NP: _pm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, -99, 0))); _pm.set_instance_custom_data(i, Color(0, 0, 0, -99))
	var po := MultiMeshInstance3D.new(); po.multimesh = _pm; po.material_override = _pmat; po.custom_aabb = m.custom_aabb; po.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(po)
	for i in 18:
		var t := Label3D.new(); t.font = load("res://assets/fontes/dela.woff2"); t.font_size = 64; t.outline_size = 18; t.outline_modulate = Color("241318"); t.billboard = BaseMaterial3D.BILLBOARD_ENABLED; t.no_depth_test = true; t.visible = false; t.render_priority = 5; t.outline_render_priority = 4; add_child(t); _num.append(t); t.set_meta("v", 9.0)


func faiscas(p: Vector3, cor: Color, n := 10, vel := 14.0, tam := 0.5, vida := 0.5, grav := 26.0, rumo := Vector3.ZERO) -> void:
	if nivel == 0: n = ceili(n / 2.5)
	for i in n:
		var a := randf() * TAU; var e := randf_range(-0.2, 1.0)
		_mm.set_instance_transform(_i, Transform3D(Basis.from_scale(Vector3(tam * randf_range(0.5, 1.2), maxf(grav, 0.01) if grav >= 0 else -0.01, vida * randf_range(0.6, 1.0))), p))
		var v := Vector3(cos(a) * randf_range(0.3, 1), e, sin(a) * randf_range(0.3, 1)) * vel
		if rumo != Vector3.ZERO: v = v * 0.45 + rumo * vel * randf_range(0.5, 1.5)  # espirra para o lado do golpe
		_mm.set_instance_custom_data(_i, Color(v.x, v.y + (-grav * 0.4 if grav < 0 else 0.0), v.z, agora)); _mm.set_instance_color(_i, cor)
		_i = (_i + 1) % N


## Nuvenzinhas de poeira que crescem e somem rente ao chão.
func poeira(p: Vector3, n: int, forca := 1.0, cor := Color("e6cfa2")) -> void:
	if nivel == 0: n = ceili(n / 3.0)
	for i in n:
		var a := randf() * TAU; var v := randf_range(2.0, 7.5) * forca
		_pm.set_instance_transform(_pi, Transform3D(Basis.from_scale(Vector3(randf_range(0.7, 1.3) * (0.5 + forca * 0.6), randf_range(0.5, 1.6) * forca + 0.3, randf_range(0.45, 0.85))), p)); _pm.set_instance_custom_data(_pi, Color(cos(a) * v, randf(), sin(a) * v, agora)); _pm.set_instance_color(_pi, cor.darkened(randf() * 0.12)); _pi = (_pi + 1) % NP


## malha com o sombreador de efeitos; passo recebe (nó, idade 0..1, material)
func novo(m: Mesh, cor: Color, vida: float, passo: Callable, tipo := 0, alfa := 1.0, brilho := 0.35) -> MeshInstance3D:
	var i := MeshInstance3D.new(); var s := ShaderMaterial.new(); s.shader = _sh
	s.set_shader_parameter("cor", cor); s.set_shader_parameter("tipo", tipo); s.set_shader_parameter("alfa", alfa); s.set_shader_parameter("brilho", brilho)
	i.mesh = m; i.material_override = s; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i)
	_lista.append({"m": i, "t": 0.0, "v": vida, "f": passo, "s": s}); s.set_shader_parameter("k", 0.0); passo.call(i, 0.0, s); return i


func objeto(n: Node3D, vida: float, passo: Callable) -> Node3D:
	add_child(n); passo.call(n, 0.0); _lista.append({"m": n, "t": 0.0, "v": vida, "f": passo, "s": null}); return n


func limpar() -> void:
	for f in _lista: f.m.queue_free()
	_lista.clear()


func passo(dt: float) -> void:
	agora += dt; _mf.set_shader_parameter("agora", agora); _pmat.set_shader_parameter("agora", agora); marcas.hora(agora)
	for i in range(_lista.size() - 1, -1, -1):
		var f := _lista[i]
		f.t += dt
		var k: float = f.t / f.v
		if k >= 1.0:
			f.m.queue_free(); _lista.remove_at(i); continue
		if f.s != null: f.s.set_shader_parameter("k", k); f.f.call(f.m, k, f.s)
		else: f.f.call(f.m, k)
	for t in _num:
		if t.visible:
			var v: float = t.get_meta("v") + dt; t.set_meta("v", v)
			t.position += (t.get_meta("d") as Vector3) * dt * (1.0 - v) + Vector3(0, dt * (11.0 - 22.0 * v), 0); t.modulate.a = clampf((0.85 - v) * 4.0, 0, 1); t.outline_modulate.a = t.modulate.a
			var e := 1.0 + 1.1 * exp(-v * 16.0) - 0.18 * exp(-v * 9.0) * sin(v * 30.0); t.scale = Vector3.ONE * e
			if v > 0.85: t.visible = false


func numero(p: Vector3, texto: String, cor: Color, grande := false) -> void:
	var t := _num[_nj]; _nj = (_nj + 1) % _num.size()
	t.text = texto; t.modulate = cor; t.position = p + Vector3(randf_range(-1.6, 1.6), randf_range(0, 1.4), 0); t.pixel_size = 0.021 if grande else 0.016; t.set_meta("v", 0.0); t.visible = true; t.set_meta("d", (camera.global_basis.x * randf_range(-3.5, 3.5)) if camera else Vector3.ZERO)


func anel(x: float, z: float, r: float, cor: Color, vida := 0.4, y := 0.25) -> void:
	novo(F.chao, cor, vida, func(m: Node3D, k: float, s: ShaderMaterial): m.position = Vector3(x, y, z); m.scale = Vector3.ONE * (0.2 + r * sqrt(k)); s.set_shader_parameter("alfa", 1.0 - k * k), 2)

func aviso(x: float, z: float, r: float, vida: float, cor := Color("f03020")) -> void:
	novo(F.chao, cor, vida, func(m: Node3D, _k: float, _s): m.position = Vector3(x, 0.2, z); m.scale = Vector3.ONE * r, 6, 0.9, 0.2)

func corte(p: Vector3, yaw: float, r: float, cor: Color, rol := 0.0, lado := 1.0, vida := 0.24) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, rol) * Basis(Vector3.RIGHT, -0.06)
	novo(F.chao, cor, vida, func(m: Node3D, k: float, s: ShaderMaterial): m.transform = Transform3D(b.scaled(Vector3.ONE * r * (0.9 + k * 0.18)), p); s.set_shader_parameter("alfa", 1.0 - smoothstep(0.55, 1.0, k)); s.set_shader_parameter("sentido", lado), 1, 1.0, 0.25)

func pilar(x: float, z: float, r: float, h: float, cor: Color, vida := 0.45) -> void:
	novo(F.tubo, cor, vida, func(m: Node3D, k: float, s: ShaderMaterial): m.position = Vector3(x, h * 0.5, z); m.scale = Vector3(r * (1 - k * 0.6), h, r * (1 - k * 0.6)); s.set_shader_parameter("alfa", 1.0 - k), 4, 1.0, 0.5)

func linha(p: Vector3, yaw: float, d: float, cor: Color, larg: float, vida := 0.3) -> void:
	var dir := Vector3(sin(yaw), 0, cos(yaw)); var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI / 2)
	novo(F.tubo, cor, vida, func(m: Node3D, k: float, s: ShaderMaterial): m.transform = Transform3D(b * Basis.from_scale(Vector3(larg * (1 - k) + 0.02, d, larg * (1 - k) + 0.02)), p + dir * d * 0.5); s.set_shader_parameter("alfa", 1.0 - k), 0, 1.0, 0.5)

func estrela(p: Vector3, cor: Color, tam: float, vida := 0.14) -> void:
	var g := randf() * 3.0
	novo(F.placa, cor, vida, func(m: Node3D, k: float, s: ShaderMaterial): m.position = p; m.scale = Vector3.ONE * tam * (0.65 + k * 0.7); s.set_shader_parameter("alfa", 1.0 - k * k); s.set_shader_parameter("giro", g), 3, 1.0, 0.5)

func clarao(p: Vector3, cor: Color, tam: float, vida := 0.3) -> void:
	novo(F.placa, cor, vida, func(m: Node3D, k: float, s: ShaderMaterial): m.position = p; m.scale = Vector3.ONE * tam * (0.7 + k * 0.5); s.set_shader_parameter("alfa", 1.0 - k), 8, 1.0, 0.8)

func raio(x: float, z: float, cor: Color, vida := 0.35) -> void:
	var a := Vector3(x + randf_range(-5, 5), 36, z)
	while a.y > 0.0:
		var ny := maxf(0.0, a.y - randf_range(4, 8)); var b := Vector3(x + (randf_range(-3, 3) if ny > 0 else 0.0), ny, z + (randf_range(-2, 2) if ny > 0 else 0.0))
		var meio := (a + b) * 0.5; var d := b - a; var l := d.length(); var base := Basis(Quaternion(Vector3.UP, d.normalized()))
		novo(F.tubo, cor, vida, func(m: Node3D, k: float, s: ShaderMaterial): m.transform = Transform3D(base * Basis.from_scale(Vector3(0.5 * (1 - k) + 0.02, l, 0.5 * (1 - k) + 0.02)), meio); s.set_shader_parameter("alfa", 1.0 - k), 0, 1.0, 0.7)
		a = b
