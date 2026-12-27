class_name CatPlate
extends PanelContainer
## Letra da categoria numa placa branca pequena.


static func make(cat: String, side := 56.0, on := true) -> CatPlate:
	var p := CatPlate.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.custom_minimum_size = Vector2(side, side)
	p.accessibility_name = Fmt.cat_title(cat)
	p.add_theme_stylebox_override("panel", SignBox.make(Ui.WHITE if on else Ui.STEEL, Ui.BLACK, 10, 4, 3).margin(8))
	var l := Ui.title(cat, int(side * (0.6 if cat.length() == 1 else 0.38)))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p
