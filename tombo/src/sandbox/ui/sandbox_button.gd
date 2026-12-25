class_name SandboxButton
extends BaseButton
## Botão do Sandbox: ícone e rótulo desenhados numa peça só. Durante a partida
## fica sem foco (senão o pulo do controle apertaria de novo o último tocado).

enum Look { SLOT, PRIMARY, CHIP, ROW, FILL }

const BODY := preload("res://assets/fonts/barlow-600.woff2")
const TITLE := preload("res://assets/fonts/barlow-condensed-800.woff2")
const LOOK_PER_PIXEL := 0.005    ## radianos de câmera por pixel arrastado

var icon := ""
var text := ""
var look := Look.SLOT
var accent := UiKit.CYAN
## Cor do botão apagado: escura sobre o jogo, mais clara dentro das gavetas.
var rest := UiKit.INK
## Aceso: ferramenta atual, opção ligada.
var lit := false
## Mostra a marca de "tem mais aqui dentro".
var more := false
## Ação do InputMap que fica apertada junto com o botão.
var action := ""
## Arrastar o dedo a partir do botão também mira.
var steers_camera := false

static var _boxes: Dictionary = {}


static func create(icon_name: String, label: String, min_size: Vector2, kind := Look.SLOT) -> SandboxButton:
	var b := SandboxButton.new()
	b.icon = icon_name
	b.text = label
	b.look = kind
	b.custom_minimum_size = min_size
	b.size = min_size
	b.focus_mode = Control.FOCUS_NONE
	return b


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	button_down.connect(_on_down)
	button_up.connect(_on_up)
	mouse_exited.connect(queue_redraw)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_on_up())


func set_state(new_text: String, new_icon := "", on := false) -> void:
	if text == new_text and lit == on and (new_icon.is_empty() or icon == new_icon):
		return
	text = new_text
	lit = on
	if not new_icon.is_empty():
		icon = new_icon
	queue_redraw()


func _on_down() -> void:
	queue_redraw()
	if not action.is_empty():
		Input.action_press(action)


func _on_up() -> void:
	queue_redraw()
	if not action.is_empty() and Input.is_action_pressed(action):
		Input.action_release(action)


func _exit_tree() -> void:
	_on_up()


func _gui_input(event: InputEvent) -> void:
	if steers_camera and event is InputEventScreenDrag and button_pressed:
		Controls.add_look((event as InputEventScreenDrag).relative * LOOK_PER_PIXEL)


func _draw() -> void:
	var down := is_pressed() or get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
	var fill := lit or look == Look.PRIMARY or look == Look.FILL
	var ink := UiKit.INK if fill else UiKit.PAPER
	var area := Rect2(Vector2.ZERO, size)
	# A área de toque tem 64 px; a etiqueta desenhada é mais baixa.
	if look == Look.CHIP:
		area = area.grow_individual(0, -8, 0, -8)
	var back := accent if fill else rest
	if down:
		back = back.darkened(0.2) if fill else UiKit.PANEL_HI.lightened(0.12)
	if disabled:
		ink = Color(ink, 0.4)
	draw_style_box(_box(back, 1.0 if fill or rest != UiKit.INK else 0.8), area)
	if has_focus():
		draw_style_box(_focus_box(), area)
	match look:
		Look.CHIP, Look.ROW, Look.FILL:
			_draw_row(area, ink)
		Look.PRIMARY:
			_draw_stack(area, ink, 54.0, 22)
		_:
			_draw_stack(area, ink, 34.0, 16)
	if more:
		var corner := area.end - Vector2(7, 7)
		draw_colored_polygon([corner, corner + Vector2(-10, 0), corner + Vector2(0, -10)], ink)


func _draw_stack(area: Rect2, ink: Color, icon_size: float, font_size: int) -> void:
	var line := TITLE.get_ascent(font_size) + TITLE.get_descent(font_size)
	var total := icon_size + (line if not text.is_empty() else 0.0)
	var top := area.position.y + (area.size.y - total) * 0.5
	SandboxIcons.draw(self, icon, Rect2(area.position.x, top, area.size.x, icon_size), ink)
	if text.is_empty():
		return
	var label := text.to_upper()
	# Rótulo comprido encolhe em vez de vazar.
	while font_size > 12 and TITLE.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > area.size.x - 6.0:
		font_size -= 1
	draw_string(TITLE, Vector2(area.position.x + 2.0, top + icon_size + TITLE.get_ascent(font_size)), label,
			HORIZONTAL_ALIGNMENT_CENTER, area.size.x - 4.0, font_size, ink)


func _draw_row(area: Rect2, ink: Color) -> void:
	var font_size := 20
	var label := text.to_upper()
	var width := TITLE.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var icon_w := 0.0 if icon.is_empty() else 28.0
	var gap := 8.0 if icon_w > 0.0 and width > 0.0 else 0.0
	var x := area.position.x + (area.size.x - width - icon_w - gap) * 0.5
	if icon_w > 0.0:
		SandboxIcons.draw(self, icon, Rect2(x, area.position.y, icon_w, area.size.y), ink)
	draw_string(TITLE, Vector2(x + icon_w + gap, area.get_center().y + (TITLE.get_ascent(font_size) - TITLE.get_descent(font_size)) * 0.5),
			label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


## Largura para caber ícone e rótulo numa etiqueta.
func fit_width(margin := 28.0) -> void:
	var w := TITLE.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + margin
	if not icon.is_empty():
		w += 28.0 + (8.0 if not text.is_empty() else 0.0)
	custom_minimum_size.x = maxf(ceilf(w), 64.0)


static func _box(color: Color, alpha: float) -> StyleBoxFlat:
	var key := Color(color, alpha).to_html()
	if not _boxes.has(key):
		_boxes[key] = UiKit.panel_box(color, alpha, 0)
	return _boxes[key]


static func _focus_box() -> StyleBoxFlat:
	if not _boxes.has("focus"):
		var s := UiKit.panel_box(UiKit.INK, 0.0, 0)
		s.draw_center = false
		s.set_border_width_all(3)
		s.border_color = UiKit.PAPER
		_boxes["focus"] = s
	return _boxes["focus"]
