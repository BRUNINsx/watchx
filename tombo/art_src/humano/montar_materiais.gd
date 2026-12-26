extends SceneTree
## Um material por textura do voluntário, com o nome que o GLB usa.
##   godot --headless --path . --script res://art_src/humano/montar_materiais.gd

const DIR := "res://assets/characters/tex/"
const OUT := "res://assets/characters/mat/"
const FIOS := ["detalhe", "cabelo_curto", "cabelo_afro", "cabelo_comprido"]
const PELES := ["pele_rosto", "pele_corpo"]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var names: Array[String] = ["liso"]
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with("_cor.png"):
			names.append(f.trim_suffix("_cor.png"))
	for n in names:
		var m := ShaderMaterial.new()
		var kind := "fio" if n in FIOS else ("pele" if n in PELES else "pano")
		m.shader = load("res://src/character/model/humano_%s.gdshader" % kind)
		m.set_shader_parameter("tex_cor", load(DIR + ("liso.png" if n == "liso" else n + "_cor.png")))
		var normal := DIR + n + "_normal.png"
		if ResourceLoader.exists(normal):
			m.set_shader_parameter("tex_normal", load(normal))
		m.set_shader_parameter("relevo", 0.55 if n == "pele_rosto" else 1.0)
		print(n, " ", error_string(ResourceSaver.save(m, OUT + n + ".tres")))
	quit()
