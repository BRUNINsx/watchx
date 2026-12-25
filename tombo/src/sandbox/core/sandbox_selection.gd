class_name SandboxSelection
extends RefCounted
## O que está selecionado. Guarda uid (não nó): sobrevive a excluir e desfazer.

signal changed()

var world: SandboxWorld
var _uids: Array[int] = []


func items() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for uid: int in _uids:
		var e := world.find(uid)
		if e:
			out.append(e)
	return out


func uids() -> Array[int]:
	return world.uids_of(items())


func size() -> int:
	return items().size()


func has(e: Node3D) -> bool:
	return world.is_registered(e) and _uids.has(world.uid_of(e))


func toggle(e: Node3D) -> void:
	var uid := world.uid_of(e)
	if _uids.has(uid):
		_uids.erase(uid)
	else:
		_uids.append(uid)
	changed.emit()


func set_items(list: Array) -> void:
	_uids = world.uids_of(list)
	changed.emit()


func clear() -> void:
	if not _uids.is_empty():
		_uids.clear()
		changed.emit()


func prune() -> void:
	var alive := uids()
	if alive.size() != _uids.size():
		_uids = alive
		changed.emit()
