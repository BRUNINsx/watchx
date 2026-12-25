class_name ToolMove
extends SandboxTool
## Mover com precisão: o objeto (e o que está soldado a ele) desliza pelas
## superfícies da mira, com grade e altura. Para jogar as coisas, use a Mão.

const LIFT_SPEED := 1.6

var placer := SandboxPlacer.new()

var _items: Array[Node3D] = []
var _offsets: Array[Transform3D] = []   # posição de cada um em relação ao principal
var _held: Array[bool] = []             # estava parado antes?
var _box := AABB()
var _base := Basis.IDENTITY
var _since := 0.0
var _lift_input := 0.0


func _init() -> void:
	id = "move"
	title = "Mover"
	icon = "move"
	hint = "Desliza sobre o que estiver na mira"
	placer.align = false


func cancel() -> void:
	_drop()


func primary_label() -> String:
	return "Soltar" if not _items.is_empty() else "Mover"


func secondary_label() -> String:
	return "Girar" if not _items.is_empty() else ""


func actions() -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"id": "grid", "icon": "grid", "label": placer.grid_label(), "on": placer.grid > 0.0}]
	if not _items.is_empty():
		out.append({"id": "up", "icon": "up", "label": "Subir", "hold": true})
		out.append({"id": "down", "icon": "down", "label": "Descer", "hold": true})
	return out


func action(action_id: String, pressed: bool) -> void:
	match action_id:
		"grid":
			if pressed:
				placer.next_grid()
				changed.emit()
		"up":
			_lift_input = 1.0 if pressed else 0.0
		"down":
			_lift_input = -1.0 if pressed else 0.0


func primary_pressed() -> void:
	if not _items.is_empty():
		_since = -INF
		_drop()
		return
	_since = mode.clock
	_pick()


func primary_released() -> void:
	if not _items.is_empty() and mode.clock - _since > ToolGun.LATCH_TIME:
		_drop()


func secondary_pressed() -> void:
	if not _items.is_empty():
		placer.turn()


func aim_skip() -> Array[RID]:
	var out: Array[RID] = []
	for e: Node3D in _items:
		if is_instance_valid(e):
			out.append_array(SandboxItem.body_rids(e))
	return out


func marks() -> Dictionary:
	var out := {}
	for e: Node3D in _items:
		out[e] = SandboxHighlight.Role.HELD
	return out


func _pick() -> void:
	var list := need_targets()
	if list.is_empty():
		return
	mode.undo.begin("Mover", mode.world.uids_of(list))
	_items = expand(mode, list)
	placer.reset()
	var first := SandboxItem.transform_of(_items[0])
	_base = first.basis
	# A caixa do conjunto no espaço do principal: é ela que encosta no chão.
	_box = AABB()
	for i in _items.size():
		var e := _items[i]
		var rel := first.affine_inverse() * SandboxItem.transform_of(e)
		_offsets.append(rel)
		_held.append(SandboxItem.is_frozen(e))
		var box := rel * SandboxVisuals.local_aabb(e)
		_box = box if i == 0 else _box.merge(box)
		SandboxItem.set_frozen(e, true)
	Sfx.ui("ui_tap")
	changed.emit()


## Os alvos mais tudo que está preso a eles por junta rígida.
static func expand(m: SandboxMode, list: Array[Node3D]) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for e: Node3D in list:
		for uid: int in m.links.group_of(m.world.uid_of(e)):
			ToolSelect._merge(out, m.world.find(uid))
	return out


func _drop() -> void:
	if _items.is_empty():
		return
	for i in _items.size():
		if is_instance_valid(_items[i]):
			SandboxItem.set_frozen(_items[i], _held[i])
	_items.clear()
	_offsets.clear()
	_held.clear()
	_lift_input = 0.0
	mode.undo.commit()
	mode.touch()
	changed.emit()


func tick(delta: float) -> void:
	if _items.is_empty():
		return
	if not is_instance_valid(_items[0]):
		_drop()
		return
	placer.lift = clampf(placer.lift + _lift_input * LIFT_SPEED * delta, 0.0, 20.0)
	var aim := mode.aim
	# Mantém a orientação que tinha: só o giro pedido entra.
	var basis := Basis(Vector3.UP, placer.yaw) * _base
	var box := Transform3D(basis, Vector3.ZERO) * _box
	var at := aim.position
	if placer.grid > 0.0 and aim.normal.y > 0.7:
		at = Vector3(snappedf(at.x, placer.grid), at.y, snappedf(at.z, placer.grid))
	var n := aim.normal
	var half := box.size * 0.5
	var depth := box.get_center().dot(n) - absf(n.x) * half.x - absf(n.y) * half.y - absf(n.z) * half.z
	var goal := Transform3D(basis, at + n * (0.01 - depth) + Vector3.UP * placer.lift)
	move_group(_items, _offsets, goal)


static func move_group(list: Array[Node3D], offsets: Array[Transform3D], goal: Transform3D) -> void:
	for i in list.size():
		if is_instance_valid(list[i]):
			SandboxItem.place(list[i], goal * offsets[i])
