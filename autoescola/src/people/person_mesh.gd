class_name PersonMesh
extends RefCounted
## Junta corpo, roupa, cabelo e acessório numa malha só: cada pessoa custa um
## desenho. A cor de cada peça vem por instância (pessoa.gdshader).

const PARTS := "res://assets/people/pecas.res"
const SHADER := "res://src/people/pessoa.gdshader"
const TEX := "res://assets/people/pessoas_cor.webp"
const NORMAL := "res://assets/people/pessoas_normal.webp"
## Erro (m) de cada nível de detalhe da malha perto e longe.
const HI_EDGES := [0.006, 0.014, 0.034]
const LO_EDGES := [0.07, 0.15, 0.4]
const CACHE_MAX := 90

static var _res: Resource
static var _cache := {}
static var _material: ShaderMaterial


static func parts() -> Dictionary:
	if _res == null:
		_res = load(PARTS)
	return _res.get_meta("parts")


static func skin() -> Skin:
	parts()
	return _res.get_meta("skin")


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load(SHADER)
		_material.set_shader_parameter("tex_cor", load(TEX))
		_material.set_shader_parameter("tex_normal", load(NORMAL))
	return _material


## `names`: peças do arquivo; `near`: malha cheia (até uns 14 m) ou leve.
static func build(names: PackedStringArray, near: bool) -> ArrayMesh:
	var key := "|".join(names) + ("+" if near else "-")
	if _cache.has(key):
		return _cache[key]
	var level := "hi" if near else "lo"
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var k := PackedByteArray()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var lods: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for name in names:
		if not parts().has(name):
			push_error("PersonMesh: peça '%s' não existe" % name)
			continue
		var p: Dictionary = parts()[name][level]
		var base := v.size()
		v.append_array(p.v)
		n.append_array(p.n)
		t.append_array(p.t)
		uv.append_array(p.uv)
		uv2.append_array(p.uv2)
		c.append_array(p.c)
		k.append_array(p.k)
		b.append_array(p.b)
		w.append_array(p.w)
		for e in 4:
			var src: PackedInt32Array = p.lods[e]
			var at := lods[e].size()
			lods[e].append_array(src)
			if base > 0:
				var dst := lods[e]
				for i in range(at, dst.size()):
					dst[i] += base
				lods[e] = dst
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TANGENT] = t
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_CUSTOM0] = k
	a[Mesh.ARRAY_BONES] = b
	a[Mesh.ARRAY_WEIGHTS] = w
	a[Mesh.ARRAY_INDEX] = lods[0]
	var edges: Array = HI_EDGES if near else LO_EDGES
	var levels := {}
	var last := lods[0].size()
	for e in 3:
		if lods[e + 1].size() < last:
			last = lods[e + 1].size()
			levels[edges[e]] = lods[e + 1]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], levels,
		Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0, material())
	if _cache.size() >= CACHE_MAX:
		_cache.clear()      # quem está em uso continua vivo no próprio nó
	_cache[key] = mesh
	return mesh
