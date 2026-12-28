class_name PartWheel
extends TouchPart
## Volante (ou guidão): o dedo gira o aro pelo ângulo de verdade e, solto, ele volta.
## No carro, o miolo é a buzina.

const RETURN := 2.6                ## Cursos por segundo na volta ao centro.

var angle := 0.0                   ## graus, + = direita
var travel := 270.0
var bars := false                  ## Guidão de moto.
var _last := 0.0
var _horn := false
var _drawn := INF


func _ready() -> void:
	travel = 55.0 if bars else TouchLayout.wheel_range()


func hits(at: Vector2) -> bool:
	return super(at) if bars else at.distance_to(size * 0.5) < size.x * 0.54


func began(at: Vector2) -> void:
	_last = _bearing(at)
	_horn = not bars and at.distance_to(size * 0.5) < size.x * 0.17
	if _horn:
		Input.action_press("horn")


func ended() -> void:
	if _horn:
		Input.action_release("horn")
	_horn = false


func moved(at: Vector2) -> void:
	if _horn:
		return
	var now := _bearing(at)
	if bars:
		angle = clampf(angle + (now - _last), -travel, travel)
	elif at.distance_to(size * 0.5) > size.x * 0.1:   # No miolo o ângulo do dedo não quer dizer nada.
		angle = clampf(angle + wrapf(now - _last, -180.0, 180.0), -travel, travel)
	_last = now
	Controls.set_touch(&"steer", angle / travel)


## Aro: direção do dedo em volta do centro. Guidão: deslocamento lateral.
func _bearing(at: Vector2) -> float:
	return at.x / size.x * travel * 2.4 if bars else rad_to_deg((at - size * 0.5).angle())


func sync(_v: SimVehicle, delta: float) -> void:
	if not held and angle != 0.0:
		angle = move_toward(angle, 0.0, travel * RETURN * delta)
		Controls.set_touch(&"steer", angle / travel)
	if absf(angle - _drawn) > 0.4 or (angle == 0.0 and _drawn != 0.0):
		_drawn = angle
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	if bars:
		_draw_bars(c)
		return
	var r := size.x * 0.5
	draw_circle(c, r * 0.86, Color(Ui.NIGHT, 0.75 if held else 0.5), false, r * 0.2, true)
	draw_circle(c, r * 0.96, Color(Ui.WHITE, 0.7), false, 2.0, true)
	draw_circle(c, r * 0.76, Color(Ui.WHITE, 0.35), false, 1.5, true)
	draw_set_transform(c, deg_to_rad(angle))
	for a: float in [0.0, 90.0, 180.0]:
		var d := Vector2.from_angle(deg_to_rad(a))
		draw_line(d * r * 0.3, d * r * 0.76, Color(Ui.NIGHT, 0.5), r * 0.15, true)
	draw_circle(Vector2.ZERO, r * 0.3, Color(Ui.NIGHT, 0.5), true, -1.0, true)
	picture("buzina", Vector2.ZERO, r * 0.32, Ui.WHITE)
	# Marca do topo: mostra quantas voltas o volante já deu.
	draw_line(Vector2(0, -r * 0.94), Vector2(0, -r * 0.78), Ui.YELLOW, r * 0.09, true)
	draw_set_transform(Vector2.ZERO)


func _draw_bars(c: Vector2) -> void:
	draw_style_box(Ui.sheet(Color(Ui.NIGHT, 0.35), 14, 0), Rect2(Vector2.ZERO, size))
	draw_set_transform(c + Vector2(0, size.y * 0.1), deg_to_rad(angle * 0.5))
	var w := size.x * 0.42
	for s: float in [-1.0, 1.0]:
		draw_line(Vector2(0, -6), Vector2(w * 0.55 * s, -16), Ui.STEEL, 10.0, true)
		draw_line(Vector2(w * 0.55 * s, -16), Vector2(w * s, 4), Ui.NIGHT, 26.0, true)
	draw_circle(Vector2.ZERO, 24.0, Ui.NIGHT, true, -1.0, true)
	draw_line(Vector2(0, -22), Vector2(0, -8), Ui.YELLOW, 8.0, true)
	draw_set_transform(Vector2.ZERO)
