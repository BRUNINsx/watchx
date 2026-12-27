class_name Gauge
extends HBoxContainer
## Régua do Godot com o valor escrito ao lado.

signal moved(value: float)

var bar := HSlider.new()
var text_of := func(v: float) -> String: return "%d%%" % roundi(v * 100.0)
var _text := Ui.label("", 24)


static func make(from: float, to: float, by: float, start: float) -> Gauge:
	var g := Gauge.new()
	g.bar.min_value = from
	g.bar.max_value = to
	g.bar.step = by
	g.bar.value = start
	return g


func _ready() -> void:
	add_theme_constant_override(&"separation", 16)
	size_flags_horizontal = SIZE_EXPAND_FILL
	bar.theme = PlateTheme.shared()
	bar.accessibility_name = accessibility_name
	bar.custom_minimum_size = Vector2(160, Ui.TOUCH)
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(bar)
	_text.custom_minimum_size.x = 84
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_text.size_flags_vertical = SIZE_SHRINK_CENTER
	_text.text = text_of.call(bar.value)
	add_child(_text)
	bar.value_changed.connect(func(v: float) -> void:
		_text.text = text_of.call(v)
		moved.emit(v))
