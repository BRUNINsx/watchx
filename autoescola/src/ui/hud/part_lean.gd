class_name PartLean
extends TouchPart
## Corpo do piloto: arrasta para inclinar a moto; solto, volta ao meio.

var value := 0.0
var _drawn := 9.0


func began(at: Vector2) -> void:
	moved(at)


func moved(at: Vector2) -> void:
	value = clampf((at.x / size.x - 0.5) * 2.4, -1.0, 1.0)
	Controls.set_touch(&"lean", value)


func sync(_v: SimVehicle, delta: float) -> void:
	if not held and value != 0.0:
		value = move_toward(value, 0.0, 4.0 * delta)
		Controls.set_touch(&"lean", value)
	if absf(value - _drawn) > 0.01:
		_drawn = value
		queue_redraw()


func _draw() -> void:
	plate(Rect2(Vector2.ZERO, size))
	draw_line(Vector2(36, size.y * 0.5), Vector2(size.x - 36, size.y * 0.5), Color(Ui.WHITE, 0.45), 5.0)
	var x := size.x * 0.5 + value * (size.x * 0.5 - 40.0)
	draw_circle(Vector2(x, size.y * 0.5), 30.0, Ui.WHITE, true, -1.0, true)
	draw_set_transform(Vector2(x, size.y * 0.5), value * 0.6)
	picture("moto", Vector2.ZERO, 40, Ui.BLACK)
	draw_set_transform(Vector2.ZERO)
