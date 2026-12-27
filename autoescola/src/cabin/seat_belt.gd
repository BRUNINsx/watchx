class_name SeatBelt
extends Node3D
## Cinto de três pontos: a fita sai da coluna, segue a lingueta que o dedo puxa e,
## ao encaixar no fecho, cruza o peito e o quadril.

const WIDTH := 0.047
const STEPS := 12

var pull := 0.0                    ## 0 recolhido, 1 no fecho.
var latched := false
var _top := Vector3.ZERO
var _anchor := Vector3.ZERO
var _buckle := Vector3.ZERO
var _rest := Vector3.ZERO          ## Onde a lingueta fica pendurada.
var _strap := MeshInstance3D.new()
var _mesh := ImmediateMesh.new()
var _tongue := MeshInstance3D.new()
var _drawn := -1.0
var _chest := Vector3.ZERO


func setup(points: Dictionary, eye: Vector3) -> void:
	name = "Belt"
	_top = CabinState._vec(points.get("top"), eye + Vector3(-0.3, -0.12, 0.28))
	_anchor = CabinState._vec(points.get("anchor"), eye + Vector3(-0.3, -0.85, 0.3))
	_buckle = CabinState._vec(points.get("buckle"), eye + Vector3(0.24, -0.68, 0.18))
	_rest = _top.lerp(_anchor, 0.33) + Vector3(0.015, 0, 0)
	_rest.z = minf(_rest.z, eye.z - 0.06)   # Ao alcance da mão e da vista.
	_strap.mesh = _mesh
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.075, 0.078, 0.085)
	cloth.roughness = 0.75
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_strap.material_override = cloth
	_strap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_strap)
	_tongue.mesh = _tongue_mesh()
	add_child(_tongue)
	var box := MeshInstance3D.new()
	box.mesh = _buckle_mesh()
	add_child(box)
	box.position = _buckle
	refresh(eye)


func tongue_point() -> Vector3:
	return _tongue.position


func buckle_point() -> Vector3:
	return _buckle


## Redesenha só quando algo mudou.
func refresh(eye: Vector3) -> void:
	var key := pull + eye.z * 10.0 + eye.y * 31.0
	if is_equal_approx(key, _drawn):
		return
	_drawn = key
	_chest = eye + Vector3(-0.03, -0.42, -0.02)
	var hand := _rest.bezier_interpolate(_rest + Vector3(0.05, 0.02, -0.22), _buckle + Vector3(-0.1, 0.2, -0.16), _buckle, pull)
	_tongue.position = hand
	_tongue.rotation = Vector3(lerpf(0.0, -0.5, pull), 0, lerpf(0.0, 0.6, pull))
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# Faixa do ombro e faixa do quadril, abauladas pelo corpo.
	_ribbon(_top, hand, Vector3(0, 0, -0.17) * pull, Vector3(0.6, 0.8, 0).normalized())
	_ribbon(_anchor, hand, Vector3(0, 0.05, -0.2) * pull, Vector3(0, 0.95, 0.3).normalized())
	_mesh.surface_end()


func _ribbon(a: Vector3, b: Vector3, bulge: Vector3, side: Vector3) -> void:
	var along := (b - a).normalized()
	var across := (side - along * side.dot(along)).normalized() * WIDTH * 0.5
	var face := along.cross(across).normalized()
	for i in STEPS:
		var t0 := float(i) / STEPS
		var t1 := float(i + 1) / STEPS
		var p0 := a.lerp(b, t0) + bulge * sin(PI * t0)
		var p1 := a.lerp(b, t1) + bulge * sin(PI * t1)
		for p: Vector3 in [p0 - across, p0 + across, p1 + across, p0 - across, p1 + across, p1 - across]:
			_mesh.surface_set_normal(face)
			_mesh.surface_add_vertex(p)


func _tongue_mesh() -> Mesh:
	var st := SurfaceTool.new()
	var plate := BoxMesh.new()
	plate.size = Vector3(0.03, 0.045, 0.003)
	st.append_from(plate, 0, Transform3D(Basis.IDENTITY, Vector3(0, -0.035, 0)))
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.75, 0.76, 0.78)
	steel.metallic = 0.9
	steel.roughness = 0.3
	st.set_material(steel)
	var m := st.commit()
	var grip := SurfaceTool.new()
	var g := BoxMesh.new()
	g.size = Vector3(0.06, 0.032, 0.012)
	grip.append_from(g, 0, Transform3D.IDENTITY)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.05, 0.05, 0.055)
	black.roughness = 0.5
	grip.set_material(black)
	return grip.commit(m)


func _buckle_mesh() -> Mesh:
	var st := SurfaceTool.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.034, 0.075, 0.02)
	st.append_from(b, 0, Transform3D(Basis.IDENTITY, Vector3(0, -0.03, 0)))
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.06, 0.06, 0.065)
	black.roughness = 0.45
	st.set_material(black)
	var m := st.commit()
	var red := SurfaceTool.new()
	var r := BoxMesh.new()
	r.size = Vector3(0.024, 0.006, 0.014)
	red.append_from(r, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.009, 0)))
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.72, 0.06, 0.05)
	red.set_material(paint)
	return red.commit(m)
