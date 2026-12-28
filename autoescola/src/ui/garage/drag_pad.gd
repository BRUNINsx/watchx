class_name DragPad
extends Control
## Área de girar com um dedo e aproximar com dois (roda do mouse e direcional
## direito do controle também).

signal turned(by: Vector2)
signal pinched(k: float)

var _at := {}


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_at[event.index] = event.position
		else:
			_at.erase(event.index)
	elif event is InputEventScreenDrag and _at.has(event.index):
		if _at.size() == 1:
			turned.emit(event.relative)
		elif _at.size() == 2:
			var keys := _at.keys()
			var before: float = (_at[keys[0]] as Vector2).distance_to(_at[keys[1]])
			_at[event.index] = event.position
			pinched.emit((_at[keys[0]] as Vector2).distance_to(_at[keys[1]]) / maxf(before, 1.0))
		_at[event.index] = event.position
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			pinched.emit(1.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			pinched.emit(0.9)


func _process(delta: float) -> void:
	var stick := Controls.consume_look()
	if stick != Vector2.ZERO:
		turned.emit(stick * 180.0 * delta * 60.0)
