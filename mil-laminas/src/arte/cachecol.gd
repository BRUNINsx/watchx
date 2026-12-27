class_name Cachecol
extends MeshInstance3D
## As duas pontas do cachecol do jogador, balançando com o movimento (corda simples de seis nós por ponta).

const N := 6
var f: Lutador
var _p: PackedVector3Array = []
var _v: PackedVector3Array = []
var _m := ImmediateMesh.new()
var _t := 0.0


func _init(l: Lutador) -> void:
	f = l; mesh = _m; top_level = true; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 1.0; m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED; material_override = m
	_p.resize(N * 2); _v.resize(N * 2); custom_aabb = AABB(Vector3(-900, -20, -900), Vector3(1800, 200, 1800))


func passo(dt: float, cor: Color) -> void:
	_t += dt; _m.clear_surfaces(); visible = f.no.visible and Salvo.look.scarf == 1
	if not visible or dt <= 0: return
	global_transform = Transform3D.IDENTITY
	var sk := f.corpo.sk; var pes := sk.global_transform * sk.get_bone_global_pose(5); var tras := -(f.no.global_basis.z).normalized(); var lado := f.no.global_basis.x.normalized(); var e := f.tam
	for c in 2:
		var anc := pes.origin + tras * 0.34 * e + lado * (0.2 if c else -0.2) * e; var o := c * N
		if _p[o].distance_to(anc) > 6: for i in N: _p[o + i] = anc + tras * i * 0.3; _v[o + i] = Vector3.ZERO
		_p[o] = anc
		for i in range(1, N):
			var vento := tras * (3.0 + 1.5 * sin(_t * 3 + c)) + lado * sin(_t * 5 + i * 0.9 + c * 2) * 3.5
			_v[o + i] = (_v[o + i] + (Vector3(0, -13, 0) + vento) * dt) * exp(-3.4 * dt); var ant := _p[o + i]; var novo := ant + _v[o + i] * dt
			var d := novo - _p[o + i - 1]; novo = _p[o + i - 1] + d.normalized() * 0.46 * e
			var dd := novo - f.no.global_position; dd.y = 0
			if not f.morto and dd.dot(tras) < 0.45 * e: novo += tras * (0.45 * e - dd.dot(tras))  # não entra nas costas de quem está de pé
			novo = _p[o + i - 1] + (novo - _p[o + i - 1]).limit_length(0.5 * e)
			novo.y = maxf(novo.y, 0.15); _v[o + i] = ((novo - ant) / dt).limit_length(60); _p[o + i] = novo
		_m.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in N:
			var q := cor if i < N - 1 else cor.lightened(0.25); var w := lado * (0.11 + 0.022 * i) * e
			for k in [-1, 1]: _m.surface_set_color(q); _m.surface_set_normal((tras + Vector3.UP * 0.6).normalized()); _m.surface_add_vertex(_p[o + i] + w * k)
		_m.surface_end()
