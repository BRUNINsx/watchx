class_name Swatches
extends HFlowContainer
## Paleta de cores tocável. O escolhido ganha o anel de papel e o visto.

signal picked(hex: String)

const SKIN := ["#f3cfb3", "#e5b48f", "#cf9468", "#a86b42", "#7a4a2c", "#4e2f1e"]
const HAIR := ["#1d1a1a", "#3a2618", "#6b4226", "#a8692f", "#d9a441", "#e8dcc0", "#8f8f94", "#c2402b", "#3f6fd1", "#d1477f"]
const CLOTH := ["#f4f1e8", "#9aa1b0", "#4a505e", "#1f232c", "#ffc21a", "#f07f2e", "#d8392c", "#b0306a", "#6a3fb0", "#2f62c9", "#35c2ff", "#1f8a70", "#4fd17a", "#7a5a3a"]
const CAR_BODY := ["#f4f1e8", "#b9bec9", "#5a5f6b", "#1b1e25", "#ffc21a", "#f07f2e", "#d8392c", "#7a1f1f", "#b0306a", "#4b2f8f", "#2348a8", "#35a7e0", "#1f8a70", "#2f6b3a", "#b7d334", "#8a6a45"]
const CAR_RIM := ["#d6dae2", "#8a909c", "#3a3f49", "#15171c", "#ffc21a", "#d8392c", "#c08a3e", "#f4f1e8"]

var _side := 64.0
var _buttons: Dictionary = {}


static func make(colors: Array, current: String, side := 64.0) -> Swatches:
	var s := Swatches.new()
	s._side = side
	s.add_theme_constant_override("h_separation", 8)
	s.add_theme_constant_override("v_separation", 8)
	for hex: String in colors:
		s._add(hex)
	s.select(current)
	return s


func select(hex: String) -> void:
	for key: String in _buttons:
		var b: Button = _buttons[key]
		var on := not hex.is_empty() and Color(key).is_equal_approx(Color(hex))
		b.set_pressed_no_signal(on)
		b.icon = UiKit.tex("ok") if on else null


func _add(hex: String) -> void:
	var b := UiKit.button("", "", Vector2(_side, _side))
	b.toggle_mode = true
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.accessibility_name = "Cor " + hex
	var c := Color(hex)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var box := UiKit.panel_box(c, 1.0, int(_side * 0.24))
		box.set_border_width_all(4 if state.contains("pressed") else 2)
		box.border_color = UiKit.PAPER if state.contains("pressed") else Color(UiKit.PAPER, 0.18)
		b.add_theme_stylebox_override(state, box)
	var mark := UiKit.INK if c.get_luminance() > 0.4 else UiKit.PAPER
	for key: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(key, mark)
	b.pressed.connect(func() -> void:
		select(hex)
		picked.emit(hex))
	add_child(b)
	_buttons[hex] = b
