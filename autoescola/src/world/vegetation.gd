class_name Vegetation
extends Node3D
## Árvores em MultiMesh por bloco: copa inteira perto, copa simples longe.

const MODELOS := "res://assets/world/arvores.glb"
const FOLHA := preload("res://src/world/folhagem.gdshader")
const BLOCO := 80.0
const TROCA := 70.0
const MATA := 1500                   ## Com mais árvores que isto, blocos maiores: menos desenhos.

var _perto: Array[MultiMeshInstance3D] = []


## arvores = [[x, y, z, giro, escala, tipo], ...]
func setup(arvores: Array, _cenario: ShaderMaterial) -> void:
	var malhas := {}
	var cena: Node = (load(MODELOS) as PackedScene).instantiate()
	for n: Node in cena.find_children("*", "MeshInstance3D", true, false):
		malhas[String(n.name)] = (n as MeshInstance3D).mesh
	cena.free()
	var mat := ShaderMaterial.new()
	mat.shader = FOLHA
	mat.set_shader_parameter(&"folhas", load("res://assets/world/folhas.webp"))
	var bloco := BLOCO if arvores.size() < MATA else 144.0
	var troca := TROCA if arvores.size() < MATA else 100.0
	var grupos := {}
	for a: Array in arvores:
		var k := "%s|%d|%d" % [a[5], floori(a[0] / bloco), floori(a[2] / bloco)]
		(grupos.get_or_add(k, []) as Array).append(a)
	for k: String in grupos:
		var lista: Array = grupos[k]
		var tipo := k.get_slice("|", 0)
		var centro := Vector3.ZERO
		for a: Array in lista:
			centro += Vector3(a[0], a[1], a[2]) / lista.size()
		for nivel: String in ["", "_longe"]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = malhas[tipo + nivel]
			mm.instance_count = lista.size()
			for i in lista.size():
				var a: Array = lista[i]
				var b := Basis(Vector3.UP, a[3]).scaled(Vector3.ONE * float(a[4]))
				mm.set_instance_transform(i, Transform3D(b, Vector3(a[0], a[1], a[2]) - centro))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = centro
			mi.material_override = mat
			mi.layers = WorldMap.CAMADA
			if nivel.is_empty():
				mi.visibility_range_end = troca
				_perto.append(mi)
			else:
				mi.visibility_range_begin = troca
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
