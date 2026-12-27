class_name PersonBuilder
extends RefCounted
## Monta a malha de uma pessoa a partir de tubos e elipsoides presos a ossos.

enum { SKIN, HAIR, TOP, LEGS, FEET, PLAIN }

var fine := true                    ## false = versão de longe, com menos lados.
var _pos := PackedVector3Array()
var _nor := PackedVector3Array()
var _uv := PackedVector2Array()
var _col := PackedColorArray()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _idx := PackedInt32Array()


## Anel: [centro, meia largura, meia profundidade, osso, outro osso, peso do outro].
## `axis`: 0 = anéis deitados (membros em pé), 1 = anéis de frente (sapato).
func tube(rings: Array, group: int, sides: int, tint := Color.WHITE, axis := 0, square := 1.0) -> void:
	var n := sides if fine else maxi(4, sides / 2 + 1)
	var first := _pos.size()
	for r: Array in rings:
		for i in n:
			var a := TAU * (i + 0.5) / n
			var u := signf(cos(a)) * pow(absf(cos(a)), square) * float(r[1])
			var w := signf(sin(a)) * pow(absf(sin(a)), square) * float(r[2])
			_vertex(r[0] + (Vector3(u, 0, w) if axis == 0 else Vector3(u, w, 0)), group, tint, r[3], r[4], r[5])
	var from := _idx.size()
	for k in rings.size() - 1:
		for i in n:
			var p := first + k * n + i
			var q := first + k * n + (i + 1) % n
			_quad(p, q, q + n, p + n)
	for end: int in [0, rings.size() - 1]:
		var r: Array = rings[end]
		_vertex(r[0], group, tint, r[3], r[4], r[5])
		var mid := _pos.size() - 1
		for i in n:
			var p := first + end * n + i
			var q := first + end * n + (i + 1) % n
			if end == 0:
				_idx.append_array([mid, q, p])
			else:
				_idx.append_array([mid, p, q])
	_close(from, first, (rings[0][0] + rings[-1][0]) * 0.5)


## Elipsoide ou pedaço dele. `lon` em volta (0 = frente), `lat` de baixo para cima.
func ball(center: Vector3, radii: Vector3, bone: int, group: int, tint := Color.WHITE, lon := Vector2(-PI, PI), lat := Vector2(-PI / 2, PI / 2), cuts := Vector2i(10, 6)) -> void:
	var nu := cuts.x if fine else maxi(4, cuts.x / 2)
	var nv := cuts.y if fine else maxi(3, cuts.y / 2)
	var first := _pos.size()
	for j in nv + 1:
		var t := lerpf(lat.x, lat.y, float(j) / nv)
		for i in nu + 1:
			var a := lerpf(lon.x, lon.y, float(i) / nu)
			_vertex(center + Vector3(sin(a) * cos(t), sin(t), -cos(a) * cos(t)) * radii, group, tint, bone, bone, 0.0)
	var from := _idx.size()
	for j in nv:
		for i in nu:
			var p := first + j * (nu + 1) + i
			_quad(p, p + 1, p + nu + 2, p + nu + 1)
	_close(from, first, center)


func _vertex(p: Vector3, group: int, tint: Color, a: int, b: int, w: float) -> void:
	_pos.append(p)
	_nor.append(Vector3.ZERO)
	_uv.append(Vector2(group, 0))
	_col.append(tint.srgb_to_linear() if group == PLAIN else tint)
	_bones.append_array([a, b, 0, 0])
	_weights.append_array([1.0 - w, w, 0.0, 0.0])


func _quad(a: int, b: int, c: int, d: int) -> void:
	_idx.append_array([a, b, c, a, c, d])


## Vira a peça para fora e soma as normais das faces em cada ponto.
func _close(from: int, first: int, center: Vector3) -> void:
	var out := 0.0
	for i in range(from, _idx.size(), 3):
		var p := _pos[_idx[i]]
		var face := (_pos[_idx[i + 2]] - p).cross(_pos[_idx[i + 1]] - p)
		out += face.dot(p - center)
	for i in range(from, _idx.size(), 3):
		if out < 0.0:
			var keep := _idx[i + 1]
			_idx[i + 1] = _idx[i + 2]
			_idx[i + 2] = keep
		var p := _pos[_idx[i]]
		var face := (_pos[_idx[i + 2]] - p).cross(_pos[_idx[i + 1]] - p)
		for k in 3:
			_nor[_idx[i + k]] += face
	for i in range(first, _pos.size()):
		_nor[i] = _nor[i].normalized() if _nor[i].length_squared() > 0.0 else (_pos[i] - center).normalized()


func finish(mat: Material) -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _pos
	data[Mesh.ARRAY_NORMAL] = _nor
	data[Mesh.ARRAY_TEX_UV] = _uv
	data[Mesh.ARRAY_COLOR] = _col
	data[Mesh.ARRAY_BONES] = _bones
	data[Mesh.ARRAY_WEIGHTS] = _weights
	data[Mesh.ARRAY_INDEX] = _idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_material(0, mat)
	return mesh
