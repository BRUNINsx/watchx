extends Node
## Guarda dicionários em disco com duas vagas por arquivo. Cada gravação vai para a
## vaga mais antiga, com número de ordem e soma de conferência; a leitura escolhe a
## vaga íntegra mais nova. Se o celular desligar no meio, sobra a anterior.

const SLOTS := [".a", ".b"]

## Pasta base. Os testes apontam para uma pasta descartável.
var root := "user://"


func write_json(file_name: String, data: Dictionary) -> bool:
	var a := _open_slot(file_name, 0)
	var b := _open_slot(file_name, 1)
	var target := 0 if int(a.get("n", 0)) <= int(b.get("n", 0)) else 1
	var body := JSON.stringify(data)
	var envelope := {"n": maxi(int(a.get("n", 0)), int(b.get("n", 0))) + 1, "sum": body.sha256_text(), "body": body}
	var where := _slot_path(file_name, target)
	DirAccess.make_dir_recursive_absolute(where.get_base_dir())
	var out := FileAccess.open(where, FileAccess.WRITE)
	if out == null:
		push_error("Gravação falhou em %s: erro %d" % [where, FileAccess.get_open_error()])
		return false
	var fine := out.store_string(JSON.stringify(envelope))
	out.close()
	return fine


## Dicionário salvo, ou {} quando nunca foi salvo ou nada se aproveita.
func read_json(file_name: String) -> Dictionary:
	var newest := {}
	for i in SLOTS.size():
		var slot := _open_slot(file_name, i)
		if int(slot.get("n", 0)) > int(newest.get("n", 0)):
			newest = slot
	if newest.is_empty():
		return {}
	return JSON.parse_string(newest.body)


func delete(file_name: String) -> void:
	for i in SLOTS.size():
		if FileAccess.file_exists(_slot_path(file_name, i)):
			DirAccess.remove_absolute(_slot_path(file_name, i))


func _slot_path(file_name: String, i: int) -> String:
	return root.path_join(file_name.get_basename() + SLOTS[i] + "." + file_name.get_extension())


## Envelope da vaga, só se estiver inteiro.
func _open_slot(file_name: String, i: int) -> Dictionary:
	var where := _slot_path(file_name, i)
	if not FileAccess.file_exists(where):
		return {}
	var reader := JSON.new()
	if reader.parse(FileAccess.get_file_as_string(where)) != OK or reader.data is not Dictionary:
		return {}
	var e: Dictionary = reader.data
	var ok: bool = e.get("body") is String and String(e.body).sha256_text() == e.get("sum", "")
	return e if ok else {}
