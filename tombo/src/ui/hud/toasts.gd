class_name Toasts
extends PanelContainer
## Aviso curto no alto da tela. Um por vez; os outros esperam a vez.

const TIME := 2.4

var _label: Label
var _queue: Array[String] = []
var _busy := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = 52
	var box := UiKit.panel_box(UiKit.INK, 0.88, 10)
	box.content_margin_left = 22
	box.content_margin_right = 22
	add_theme_stylebox_override("panel", box)
	_label = UiKit.label("", 24, UiKit.PAPER)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	visible = false


func _ready() -> void:
	Events.toast.connect(push)


func push(text: String) -> void:
	if text.is_empty() or (_busy and _label.text == text) or _queue.has(text):
		return
	_queue.append(text)
	if not _busy:
		_next()


func _next() -> void:
	if _queue.is_empty():
		_busy = false
		visible = false
		return
	_busy = true
	_label.text = _queue.pop_front()
	reset_size()
	visible = true
	modulate.a = 0.0
	offset_transform_enabled = true
	offset_transform_position = Vector2(0, -20)
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, 0.14)
	t.parallel().tween_property(self, "offset_transform_position", Vector2.ZERO, 0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_interval(TIME if _queue.is_empty() else TIME * 0.6)
	t.tween_property(self, "modulate:a", 0.0, 0.2)
	t.tween_callback(_next)
