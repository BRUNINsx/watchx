class_name ToolRotate
extends SandboxTool
## Girar em passos de 90/45/15 graus ou livre (gira enquanto segura).

const STEPS := [45.0, 15.0, 90.0, 0.0]
const FREE_SPEED := 90.0     ## graus por segundo
const AXES := [["Y", "axis_y"], ["X", "axis_x"], ["Z", "axis_z"]]

var step := 45.0
var axis := 0

var _spin := 0.0             # sentido enquanto segura, no modo livre
var _spinning: Array[Node3D] = []


func _init() -> void:
	id = "rotate"
	title = "Girar"
	icon = "rotate"
	hint = "Gira em volta do próprio centro"


func cancel() -> void:
	_stop()


func primary_label() -> String:
	return "Girar"


func secondary_label() -> String:
	return "Voltar"


func actions() -> Array[Dictionary]:
	return [
		{"id": "axis", "icon": "axis", "label": "Eixo %s" % AXES[axis][0]},
		{"id": "step", "icon": "snap", "label": "Livre" if step == 0.0 else "%d°" % int(step), "on": step > 0.0},
	]


func action(action_id: String, pressed: bool) -> void:
	if not pressed:
		return
	if action_id == "axis":
		axis = (axis + 1) % AXES.size()
	else:
		step = STEPS[(STEPS.find(step) + 1) % STEPS.size()]
	changed.emit()


func primary_pressed() -> void:
	_start(1.0)


func primary_released() -> void:
	_stop()


func secondary_pressed() -> void:
	_start(-1.0)


func secondary_released() -> void:
	_stop()


func _start(sign_dir: float) -> void:
	_stop()
	var list := need_targets()
	if list.is_empty():
		return
	mode.undo.begin("Girar", mode.world.uids_of(list))
	var whole := ToolMove.expand(mode, list)
	if step > 0.0:
		turn(whole, deg_to_rad(step) * sign_dir)
		mode.undo.commit()
		mode.touch()
		Sfx.ui("ui_tap")
	else:
		_spinning = whole
		_spin = sign_dir


func _stop() -> void:
	if _spinning.is_empty():
		return
	_spinning.clear()
	mode.undo.commit()
	mode.touch()


func tick(delta: float) -> void:
	if not _spinning.is_empty():
		turn(_spinning, deg_to_rad(FREE_SPEED) * _spin * delta)


## Gira o conjunto em volta do centro, sem enterrar no chão.
func turn(list: Array[Node3D], angle: float) -> void:
	var box := _bounds(list)
	if list.is_empty():
		return
	var pivot := box.get_center()
	# Eixos vistos pelo jogador: X é a direita dele, Z é para onde ele olha.
	var fwd := mode.aim.flat_forward()
	var world_axis: Vector3 = [Vector3.UP, fwd.cross(Vector3.UP), fwd][axis]
	var spin := Transform3D(Basis(world_axis.normalized(), angle), Vector3.ZERO)
	var around := Transform3D(Basis.IDENTITY, pivot) * spin * Transform3D(Basis.IDENTITY, -pivot)
	for e: Node3D in list:
		if is_instance_valid(e):
			SandboxItem.place(e, around * SandboxItem.transform_of(e))
	var sunk := box.position.y - _bounds(list).position.y
	if sunk > 0.001:
		for e: Node3D in list:
			if is_instance_valid(e):
				SandboxItem.place(e, SandboxItem.transform_of(e).translated(Vector3.UP * sunk))


static func _bounds(list: Array[Node3D]) -> AABB:
	var box := AABB()
	var first := true
	for e: Node3D in list:
		if is_instance_valid(e):
			box = SandboxVisuals.world_aabb(e) if first else box.merge(SandboxVisuals.world_aabb(e))
			first = false
	return box
