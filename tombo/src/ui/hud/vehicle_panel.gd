class_name VehiclePanel
extends Control
## Estado do veículo: vista de cima que muda de cor com a avaria e a
## porcentagem. No limite, a faixa de alerta aparece embaixo.

const W := 86.0
const H := 148.0

var vehicle: Vehicle
var _shown := 1.0
var _flash := 0.0
var _lost := 0
var _font: Font


func _init() -> void:
	custom_minimum_size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load(UiKit.FONT_TITLE)
	set_process(false)


func follow(v: Vehicle) -> void:
	if is_instance_valid(vehicle) and vehicle != v:
		vehicle.health_changed.disconnect(_on_health)
		vehicle.part_lost.disconnect(_on_part)
	if v != null and v != vehicle:
		v.health_changed.connect(_on_health)
		v.part_lost.connect(_on_part)
		_lost = 0
	vehicle = v
	if v:
		_shown = v.health
		queue_redraw()


func _on_health(value: float) -> void:
	if value < _shown - 0.005:
		_flash = 1.0
		set_process(true)
	if value > 0.99:
		_lost = 0
	_shown = value
	queue_redraw()


func _on_part(_part: StringName) -> void:
	_lost += 1
	queue_redraw()


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta * 3.0, 0.0)
	set_process(_flash > 0.0)
	queue_redraw()


func _draw() -> void:
	var c := BodyDoll.color_for(1.0 - _shown).lerp(Color.WHITE, _flash * 0.6)
	var body := Rect2(17, 6, 52, 104).grow(_flash * 3.0)
	var shadow := UiKit.panel_box(UiKit.INK, 0.78, 0)
	shadow.set_corner_radius_all(16)
	for y: float in [22.0, 76.0]:
		for x: float in [11.0, 65.0]:
			draw_rect(Rect2(x, y, 10, 20), Color(UiKit.INK, 0.9))
	draw_style_box(shadow, body.grow(3))
	var skin := UiKit.panel_box(c, 1.0, 0)
	skin.set_corner_radius_all(14)
	draw_style_box(skin, body)
	# Para-brisa, vidro traseiro e teto.
	draw_colored_polygon([Vector2(24, 44), Vector2(62, 44), Vector2(57, 56), Vector2(29, 56)], UiKit.INK)
	draw_colored_polygon([Vector2(29, 82), Vector2(57, 82), Vector2(61, 91), Vector2(25, 91)], UiKit.INK)
	var text := "%d%%" % roundi(_shown * 100.0)
	draw_string_outline(_font, Vector2(0, 138), text, HORIZONTAL_ALIGNMENT_CENTER, W, 28, 7, Color(UiKit.INK, 0.82))
	draw_string(_font, Vector2(0, 138), text, HORIZONTAL_ALIGNMENT_CENTER, W, 28, c)
	if _shown < 0.25:
		for i in 5:
			var x := 8.0 + i * 14.0
			draw_colored_polygon([Vector2(x, H), Vector2(x + 6, H - 6), Vector2(x + 14, H - 6), Vector2(x + 8, H)], UiKit.YELLOW)
