class_name SandboxSwatch
extends BaseButton
## Amostra de cor da paleta.

var color := Color.WHITE
var lit := false


func _init() -> void:
	custom_minimum_size = Vector2(64, 64)
	focus_mode = Control.FOCUS_NONE


func _draw() -> void:
	var c := size * 0.5
	if lit:
		draw_circle(c, 26.0, UiKit.PAPER, true, -1.0, true)
	draw_circle(c, 22.0, UiKit.INK, true, -1.0, true)
	draw_circle(c, 19.0, color, true, -1.0, true)
