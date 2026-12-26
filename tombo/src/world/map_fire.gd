class_name MapFire
extends Node3D
## Fogo contínuo preso ao cenário (aro da arena, fogueira). Usa o emissor do
## Fx; longe da câmera a chama some para não gastar.

const RANGE := 95.0

## Pontos das chamas, no espaço do mapa.
@export var spots := PackedVector3Array()


func _ready() -> void:
	for p: Vector3 in spots:
		var flame := Fx.attach(&"fire", self, p)
		if flame:
			flame.visibility_range_end = RANGE
