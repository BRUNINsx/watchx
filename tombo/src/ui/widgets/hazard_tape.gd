class_name HazardTape
extends Control
## Faixa de alerta diagonal. Só aparece onde há perigo de verdade: apagar
## progresso, corpo ou veículo no limite, e a borda da mureta de impacto.

const STRIPE := 18.0


func _init(height := 12.0) -> void:
	custom_minimum_size = Vector2(0, height)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.YELLOW)
	var x := -size.y
	while x < size.x + size.y:
		draw_colored_polygon([Vector2(x, size.y), Vector2(x + size.y, 0), Vector2(x + size.y + STRIPE, 0), Vector2(x + STRIPE, size.y)], UiKit.INK)
		x += STRIPE * 2.0
