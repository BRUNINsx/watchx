class_name ExerciseField
extends Node3D
## Cones soltos e marcação de um exercício. Os cones são corpos de verdade: caem,
## rolam e contam como derrubados.

const FALL_ANGLE := 0.6
const PUSHED := 0.35

static var _mesh: ArrayMesh
static var _mat: StandardMaterial3D

var _cones: Array[RigidBody3D] = []
var _home: PackedVector3Array = []
var _strips: Array[MeshInstance3D] = []
var _on: StandardMaterial3D
var _off: StandardMaterial3D


func build(cones: Array, gates: Array, box: Dictionary, ease: float) -> void:
	_on = _paint(Color(1.0, 0.82, 0.1, 0.9))
	_off = _paint(Color(1.0, 1.0, 1.0, 0.35))
	for p: Vector3 in cones:
		_add_cone(p)
	for g: Dictionary in gates:
		_strips.append(_strip(g.pos, g.yaw, Vector2(float(g.width) * ease, 0.18), _off))
	if not box.is_empty():
		_strip(box.pos, box.yaw, Vector2(float(box.width), float(box.len) * ease), _paint(Color(0.2, 0.75, 0.4, 0.22)))


func highlight(i: int) -> void:
	for k in _strips.size():
		_strips[k].material_override = _on if k == i else _off
		_strips[k].visible = k >= i


func fallen() -> int:
	var n := 0
	for i in _cones.size():
		var c := _cones[i]
		if c.global_basis.y.angle_to(Vector3.UP) > FALL_ANGLE or Vector2(c.global_position.x - _home[i].x, c.global_position.z - _home[i].z).length() > PUSHED:
			n += 1
	return n


func _paint(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _strip(pos: Vector3, yaw: float, size: Vector2, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = pos + Vector3.UP * 0.03
	mi.rotation.y = yaw
	return mi


func _add_cone(p: Vector3) -> void:
	var b := RigidBody3D.new()
	b.mass = 1.6
	b.collision_layer = Layers.PROPS
	b.add_to_group(&"treino")       # Cone derrubado conta na aula, não na fiscalização.
	b.collision_mask = Layers.MASK_PROP
	b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	b.center_of_mass = Vector3(0, 0.12, 0)
	b.angular_damp = 0.6
	var cone := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.11
	cyl.height = 0.68
	cone.shape = cyl
	cone.position.y = 0.36
	b.add_child(cone)
	var base := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.36, 0.04, 0.36)
	base.shape = box
	base.position.y = 0.02
	b.add_child(base)
	var mi := MeshInstance3D.new()
	mi.mesh = _cone_mesh()
	mi.material_override = _mat
	b.add_child(mi)
	add_child(b)
	b.position = p + Vector3.UP * 0.01
	_cones.append(b)
	_home.append(p)


## Cone laranja com duas faixas brancas, uma malha só com cor por vértice.
static func _cone_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.roughness = 0.55
	var orange := Color(0.95, 0.33, 0.05)
	var white := Color(0.95, 0.95, 0.95)
	# [altura, raio, cor do trecho acima]
	var rings := [[0.04, 0.14, orange], [0.24, 0.108, white], [0.36, 0.088, orange], [0.46, 0.072, white], [0.56, 0.055, orange], [0.72, 0.028, orange]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	for r in rings.size() - 1:
		for i in n:
			var a := TAU * i / n
			var b := TAU * (i + 1) / n
			var quad := [Vector3(cos(a) * rings[r][1], rings[r][0], sin(a) * rings[r][1]), Vector3(cos(b) * rings[r][1], rings[r][0], sin(b) * rings[r][1]),
				Vector3(cos(b) * rings[r + 1][1], rings[r + 1][0], sin(b) * rings[r + 1][1]), Vector3(cos(a) * rings[r + 1][1], rings[r + 1][0], sin(a) * rings[r + 1][1])]
			var na := Vector3(cos(a), 0.17, sin(a)).normalized()
			var nb := Vector3(cos(b), 0.17, sin(b)).normalized()
			var normals := [na, nb, nb, na]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(rings[r][2])
				st.set_normal(normals[k])
				st.add_vertex(quad[k])
	st.set_smooth_group(-1)
	var box := BoxMesh.new()
	box.size = Vector3(0.36, 0.04, 0.36)
	var arr := box.get_mesh_arrays()
	for k: int in arr[Mesh.ARRAY_INDEX]:
		st.set_color(Color(0.1, 0.1, 0.1))
		st.set_normal(arr[Mesh.ARRAY_NORMAL][k])
		st.add_vertex(arr[Mesh.ARRAY_VERTEX][k] + Vector3(0, 0.02, 0))
	_mesh = st.commit()
	return _mesh
