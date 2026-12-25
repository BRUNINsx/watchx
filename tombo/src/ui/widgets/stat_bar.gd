class_name StatBar
extends Control
## Atributo 0..1 com régua. Mostra três coisas: o valor, o ganho de uma melhoria
## (verde) e a marca do veículo em uso, para comparar sem decorar número.

var caption := ""
var value := 0.0
var gain := 0.0
## -1 = sem marca de comparação.
var reference := -1.0

const CAPTION_W := 132.0
const NUMBER_W := 46.0
const BAR_H := 14.0

var _font: Font
var _title: Font
var _shown := 0.0
var _tween: Tween


func _init(text := "") -> void:
	caption = text
	custom_minimum_size = Vector2(320, 34)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load(UiKit.FONT_BODY)
	_title = load(UiKit.FONT_TITLE)


func show_value(v: float, gain_to := 0.0, compare := -1.0) -> void:
	value = clampf(v, 0.0, 1.0)
	gain = clampf(gain_to, 0.0, 1.0 - value)
	reference = compare
	if not is_inside_tree():
		_set_shown(value)
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_shown, _shown, value, 0.35).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _set_shown(v: float) -> void:
	_shown = v
	queue_redraw()


func _draw() -> void:
	var y := (size.y - BAR_H) * 0.5
	var w := size.x - CAPTION_W - NUMBER_W
	draw_string(_font, Vector2(0, size.y * 0.5 + 7), caption, HORIZONTAL_ALIGNMENT_LEFT, CAPTION_W, UiKit.T_BODY, UiKit.PAPER)
	draw_rect(Rect2(CAPTION_W, y, w, BAR_H), Color(UiKit.PAPER, 0.12))
	draw_rect(Rect2(CAPTION_W, y, w * _shown, BAR_H), UiKit.PAPER)
	if gain > 0.001:
		draw_rect(Rect2(CAPTION_W + w * _shown, y, w * gain, BAR_H), UiKit.GREEN)
	for i in range(1, 10):
		var x := CAPTION_W + w * i / 10.0
		draw_line(Vector2(x, y), Vector2(x, y + BAR_H), Color(UiKit.INK, 0.75), 2.0)
	if reference >= 0.0:
		var x := CAPTION_W + w * clampf(reference, 0.0, 1.0)
		draw_colored_polygon([Vector2(x - 7, y - 9), Vector2(x + 7, y - 9), Vector2(x, y + 1)], UiKit.YELLOW)
		draw_line(Vector2(x, y), Vector2(x, y + BAR_H), UiKit.YELLOW, 3.0)
	draw_string(_title, Vector2(size.x - NUMBER_W, size.y * 0.5 + 9), str(roundi((_shown + gain) * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, NUMBER_W, 26, UiKit.GREEN if gain > 0.001 else UiKit.PAPER)
