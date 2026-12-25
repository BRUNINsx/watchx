class_name ToolFreeze
extends ToolToggle
## Congelar no lugar, até no ar. A Mão física descongela ao pegar.


func _init() -> void:
	id = "freeze"
	title = "Congelar"
	icon = "freeze"
	hint = "Para no lugar, até no ar"


func primary_label() -> String:
	var e := mode.aim.entity
	return "Descongelar" if e and SandboxItem.is_frozen(e) else "Congelar"


func actions() -> Array[Dictionary]:
	return [{"id": "thaw", "icon": "thaw", "label": "Soltar tudo"}]


func action(_action_id: String, pressed: bool) -> void:
	if pressed:
		thaw_all(mode)


static func thaw_all(m: SandboxMode) -> void:
	var list := m.world.entities().filter(func(e: Node3D) -> bool: return SandboxItem.is_frozen(e))
	if list.is_empty():
		Events.toast.emit("Nada está congelado")
		return
	m.undo.begin("Descongelar tudo", m.world.uids_of(list))
	for e: Node3D in list:
		SandboxItem.set_frozen(e, false)
	m.undo.commit()
	m.touch()
	Events.toast.emit("%d descongelado(s)" % list.size())


func _is_on(e: Node3D) -> bool:
	return SandboxItem.is_frozen(e)


func _set_on(e: Node3D, on: bool) -> bool:
	SandboxItem.set_frozen(e, on)
	return true


func _message(on: bool) -> String:
	return "Congelado" if on else "Descongelado"
