class_name Segmented
extends HBoxContainer
## Escolha de uma opção entre poucas, todas à vista. O selecionado fica em papel.

signal selected(id: Variant)

var _buttons: Dictionary = {}   # id -> Button
var _group := ButtonGroup.new()


## options: lista de [id, texto] ou [id, texto, ícone].
static func make(options: Array, current: Variant, min_w := 0.0) -> Segmented:
	var s := Segmented.new()
	s.add_theme_constant_override("separation", 4)
	for o: Array in options:
		s._add(o[0], o[1], o[2] if o.size() > 2 else "", min_w)
	s.select(current)
	return s


func select(id: Variant) -> void:
	for key: Variant in _buttons:
		(_buttons[key] as Button).set_pressed_no_signal(_same(key, id))
		_paint(_buttons[key])


func button_of(id: Variant) -> Button:
	return _buttons.get(id)


func current() -> Variant:
	for key: Variant in _buttons:
		if (_buttons[key] as Button).button_pressed:
			return key
	return null


func _add(id: Variant, text: String, icon_name: String, min_w: float) -> void:
	var b := UiKit.button(text, "", Vector2(min_w, UiKit.TOUCH))
	b.toggle_mode = true
	b.button_group = _group
	b.add_theme_font_size_override("font_size", 24)
	if not icon_name.is_empty():
		UiKit.with_icon(b, icon_name, 28)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var on := UiKit.panel_box(UiKit.PAPER, 1.0, 12)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.toggled.connect(func(pressed_now: bool) -> void:
		_paint(b)
		if pressed_now:
			selected.emit(id))
	add_child(b)
	_buttons[id] = b


func _paint(b: Button) -> void:
	var c := UiKit.INK if b.button_pressed else UiKit.PAPER
	for key: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color",
			"icon_normal_color", "icon_hover_color", "icon_focus_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(key, c)


## Save em JSON devolve 60.0 onde a opção é 60.
func _same(a: Variant, b: Variant) -> bool:
	if a is String or b is String:
		return str(a) == str(b)
	return float(a) == float(b)
