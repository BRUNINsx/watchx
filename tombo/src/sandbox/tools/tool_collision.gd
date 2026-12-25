class_name ToolCollision
extends ToolToggle
## Colisão ligada ou desligada. Desligada, atravessa tudo menos o mapa.


func _init() -> void:
	id = "collision"
	title = "Colisão"
	icon = "collision"
	hint = "Desligada: atravessa tudo, menos o mapa"


func primary_label() -> String:
	var e := mode.aim.entity
	return "Ligar" if e and not SandboxItem.is_solid(e) else "Desligar"


func _is_on(e: Node3D) -> bool:
	return SandboxItem.is_solid(e)


func _set_on(e: Node3D, on: bool) -> bool:
	return SandboxItem.set_solid(e, on)


func _message(on: bool) -> String:
	return "Colisão ligada" if on else "Colisão desligada: atravessa tudo, menos o mapa"
