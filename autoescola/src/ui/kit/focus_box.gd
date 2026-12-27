class_name FocusBox
extends StyleBox
## Anel de foco em duas cores (preto por fora, amarelo por dentro): aparece tanto
## sobre o verde das placas quanto sobre o fundo claro.

var expand := 5
var _out := StyleBoxFlat.new()
var _in := StyleBoxFlat.new()


func _init() -> void:
	for s: StyleBoxFlat in [_out, _in]:
		s.draw_center = false
		s.set_corner_radius_all(14)
	_out.border_color = Color("17191b")
	_out.set_border_width_all(7)
	_in.border_color = Color("ffc20e")
	_in.set_border_width_all(4)


func _draw(item: RID, rect: Rect2) -> void:
	_out.draw(item, rect.grow(expand + 1))
	_in.draw(item, rect.grow(expand - 0.5))
