class_name TouchControl
extends Control
## Base dos controles de toque: segue um dedo só (por índice), guarda quais
## ações segurou e solta todas se o dedo, a tela ou o jogo sumirem.

var id := ""
## No editor de botões o controle só se mostra: não aperta nada.
var editing := false

var _finger := -1
var _held: Dictionary = {}   # ação -> força


func place(area: Vector2) -> void:
	var r := TouchLayout.rect(id, area)
	position = r.position
	size = r.size
	modulate.a = TouchLayout.opacity(id)
	queue_redraw()


func is_held() -> bool:
	return _finger >= 0


func hold(action: String, strength := 1.0) -> void:
	if not _held.has(action) or not is_equal_approx(_held[action], strength):
		_held[action] = strength
		Input.action_press(action, strength)


func let_go(action: String) -> void:
	if _held.erase(action):
		Input.action_release(action)


## Esquece o dedo e solta tudo.
func reset() -> void:
	_finger = -1
	for action: String in _held.keys():
		let_go(action)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if editing:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0:
			_finger = event.index
			_touch_down(event.position)
		elif not event.pressed and event.index == _finger:
			_touch_up(event.canceled)
			reset()
		accept_event()
	elif event is InputEventScreenDrag and event.index == _finger:
		_touch_move(event.position)
		accept_event()


func _touch_down(_at: Vector2) -> void:
	pass


func _touch_move(_at: Vector2) -> void:
	pass


func _touch_up(_canceled: bool) -> void:
	pass


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_VISIBILITY_CHANGED:
			if not is_visible_in_tree():
				reset()
		NOTIFICATION_EXIT_TREE, NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			reset()
