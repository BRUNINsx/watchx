class_name UiKit
extends RefCounted
## Identidade visual num lugar só. Ninguém cria StyleBox ou cor solta em tela:
## pede aqui. Linguagem: laboratório de testes de impacto (placa de estrada com
## filete, alvo de crash-test, ficha de ensaio em papel, faixa de alerta rara).

const INK := Color("14161b")        ## fundo
const PANEL := Color("1f232c")      ## superfície
const PANEL_HI := Color("2b303c")   ## superfície elevada
const PAPER := Color("f4f1e8")      ## texto principal, ficha de ensaio
const MUTED := Color("9aa1b0")      ## texto secundário sobre fundo escuro
const GRAPHITE := Color("5a5f6b")   ## texto secundário sobre papel
const YELLOW := Color("ffc21a")     ## marca, ação principal
const RED := Color("ff4d3d")        ## perigo, dano
const CYAN := Color("35c2ff")       ## informação, Sandbox
const GREEN := Color("4fd17a")      ## sucesso, dinheiro

const FONT_BODY := "res://assets/fonts/barlow-600.woff2"
const FONT_TITLE := "res://assets/fonts/barlow-condensed-800.woff2"
const ICON_PATH := "res://assets/ui/icons/%s.svg"

## Escala tipográfica (px na base 1280x720; no celular 1 px vale ~0,55 dp).
const T_DISPLAY := 84
const T_TITLE := 46
const T_HEAD := 34
const T_ACTION := 28
const T_BODY := 21
const T_NOTE := 18

const RADIUS := 6
const TOUCH := 64

static var _theme: Theme
## Última entrada foi tecla ou controle: só então o anel de foco aparece.
static var _keys := false


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = load(FONT_BODY)
	t.default_font_size = T_BODY
	t.set_color("font_color", "Label", PAPER)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		t.set_stylebox(state, "Button", _button_box(PANEL_HI, state, false))
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", PAPER)
	t.set_color("font_disabled_color", "Button", MUTED)
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	var edit := panel_box(INK, 1.0, 14)
	edit.set_border_width_all(2)
	edit.border_color = MUTED
	t.set_stylebox("normal", "LineEdit", edit)
	t.set_stylebox("focus", "LineEdit", focus_ring(0))
	t.set_color("font_color", "LineEdit", PAPER)
	t.set_color("caret_color", "LineEdit", YELLOW)
	t.set_font_size("font_size", "LineEdit", 26)
	for bar: String in ["VScrollBar", "HScrollBar"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color(PAPER, 0.06)
		track.set_corner_radius_all(3)
		track.set_content_margin_all(3)
		t.set_stylebox("scroll", bar, track)
		for g: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
			var grab := StyleBoxFlat.new()
			grab.bg_color = Color(PAPER, 0.35)
			grab.set_corner_radius_all(3)
			t.set_stylebox(g, bar, grab)
	_theme = t
	return t


static func panel_box(color := PANEL, alpha := 0.94, margin := 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(color, alpha)
	s.set_corner_radius_all(RADIUS)
	s.set_content_margin_all(margin)
	return s


## Contorno de foco: visível sobre qualquer fundo, por fora da peça.
static func focus_ring(expand := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.set_border_width_all(4)
	s.border_color = PAPER
	s.set_corner_radius_all(RADIUS + 5)
	s.set_expand_margin_all(expand)
	return s


## kind: "primary" (placa amarela), "danger", "info", "paper" (sobre papel) ou "" (neutro).
static func button(text: String, kind := "", min_size := Vector2(160, 64)) -> Button:
	var b := Button.new()
	b.theme = theme()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var base: Color = {"primary": YELLOW, "danger": RED, "info": CYAN, "paper": INK}.get(kind, PANEL_HI)
	var ink := PAPER if kind in ["", "paper"] else INK
	if kind != "":
		for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(state, _button_box(base, state, kind != "paper"))
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(c, ink)
	b.add_theme_color_override("icon_disabled_color", MUTED)
	if kind == "paper":
		b.add_theme_color_override("font_disabled_color", GRAPHITE)
	b.add_theme_font_override("font", load(FONT_TITLE))
	b.add_theme_font_size_override("font_size", T_ACTION)
	b.add_theme_constant_override("h_separation", 12)
	b.pressed.connect(tap_sound)
	b.button_down.connect(_press_scale.bind(b, 0.96))
	b.button_up.connect(_press_scale.bind(b, 1.0))
	return b


## Botão quadrado só com pictograma. `hint` é o nome lido por leitores de tela.
static func icon_button(icon_name: String, hint: String, kind := "", side := 64.0) -> Button:
	var b := button("", kind, Vector2(side, side))
	b.icon = tex(icon_name)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.accessibility_name = hint
	var base: Color = {"primary": YELLOW, "danger": RED, "info": CYAN, "paper": INK}.get(kind, PANEL_HI)
	for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		# Fora da árvore o tema ainda não vale: a caixa é montada aqui.
		var box := _button_box(base, state, not kind in ["", "paper"])
		for m: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			box.set_content_margin(m, side * 0.22)
		b.add_theme_stylebox_override(state, box)
	return b


## Põe um pictograma à esquerda do texto de um botão.
static func with_icon(b: Button, icon_name: String, side := 32) -> Button:
	b.icon = tex(icon_name)
	b.add_theme_constant_override("icon_max_width", side)
	return b


static func label(text: String, size := 20, color := PAPER, title := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", load(FONT_TITLE if title else FONT_BODY))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Texto corrido que quebra linha na largura do pai.
static func paragraph(text: String, size := T_BODY, color := PAPER) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Guarda a referência: `draw_texture` não segura a textura, e sem dono ela
## some antes do quadro sair (vira um quadrado branco).
static func tex(icon_name: String) -> Texture2D:
	if not _icons.has(icon_name):
		var path := ICON_PATH % icon_name
		_icons[icon_name] = load(path if ResourceLoader.exists(path) else ICON_PATH % "alvo")
	return _icons[icon_name]


static var _icons := {}


static func icon(icon_name: String, side := 32.0, color := PAPER) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(icon_name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(side, side)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.modulate = color
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Caixa horizontal ou vertical com espaçamento.
static func box(vertical: bool, gap := 12) -> BoxContainer:
	var b: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	return b


static func spacer(vertical := false) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if vertical:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## Dá o foco sem desenhar o anel quando a pessoa está usando o dedo.
static func focus(c: Control) -> void:
	if c and c.is_inside_tree():
		c.grab_focus(not _keys)


static func track_navigation(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton:
		_keys = true
	elif event is InputEventScreenTouch or event is InputEventMouseButton:
		_keys = false


## Primeiro botão utilizável dentro de um nó, para o foco inicial.
static func first_button(root: Node) -> Control:
	for n: Node in root.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b.is_visible_in_tree() and not b.disabled and b.focus_mode == Control.FOCUS_ALL:
			return b
	return null


static func number(value: int) -> String:
	var s := str(absi(value))
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if value < 0 else "") + s + out


static func money(value: int) -> String:
	return ("-" if value < 0 else "") + "T$ " + number(absi(value))


## Som de toque padrão dos botões.
static func tap_sound() -> void:
	Sfx.ui()


static func _press_scale(b: Button, to: float) -> void:
	if not b.is_inside_tree():
		return
	b.offset_transform_enabled = true
	b.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	var t := b.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale()
	t.tween_property(b, "offset_transform_scale", Vector2.ONE * to, 0.07).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


static func _button_box(base: Color, state: String, plate: bool) -> StyleBox:
	if state == "focus":
		return focus_ring()
	var fill := base
	match state:
		"hover": fill = base.lightened(0.08)
		"pressed", "hover_pressed": fill = base.darkened(0.15)
		"disabled": fill = PANEL_HI if plate else Color(base, 0.5)
	if plate:
		return PlateBox.make(fill, Color(MUTED, 0.35) if state == "disabled" else INK)
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(RADIUS)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.bg_color = fill
	return s
