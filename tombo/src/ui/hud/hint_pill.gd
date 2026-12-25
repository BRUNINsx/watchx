class_name HintPill
extends PanelContainer
## Dica contextual acima do centro inferior: mostra a tecla do controle ou vira
## botão quando há o que fazer (desvirar o carro).

var _key: Label
var _key_box: PanelContainer
var _text: Label
var _button: Button
var _what := Callable()
var _state := ""


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_bottom = -178
	offset_top = -178
	var row := UiKit.box(false, 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_key_box = PanelContainer.new()
	_key_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var round_box := UiKit.panel_box(UiKit.PAPER, 1.0, 0)
	round_box.set_corner_radius_all(20)
	round_box.content_margin_left = 13
	round_box.content_margin_right = 13
	_key_box.add_theme_stylebox_override("panel", round_box)
	_key = UiKit.label("A", 28, UiKit.INK, true)
	_key_box.add_child(_key)
	row.add_child(_key_box)
	_text = UiKit.label("", 28, UiKit.PAPER, true)
	HudInfo.outline(_text)
	row.add_child(_text)
	_button = UiKit.button("", "primary", Vector2(210, 72))
	_button.focus_mode = Control.FOCUS_NONE
	_button.pressed.connect(func() -> void:
		if _what.is_valid():
			_what.call())
	row.add_child(_button)


func show_hint(key: String, text: String) -> void:
	_show_as(key + text, false)
	_key_box.visible = not key.is_empty()
	_key.text = key
	_text.text = text


func show_action(icon_name: String, text: String, what: Callable) -> void:
	_what = what
	_show_as(text, true)
	_button.text = text
	UiKit.with_icon(_button, icon_name, 36)


func _show_as(state: String, as_button: bool) -> void:
	_button.visible = as_button
	_text.visible = not as_button
	if as_button:
		_key_box.visible = false
	if not visible or state != _state:
		_state = state
		visible = true
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.15)
