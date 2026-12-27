class_name ItemRow
extends PanelContainer
## Linha de lista tocável: chapinha, título, legenda e avisos à direita. O painel dá
## a altura pelo texto e um botão transparente por cima recebe toque e foco.

signal pressed()

var tone := Ui.GREEN
var hit := Button.new()
var _line := Ui.row(16)
var _held := false
var _picked := false


static func make(heading: String, note_text := "", picture := "", color := Ui.GREEN, floor_height := 84.0) -> ItemRow:
	var r := ItemRow.new()
	r.tone = color
	r.mouse_filter = MOUSE_FILTER_PASS
	r.custom_minimum_size.y = floor_height
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	r.add_child(r._line)
	if not picture.is_empty():
		r._line.add_child(Ui.badge(picture, color))
	var words := Ui.col(0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_child(Ui.para(heading, 24, Ui.BLACK, 700))
	if not note_text.is_empty():
		words.add_child(Ui.para(note_text, Ui.T_NOTE, Ui.MUTED))
	r._line.add_child(words)
	r._add_hit(heading)
	r._restyle()
	return r


func _add_hit(spoken: String) -> void:
	hit.accessibility_name = spoken
	hit.mouse_filter = MOUSE_FILTER_PASS
	for look: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		hit.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	var ring := FocusBox.new()
	ring.expand = 14
	hit.add_theme_stylebox_override(&"focus", ring)
	hit.pressed.connect(func() -> void:
		Sfx.ui(&"tap")
		pressed.emit())
	hit.button_down.connect(_hold.bind(true))
	hit.button_up.connect(_hold.bind(false))
	add_child(hit)


func _hold(on: bool) -> void:
	_held = on
	_restyle()


func _restyle() -> void:
	var box := Ui.sheet(Ui.WHITE.lerp(tone, 0.2) if _held else Ui.WHITE, 8, 14)
	box.content_margin_right = 20
	if _picked:
		box.set_border_width_all(4)
		box.border_color = tone
	add_theme_stylebox_override(&"panel", box)


func pick(on: bool) -> void:
	_picked = on
	_restyle()


func lock(on: bool) -> void:
	hit.disabled = on
	_line.modulate.a = 0.62 if on else 1.0


## Peça antes do texto.
func lead(c: Control) -> void:
	_line.add_child(c)
	_line.move_child(c, 0)


func note(text: String, color := Ui.BLACK) -> void:
	var l := Ui.label(text, Ui.T_BODY, color)
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	_line.add_child(l)


func sign_off(picture: String, color := Ui.BLACK, side := 30.0) -> void:
	_line.add_child(Ui.icon(picture, side, color))
