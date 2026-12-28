extends Page
## Início: o pórtico com a próxima etapa do aluno na placa grande e os outros
## destinos nas menores. A cor de cada placa diz o tipo de lugar.

## [tela, args, nome, pictograma, papel]
const PLACES := [
	["school", {}, "Autoescola", "escola", "info"],
	["garage", {}, "Garagem", "garagem", "info"],
	["lessons", {}, "Aulas práticas", "volante", "go"],
	["theory", {}, "Aulas teóricas", "livro", "go"],
	["practice", {"kind": "simulado"}, "Simulados", "prova", "go"],
	["practice", {"kind": "exame"}, "Exames", "prancheta", "go"],
	["free", {}, "Modo livre", "mapa", "tour"],
	["history", {}, "Histórico", "grafico", "info"],
]
const TOP := 78.0

var _drop: HomeBackdrop
var _start: Button
var _plates: Control


func bare() -> bool:
	return true


func entry() -> Control:
	return _start


func compose() -> void:
	_drop = HomeBackdrop.new()
	menu.ground.visible = true
	# O fundo passa por baixo da área segura: vai na casca, não na tela.
	menu.ground.add_child(_drop)
	tree_exiting.connect(_drop.queue_free)
	_top_bar()
	var plates := Ui.row(20)
	_plates = plates
	plates.anchor_right = 1.0
	plates.anchor_bottom = 1.0
	plates.offset_left = 10
	plates.offset_right = -10
	plates.offset_top = TOP + 38
	plates.offset_bottom = -12
	add_child(plates)
	_main_plate(plates)
	_small_plates(plates)
	resized.connect(_hang)
	_hang.call_deferred()


func _hang() -> void:
	if not is_inside_tree():
		return
	var r := _plates.get_global_rect()
	_drop.set_beam(r.position.y - 13.0, r.position.x + 90.0, r.end.x - 90.0)


func _top_bar() -> void:
	var r := Ui.row(14)
	r.anchor_right = 1.0
	r.offset_bottom = Ui.TOUCH - 8
	r.offset_left = 10
	r.offset_right = -10
	add_child(r)
	r.add_child(Ui.title("Autoescola 3D", 40, Ui.BLACK))
	r.add_child(Ui.push())
	r.add_child(Ui.icon("calendario", 28, Ui.BLACK))
	r.add_child(Ui.label(Fmt.day(int(Student.d.day))))
	var gear := Ui.icon_button("config", "Configurações", "", 76)
	gear.custom_minimum_size.x = Ui.TOUCH
	gear.pressed.connect(go.bind("settings"))
	r.add_child(gear)


func _main_plate(parent: Control) -> void:
	var cat: String = NextStep.current_cat()
	var next := NextStep.of(cat)
	var made := Ui.panel(SignBox.make(Ui.GREEN, Ui.WHITE, 22, 9, 5).margin(34), 6)
	var p: PanelContainer = made[0]
	var c: VBoxContainer = made[1]
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = 1.1
	parent.add_child(p)
	var head := Ui.row(14)
	c.add_child(head)
	head.add_child(Ui.label(String(Student.d.name), Ui.T_HEAD, Ui.WHITE))
	head.add_child(Ui.push())
	if not cat.is_empty():
		head.add_child(CatPlate.make(cat, 54))
	c.add_child(Ui.push(true))
	var goal := Ui.row(20)
	c.add_child(goal)
	goal.add_child(Ui.icon("subir", 78, Ui.WHITE))
	var t := Ui.title(next.title, 46 if String(next.title).length() < 22 else 38, Ui.WHITE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	t.size_flags_vertical = SIZE_SHRINK_CENTER
	t.add_theme_constant_override("line_spacing", -4)
	goal.add_child(t)
	c.add_child(Ui.para(next.detail, Ui.T_BODY, Ui.WHITE))
	c.add_child(Ui.push(true))
	if not cat.is_empty():
		_after(c, cat)
	_start = Ui.button("Iniciar", "warn", Vector2(0, 92))
	_start.add_theme_font_override("font", Ui.font(900))
	_start.add_theme_font_size_override("font_size", 34)
	_start.accessibility_name = "Iniciar: %s" % next.button
	_start.pressed.connect(go.bind(next.screen, next.args))
	c.add_child(_start)


## O que vem depois, como as distâncias numa placa de estrada.
func _after(c: VBoxContainer, cat: String) -> void:
	var rest := Student.steps(cat).filter(func(s: Dictionary) -> bool: return not s.done and not s.open)
	for s: Dictionary in rest.slice(0, 2):
		var r := Ui.row(12)
		c.add_child(r)
		r.add_child(Ui.label(s.title, Ui.T_BODY, Ui.WHITE, 500))
		r.add_child(Ui.push())
	var pr := NextStep.progress(cat)
	c.add_child(StepBar.make(pr.x, pr.y))
	c.add_child(Ui.push())


func _small_plates(parent: Control) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	parent.add_child(g)
	for p: Array in PLACES:
		var b := Ui.button(p[2], p[4], Vector2(0, Ui.TOUCH))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.size_flags_vertical = SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		Ui.mark(b, p[3], 46)
		b.add_theme_constant_override("h_separation", 16)
		b.pressed.connect(go.bind(p[0], p[1]))
		g.add_child(b)
