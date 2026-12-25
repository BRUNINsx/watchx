class_name SandboxUndo
extends RefCounted
## Desfazer por retrato: antes de cada operação guarda o estado do que ela vai
## tocar. Desfazer devolve esse estado, recriando o que sumiu e tirando o que
## nasceu. Uma regra só serve para criar, excluir, mover, soldar, pintar...

signal changed()

const LIMIT := 60

var world: SandboxWorld
var links: SandboxLinks

## [{label, items: {uid: retrato ou null}, links: {uid: retrato ou null}}]
var _stack: Array[Dictionary] = []
var _open: Dictionary = {}


## Abre uma operação sobre estas coisas (o que está preso a elas vai junto).
func begin(label: String, uids: Array) -> void:
	commit()
	_open = {"label": label, "items": {}, "links": {}}
	for uid: int in uids:
		for member: int in links.group_of(uid):
			_remember(member)


func is_open() -> bool:
	return not _open.is_empty()


func _remember(uid: int) -> void:
	if _open.items.has(uid):
		return
	var e := world.find(uid)
	if e == null:
		return
	_open.items[uid] = world.capture(e)
	for l: SandboxLink in links.links_of(uid):
		if not _open.links.has(l.uid):
			_open.links[l.uid] = links.capture(l)


## Marca o que nasceu dentro da operação aberta.
func created(uid: int) -> void:
	if is_open():
		_open.items[uid] = null


func created_link(uid: int) -> void:
	if is_open():
		_open.links[uid] = null


func commit() -> void:
	if not is_open():
		return
	if not _open.items.is_empty() or not _open.links.is_empty():
		_stack.append(_open)
		if _stack.size() > LIMIT:
			_stack.pop_front()
	_open = {}
	changed.emit()


## Desiste da operação aberta sem guardar.
func cancel() -> void:
	_open = {}


func size() -> int:
	return _stack.size()


func last_label() -> String:
	return "" if _stack.is_empty() else String(_stack.back().label)


func clear() -> void:
	_stack.clear()
	_open = {}
	changed.emit()


## Devolve o nome do que foi desfeito ("" se não havia nada).
func undo() -> String:
	commit()
	if _stack.is_empty():
		return ""
	var op: Dictionary = _stack.pop_back()
	# Primeiro solta o que nasceu ou mudou de ligação, depois recoloca as coisas
	# no lugar e só então refaz as juntas, que guardam a posição do instante.
	for uid: int in op.links:
		links.remove(uid)
	for uid: int in op.items:
		if op.items[uid] == null:
			world.remove(uid)
	for uid: int in op.items:
		if op.items[uid] != null:
			world.restore(op.items[uid])
	links.restore_all(op.links.values().filter(func(v: Variant) -> bool: return v != null))
	changed.emit()
	return op.label
