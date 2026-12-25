class_name Speedometer
extends Control
## Velocímetro: arco do giro com a faixa vermelha, velocidade no meio, marcha ao
## lado. Redesenha só quando algum número muda.

const W := 250.0
const H := 140.0
const FROM := PI * 1.08
const TO := PI * 1.92
const RED_FROM := 0.86

var vehicle: Vehicle

var _speed := -1
var _gear := 99
var _rpm := 0.0
var _title: Font
var _body: Font
var _batch := ShapeBatch.new()


func _init() -> void:
	custom_minimum_size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = load(UiKit.FONT_TITLE)
	_body = load(UiKit.FONT_BODY)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(vehicle):
		return
	var speed := roundi(vehicle.speed_kmh())
	var gear := vehicle.gear()
	var rpm := lerpf(_rpm, vehicle.rpm_ratio(), 1.0 - exp(-14.0 * delta))
	if speed != _speed or gear != _gear or absf(rpm - _rpm) > 0.004:
		_speed = speed
		_gear = gear
		_rpm = rpm
		queue_redraw()


func _draw() -> void:
	var c := Vector2(W * 0.5, H + 18.0)
	var r := 134.0
	_batch.arc(c, r - 7.0, FROM, TO, 24, Color(UiKit.INK, 0.72), 30.0)
	_batch.arc(c, r, FROM, lerpf(FROM, TO, RED_FROM), 20, Color(UiKit.PAPER, 0.3), 7.0)
	_batch.arc(c, r, lerpf(FROM, TO, RED_FROM), TO, 4, Color(UiKit.RED, 0.75), 7.0)
	if _rpm > 0.01:
		var hot := _rpm > RED_FROM
		_batch.arc(c, r, FROM, lerpf(FROM, TO, _rpm), 20, UiKit.RED if hot else UiKit.YELLOW, 7.0)
	for i in 9:
		var d := Vector2.from_angle(lerpf(FROM, TO, i / 8.0))
		_batch.line(c + d * (r - 16.0), c + d * (r - 8.0), 3.0 if i % 2 == 0 else 2.0, Color(UiKit.PAPER, 0.8))
	_batch.flush(self)
	var text := str(maxi(_speed, 0))
	_text(_title, Vector2(0, H - 28.0), text, W, 74, UiKit.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	_text(_body, Vector2(0, H - 4.0), "km/h", W, 19, UiKit.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	var gear_text: String = "R" if _gear < 0 else ("N" if _gear == 0 else str(_gear))
	_text(_title, Vector2(W - 62.0, H - 4.0), gear_text, 44, 38, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)


func _text(font: Font, at: Vector2, text: String, w: float, px: int, color: Color, align: HorizontalAlignment) -> void:
	draw_string_outline(font, at, text, align, w, px, 8, Color(UiKit.INK, 0.82))
	draw_string(font, at, text, align, w, px, color)
