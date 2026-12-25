class_name ScoreFeed
extends VBoxContainer
## "Capotagem 500": o que acabou de render ponto. Linhas reaproveitadas.

const LINES := 5
const LIFE := 2.2

var _rows: Array[HBoxContainer] = []
var _left: Array[float] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 0)
	custom_minimum_size.x = 400
	for i in LINES:
		var row := UiKit.box(false, 12) as HBoxContainer
		row.alignment = BoxContainer.ALIGNMENT_END
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var what := UiKit.label("", 26, UiKit.PAPER, true)
		var points := UiKit.label("", 30, UiKit.YELLOW, true)
		HudInfo.outline(what)
		HudInfo.outline(points)
		row.add_child(what)
		row.add_child(points)
		row.visible = false
		add_child(row)
		_rows.append(row)
		_left.append(0.0)


func _ready() -> void:
	Events.score_event.connect(push)


func push(label: String, points: int) -> void:
	# A mais nova entra em cima; a última da fila é reaproveitada.
	var row: HBoxContainer = _rows.pop_back()
	_left.pop_back()
	_rows.push_front(row)
	_left.push_front(LIFE)
	move_child(row, 0)
	(row.get_child(0) as Label).text = label
	(row.get_child(1) as Label).text = "%+d" % points if absi(points) < 1000 else ("+" if points > 0 else "-") + UiKit.number(absi(points))
	(row.get_child(1) as Label).add_theme_color_override("font_color", UiKit.YELLOW if points >= 0 else UiKit.RED)
	row.visible = true
	row.modulate.a = 1.0
	row.offset_transform_enabled = true
	row.offset_transform_position = Vector2(60, 0)
	row.create_tween().tween_property(row, "offset_transform_position", Vector2.ZERO, 0.16).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	set_process(true)


func _process(delta: float) -> void:
	var any := false
	for i in LINES:
		if _left[i] <= 0.0:
			continue
		_left[i] -= delta
		_rows[i].modulate.a = clampf(_left[i] / 0.35, 0.0, 1.0)
		_rows[i].visible = _left[i] > 0.0
		any = true
	set_process(any)
