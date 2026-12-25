extends Node3D
## Escada mínima para testar o contrato bottom()/top()/normal().


func bottom() -> Vector3:
	return global_position


func top() -> Vector3:
	return global_position + Vector3.UP * 4.0


func normal() -> Vector3:
	return Vector3.BACK
