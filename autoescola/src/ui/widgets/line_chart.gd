class_name LineChart
extends Control
## Evolução das notas (0 a 100), da mais antiga para a mais nova.

var values: Array[float] = []


static func make(list: Array[float], height := 210.0) -> LineChart:
	var c := LineChart.new()
	c.values = list
	c.custom_minimum_size = Vector2(300, height)
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.accessibility_name = "Evolução das notas: de %d para %d" % [int(list.front()), int(list.back())] if not list.is_empty() else ""
	return c


func _draw() -> void:
	if values.is_empty():
		return
	var f := Ui.font(500)
	var area := Rect2(44, 12, size.x - 44 - 60, size.y - 36)
	for v: int in [0, 50, 100]:
		var y := area.end.y - area.size.y * v / 100.0
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Ui.STEEL, 2.0)
		draw_string(f, Vector2(0, y + 6), str(v), HORIZONTAL_ALIGNMENT_RIGHT, 36, Ui.T_NOTE - 1, Ui.MUTED)
	var pts := PackedVector2Array()
	for i in values.size():
		var x := area.position.x + (area.size.x * i / (values.size() - 1) if values.size() > 1 else area.size.x * 0.5)
		pts.append(Vector2(x, area.end.y - area.size.y * clampf(values[i], 0.0, 100.0) / 100.0))
	if pts.size() > 1:
		draw_polyline(pts, Ui.GREEN, 5.0, true)
	for p in pts:
		draw_circle(p, 6.0, Ui.GREEN, true, -1.0, true)
	var last := pts[-1]
	draw_circle(last, 9.0, Ui.GREEN, true, -1.0, true)
	draw_string(Ui.font(900), last + Vector2(16, 9), str(int(values.back())), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Ui.BLACK)
	draw_string(f, Vector2(area.position.x, size.y - 2), "mais antiga", HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.T_NOTE - 1, Ui.MUTED)
	draw_string(f, Vector2(area.position.x, size.y - 2), "última", HORIZONTAL_ALIGNMENT_RIGHT, area.size.x, Ui.T_NOTE - 1, Ui.MUTED)
