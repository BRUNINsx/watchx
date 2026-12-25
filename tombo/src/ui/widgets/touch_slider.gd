class_name TouchSlider
extends Control
## Controle deslizante que funciona com o dedo (o HSlider do Godot só ouve o
## mouse), com teclado e com controle. Não rouba a rolagem vertical da lista.

signal value_changed(value: float)

var min_value := 0.0
var max_value := 1.0
var step := 0.05
var value := 0.0: set = set_value
## Texto à direita; recebe o valor.
var format := func(v: float) -> String: return "%d%%" % roundi(v * 100.0)

const KNOB := 15.0
const TEXT_W := 78.0
const DRAG_START := 8.0

var _finger := -1
var _start := Vector2.ZERO
var _dragging := false
var _font: Font


static func make(from: float, to: float, step_size: float, initial: float) -> TouchSlider:
	var s := TouchSlider.new()
	s.min_value = from
	s.max_value = to
	s.step = step_size
	s.value = initial
	return s


func _init() -> void:
	custom_minimum_size = Vector2(320, UiKit.TOUCH)
	focus_mode = Control.FOCUS_ALL
	_font = load(UiKit.FONT_BODY)


func set_value(v: float) -> void:
	v = clampf(snappedf(v, step), min_value, max_value)
	if is_equal_approx(v, value):
		return
	value = v
	queue_redraw()
	value_changed.emit(v)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0:
			_finger = event.index
			_start = event.position
			_dragging = false
		elif not event.pressed and event.index == _finger:
			if not _dragging and not event.canceled and event.position.distance_to(_start) < DRAG_START * 2.0:
				_from_x(event.position.x)
			_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		var d: Vector2 = event.position - _start
		if not _dragging and absf(d.x) > DRAG_START and absf(d.x) > absf(d.y):
			_dragging = true
		if _dragging:
			_from_x(event.position.x)
			accept_event()
	elif event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		var dir := -1.0 if event.is_action_pressed("ui_left", true) else 1.0
		value += dir * maxf(step, (max_value - min_value) / 20.0)
		accept_event()


func _from_x(x: float) -> void:
	var t := inverse_lerp(KNOB, size.x - TEXT_W - KNOB, x)
	value = lerpf(min_value, max_value, clampf(t, 0.0, 1.0))


func _draw() -> void:
	var y := size.y * 0.5
	var right := size.x - TEXT_W - KNOB
	var x := lerpf(KNOB, right, inverse_lerp(min_value, max_value, value))
	draw_line(Vector2(KNOB, y), Vector2(right, y), Color(UiKit.PAPER, 0.18), 6.0)
	draw_line(Vector2(KNOB, y), Vector2(x, y), UiKit.YELLOW, 6.0)
	draw_circle(Vector2(x, y), KNOB, UiKit.PAPER, true, -1.0, true)
	draw_circle(Vector2(x, y), 5.0, UiKit.INK, true, -1.0, true)
	if has_focus():
		draw_style_box(UiKit.focus_ring(0), Rect2(Vector2.ZERO, size))
	draw_string(_font, Vector2(size.x - TEXT_W + 8.0, y + 8.0), format.call(value), HORIZONTAL_ALIGNMENT_RIGHT, TEXT_W - 8.0, UiKit.T_BODY, UiKit.PAPER)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT, NOTIFICATION_RESIZED]:
		queue_redraw()
