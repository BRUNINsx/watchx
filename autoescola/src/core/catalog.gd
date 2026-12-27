extends Node
## Consulta aos dados de data/: veículos, mapas, categorias, aulas, teoria,
## questões e sons. Cada tabela é lida na primeira consulta. As leis têm leitor
## próprio (`Law`).

class Table:
	var rows: Array[Dictionary] = []
	var at := {}

	func _init(name: String) -> void:
		var where := "res://data/" + name + ".json"
		var content: Variant = JSON.parse_string(FileAccess.get_file_as_string(where)) if FileAccess.file_exists(where) else []
		assert(content is Array, "data/%s.json precisa ser uma lista" % name)
		for row: Dictionary in content:
			assert(not at.has(row.id), "id repetido em %s: %s" % [name, row.id])
			at[row.id] = rows.size()
			rows.append(row)


var _cache := {}


func _table(name: String) -> Table:
	if name not in _cache:
		_cache[name] = Table.new(name)
	return _cache[name]


## Linha com esse id, ou {}.
func get_def(table: String, id: String) -> Dictionary:
	var t := _table(table)
	return t.rows[t.at[id]] if t.at.has(id) else {}


func has(table: String, id: String) -> bool:
	return _table(table).at.has(id)


## Linhas na ordem do arquivo.
func all(table: String) -> Array[Dictionary]:
	return _table(table).rows.duplicate()


func ids(table: String) -> Array[String]:
	var out: Array[String] = []
	out.assign(_table(table).at.keys())
	return out


func reload() -> void:
	_cache.clear()
