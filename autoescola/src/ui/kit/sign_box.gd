class_name SignBox
extends StyleBox
## Chapa de placa: fundo, filete por dentro da borda e canto arredondado, como
## nas placas de indicação brasileiras. Toda ação importante da interface é uma.

var fill := Color.WHITE
var line := Color.BLACK
var radius := 12.0
var inset := 5.0                 ## Da borda até o filete.
var line_w := 3.0
var _a := StyleBoxFlat.new()
var _b := StyleBoxFlat.new()


static func make(fill_color: Color, line_color: Color, corner := 12.0, gap := 5.0, width := 3.0) -> SignBox:
	var s := SignBox.new()
	s.fill = fill_color
	s.line = line_color
	s.radius = corner
	s.inset = gap
	s.line_w = width
	s._a.bg_color = fill_color
	s._a.set_corner_radius_all(int(corner))
	s._b.draw_center = false
	s._b.border_color = line_color
	s._b.set_border_width_all(int(width))
	s._b.set_corner_radius_all(int(maxf(corner - gap, 2.0)))
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


func margin(all: float) -> SignBox:
	set_content_margin_all(all)
	return self


func _draw(item: RID, rect: Rect2) -> void:
	_a.draw(item, rect)
	if line_w > 0.0:
		_b.draw(item, rect.grow(-inset))
