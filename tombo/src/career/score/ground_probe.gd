class_name GroundProbe
extends RefCounted
## Distância até o chão logo abaixo de um corpo, com a consulta reaproveitada.

var _query := PhysicsRayQueryParameters3D.new()


func _init(mask: int) -> void:
	_query.collision_mask = mask


## `reach` se não achar nada até lá.
func height(node: Node3D, from: Vector3, reach: float, exclude: Array[RID]) -> float:
	_query.from = from
	_query.to = from + Vector3.DOWN * reach
	_query.exclude = exclude
	var hit := node.get_world_3d().direct_space_state.intersect_ray(_query)
	return from.y - (hit.position as Vector3).y if hit else reach
