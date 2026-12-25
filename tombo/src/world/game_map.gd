class_name GameMap
extends Node3D
## Base de todo mapa. Pontos de partida são Marker3D em grupos "spawn_<tipo>".

@export var map_id := ""

## Transformações iniciais dos objetos soltos, para `reset()`.
var _initial: Array[Dictionary] = []


## Ponto de partida do tipo pedido: "player", "vehicle", ou o nome usado pela
## fase ("ramp_start"...). `index` escolhe entre vários.
func get_spawn(kind: StringName, index := 0) -> Transform3D:
	var found: Array[Marker3D] = get_markers(StringName("spawn_" + kind))
	if found.is_empty():
		push_warning("GameMap %s: sem spawn '%s'" % [map_id, kind])
		return Transform3D(Basis(), Vector3(0, 1, 0))
	return found[clampi(index, 0, found.size() - 1)].global_transform


func get_markers(group: StringName) -> Array[Marker3D]:
	var out: Array[Marker3D] = []
	for node: Node in get_tree().get_nodes_in_group(group):
		if node is Marker3D and is_ancestor_of(node):
			out.append(node)
	out.sort_custom(func(a: Marker3D, b: Marker3D) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
	return out


## Devolve o mapa ao estado inicial (objetos quebrados voltam).
func reset() -> void:
	pass
