class_name HudOverlay
extends Control
## Marcas presas ao mundo: a peça da cabine sob o dedo e o ponto do exercício.

var session: Session
var marker: Variant = null
var _shown := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	var on := marker is Vector3 or not session.cabin.hot.is_empty()
	if on or _shown:
		_shown = on
		queue_redraw()


func _draw() -> void:
	if session == null or session.camera == null:
		return
	if marker is Vector3 and session.cabin.focused.is_empty():
		_goal(marker)
	var hot: Dictionary = session.cabin.hot
	if not hot.is_empty():
		_tag(hot.label, (hot.pos as Vector2) + Vector2(0, -74))


func _goal(at: Vector3) -> void:
	var cam := session.camera.cam
	if cam.is_position_behind(at):
		return
	var p := cam.unproject_position(at + Vector3.UP * 1.2)
	if not get_rect().grow(-30).has_point(p):
		return
	var r := 15.0
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), Ui.BLACK)
	r = 11.0
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), Ui.YELLOW)
	_tag("%d m" % roundi(at.distance_to(session.vehicle.global_position)), p + Vector2(0, -44))


func _tag(text: String, at: Vector2) -> void:
	var f := Ui.font(700)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 28.0
	var box := Rect2(clampf(at.x - w * 0.5, 8.0, size.x - w - 8.0), maxf(at.y - 19.0, 8.0), w, 38.0)
	draw_style_box(Ui.sheet(Ui.NIGHT, 6, 0), box)
	draw_string(f, box.position + Vector2(14, 27), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Ui.WHITE)
