class_name PartPedal
extends TouchPart
## Pedal ou manete: a altura do dedo é o curso. Ao tirar o dedo a embreagem sobe
## macia, como o pé que alivia; os outros soltam na hora.

const NAMES := {&"throttle": "Acelerador", &"brake": "Freio", &"clutch": "Embreagem", &"front_brake": "Freio diant."}
const CLUTCH_UP := 1.7             ## Cursos por segundo.

var axis := &"throttle"
var value := 0.0
var moto := false
var _drawn := -1.0


func began(at: Vector2) -> void:
	moved(at)


func moved(at: Vector2) -> void:
	# Um dedo no pé da peça já encosta no pedal; perto do topo, é fundo.
	value = clampf(inverse_lerp(size.y * 0.96, size.y * 0.2, at.y), 0.04, 1.0)
	Controls.set_touch(axis, value)


func ended() -> void:
	if axis != &"clutch":
		value = 0.0
		Controls.set_touch(axis, 0.0)


func sync(_v: SimVehicle, delta: float) -> void:
	if not held and value > 0.0:
		value = move_toward(value, 0.0, CLUTCH_UP * delta)
		Controls.set_touch(axis, value)
	if absf(value - _drawn) > 0.008:
		_drawn = value
		queue_redraw()


func _draw() -> void:
	plate(Rect2(Vector2.ZERO, size))
	var tone: Color = {&"throttle": Ui.GREEN, &"clutch": Ui.BLUE}.get(axis, Ui.RED)
	var room := Rect2(10, 10, size.x - 20, size.y - 20)
	var h := room.size.y * value
	if h > 4.0:
		draw_style_box(Ui.sheet(tone, 6, 0), Rect2(room.position.x, room.end.y - h, room.size.x, h))
	# Ranhuras da borracha do pedal.
	for i in 5:
		var y := room.position.y + room.size.y * (0.2 + 0.13 * i)
		draw_line(Vector2(size.x * 0.28, y), Vector2(size.x * 0.72, y), Color(Ui.WHITE, 0.55), 4.0)
	var text: String = "Freio tras." if moto and axis == &"brake" else NAMES[axis]
	word(text, Vector2(size.x * 0.5, size.y - 22), 15, Ui.WHITE, 700)
