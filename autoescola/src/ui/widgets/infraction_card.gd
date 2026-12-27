class_name InfractionCard
extends PanelContainer
## Uma infração registrada: o que foi, quanto pesou, por que e como corrigir.


static func make(e: Dictionary) -> InfractionCard:
	var p := InfractionCard.new()
	var tone := Fmt.gravity_color(e.get("gravity", ""))
	var box := Ui.sheet(Ui.WHITE, 8, 18)
	p.add_theme_stylebox_override("panel", box)
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	var row := Ui.row(18)
	p.add_child(row)
	var made := Ui.panel(Ui.sheet(tone, 7, 6), 0)
	(made[0] as Control).size_flags_vertical = SIZE_SHRINK_BEGIN
	(made[0] as Control).custom_minimum_size = Vector2(62, 56)
	var pts := Ui.title("+%d" % int(e.get("weight", 0)), 30, Ui.WHITE)
	pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made[1].alignment = BoxContainer.ALIGNMENT_CENTER
	made[1].add_child(pts)
	row.add_child(made[0])
	var c := Ui.col(4)
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(c)
	c.add_child(Ui.para(e.title, 24, Ui.BLACK, 900))
	var line := "%s, art. %s" % [Law.gravity_name(e.gravity).capitalize(), e.art]
	if e.has("time"):
		line += ", aos %s" % Fmt.duration(float(e.time))
	c.add_child(Ui.label(line, Ui.T_NOTE + 1, tone))
	if String(e.get("note", "")) != "":
		c.add_child(Ui.para(e.note, Ui.T_BODY, Ui.BLACK, 700))
	c.add_child(Ui.para(e.why, Ui.T_BODY))
	c.add_child(Ui.para("Como fazer certo: %s" % e.how, Ui.T_BODY, Ui.GREEN))
	return p
