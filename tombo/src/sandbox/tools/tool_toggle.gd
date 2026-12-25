class_name ToolToggle
extends SandboxTool
## Base das ferramentas que ligam e desligam um estado: se algum alvo está
## ligado, desliga todos; senão liga todos.


func _is_on(_e: Node3D) -> bool:
	return false


func _set_on(_e: Node3D, _on: bool) -> bool:
	return false


func _message(_on: bool) -> String:
	return ""


func primary_pressed() -> void:
	var list := need_targets()
	if not list.is_empty():
		flip(list)


func flip(list: Array[Node3D]) -> void:
	var on := not list.any(_is_on)
	var refused := [0]
	apply_all(title, list, func(e: Node3D) -> void:
		if not _set_on(e, on):
			refused[0] += 1)
	say(_message(on) if refused[0] < list.size() else "Não funciona com personagens")
	changed.emit()
