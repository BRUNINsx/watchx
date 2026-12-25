class_name CurveTube
extends MeshInstance3D
## Tubo curvo barato: uma malha e um material para todas as cordas e feixes.

const RINGS := 14
const SIDES := 6

static var _mesh: ArrayMesh
static var _material: ShaderMaterial


static func create(color: Color, radius: float, glow := 0.0, stripes := 0.0) -> CurveTube:
	var t := CurveTube.new()
	t.mesh = _shared_mesh()
	t.material_override = _material
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	t.top_level = true
	t.set_instance_shader_parameter(&"tint", color)
	t.set_instance_shader_parameter(&"radius", radius)
	t.set_instance_shader_parameter(&"glow", glow)
	t.set_instance_shader_parameter(&"stripes", stripes)
	return t


## Curva de `a` até `b` puxada para `ctrl` (coordenadas do mundo).
func set_curve(a: Vector3, ctrl: Vector3, b: Vector3) -> void:
	set_instance_shader_parameter(&"p0", a)
	set_instance_shader_parameter(&"p1", ctrl)
	set_instance_shader_parameter(&"p2", b)
	# A malha não sai da origem: o descarte por câmera precisa da caixa real.
	custom_aabb = AABB(a, Vector3.ZERO).expand(ctrl).expand(b).grow(0.3)


func set_tint(color: Color) -> void:
	set_instance_shader_parameter(&"tint", color)


static func _shared_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	_material = ShaderMaterial.new()
	_material.shader = load("res://src/sandbox/fx/curve_tube.gdshader")
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for r in RINGS + 1:
		for s in SIDES + 1:
			var angle := TAU * s / SIDES
			verts.append(Vector3(cos(angle), sin(angle), float(r) / RINGS))
			uvs.append(Vector2(float(s) / SIDES, float(r) / RINGS))
	var row := SIDES + 1
	for r in RINGS:
		for s in SIDES:
			var i := r * row + s
			index.append_array([i, i + 1, i + row, i + 1, i + row + 1, i + row])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _mesh
