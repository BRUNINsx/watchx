class_name ToolDelete
extends SandboxTool
## Excluir o que está na mira ou a seleção inteira.


func _init() -> void:
	id = "delete"
	title = "Excluir"
	icon = "trash"
	hint = "Dá para desfazer"


func primary_label() -> String:
	return "Excluir"


func primary_pressed() -> void:
	var list := need_targets()
	if not list.is_empty():
		erase(mode, list)


static func erase(m: SandboxMode, list: Array[Node3D]) -> void:
	var gone := list.filter(func(e: Node3D) -> bool: return e != m.game.player)
	if gone.size() < list.size():
		Events.toast.emit("Você está neste personagem: assuma outro antes de excluir")
	if gone.is_empty():
		return
	m.undo.begin("Excluir", m.world.uids_of(gone))
	for e: Node3D in gone:
		Fx.burst(&"dust", SandboxItem.transform_of(e).origin, Vector3.UP, 0.3)
		m.world.remove(m.world.uid_of(e))
	m.undo.commit()
	m.selection.prune()
	m.touch()
	Sfx.ui("delete")
