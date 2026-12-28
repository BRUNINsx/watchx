class_name PrepChip
extends Button
## Ficha da lista de preparação: pequena para não tapar a cabine, com alvo de toque
## inteiro. O que já foi feito fica riscado e ainda pode ser revisto.

const PX := 18
const HIGH := 40.0

var done := false
var _label := ""


static func make(label: String, is_done: bool) -> PrepChip:
	var c := PrepChip.new()
	c._label = label
	c.done = is_done
	c.accessibility_name = label + (", feito" if is_done else "")
	c.custom_minimum_size = Vector2(maxf(Ui.TOUCH, Ui.font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x + 32.0), Ui.TOUCH)
	for look: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		c.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	c.add_theme_stylebox_override(&"focus", FocusBox.new())
	return c


func _draw() -> void:
	var r := Rect2(4, (size.y - HIGH) * 0.5, size.x - 8, HIGH)
	draw_style_box(Ui.sheet(Color(Ui.NIGHT, 0.5) if done else Ui.YELLOW, 7, 0), r)
	var f := Ui.font()
	var w := f.get_string_size(_label, HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x
	var x := (size.x - w) * 0.5
	var ink := Ui.WHITE if done else Ui.BLACK
	draw_string(f, Vector2(x, r.get_center().y + 6.5), _label, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, ink)
	if done:
		draw_line(Vector2(x - 4, r.get_center().y + 1), Vector2(x + w + 4, r.get_center().y + 1), ink, 2.0)
