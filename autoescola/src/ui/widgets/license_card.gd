class_name LicenseCard
extends PanelContainer
## Cartão de habilitação FICTÍCIO. De propósito não usa brasão, layout, cor nem
## numeração do documento verdadeiro, e leva "SIMULAÇÃO" por cima de tudo.

const SIZE := Vector2(720, 392)


static func make(cat: String) -> LicenseCard:
	var p := LicenseCard.new()
	p._build(cat)
	return p


func _build(cat: String) -> void:
	custom_minimum_size = SIZE
	size_flags_horizontal = SIZE_SHRINK_BEGIN
	add_theme_stylebox_override("panel", SignBox.make(Ui.WHITE, Ui.BLUE, 20, 8, 4).margin(26))
	var rec := Student.cat(cat)
	var definitive: bool = rec.get("definitive", false)
	var c := Ui.col(10)
	add_child(c)
	var head := Ui.row(14)
	c.add_child(head)
	var t := Ui.col(0)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(t)
	t.add_child(Ui.title("CNH de treino" if definitive else "Permissão de treino", Ui.T_HEAD + 3, Ui.BLUE))
	t.add_child(Ui.label("Autoescola 3D, cartão de simulação", Ui.T_NOTE, Ui.MUTED))
	head.add_child(CatPlate.make(cat, 72))
	var mid := Ui.row(24)
	mid.size_flags_vertical = SIZE_EXPAND_FILL
	c.add_child(mid)
	var photo := PanelContainer.new()
	photo.custom_minimum_size = Vector2(150, 0)
	photo.add_theme_stylebox_override("panel", Ui.sheet(Ui.GROUND, 8, 18))
	photo.add_child(Ui.icon("pessoa", 100, Ui.BLUE))
	mid.add_child(photo)
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 6)
	mid.add_child(g)
	var day := int(rec.get("licensed_day", 0))
	var permit := int(Law.rules(Student.state_id()).permit_days)
	var facts := [["Nome", Student.d.name], ["Estado", Law.state(Student.state_id()).name], ["Aprovado em", Fmt.day(day)],
		["Situação", "Definitiva" if definitive else "Permissão até %s" % Fmt.day(day + permit).to_lower()]]
	for f: Array in facts:
		var cell := Ui.col(-2)
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		g.add_child(cell)
		cell.add_child(Ui.label(f[0], Ui.T_NOTE, Ui.MUTED, 500))
		cell.add_child(Ui.para(String(f[1]), Ui.T_BODY, Ui.BLACK, 700))
	c.add_child(Ui.label("SIMULAÇÃO. Sem valor legal.", Ui.T_BODY, Ui.RED, 900))
	add_child(Watermark.new())


## "SIMULAÇÃO" em diagonal, por cima do cartão inteiro.
class Watermark extends Control:
	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		clip_contents = true

	func _draw() -> void:
		draw_set_transform(size * 0.5, -0.42, Vector2.ONE)
		draw_string(Ui.font(900), Vector2(-420, 44), "SIMULAÇÃO", HORIZONTAL_ALIGNMENT_CENTER, 840, 118, Color(Ui.RED, 0.14))
