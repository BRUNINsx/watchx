class_name ObjectivesPanel
extends VBoxContainer
## Objetivos da fase com andamento. Cumprido fica marcado; falhado, riscado.

var _rows: Array[ObjectiveLine] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 2)


func _ready() -> void:
	Events.objectives_changed.connect(show_list)


func clear() -> void:
	show_list([])


func show_list(list: Array) -> void:
	while _rows.size() < list.size():
		var line := ObjectiveLine.new()
		add_child(line)
		_rows.append(line)
	for i in _rows.size():
		_rows[i].visible = i < list.size()
		if i < list.size():
			_rows[i].show_data(list[i])


class ObjectiveLine extends Control:
	var _data := {}
	var _font: Font = load(UiKit.FONT_BODY)

	func _init() -> void:
		custom_minimum_size = Vector2(330, 29)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_data(d: Dictionary) -> void:
		var was: bool = _data.get("done", false)
		if d == _data:
			return
		_data = d
		queue_redraw()
		if d.get("done", false) and not was:
			Sfx.ui("ui_ok")
			offset_transform_enabled = true
			offset_transform_position = Vector2(14, 0)
			create_tween().tween_property(self, "offset_transform_position", Vector2.ZERO, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var done: bool = _data.get("done", false)
		var failed: bool = _data.get("failed", false)
		var progress := clampf(float(_data.get("progress", 0.0)), 0.0, 1.0)
		var label := _label()
		var w := minf(_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, size.x - 32)
		# Tarja de fundo: o céu e a areia da Vila são claros demais para texto solto.
		draw_rect(Rect2(0, 1, w + 40, 27), Color(UiKit.INK, 0.5))
		var box := Rect2(3, 5, 19, 19)
		draw_rect(box.grow(2), Color(UiKit.INK, 0.8))
		draw_rect(box, UiKit.GREEN if done else Color(UiKit.INK, 0.6))
		if done:
			draw_polyline([Vector2(7, 14), Vector2(11, 19), Vector2(18, 9)], UiKit.INK, 3.5, true)
		else:
			# O próprio quadrado enche com o andamento.
			draw_rect(Rect2(box.position.x, box.end.y - box.size.y * progress, box.size.x, box.size.y * progress), UiKit.YELLOW)
			draw_rect(box, UiKit.PAPER, false, 2.0)
		var color := UiKit.PAPER if not (done or failed) else Color(UiKit.PAPER, 0.7)
		var at := Vector2(32, 21)
		draw_string_outline(_font, at, label, HORIZONTAL_ALIGNMENT_LEFT, size.x - 32, 20, 6, Color(UiKit.INK, 0.82))
		draw_string(_font, at, label, HORIZONTAL_ALIGNMENT_LEFT, size.x - 32, 20, color)
		if failed:
			draw_line(Vector2(32, 15), Vector2(32 + w, 15), UiKit.RED, 3.0)

	func _label() -> String:
		var text := String(_data.get("label", ""))
		return text + "  (extra)" if _data.get("optional", false) else text
