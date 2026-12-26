class_name ShadowBody
extends RefCounted
## Corpo simplificado que só projeta sombra: junta numa malha só as cascas leves
## de cada peça vestida (malhas "sombra_*" do GLB, feitas em art_src/character/sombra.py).
## Sem isto cada voluntário custa oito desenhos e ~17 mil triângulos por cascata de sombra.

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
	if not _parts.has(m):
		var a := m.surface_get_arrays(0)
		_parts[m] = {
			"v": a[Mesh.ARRAY_VERTEX], "b": PackedInt32Array(a[Mesh.ARRAY_BONES]),
			"w": PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS]), "i": a[Mesh.ARRAY_INDEX],
		}
	return _parts[m]
