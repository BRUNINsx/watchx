class_name VehicleMeshes
extends RefCounted
## Biblioteca das malhas dos veículos: lê cada .glb uma vez e divide os mesmos três
## materiais (corpo, longe e vidro) entre todos os veículos do jogo.

const DIR := "res://assets/vehicles/"
const SHADERS := "res://src/vehicles/visual/vehicle_%s.gdshader"

static var _lib: Dictionary = {}     ## "hatch#0" -> {nome: [Mesh, Transform3D]}
static var _meta: Dictionary = {}
static var _materials: Dictionary = {}


## Medidas do modelo (assets/vehicles/<model>.json). Só leitura; {} se não existir.
static func meta(model: String) -> Dictionary:
	if not _meta.has(model):
		var data: Variant = null
		if FileAccess.file_exists(DIR + model + ".json"):
			data = JSON.parse_string(FileAccess.get_file_as_string(DIR + model + ".json"))
		var d: Dictionary = data if data is Dictionary else {}
		d.make_read_only()
		_meta[model] = d
	return _meta[model]


static func path(unit: String, detail: int) -> String:
	return DIR + unit + (".glb" if detail == 0 else "_lod%d.glb" % detail)


static func has(unit: String, detail: int) -> bool:
	return ResourceLoader.exists(path(unit, detail))


## nome da peça -> [Mesh, Transform3D]. Vazio se o modelo ainda não foi gerado.
static func parts(unit: String, detail: int) -> Dictionary:
	var key := "%s#%d" % [unit, detail]
	if not _lib.has(key):
		var out: Dictionary = {}
		if has(unit, detail):
			var root: Node = (load(path(unit, detail)) as PackedScene).instantiate()
			for n: Node in root.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				out[String(mi.name)] = [mi.mesh, mi.transform]
			root.free()
		else:
			push_warning("VehicleMeshes: modelo ainda não gerado: %s" % path(unit, detail))
		_lib[key] = out
	return _lib[key]


## body | far | window
static func material(kind: String) -> ShaderMaterial:
	if not _materials.has(kind):
		var m := ShaderMaterial.new()
		m.shader = load(SHADERS % kind)
		if kind != "window":
			m.set_shader_parameter(&"atlas", load(DIR + "atlas.png"))
			m.set_shader_parameter(&"surface", load(DIR + "surface.png"))
		if kind == "body":
			m.set_shader_parameter(&"grain", load(DIR + "grain.png"))
		_materials[kind] = m
	return _materials[kind]
