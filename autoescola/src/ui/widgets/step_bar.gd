class_name StepBar
extends Control
## Etapas vencidas de um caminho: um traço por etapa, como a faixa tracejada.

var done := 0
var total := 1
var ink := Ui.WHITE
var active := Ui.YELLOW


static func make(done_n: int, total_n: int, color := Ui.WHITE, now := Ui.YELLOW) -> StepBar:
	var s := StepBar.new()
	s.done = done_n
	s.total = maxi(total_n, 1)
	s.ink = color
	s.active = now
	s.custom_minimum_size = Vector2(120, 26)
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.mouse_filter = MOUSE_FILTER_IGNORE
	s.accessibility_name = "%d de %d etapas" % [done_n, total_n]
	return s


func set_done(n: int) -> void:
	done = n
	queue_redraw()


func _draw() -> void:
	var gap := 8.0
	var w := (size.x - gap * (total - 1)) / total
	for i in total:
		var c := ink if i < done else (active if i == done else Color(ink, 0.32))
		draw_rect(Rect2(i * (w + gap), size.y * 0.5 - 5.0, w, 10), c)
