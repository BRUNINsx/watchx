class_name PlateTheme
## O Theme do jogo. Cada papel de placa vira uma variação de Button ("PlateGo",
## "PlateGoTight"), então as caixas são as mesmas para todos os botões da tela.

static var _made: Theme


static func shared() -> Theme:
	if _made == null:
		_made = Theme.new()
		_made.default_font = Ui.font()
		_made.default_font_size = Ui.T_BODY
		_made.set_color(&"font_color", &"Label", Ui.BLACK)
		_made.set_stylebox(&"panel", &"PanelContainer", Ui.sheet())
		for paper: String in Ui.PAPERS:
			_plate(paper, false)
			_plate(paper, true)
		_line_edit()
		_scroll()
		_slider()
	return _made


static func variation(paper: String, tight := false) -> StringName:
	return StringName("Plate" + paper.capitalize() + ("Tight" if tight else ""))


static func _plate(paper: String, tight: bool) -> void:
	var kind := variation(paper, tight)
	var fill: Color = Ui.PAPERS[paper][0]
	var ink: Color = Ui.PAPERS[paper][1]
	_made.set_type_variation(kind, &"Button")
	var looks := {&"normal": fill, &"hover": fill.lerp(ink, 0.07), &"pressed": fill.lerp(Ui.BLACK, 0.22), &"disabled": Ui.GROUND.darkened(0.05)}
	for look: StringName in looks:
		var box := SignBox.make(looks[look], Color(Ui.MUTED, 0.35) if look == &"disabled" else ink)
		if tight:
			box.margin(10)
		_made.set_stylebox(look, kind, box)
	_made.set_stylebox(&"focus", kind, FocusBox.new())
	for part: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"icon_normal_color",
			&"icon_hover_color", &"icon_pressed_color", &"icon_focus_color"]:
		_made.set_color(part, kind, ink)
	_made.set_color(&"font_disabled_color", kind, Ui.MUTED)
	_made.set_color(&"icon_disabled_color", kind, Ui.MUTED)
	_made.set_font_size(&"font_size", kind, Ui.T_ACTION)
	_made.set_constant(&"h_separation", kind, 12)


static func _line_edit() -> void:
	_made.set_stylebox(&"normal", &"LineEdit", SignBox.make(Ui.WHITE, Ui.BLACK, 10, 0, 3))
	_made.set_stylebox(&"focus", &"LineEdit", FocusBox.new())
	_made.set_font_size(&"font_size", &"LineEdit", 26)
	var inks := {&"font_color": Ui.BLACK, &"caret_color": Ui.BLACK, &"font_selected_color": Ui.BLACK, &"clear_button_color": Ui.BLACK,
		&"font_placeholder_color": Ui.MUTED, &"selection_color": Color(Ui.YELLOW, 0.6)}
	for k: StringName in inks:
		_made.set_color(k, &"LineEdit", inks[k])


static func _scroll() -> void:
	_made.set_stylebox(&"scroll", &"VScrollBar", Ui.sheet(Color(Ui.BLACK, 0.07), 4, 4))
	for look: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		_made.set_stylebox(look, &"VScrollBar", Ui.sheet(Color(Ui.MUTED, 0.65), 4, 0))
	_made.set_stylebox(&"focus", &"ScrollContainer", StyleBoxEmpty.new())


static func _slider() -> void:
	_made.set_stylebox(&"slider", &"HSlider", Ui.sheet(Ui.STEEL, 6, 6))
	for look: StringName in [&"grabber_area", &"grabber_area_highlight"]:
		_made.set_stylebox(look, &"HSlider", Ui.sheet(Ui.GREEN, 6, 6))
	_made.set_stylebox(&"focus", &"HSlider", FocusBox.new())
	for look: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		_made.set_icon(look, &"HSlider", load("res://assets/ui/icons/puxador.svg"))
