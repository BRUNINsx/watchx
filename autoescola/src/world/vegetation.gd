class_name Vegetation
extends Node3D
## Árvores em três níveis encadeados: copa inteira perto (MultiMesh por espécie), copa
## simples fundida por bloco à média distância, e blocos grandes fundidos ao longe. Um
## nível só aparece quando o de cima some (visibility_parent), sem buraco nem sobra.

const MODELOS := "res://assets/world/arvores.glb"
const FOLHA := preload("res://src/world/folhagem.gdshader")
const BLOCO := 80.0
const TROCA := 70.0
const MATA := 1500                   ## Com mais árvores que isto, blocos maiores: menos desenhos.
const JUNTA := 3                     ## Bloco grande = 3 x 3 blocos.

var _mat := ShaderMaterial.new()


## arvores = [[x, y, z, giro, escala, tipo], ...]
func setup(arvores: Array, _cenario: ShaderMaterial) -> void:
	var malhas := {}
	var cena: Node = (load(MODELOS) as PackedScene).instantiate()
	for n: Node in cena.find_children("*", "MeshInstance3D", true, false):
		malhas[String(n.name)] = (n as MeshInstance3D).mesh
	cena.free()
	_mat.shader = FOLHA
	_mat.set_shader_parameter(&"folhas", load("res://assets/world/folhas.webp"))
	var bloco := BLOCO if arvores.size() < MATA else 144.0
	var troca := TROCA if arvores.size() < MATA else 100.0
	var grandes := {}                ## bloco grande -> {bloco -> {tipo -> árvores}}
	for a: Array in arvores:
		var k := Vector2i(floori(a[0] / bloco), floori(a[2] / bloco))
		var g := Vector2i(floori(float(k.x) / JUNTA), floori(float(k.y) / JUNTA))
		var tipos: Dictionary = (grandes.get_or_add(g, {}) as Dictionary).get_or_add(k, {})
		(tipos.get_or_add(a[5], []) as Array).append(a)
	for g: Vector2i in grandes:
		var todas: Array = []
		for k: Vector2i in grandes[g]:
			for t: String in grandes[g][k]:
				todas.append_array(grandes[g][k][t])
		var longe := _fundida(todas, malhas, bloco * JUNTA * 0.72 + troca)
		for k: Vector2i in grandes[g]:
			var do_bloco: Array = []
			for t: String in grandes[g][k]:
				do_bloco.append_array(grandes[g][k][t])
			var meio := _fundida(do_bloco, malhas, troca)
			meio.visibility_parent = meio.get_path_to(longe)
			for t: String in grandes[g][k]:
				var perto := _perto(grandes[g][k][t], malhas[t])
				perto.visibility_parent = perto.get_path_to(meio)


func _pose(a: Array, centro: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, a[3]).scaled(Vector3.ONE * float(a[4])), Vector3(a[0], a[1], a[2]) - centro)


func _centro(lista: Array) -> Vector3:
	var c := Vector3.ZERO
	for a: Array in lista:
		c += Vector3(a[0], a[1], a[2]) / lista.size()
	return c


func _poe(mi: GeometryInstance3D, centro: Vector3) -> void:
	mi.position = centro
	mi.material_override = _mat
	mi.layers = WorldMap.CAMADA
	add_child(mi)


func _perto(lista: Array, malha: Mesh) -> MultiMeshInstance3D:
	var centro := _centro(lista)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malha
	mm.instance_count = lista.size()
	for i in lista.size():
		mm.set_instance_transform(i, _pose(lista[i], centro))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	_poe(mi, centro)
	return mi


## Copas simples de todas as espécies numa malha só, vista a partir de `desde` metros.
func _fundida(lista: Array, malhas: Dictionary, desde: float) -> MeshInstance3D:
	var centro := _centro(lista)
	var junta := []
	junta.resize(Mesh.ARRAY_MAX)
	junta[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	junta[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	junta[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	junta[Mesh.ARRAY_COLOR] = PackedColorArray()
	junta[Mesh.ARRAY_INDEX] = PackedInt32Array()
	var lidas := {}
	for a: Array in lista:
		var tipo: String = a[5]
		if not lidas.has(tipo):
			lidas[tipo] = (malhas[tipo + "_longe"] as Mesh).surface_get_arrays(0)
		var de: Array = lidas[tipo]
		var base: int = junta[Mesh.ARRAY_VERTEX].size()
		junta[Mesh.ARRAY_VERTEX].append_array(_pose(a, centro) * (de[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		junta[Mesh.ARRAY_NORMAL].append_array(Transform3D(Basis(Vector3.UP, a[3]), Vector3.ZERO) * (de[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		junta[Mesh.ARRAY_TEX_UV].append_array(de[Mesh.ARRAY_TEX_UV])
		junta[Mesh.ARRAY_COLOR].append_array(de[Mesh.ARRAY_COLOR])
		for i: int in de[Mesh.ARRAY_INDEX]:
			junta[Mesh.ARRAY_INDEX].append(base + i)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, junta)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_begin = desde
	_poe(mi, centro)
	return mi
