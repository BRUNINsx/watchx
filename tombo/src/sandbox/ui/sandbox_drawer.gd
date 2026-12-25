class_name SandboxDrawer
extends Control
## Gaveta que entra pela esquerda. Enquanto aberta, os controles de jogo somem;
## tocar fora fecha. As gavetas de verdade montam o conteúdo em `_build`.

signal closed()

const WIDTH := 640.0
const SLIDE := 0.18

var mode: SandboxMode
var title := ""

var body := VBoxContainer.new()

var _sheet := PanelContainer.new()
var _closing := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := UiKit.panel_box(UiKit.INK, 0.96, 18)
	style.set_corner_radius_all(0)
	style.content_margin_top = 28
	style.border_width_right = 3
	style.border_color = UiKit.CYAN
	_sheet.add_theme_stylebox_override("panel", style)
	_sheet.theme = UiKit.theme()
	_sheet.anchor_bottom = 1.0
	_sheet.offset_right = WIDTH
	_sheet.draw.connect(_draw_stripe)
	add_child(_sheet)
	body.add_theme_constant_override("separation", 12)
	_sheet.add_child(body)
	var head := HBoxContainer.new()
	body.add_child(head)
	var label := UiKit.label(title.to_upper(), 40, UiKit.PAPER, true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(label)
	var close_button := make_button("close", "", Vector2(64, 64))
	close_button.pressed.connect(close)
	head.add_child(close_button)
	_build()
	_sheet.position.x = -WIDTH
	create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).tween_property(_sheet, "position:x", 0.0, SLIDE)
	# Quem abriu pelo controle precisa de um botão com foco para navegar.
	if Controls.using_gamepad:
		close_button.grab_focus.call_deferred()


func _build() -> void:
	pass


func close() -> void:
	if _closing:
		return
	_closing = true
	Sfx.ui()
	closed.emit()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(_sheet, "position:x", -WIDTH - 10.0, SLIDE * 0.7)
	t.tween_callback(queue_free)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		close()


## Faixa de alerta no topo, em ciano: a cor do Sandbox.
func _draw_stripe() -> void:
	var h := 10.0
	_sheet.draw_rect(Rect2(0, 0, _sheet.size.x, h), UiKit.CYAN)
	var x := 0.0
	while x + 14.0 + h <= _sheet.size.x:
		_sheet.draw_colored_polygon([Vector2(x, h), Vector2(x + 14.0, h), Vector2(x + 14.0 + h, 0), Vector2(x + h, 0)], UiKit.INK)
		x += 28.0


# --- Peças comuns -------------------------------------------------------------------

func make_button(icon: String, text: String, min_size: Vector2, look := SandboxButton.Look.SLOT) -> SandboxButton:
	var b := SandboxButton.create(icon, text, min_size, look)
	b.rest = UiKit.PANEL_HI
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(func() -> void: Sfx.ui())
	return b


## Botão de apagar que pede um segundo toque antes de agir.
func make_risky(icon: String, text: String, min_size: Vector2, run: Callable, look := SandboxButton.Look.CHIP) -> SandboxButton:
	var b := make_button(icon, text, min_size, look)
	b.accent = UiKit.RED
	b.pressed.connect(func() -> void:
		if b.lit:
			run.call()
			return
		b.set_state("Confirmar" if not text.is_empty() else "", "check", true)
		await get_tree().create_timer(2.5, true, false, true).timeout
		if is_instance_valid(b):
			b.set_state(text, icon, false))
	return b


## Lista que rola com o dedo.
func make_scroll() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.scroll_deadzone = 12
	return s


func heading(text: String) -> Label:
	return UiKit.label(text, 18, UiKit.MUTED)


## Escolha de uma entre poucas opções: [[id, rótulo]].
func make_choice(options: Array, current: String, picked: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for o: Array in options:
		var b := make_button("", o[1], Vector2(64, 64), SandboxButton.Look.CHIP)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.lit = o[0] == current
		b.pressed.connect(func() -> void:
			for other: SandboxButton in row.get_children():
				other.lit = other == b
				other.queue_redraw()
			picked.call(o[0]))
		row.add_child(b)
	return row


## Campo de texto que abre o teclado do aparelho ao toque.
func make_field(hint: String, value := "") -> LineEdit:
	var f := LineEdit.new()
	f.placeholder_text = hint
	f.text = value
	f.max_length = 40
	f.custom_minimum_size.y = 64
	f.add_theme_font_size_override("font_size", 22)
	f.add_theme_color_override("font_color", UiKit.PAPER)
	f.add_theme_color_override("font_placeholder_color", UiKit.MUTED)
	f.add_theme_color_override("caret_color", UiKit.CYAN)
	f.add_theme_stylebox_override("normal", UiKit.panel_box(UiKit.PANEL_HI, 1.0, 14))
	var focus := UiKit.panel_box(UiKit.PANEL_HI, 1.0, 14)
	focus.set_border_width_all(2)
	focus.border_color = UiKit.CYAN
	f.add_theme_stylebox_override("focus", focus)
	f.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenTouch and not event.pressed and not f.is_editing():
			f.grab_focus()
			f.edit())
	return f
