class_name RowButton
extends Button
## Linha tocável de lista: pictograma, título, legenda e algo à direita (preço,
## estrelas, contagem). Selecionada vira papel com tinta escura.

var _title: Label
var _sub: Label
var _icon: TextureRect
var _row: HBoxContainer
var _stars: StarRow
## CanvasItem -> [cor normal, cor quando selecionada]
var _tints: Dictionary = {}


static func make(title: String, subtitle := "", icon_name := "", height := 76.0, title_size := 28) -> RowButton:
	var b := RowButton.new()
	b._build(title, subtitle, icon_name, height, title_size)
	return b


func _build(title: String, subtitle: String, icon_name: String, height: float, title_size: int) -> void:
	theme = UiKit.theme()
	custom_minimum_size = Vector2(0, height)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	accessibility_name = title
	_row = UiKit.box(false, 14) as HBoxContainer
	_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_row.offset_left = 16
	_row.offset_right = -16
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	if not icon_name.is_empty():
		_icon = UiKit.icon(icon_name, 34)
		_row.add_child(_icon)
		_tints[_icon] = [UiKit.PAPER, UiKit.INK]
	var col := UiKit.box(true, -4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(col)
	_title = _text(col, title, title_size, true, UiKit.PAPER, UiKit.INK)
	if not subtitle.is_empty():
		_sub = _text(col, subtitle, UiKit.T_NOTE, false, UiKit.MUTED, UiKit.GRAPHITE)
	pressed.connect(UiKit.tap_sound)
	set_selected(false)


func _text(parent: Control, text_value: String, size_px: int, title: bool, normal: Color, on: Color) -> Label:
	var l := UiKit.label(text_value, size_px, normal, title)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	_tints[l] = [normal, on]
	return l


func set_subtitle(t: String) -> void:
	if _sub:
		_sub.text = t


## Texto à direita (número, preço, situação).
func add_note(text_value: String, color := UiKit.PAPER, size_px := 24) -> Label:
	var l := UiKit.label(text_value, size_px, color, true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(l)
	_tints[l] = [color, UiKit.INK]
	return l


func add_trailing(c: Control) -> void:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(c)
	if c is StarRow:
		_stars = c


func add_trailing_icon(icon_name: String, side := 28.0, color := UiKit.PAPER) -> TextureRect:
	var t := UiKit.icon(icon_name, side, color)
	_row.add_child(t)
	_tints[t] = [color, UiKit.INK]
	return t


func set_selected(on: bool, base := UiKit.PANEL_HI, alpha := 1.0) -> void:
	if _stars:
		_stars.set_on_paper(on)
	var fill := UiKit.PAPER if on else base
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var s := UiKit.panel_box(fill, 1.0 if on else alpha, 0)
		if state == "hover":
			s.bg_color = Color(fill.lightened(0.06), maxf(s.bg_color.a, 0.35))
		elif state.contains("pressed"):
			s.bg_color = Color(fill.darkened(0.12), maxf(s.bg_color.a, 0.5))
		add_theme_stylebox_override(state, s)
	add_theme_stylebox_override("focus", UiKit.focus_ring(-1))
	for item: CanvasItem in _tints:
		var c: Color = _tints[item][1 if on else 0]
		if item is Label:
			(item as Label).add_theme_color_override("font_color", c)
		else:
			item.modulate = c
