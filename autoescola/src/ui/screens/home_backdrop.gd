class_name HomeBackdrop
extends Control
## Cena do início: um pórtico de rodovia segurando as placas, com a estrada ao
## fundo. Desenhada uma vez só; não se mexe nem gasta quadro.

const SKY_TOP := Color("7fb4d6")
const SKY_LOW := Color("dcebf0")
const HILL_FAR := Color("8fb3a4")
const HILL := Color("5b8f6a")
const GRASS := Color("6f9a4e")
const ASPHALT := Color("4a4f52")
const STEEL := Color("8b9499")
const STEEL_D := Color("5f686d")

## Onde a viga passa (px da tela) e o miolo que as placas ocupam.
var beam_y := 96.0
var posts := Vector2(40, 1240)


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func set_beam(y: float, left: float, right: float) -> void:
	beam_y = y
	posts = Vector2(left, right)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var hz := h * 0.62
	draw_polygon([Vector2(0, 0), Vector2(w, 0), Vector2(w, hz), Vector2(0, hz)], [SKY_TOP, SKY_TOP, SKY_LOW, SKY_LOW])
	_hills(hz, 70.0, 0.0042, 0.7, HILL_FAR)
	_hills(hz + 6.0, 40.0, 0.0071, 2.1, HILL)
	draw_rect(Rect2(0, hz, w, h - hz), GRASS)
	_road(w, h, hz)
	_gantry(h)


func _hills(base: float, amp: float, freq: float, phase: float, color: Color) -> void:
	var pts := PackedVector2Array([Vector2(0, base)])
	var x := 0.0
	while x <= size.x + 24.0:
		pts.append(Vector2(x, base - amp * (0.55 + 0.3 * sin(x * freq + phase) + 0.15 * sin(x * freq * 2.7 + phase * 3.0))))
		x += 24.0
	pts.append(Vector2(size.x + 24.0, base))
	draw_colored_polygon(pts, color)


## Pista de mão dupla: eixo amarelo duplo, bordo branco, como manda a sinalização.
func _road(w: float, h: float, hz: float) -> void:
	var van := Vector2(w * 0.5, hz - 2.0)
	var at := func(x: float) -> Vector2: return Vector2(w * 0.5 + x * w * 0.62, h)
	var strip := func(a: float, b: float, c: Color) -> void:
		draw_colored_polygon([van, at.call(b), at.call(a)], c)
	strip.call(-1.12, 1.12, Color("7c8074"))
	strip.call(-1.0, 1.0, ASPHALT)
	strip.call(-0.955, -0.925, Ui.WHITE)
	strip.call(0.925, 0.955, Ui.WHITE)
	strip.call(-0.028, -0.01, Ui.YELLOW)
	strip.call(0.01, 0.028, Ui.YELLOW)


func _gantry(h: float) -> void:
	for x: float in [posts.x, posts.y]:
		draw_rect(Rect2(x - 11, beam_y - 34, 22, h - beam_y + 34), STEEL)
		draw_rect(Rect2(x + 3, beam_y - 34, 8, h - beam_y + 34), STEEL_D)
	var top := beam_y - 26.0
	var low := beam_y + 14.0
	var pts := PackedVector2Array()
	var x := posts.x
	var up := false
	while x < posts.y:
		var nx := minf(x + 40.0, posts.y)
		pts.append(Vector2(x, top if up else low))
		pts.append(Vector2(nx, low if up else top))
		up = not up
		x = nx
	draw_multiline(pts, STEEL_D, 5.0)
	draw_rect(Rect2(posts.x, top - 5, posts.y - posts.x, 10), STEEL)
	draw_rect(Rect2(posts.x, low - 5, posts.y - posts.x, 10), STEEL)
