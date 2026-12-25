class_name ToolPhysics
extends ToolToggle
## Física ligada ou desligada. Desligada, o objeto vira cenário: não cai, não é
## empurrado e a Mão não pega por engano.


func _init() -> void:
	id = "physics"
	title = "Física"
	icon = "physics"
	hint = "Desligada: o objeto vira cenário"


func primary_label() -> String:
	var e := mode.aim.entity
	return "Ligar" if e and not SandboxItem.has_physics(e) else "Desligar"


func _is_on(e: Node3D) -> bool:
	return SandboxItem.has_physics(e)


func _set_on(e: Node3D, on: bool) -> bool:
	SandboxItem.set_physics(e, on)
	return true


func _message(on: bool) -> String:
	return "Física ligada" if on else "Física desligada: agora é cenário"
