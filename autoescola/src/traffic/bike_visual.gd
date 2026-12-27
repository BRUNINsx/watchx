class_name BikeVisual
extends Node3D
## Bicicleta urbana montada por código (o catálogo de veículos só tem motores).
## Um desenho para o quadro e um por roda.

const R := 0.335

static var _frame: ArrayMesh
static var _wheel: ArrayMesh

var _wheels: Array[MeshInstance3D] = []


static func create() -> BikeVisual:
	if _frame == null:
		_make()
	var b := BikeVisual.new()
	var f := MeshInstance3D.new()
	f.mesh = _frame
	b.add_child(f)
	for z: float in [-0.53, 0.53]:
		var w := MeshInstance3D.new()
		w.mesh = _wheel
		w.position = Vector3(0, R, z)
		b.add_child(w)
		b._wheels.append(w)
	return b


func roll(dist: float) -> void:
	for w in _wheels:
		w.rotation.x = fmod(w.rotation.x - dist / R, TAU)


static func _make() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := Color("#2b6f9e")
	var steel := Color("#b9bcc0")
	var dark := Color("#1c1d20")
	var bb := Vector3(0, 0.30, 0.10)           # movimento central
	var seat := Vector3(0, 0.86, 0.27)
	var head := Vector3(0, 0.86, -0.34)
	var head_low := Vector3(0, 0.70, -0.39)
	var rear := Vector3(0, R, 0.53)
	var front := Vector3(0, R, -0.53)
	_tube(st, bb, seat, 0.016, paint)
	_tube(st, bb, head_low, 0.019, paint)
	_tube(st, seat - Vector3(0, 0.08, 0.03), head, 0.015, paint)
	_tube(st, head_low, head, 0.018, paint)
	_tube(st, seat, seat + Vector3(0, 0.07, 0.02), 0.012, steel)
	_tube(st, head, head + Vector3(0, 0.14, 0.03), 0.012, steel)
	for sx: float in [-0.05, 0.05]:
		var o := Vector3(sx, 0, 0)
		_tube(st, bb + o * 0.6, rear + o, 0.009, paint)
		_tube(st, seat + o * 0.4 - Vector3(0, 0.08, 0), rear + o, 0.008, paint)
		_tube(st, head_low + o * 0.7, front + o, 0.011, paint)
	var bar := head + Vector3(0, 0.16, 0.08)
	_tube(st, bar - Vector3(0.27, 0, 0), bar + Vector3(0.27, 0, 0), 0.011, steel)
	for s: float in [-1.0, 1.0]:
		_tube(st, bar + Vector3(0.18 * s, 0, 0), bar + Vector3(0.29 * s, 0, 0.01), 0.016, dark)
		var crank := bb + Vector3(0.075 * s, -0.12 * s, 0.10 * s)
		_tube(st, bb, crank, 0.009, steel)
		_tube(st, crank, crank + Vector3(0.085 * s, 0, 0), 0.018, dark)
	_tube(st, seat + Vector3(0, 0.08, -0.12), seat + Vector3(0, 0.085, 0.13), 0.045, dark)
	_tube(st, bb + Vector3(0.05, 0, 0), bb + Vector3(0.058, 0, 0), 0.085, steel, 14)
	st.generate_normals()
	_frame = st.commit()
	_frame.surface_set_material(0, _mat())
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	for i in n:
		var a := _rim(TAU * i / n)
		_tube(st, a * R * 0.955, _rim(TAU * (i + 1) / n) * R * 0.955, 0.017, dark, 5)
		if i % 2 == 0:
			_tube(st, Vector3.ZERO, a * R * 0.93, 0.0022, steel, 3)
	_tube(st, Vector3(-0.045, 0, 0), Vector3(0.045, 0, 0), 0.02, steel)
	st.generate_normals()
	_wheel = st.commit()
	_wheel.surface_set_material(0, _mat())


static func _rim(a: float) -> Vector3:
	return Vector3(0, cos(a), sin(a))


static func _mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.45
	m.metallic = 0.2
	return m


static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r: float, c: Color, sides := 6) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized() * r
	var z := y.cross(x)
	st.set_color(c)
	for i in sides:
		var p := x * cos(TAU * i / sides) + z * sin(TAU * i / sides)
		var q := x * cos(TAU * (i + 1) / sides) + z * sin(TAU * (i + 1) / sides)
		for v: Vector3 in [a + p, b + p, b + q, a + p, b + q, a + q, a, a + p, a + q, b, b + q, b + p]:
			st.add_vertex(v)
