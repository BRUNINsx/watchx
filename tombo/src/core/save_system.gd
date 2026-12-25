extends Node
## Entrada e saída de arquivos em user://. Grava em arquivo temporário, guarda
## uma cópia anterior e recupera dela se o principal estiver corrompido.

const SCENES_DIR := "user://scenes"

## Os testes trocam para não tocar no save real.
var root := "user://"


func _enter_tree() -> void:
	DirAccess.make_dir_recursive_absolute(SCENES_DIR)


func write_json(file_name: String, data: Dictionary) -> bool:
	var path := root.path_join(file_name)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Save: não abriu %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK


## Devolve {} se não houver arquivo legível.
func read_json(file_name: String) -> Dictionary:
	var path := root.path_join(file_name)
	for candidate: String in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(candidate)) == OK and json.data is Dictionary:
			return json.data
		push_warning("Save: %s ilegível, tentando a cópia anterior" % candidate)
	return {}


func delete(file_name: String) -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		var path := root.path_join(file_name) + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


# --- Cenas do Sandbox ---------------------------------------------------------
# Cada cena é um arquivo scenes/<slot>.json:
# {name, map, saved_at, objects: [...], ...} (formato interno do SandboxMode).

func list_scenes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir := DirAccess.open(root.path_join("scenes"))
	if dir == null:
		return out
	for file: String in dir.get_files():
		if file.ends_with(".json"):
			var data := read_json("scenes/" + file)
			if not data.is_empty():
				out.append({
					"slot": file.trim_suffix(".json"),
					"name": data.get("name", "Sem nome"),
					"map": data.get("map", ""),
					"saved_at": data.get("saved_at", 0.0),
					"count": (data.get("objects", []) as Array).size(),
				})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.saved_at > b.saved_at)
	return out


func new_scene_slot() -> String:
	return "cena_%d_%03d" % [int(Time.get_unix_time_from_system()), randi() % 1000]


func save_scene(slot: String, data: Dictionary) -> bool:
	data["saved_at"] = Time.get_unix_time_from_system()
	return write_json("scenes/%s.json" % slot, data)


func load_scene(slot: String) -> Dictionary:
	return read_json("scenes/%s.json" % slot)


func delete_scene(slot: String) -> void:
	delete("scenes/%s.json" % slot)


func rename_scene(slot: String, new_name: String) -> bool:
	var data := load_scene(slot)
	if data.is_empty():
		return false
	data["name"] = new_name
	return write_json("scenes/%s.json" % slot, data)


func duplicate_scene(slot: String) -> String:
	var data := load_scene(slot)
	if data.is_empty():
		return ""
	data["name"] = "%s (cópia)" % data.get("name", "Cena")
	var copy := new_scene_slot()
	return copy if save_scene(copy, data) else ""
