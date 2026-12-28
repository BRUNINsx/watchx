class_name Choice
extends GridContainer
## Opções à vista, uma escolhida (placa verde). Serve também de Não/Sim.

signal changed(id: Variant)

var value: Variant
var _cells := {}


## `options`: [[id, texto, pictograma opcional], ...]. `per_line` 0 = tudo numa linha.
static func make(options: Array, current: Variant, per_line := 0, height := float(Ui.TOUCH)) -> Choice:
	var c := Choice.new()
	c.columns = per_line if per_line > 0 else maxi(options.size(), 1)
	c.add_theme_constant_override(&"h_separation", 8)
	c.add_theme_constant_override(&"v_separation", 8)
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	for o: Array in options:
		var b := Ui.button(o[1], "", Vector2(0, height), o.size() < 3)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override(&"font_size", Ui.T_BODY)
		if o.size() > 2:
			Ui.mark(b, o[2], 30)
		b.pressed.connect(c._take.bind(o[0]))
		c.add_child(b)
		c._cells[o[0]] = b
	c.put(current)
	return c


static func yes_no(on: bool, spoken: String) -> Choice:
	var c := make([[false, "Não"], [true, "Sim"]], on)
	c.size_flags_horizontal = SIZE_SHRINK_END
	for b: Button in c._cells.values():
		b.custom_minimum_size.x = 92
		b.accessibility_name = "%s: %s" % [spoken, b.text]
	return c


func cell(id: Variant) -> Button:
	return _cells[id]


## Marca sem avisar. Número salvo em JSON volta como 60.0 e casa com 60.
func put(id: Variant) -> void:
	for k: Variant in _cells:
		var on: bool = str(k) == str(id) or ((k is int or k is float) and (id is int or id is float) and is_equal_approx(k, id))
		if on:
			value = k
		Ui.paint(_cells[k], "go" if on else "", (_cells[k] as Button).icon == null)


func _take(id: Variant) -> void:
	if id != value:
		put(id)
		changed.emit(id)
