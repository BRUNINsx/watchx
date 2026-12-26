class_name AirFx
extends Node3D
## O ar de cada mapa (folhas, areia, neve, poeira de estádio) e os riscos de
## vento quando o jogador corre muito ou despenca. Uma chamada de desenho cada.

const MAPS := {
	"vila_tombo": {"count": 44, "look": 0, "box": Vector3(24, 10, 24), "wind": Vector3(1.7, -0.45, 0.6), "flutter": 0.9, "size": Vector2(0.07, 0.13),
		"color_a": Color(0.45, 0.56, 0.18, 0.95), "color_b": Color(0.80, 0.55, 0.20, 0.95)},
	"campo_aberto": {"count": 30, "look": 0, "box": Vector3(24, 10, 24), "wind": Vector3(2.2, -0.35, 0.4), "flutter": 0.8, "size": Vector2(0.05, 0.10),
		"color_a": Color(0.50, 0.60, 0.22, 0.95), "color_b": Color(0.74, 0.66, 0.34, 0.95)},
	"sertao": {"count": 240, "look": 2, "box": Vector3(20, 7, 20), "wind": Vector3(6.5, -0.1, 1.6), "flutter": 0.5, "size": Vector2(0.015, 0.035),
		"stretch": Vector3(0.6, 0.0, 0.15), "color_a": Color(0.96, 0.84, 0.62, 0.34), "color_b": Color(0.80, 0.60, 0.38, 0.28)},
	"serra_gelada": {"count": 1000, "look": 1, "box": Vector3(20, 12, 20), "wind": Vector3(0.9, -1.7, 0.35), "flutter": 0.45, "size": Vector2(0.03, 0.075),
		"color_a": Color(1.0, 1.0, 1.0, 0.9), "color_b": Color(0.88, 0.94, 1.0, 0.7)},
	"arena": {"count": 120, "look": 1, "box": Vector3(16, 8, 16), "wind": Vector3(0.35, 0.10, 0.2), "flutter": 1.1, "size": Vector2(0.018, 0.04),
		"color_a": Color(1.0, 0.92, 0.74, 0.5), "color_b": Color(1.0, 0.85, 0.6, 0.32)},
}
const LINES := 90
const LINES_FROM := 11.0         ## m/s; mais que o pique, então só corrida lançada, queda e voo
const LINES_FULL := 30.0

var _weather: MultiMeshInstance3D
var _lines: MultiMeshInstance3D
var _seen := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_weather = _layer()
	_lines = _layer()
	_dress(_lines, {"look": 2, "box": Vector3(8, 8, 8), "wind": Vector3.ZERO, "flutter": 0.0, "size": Vector2(0.012, 0.03),
		"color_a": Color(1, 1, 1, 0.42), "color_b": Color(0.9, 0.96, 1.0, 0.26)})


## Mapa sem receita fica com o ar limpo.
func enter(map: String) -> void:
	var def: Dictionary = MAPS.get(map, {})
	_weather.visible = not def.is_empty()
	if def.is_empty():
		return
	_dress(_weather, def)
	_fill(_weather, int(int(def.count) * Quality.particle_scale()))
	_fill(_lines, int(LINES * Quality.particle_scale()))


func _process(delta: float) -> void:
	var playing := Game.is_playing()
	if not playing:
		_weather.visible = false
		_lines.visible = false
		return
	var target := 0.0
	var v := Vector3.ZERO
	var who := Game.gameplay.player
	# Dentro do carro o para-brisa segura o vento.
	if is_instance_valid(who) and who.mode != Actor.Mode.SEATED:
		v = who.focus_velocity()
		target = clampf((v.length() - LINES_FROM) / (LINES_FULL - LINES_FROM), 0.0, 1.0)
	_seen = lerpf(_seen, target, 1.0 - exp(-delta * 7.0))
	_lines.visible = _seen > 0.02
	if _lines.visible:
		var mat := _lines.material_override as ShaderMaterial
		mat.set_shader_parameter(&"strength", _seen)
		if target > 0.0:
			mat.set_shader_parameter(&"stretch", v.limit_length(40.0) * 0.055)


func _layer() -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = QuadMesh.new()
	node.multimesh.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1500, 4000))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/fx/vento.gdshader")
	node.material_override = mat
	node.visible = false
	add_child(node)
	return node


static func _fill(node: MultiMeshInstance3D, count: int) -> void:
	var mm := node.multimesh
	if mm.instance_count == count:
		return
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)


static func _dress(node: MultiMeshInstance3D, def: Dictionary) -> void:
	for key: String in def:
		if key != "count":
			(node.material_override as ShaderMaterial).set_shader_parameter(key, def[key])
