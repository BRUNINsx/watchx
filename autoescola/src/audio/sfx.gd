extends Node
## Efeitos sonoros. Contrato: `ui(nome)` na interface, `at(nome, posição)` no mundo.


func ui(_sound: StringName, _volume_db := 0.0) -> void:
	pass


func at(_sound: StringName, _pos: Vector3, _volume_db := 0.0, _pitch := 1.0) -> void:
	pass
