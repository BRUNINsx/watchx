extends TestBase
## Todo script do projeto compila (um erro de tipo só apareceria ao abrir a tela).

func t_scripts() -> bool:
	var bad: Array[String] = []
	var n := 0
	var todo: Array[String] = ["res://src", "res://tools", "res://tests"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			todo.append(dir.path_join(sub))
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				n += 1
				var s: GDScript = load(dir.path_join(f))
				if s == null or not s.can_instantiate() and not s.is_abstract():
					bad.append(f)
	check(bad.is_empty(), "%d scripts compilam. Com erro: %s" % [n, str(bad)])
	return true
