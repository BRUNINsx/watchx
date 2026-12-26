class_name TouchButton
extends TouchControl
## Botão de jogo na tela. Segura a ação enquanto o dedo estiver nele.

signal tapped()

var action := ""
var icon_name := "": set = set_icon
var shape := "round"
var text := "": set = set_text
## Ligado sem o dedo em cima (corrida travada).
var lit := false: set = set_lit

var _tex: Texture2D
var _font: Font


static func make(name_id: String) -> TouchButton:
	var d: Array = TouchLayout.DEFS[name_id]
	var b := TouchButton.new()
	b.id = name_id
	b.name = name_id.to_pascal_case()
	b.action = d[4]
	b.icon_name = d[5]
	b.accessibility_name = d[6]
	b.shape = d[7]
	return b


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_font = load(UiKit.FONT_TITLE)


func set_icon(n: String) -> void:
	if n != icon_name:
		icon_name = n
		_tex = UiKit.tex(n)
		queue_redraw()


func set_text(t: String) -> void:
	if t != text:
		text = t
		queue_redraw()


func set_lit(on: bool) -> void:
	if on != lit:
		lit = on
		queue_redraw()


func _touch_down(_at: Vector2) -> void:
	if not action.is_empty():
		hold(action)
	Controls.vibrate(12)
	tapped.emit()
	queue_redraw()


func _draw() -> void:
	var on := is_held() or lit
	var r := Rect2(Vector2.ZERO, size)
	var k := minf(size.x, size.y)
	var radius := k * 0.5
	if shape == "pedal":
		radius = k * 0.17
	elif shape == "prompt":
		radius = k * 0.2
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(radius))
	box.corner_detail = 12
	box.set_border_width_all(maxi(2, int(k * 0.028)))
	box.bg_color = UiKit.YELLOW if on else Color(UiKit.INK, 0.62)
	box.border_color = UiKit.INK if on else (UiKit.RED if shape == "danger" else Color(UiKit.PAPER, 0.62))
	if shape == "prompt" and not on:
		box.bg_color = UiKit.YELLOW
		box.border_color = UiKit.INK
	draw_style_box(box, r)
	var ink := UiKit.INK if on or shape == "prompt" else UiKit.PAPER
	if shape == "prompt":
		_draw_prompt(ink)
		return
	if shape == "pedal":
		# Ranhuras do pedal no pé e na cabeça da chapa.
		for i in 3:
			for y: float in [size.y * 0.1 + i * 7.0, size.y * 0.9 - i * 7.0]:
				draw_line(Vector2(size.x * 0.22, y), Vector2(size.x * 0.78, y), Color(ink, 0.3), 3.0)
	var side := k * 0.56
	draw_texture_rect(_tex, Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side)), false, ink)


func _draw_prompt(ink: Color) -> void:
	var side := size.y * 0.5
	var px := int(size.y * 0.38)
	var avail := size.x - side - size.y * 0.6
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	# Texto comprido encolhe até caber; nunca é cortado.
	while w > avail and px > 14:
		px -= 1
		w = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := (size.x - side - 10.0 - w) * 0.5
	draw_texture_rect(_tex, Rect2(x, (size.y - side) * 0.5, side, side), false, ink)
	draw_string(_font, Vector2(x + side + 10.0, size.y * 0.5 + px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
