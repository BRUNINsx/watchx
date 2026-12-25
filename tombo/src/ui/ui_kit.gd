class_name UiKit
extends RefCounted
## Identidade visual num lugar só. Ninguém cria StyleBox ou cor solta em tela:
## pede aqui. Linguagem: laboratório de testes de impacto (faixa de alerta,
## alvo de crash-test, letra de placa de estrada).

const INK := Color("14161b")        ## fundo
const PANEL := Color("1f232c")      ## superfície
const PANEL_HI := Color("2b303c")   ## superfície elevada
const PAPER := Color("f4f1e8")      ## texto principal
const MUTED := Color("9aa1b0")      ## texto secundário
const YELLOW := Color("ffc21a")     ## marca, ação principal
const RED := Color("ff4d3d")        ## perigo, dano
const CYAN := Color("35c2ff")       ## informação, Sandbox
const GREEN := Color("4fd17a")      ## sucesso, dinheiro

const FONT_BODY := "res://assets/fonts/barlow-600.woff2"
const FONT_TITLE := "res://assets/fonts/barlow-condensed-800.woff2"

const RADIUS := 6

static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = load(FONT_BODY)
	t.default_font_size = 20
	t.set_color("font_color", "Label", PAPER)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(state, "Button", _button_box(PANEL_HI, state))
	t.set_color("font_color", "Button", PAPER)
	t.set_color("font_hover_color", "Button", PAPER)
	t.set_color("font_pressed_color", "Button", PAPER)
	t.set_color("font_disabled_color", "Button", Color(MUTED, 0.6))
	t.set_stylebox("panel", "PanelContainer", panel_box())
	_theme = t
	return t


static func panel_box(color := PANEL, alpha := 0.94, margin := 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(color, alpha)
	s.set_corner_radius_all(RADIUS)
	s.set_content_margin_all(margin)
	return s


## kind: "primary" (amarelo), "danger", "info" ou "" (neutro).
static func button(text: String, kind := "", min_size := Vector2(160, 56)) -> Button:
	var b := Button.new()
	b.theme = theme()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	var base: Color = {"primary": YELLOW, "danger": RED, "info": CYAN}.get(kind, PANEL_HI)
	if kind != "":
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(state, _button_box(base, state))
		for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, INK)
	b.add_theme_font_override("font", load(FONT_TITLE))
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(func() -> void: Sfx.ui())
	return b


static func label(text: String, size := 20, color := PAPER, title := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", load(FONT_TITLE if title else FONT_BODY))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func money(value: int) -> String:
	var s := str(absi(value))
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if value < 0 else "") + "T$ " + s + out


static func _button_box(base: Color, state: String) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(RADIUS)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	match state:
		"hover":
			s.bg_color = base.lightened(0.08)
		"pressed":
			s.bg_color = base.darkened(0.15)
		"disabled":
			s.bg_color = Color(base, 0.35)
		"focus":
			s.bg_color = Color.TRANSPARENT
			s.draw_center = false
			s.set_border_width_all(3)
			s.border_color = PAPER
		_:
			s.bg_color = base
	return s
