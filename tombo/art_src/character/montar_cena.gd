extends SceneTree
## Gera assets/characters/voluntario.tscn (esqueleto + encaixes vazios) a partir do GLB.
##   godot --headless --path . --script res://art_src/character/montar_cena.gd
## Rodar só se o esqueleto ou a lista de encaixes mudar; trocar malha não precisa.

const SLOTS := ["Cabeca", "Rosto", "Bracos", "Pernas", "Top", "Bottom", "Shoes", "Hair", "Hat", "Face"]


func _initialize() -> void:
	await process_frame
	var src: Node = (load("res://assets/characters/voluntario.glb") as PackedScene).instantiate()
	var skel: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	var bones := Skeleton3D.new()
	for i in skel.get_bone_count():
		bones.add_bone(skel.get_bone_name(i))
	for i in skel.get_bone_count():
		bones.set_bone_parent(i, skel.get_bone_parent(i))
		bones.set_bone_rest(i, skel.get_bone_rest(i))
	bones.reset_bone_poses()
	bones.name = "Skeleton3D"
	var root_node := Node3D.new()
	root_node.name = "Voluntario"
	var rig := Node3D.new()
	rig.name = "Rig"
	rig.rotation_degrees.y = 180   # o GLB olha para +Z; o jogo usa frente = -Z
	root_node.add_child(rig)
	rig.owner = root_node
	rig.add_child(bones)
	bones.owner = root_node
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/character/model/personagem.gdshader")
	mat.set_shader_parameter("atlas", load("res://assets/characters/voluntario_atlas.png"))
	mat.set_shader_parameter("detalhe", load("res://assets/characters/voluntario_detalhe.png"))
	ResourceSaver.save(mat, "res://assets/characters/voluntario.tres")
	for s: String in SLOTS:
		var mi := MeshInstance3D.new()
		mi.name = s
		if s in ["Rosto", "Face"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bones.add_child(mi)
		mi.owner = root_node
		mi.skeleton = NodePath("..")
	root_node.set_script(load("res://src/character/model/character_model.gd"))
	var ps := PackedScene.new()
	ps.pack(root_node)
	print("cena: ", error_string(ResourceSaver.save(ps, "res://assets/characters/voluntario.tscn")))
	src.free()
	root_node.free()
	quit()
