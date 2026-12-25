class_name PlateBox
extends StyleBox
## Placa de estrada: chapa com o filete por dentro da borda. É a assinatura
## visual do jogo, reservada para a ação principal de cada tela.

var plate := StyleBoxFlat.new()
var line := StyleBoxFlat.new()
var inset := 5.0


static func make(fill: Color, line_color: Color, radius := 9, line_width := 3, line_inset := 5.0) -> PlateBox:
	var b := PlateBox.new()
	b.plate.bg_color = fill
	b.plate.set_corner_radius_all(radius)
	b.line.draw_center = false
	b.line.border_color = line_color
	b.line.set_border_width_all(line_width)
	b.line.set_corner_radius_all(maxi(radius - int(line_inset * 0.6), 2))
	b.inset = line_inset
	b.set_margins(22, 10)
	return b


func set_margins(h: float, v: float) -> void:
	content_margin_left = h
	content_margin_right = h
	content_margin_top = v
	content_margin_bottom = v


func _draw(ci: RID, rect: Rect2) -> void:
	plate.draw(ci, rect)
	line.draw(ci, rect.grow(-inset))
