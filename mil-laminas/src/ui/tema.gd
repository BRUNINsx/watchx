class_name Tema
extends RefCounted
## Cores, letras e peças da interface: laca vermelha, tinta escura, papel e ouro.

const TINTA := Color("1c1116"); const LACA := Color("b3242b"); const LACA2 := Color("7d1420"); const OURO := Color("dba544"); const PAPEL := Color("f5ead4"); const PAPEL2 := Color("e6d5b4"); const TEXTO := Color("35232a"); const FRACO := Color("7b6358")
static var titulo: Font = load("res://assets/fontes/dela.woff2")
static var texto: Font = load("res://assets/fontes/round500.woff2")
static var forte: Font = load("res://assets/fontes/round800.woff2")
static var _t: Theme


static func caixa(cor: Color, raio := 8, borda := Color.TRANSPARENT, larg := 0, mx := 16, my := 10, baixo := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = cor; s.set_corner_radius_all(raio); s.corner_detail = 4; s.border_color = borda; s.set_border_width_all(larg)
	if baixo: s.border_width_bottom = baixo
	s.content_margin_left = mx; s.content_margin_right = mx; s.content_margin_top = my; s.content_margin_bottom = my
	return s


static func tema() -> Theme:
	if _t: return _t
	_t = Theme.new(); _t.default_font = texto; _t.default_font_size = 20
	_t.set_color("font_color", "Label", TEXTO)
	var v := VScrollBar.new(); v.free()
	_t.set_stylebox("scroll", "VScrollBar", caixa(Color(0, 0, 0, 0.08), 4, Color.TRANSPARENT, 0, 3, 0)); _t.set_stylebox("grabber", "VScrollBar", caixa(Color(LACA, 0.55), 4, Color.TRANSPARENT, 0, 3, 0)); _t.set_stylebox("grabber_highlight", "VScrollBar", caixa(LACA, 4, Color.TRANSPARENT, 0, 3, 0)); _t.set_stylebox("grabber_pressed", "VScrollBar", caixa(LACA, 4, Color.TRANSPARENT, 0, 3, 0))
	for e in ["normal", "focus", "read_only"]: _t.set_stylebox(e, "TextEdit", caixa(Color.WHITE, 6, PAPEL2, 2, 10, 8))
	_t.set_color("font_color", "TextEdit", TEXTO); _t.set_color("caret_color", "TextEdit", LACA); _t.set_font_size("font_size", "TextEdit", 14)
	return _t


static var _img := {}  ## guarda as imagens usadas: recarregar a cada desenho deixaria tudo branco
static func _tex(c: String) -> Texture2D:
	if not _img.has(c): _img[c] = load(c)
	return _img[c]
static func icone(n: String) -> Texture2D: return _tex("res://assets/icones/%s.svg" % n)
static func arma(a: Dictionary, v := false) -> Texture2D: return _tex("res://assets/armas/%s%s.webp" % [a.id, "_v" if v and a.i > 0 else ""])
static func rar(r: int, sobre_escuro := false) -> Color:
	var c := Color(Dados.RAR[r].color)
	return Color("efe6da") if sobre_escuro and r in [8, 10] else (c.lightened(0.4) if sobre_escuro else c)


static func rotulo(t: String, tam := 20, cor := TEXTO, f: Font = null, quebra := false) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", tam); l.add_theme_color_override("font_color", cor)
	l.add_theme_font_override("font", f if f else texto)
	if quebra: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l


static func contornar(l: Label, n := 8, cor := TINTA) -> Label: l.add_theme_constant_override("outline_size", n); l.add_theme_color_override("font_outline_color", cor); return l


## tipo: "pri" vermelho, "esc" escuro, "claro" papel, "chip" pequeno que liga e desliga
static func botao(t: String, fn: Callable, tipo := "claro", ic := "", tam := 21) -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_override("font", forte); b.add_theme_font_size_override("font_size", tam); b.mouse_filter = Control.MOUSE_FILTER_PASS
	var fundo: Color = {"pri": LACA, "esc": Color(TINTA, 0.86), "claro": Color("fffaf0"), "chip": Color("fffaf0")}[tipo]; var borda: Color = {"pri": LACA2, "esc": Color(OURO, 0.65), "claro": Color("cdb68e"), "chip": Color("cdb68e")}[tipo]; var letra: Color = PAPEL if tipo in ["pri", "esc"] else TEXTO
	var my := 6 if tipo == "chip" else 11; var baixo := 5 if tipo != "chip" else 2
	b.add_theme_stylebox_override("normal", caixa(fundo, 8, borda, 2, 14 if tipo == "chip" else 20, my, baixo)); b.add_theme_stylebox_override("hover", b.get_theme_stylebox("normal"))
	var p := caixa(fundo.darkened(0.12), 8, borda, 2, 14 if tipo == "chip" else 20, my, 2); p.content_margin_top = my + baixo - 2; b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", caixa(Color(fundo, 0.45) if tipo != "pri" else Color("a89a88"), 8, Color(borda, 0.4), 2, 20, my, baixo))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(c, letra)
	b.add_theme_color_override("font_disabled_color", Color(letra, 0.6))
	if tipo == "chip":
		b.toggle_mode = true; var lig := caixa(LACA, 8, LACA2, 2, 14, my, 2); b.add_theme_stylebox_override("pressed", lig); b.add_theme_stylebox_override("hover_pressed", lig); b.add_theme_color_override("font_pressed_color", PAPEL); b.add_theme_color_override("font_hover_pressed_color", PAPEL); b.custom_minimum_size.y = 46
	else: b.custom_minimum_size.y = 56
	if ic != "":
		b.icon = icone(ic); b.expand_icon = false; b.add_theme_constant_override("icon_max_width", 26); b.add_theme_constant_override("h_separation", 10)
		for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]: b.add_theme_color_override(c, letra if tipo != "claro" else LACA)
		b.add_theme_color_override("icon_disabled_color", Color(letra, 0.5))
	b.pressed.connect(func(): Som.toca("toque", 0.6); Som.vibra(8); fn.call()); mola(b); return b


## O botão afunda no toque e volta com um pulinho. Não mexe no lugar dele na tela, só no desenho.
static func mola(b: BaseButton) -> void:
	b.offset_transform_enabled = true; b.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	b.button_down.connect(func(): b.create_tween().tween_property(b, "offset_transform_scale", Vector2(0.93, 0.93), 0.05))
	b.button_up.connect(func(): if b.is_inside_tree(): b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(b, "offset_transform_scale", Vector2.ONE, 0.22))


## Entrada em cascata: cada peça sobe e aparece um pouco depois da anterior.
static func entrar(l: Array, de := Vector2(0, 26), passo := 0.035, atraso := 0.0) -> void:
	for i in l.size():
		var c: Control = l[i]; c.offset_transform_enabled = true; c.offset_transform_visual_only = true; c.offset_transform_position = de; c.modulate.a = 0.0; var t := c.create_tween().set_parallel(); var q := atraso + minf(i, 14) * passo
		t.tween_property(c, "offset_transform_position", Vector2.ZERO, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(q); t.tween_property(c, "modulate:a", 1.0, 0.16).set_delay(q)


static func painel(cor := PAPEL, raio := 10, borda := Color.TRANSPARENT, larg := 0, mx := 16, my := 12) -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", caixa(cor, raio, borda, larg, mx, my)); p.mouse_filter = Control.MOUSE_FILTER_PASS; return p


static func pilha(vert: bool, sep := 10, filhos: Array = []) -> BoxContainer:
	var b: BoxContainer = VBoxContainer.new() if vert else HBoxContainer.new(); b.add_theme_constant_override("separation", sep); b.mouse_filter = Control.MOUSE_FILTER_PASS
	for f in filhos: b.add_child(f)
	return b


static func imagem(t: Texture2D, lado: float, cor := Color.WHITE) -> TextureRect:
	var i := TextureRect.new(); i.texture = t; i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; i.custom_minimum_size = Vector2(lado, lado); i.modulate = cor; i.mouse_filter = Control.MOUSE_FILTER_IGNORE; return i


static func medidor(v: float, cor := LACA, alt := 10) -> Control:
	var b := Panel.new(); b.custom_minimum_size = Vector2(60, alt); b.add_theme_stylebox_override("panel", caixa(Color(0, 0, 0, 0.13), alt / 2)); b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := Panel.new(); f.add_theme_stylebox_override("panel", caixa(cor, alt / 2)); f.anchor_right = clampf(v, 0, 1); f.anchor_bottom = 1; f.visible = v > 0.01; f.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(f); return b


static func moedas(n: int, cor := PAPEL, tam := 22) -> BoxContainer:
	var m := Moeda.new(); m.custom_minimum_size = Vector2(tam, tam); return pilha(false, 7, [m, rotulo(milhar(n), tam, cor, forte)])


class Moeda extends Control:
	func _draw() -> void:
		var r := size.x * 0.5; var c := Vector2(r, size.y * 0.5); draw_circle(c, r, Color("8a5a12"), true, -1, true); draw_circle(c, r * 0.86, Color("f2c14e"), true, -1, true); draw_rect(Rect2(c - Vector2.ONE * r * 0.28, Vector2.ONE * r * 0.56), Color("8a5a12"))


static func milhar(n: int) -> String:
	var s := str(n); var r := ""
	for i in s.length(): r += s[i] + ("." if (s.length() - i - 1) % 3 == 0 and i < s.length() - 1 else "")
	return r


## chances minúsculas aparecem inteiras: 0,0000001%
static func pct(p: float) -> String:
	var casas := 1 if p >= 10 else (2 if p >= 0.1 else 3)
	while casas < 10 and p < 0.1 and absf(p - snappedf(p, pow(10, -casas))) > p * 0.02: casas += 1
	var s := String.num(p, casas)
	if s.contains("e") : s = "%.*f" % [casas, p]
	return s.replace(".", ",") + "%"


static func limpar(n: Node) -> void:
	for f in n.get_children(): n.remove_child(f); f.queue_free()
