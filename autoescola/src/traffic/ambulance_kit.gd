class_name AmbulanceKit
extends RefCounted
## Transforma um furgão em ambulância: faixas vermelhas, cruz e barra de luz que
## pisca. As peças são dois desenhos presos ao corpo.

const SIZE := Vector3(1.99, 2.3, 5.4)

static var _paint: ArrayMesh


static func dress(b: TrafficBody) -> void:
	for v: Node in b.get_children():
		if v.has_method("set_look"):
			v.call("set_look", {"color": "#f4f5f4"})
	var k: Node3D = b.get_node_or_null("Ambulancia")
	if k == null:
		k = Beacon.new()
		k.name = "Ambulancia"
		b.add_child(k)
		var body := MeshInstance3D.new()
		body.mesh = _stripes()
		k.add_child(body)
	k.visible = true


static func undress(b: TrafficBody) -> void:
	var k: Node3D = b.get_node_or_null("Ambulancia")
	if k:
		k.visible = false


static func _stripes() -> ArrayMesh:
	if _paint:
		return _paint
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := SIZE.x * 0.5 + 0.012
	for side: float in [-1.0, 1.0]:
		_plate(st, side * x, Vector2(0.55, 0.98), Vector2(-0.9, 2.45), side)
		_plate(st, side * x, Vector2(1.25, 1.95), Vector2(1.15, 1.35), side)
		_plate(st, side * x, Vector2(1.50, 1.70), Vector2(0.90, 1.60), side)
	st.generate_normals()
	_paint = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#c81e26")
	m.roughness = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint.surface_set_material(0, m)
	return _paint


static func _plate(st: SurfaceTool, x: float, y: Vector2, z: Vector2, side: float) -> void:
	var p := [Vector3(x, y.x, z.x), Vector3(x, y.y, z.x), Vector3(x, y.y, z.y), Vector3(x, y.x, z.y)]
	var order := [0, 1, 2, 0, 2, 3] if side > 0.0 else [0, 2, 1, 0, 3, 2]
	for i: int in order:
		st.add_vertex(p[i])


class Beacon:
	extends Node3D
	## Barra de luz: duas metades que alternam.
	var _mats: Array[StandardMaterial3D] = []
	var _t := 0.0

	func _init() -> void:
		for sx: float in [-0.36, 0.36]:
			var mi := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.62, 0.12, 0.26)
			mi.mesh = box
			mi.position = Vector3(sx, SIZE.y + 0.05, -1.35)
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("#d3121c")
			m.emission_enabled = true
			m.emission = Color("#ff2a30")
			mi.material_override = m
			add_child(mi)
			_mats.append(m)

	func _process(dt: float) -> void:
		if not is_visible_in_tree():
			return
		_t = fmod(_t + dt, 0.6)
		var left := _t < 0.3
		var pulse := fmod(_t, 0.15) < 0.09
		_mats[0].emission_energy_multiplier = 5.0 if left and pulse else 0.1
		_mats[1].emission_energy_multiplier = 5.0 if not left and pulse else 0.1
