class_name SwitchButton
extends Button
## Chave liga/desliga desenhada como interruptor de painel.

var _knob := 0.0


static func make(on: bool, hint: String) -> SwitchButton:
	var b := SwitchButton.new()
	b.toggle_mode = true
	b.set_pressed_no_signal(on)
	b.accessibility_name = hint
	b._knob = 1.0 if on else 0.0
	return b


func _init() -> void:
	custom_minimum_size = Vector2(108, UiKit.TOUCH)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_stylebox_override("focus", UiKit.focus_ring(0))
	toggled.connect(_press_slide)


func _press_slide(on: bool) -> void:
	UiKit.tap_sound()
	create_tween().tween_method(_slide, _knob, 1.0 if on else 0.0, 0.12)


func _slide(v: float) -> void:
	_knob = v
	queue_redraw()


func _draw() -> void:
	var r := Rect2(12, size.y * 0.5 - 19, 84, 38)
	var track := UiKit.panel_box(Color(UiKit.PAPER, 0.16).blend(Color(UiKit.YELLOW, _knob)), 1.0, 0)
	track.bg_color = UiKit.PANEL_HI.lightened(0.12).lerp(UiKit.YELLOW, _knob)
	track.set_corner_radius_all(8)
	draw_style_box(track, r)
	var knob := UiKit.panel_box(UiKit.PAPER.lerp(UiKit.INK, _knob), 1.0, 0)
	draw_style_box(knob, Rect2(r.position + Vector2(5 + 40 * _knob, 5), Vector2(34, 28)))
