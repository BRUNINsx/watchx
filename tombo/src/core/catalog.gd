extends Node
## Carrega os dados do jogo (data/*.json) e responde por id. Conteúdo novo entra
## por JSON, sem mexer em código.

const TABLES := ["vehicles", "upgrades", "props", "maps", "levels", "emotes", "cosmetics", "sounds", "npc_lines"]

var _tables: Dictionary = {}   # tabela -> {id -> Dictionary}
var _order: Dictionary = {}    # tabela -> Array[String]


func _enter_tree() -> void:
	reload()


func reload() -> void:
	for table: String in TABLES:
		_tables[table] = {}
		_order[table] = [] as Array[String]
		var path := "res://data/%s.json" % table
		if not FileAccess.file_exists(path):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is not Array:
			push_error("Catalog: %s não é uma lista JSON válida" % path)
			continue
		for entry: Dictionary in parsed:
			var id := String(entry.get("id", ""))
			if id.is_empty() or _tables[table].has(id):
				push_error("Catalog: id vazio ou repetido em %s: '%s'" % [path, id])
				continue
			# Fase de um mapa que não veio nesta versão não aparece para comprar.
			if table == "levels" and not _tables.maps.has(entry.get("map", "")):
				continue
			_tables[table][id] = entry
			_order[table].append(id)


func ids(table: String) -> Array[String]:
	return _order.get(table, [] as Array[String])


func all(table: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in ids(table):
		out.append(_tables[table][id])
	return out


func has(table: String, id: String) -> bool:
	return _tables.get(table, {}).has(id)


## Devolve {} se o id não existir.
func get_def(table: String, id: String) -> Dictionary:
	return _tables.get(table, {}).get(id, {})
