extends Node
## Entrada e saída de arquivos em user://. Grava em arquivo temporário, guarda
## uma cópia anterior e recupera dela se o principal estiver corrompido.

## Os testes trocam para não tocar no save real.
var root := "user://"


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
