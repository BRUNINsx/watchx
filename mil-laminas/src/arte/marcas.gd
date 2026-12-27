class_name Marcas
extends MultiMeshInstance3D
## O que fica no chão depois da luta: pegadas, riscos de dash, rachaduras, cortes e queimados. Um anel de cópias; as mais velhas dão lugar às novas.

enum {PE, RISCO, RACHA, CORTE, QUEIMA}
const N := 260
var _i := 0
var _mat := ShaderMaterial.new()


func _init() -> void:
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_colors = true; multimesh.use_custom_data = true
	var p := PlaneMesh.new(); p.size = Vector2(2, 2); multimesh.mesh = p; multimesh.instance_count = N
	_mat.shader = load("res://assets/shaders/marcas.gdshader"); _mat.set_shader_parameter("grao", load("res://assets/tex/grao.png")); _mat.render_priority = -2
	material_override = _mat; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; custom_aabb = AABB(Vector3(-900, -5, -900), Vector3(1800, 20, 1800)); limpar()


func limpar() -> void:
	_i = 0
	for i in N: multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -9, 0))); multimesh.set_instance_custom_data(i, Color(0, -99, 1, 0))


func hora(t: float) -> void: _mat.set_shader_parameter("agora", t)


func por(tipo: int, p: Vector3, yaw: float, tam: Vector2, vida: float, agora: float, cor := Color(0.30, 0.18, 0.10, 0.5), palco := false) -> void:
	if absf(p.x) > 400 and not palco: return  # no palco das cenas não há areia
	multimesh.set_instance_transform(_i, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(tam.x, 1, tam.y)), Vector3(p.x, 0.075 + 0.0002 * _i, p.z)))
	multimesh.set_instance_custom_data(_i, Color(tipo, agora, vida, randf())); multimesh.set_instance_color(_i, cor); _i = (_i + 1) % N
