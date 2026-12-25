class_name ToolSelect
extends SandboxTool
## Selecionar um ou vários. As outras ferramentas agem sobre a seleção inteira.


func _init() -> void:
	id = "select"
	title = "Selecionar"
	icon = "select"
	hint = "Toque soma ou tira da seleção"


func primary_label() -> String:
	var e := mode.aim.entity
	return "Tirar" if e and mode.selection.has(e) else "Marcar"


func secondary_label() -> String:
	return "Limpar" if mode.selection.size() > 0 else ""


func actions() -> Array[Dictionary]:
	return [
		{"id": "linked", "icon": "weld", "label": "Os ligados"},
		{"id": "near", "icon": "area", "label": "Em volta"},
	]


func action(action_id: String, pressed: bool) -> void:
	if not pressed:
		return
	var e := mode.aim.entity
	if e == null:
		say("Nada na mira")
		return
	var list: Array[Node3D] = mode.selection.items()
	if action_id == "linked":
		for uid: int in mode.links.group_of(mode.world.uid_of(e), false):
			_merge(list, mode.world.find(uid))
	else:
		var center := SandboxItem.transform_of(e).origin
		for other: Node3D in mode.physics.in_blast(center, "pequena"):
			if other != mode.game.player:
				_merge(list, other)
	mode.selection.set_items(list)
	say(plural(list.size(), "selecionado", "selecionados"))


static func _merge(list: Array[Node3D], e: Node3D) -> void:
	if e and not list.has(e):
		list.append(e)


func primary_pressed() -> void:
	if mode.aim.entity == null:
		say("Nada na mira")
		return
	mode.selection.toggle(mode.aim.entity)
	Sfx.ui("ui_tap")


func secondary_pressed() -> void:
	mode.selection.clear()
