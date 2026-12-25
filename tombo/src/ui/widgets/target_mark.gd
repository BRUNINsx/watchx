class_name TargetMark
extends Control
## Alvo de crash-test: a marca do Instituto. `spin_in` é a entrada do menu.

var ink := UiKit.INK
var paper := UiKit.YELLOW
var angle := 0.0: set = _set_angle


func _init(side := 64.0) -> void:
	custom_minimum_size = Vector2(side, side)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func spin_in() -> void:
	angle = -PI
	scale = Vector2.ONE * 0.6
	pivot_offset = custom_minimum_size * 0.5
	var t := create_tween().set_parallel()
	t.tween_property(self, "angle", 0.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_angle(a: float) -> void:
	angle = a
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	draw_circle(c, r, paper, true, -1.0, true)
	draw_circle(c, r * 0.86, ink, true, -1.0, true)
	draw_circle(c, r * 0.72, paper, true, -1.0, true)
	for q in 2:
		var pts := PackedVector2Array([c])
		for i in 13:
			var a := angle + q * PI + (PI * 0.5) * i / 12.0
			pts.append(c + Vector2(cos(a), sin(a)) * r * 0.72)
		draw_colored_polygon(pts, ink)
