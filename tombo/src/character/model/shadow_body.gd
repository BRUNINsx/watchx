class_name ShadowBody
extends RefCounted
## Corpo simplificado que só projeta sombra: junta as peças vestidas numa malha
## só, com o LOD que o importador já gerou. Sem isto cada voluntário custa oito
## desenhos e ~10 mil triângulos por cascata de sombra.

## Erro aceito na silhueta (m) e quanto o corpo encolhe para não sombrear a
## própria roupa.
const ERROR := 0.042
const SHRINK := 0.014
const CACHE_MAX := 24

static var _parts := {}      # Mesh -> {v, b, w, i}
static var _bodies := {}     # ids das malhas -> ArrayMesh
static var _material: StandardMaterial3D


static func mesh_for(meshes: Array[Mesh]) -> ArrayMesh:
	var key := ""
	for m in meshes:
		key += str(m.get_instance_id()) + " "
	if _bodies.has(key):
		return _bodies[key]
	var verts := PackedVector3Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var index := PackedInt32Array()
	for m in meshes:
		var p := _part(m)
		var base := verts.size()
		verts.append_array(p.v)
		bones.append_array(p.b)
		weights.append_array(p.w)
		for i: int in p.i:
			index.append(base + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	out.surface_set_material(0, _material)
	if _bodies.size() >= CACHE_MAX:
		_bodies.clear()      # quem está em uso continua vivo no próprio nó
	_bodies[key] = out
	return out


static func release() -> void:
	_parts.clear()
	_bodies.clear()
	_material = null


static func _part(m: Mesh) -> Dictionary:
	if _parts.has(m):
		return _parts[m]
	var a := m.surface_get_arrays(0)
	var src: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var bones := PackedInt32Array(a[Mesh.ARRAY_BONES])
	var weights := PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS])
	var v := PackedVector3Array()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var index := PackedInt32Array()
	var renamed := {}
	for i in _lod_index(m, a[Mesh.ARRAY_INDEX], src.size()):
		if not renamed.has(i):
			renamed[i] = renamed.size()
			v.append(src[i] - normals[i] * SHRINK)
			b.append_array(bones.slice(i * 4, i * 4 + 4))
			w.append_array(weights.slice(i * 4, i * 4 + 4))
		index.append(renamed[i])
	_parts[m] = {"v": v, "b": b, "w": w, "i": index}
	return _parts[m]


## O LOD mais leve dentro do erro aceito.
static func _lod_index(m: Mesh, full: PackedInt32Array, vertex_count: int) -> PackedInt32Array:
	var best := PackedByteArray()
	for lod: Dictionary in RenderingServer.mesh_get_surface(m.get_rid(), 0).get("lods", []):
		if float(lod.edge_length) <= ERROR:
			best = lod.index_data
	if best.is_empty():
		return full
	if vertex_count > 65535:
		return best.to_int32_array()
	var out := PackedInt32Array()
	for i in best.size() / 2:
		out.append(best.decode_u16(i * 2))
	return out
