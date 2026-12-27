class_name Rastro
extends MeshInstance3D
## A fita de luz que segue a lâmina de verdade durante o golpe, ligando a base e a ponta de cada quadro.

const VIDA := 0.15
var f: Lutador
var esq := false
var _l: Array = []  ## [base, ponta, idade]
var _m := ImmediateMesh.new()
static var _mat: StandardMaterial3D


func _init(l: Lutador, e: bool) -> void:
	f = l; esq = e; mesh = _m; top_level = true; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; custom_aabb = AABB(Vector3(-900, -50, -900), Vector3(1800, 300, 1800))
	if _mat == null: _mat = StandardMaterial3D.new(); _mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _mat.vertex_color_use_as_albedo = true; _mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _mat.cull_mode = BaseMaterial3D.CULL_DISABLED; _mat.disable_fog = true
	material_override = _mat


func passo(dt: float, ativo: bool, cor: Color) -> void:
	if _l.is_empty() and not ativo: return
	for q in _l: q[2] += dt
	while not _l.is_empty() and _l[0][2] > VIDA: _l.pop_front()
	if ativo:
		var q := f.corpo.lamina(esq)
		if not _l.is_empty() and (_l[-1][1] as Vector3).distance_to(q[1]) > 14.0: _l.clear()
		_l.append([q[0], q[1], 0.0])
	_m.clear_surfaces()
	var n := _l.size()
	if n < 3: return
	global_transform = Transform3D.IDENTITY; _m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n - 1:
		var a: Array = _l[maxi(0, i - 1)]; var b: Array = _l[i]; var c: Array = _l[i + 1]; var d: Array = _l[mini(n - 1, i + 2)]
		for s in 4 if i < n - 2 else 5:
			var u := s / 4.0; var v := 1.0 - lerpf(b[2], c[2], u) / VIDA; var k := cor.lerp(Color.WHITE, 0.25 + 0.6 * v * v)
			var p0 := (b[0] as Vector3).cubic_interpolate(c[0], a[0], d[0], u); var p1 := (b[1] as Vector3).cubic_interpolate(c[1], a[1], d[1], u)
			_m.surface_set_color(Color(k, 0.0)); _m.surface_add_vertex(p1.lerp(p0, 0.35 + 0.65 * v)); _m.surface_set_color(Color(k, 0.85 * v * v)); _m.surface_add_vertex(p1)
	_m.surface_end()
