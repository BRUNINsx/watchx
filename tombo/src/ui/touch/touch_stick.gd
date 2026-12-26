class_name TouchStick
extends TouchControl
## Joystick flutuante: nasce onde o dedo encosta, dentro da zona. Com "Correr com
## um toque" desligado, passar do anel segura a corrida até voltar ao centro. `axis_only` vira volante.

const DEAD := 0.12
const LOCK_AT := 1.45

var axis_only := false
var sprint_lock := false
var value := Vector2.ZERO

var _home := Vector2.ZERO      # centro de repouso, no espaço deste nó
var _center := Vector2.ZERO
var _radius := 100.0
var _run: Texture2D
var _batch := ShapeBatch.new()


static func make(name_id: String, steering := false) -> TouchStick:
	var s := TouchStick.new()
	s.id = name_id
	s.name = name_id.to_pascal_case()
	s.axis_only = steering
	s.accessibility_name = TouchLayout.DEFS[name_id][6]
	return s


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_run = UiKit.tex("correr")


## A zona de toque é bem maior que o anel desenhado; no editor é só o anel.
func place(area: Vector2) -> void:
	var r := TouchLayout.rect(id, area)
	_radius = r.size.x * 0.5
	if editing:
		position = r.position
		size = r.size
	else:
		var zone := Rect2(r.get_center() - Vector2(_radius, _radius) * 1.75, Vector2(_radius, _radius) * 3.5)
		zone = zone.intersection(Rect2(Vector2.ZERO, area))
		position = zone.position
		size = zone.size
	_home = r.get_center() - position
	if not is_held():
		_center = _home
	modulate.a = TouchLayout.opacity(id)
	queue_redraw()


func reset() -> void:
	super.reset()
	value = Vector2.ZERO
	sprint_lock = false
	_center = _home


func _touch_down(at: Vector2) -> void:
	# O anel não nasce cortado pela borda da tela.
	_center = at.clamp(Vector2.ONE * _radius * 0.7, (size - Vector2.ONE * _radius * 0.7).max(Vector2.ONE * _radius * 0.7))
	_apply(at)


func _touch_move(at: Vector2) -> void:
	_apply(at)


func _apply(at: Vector2) -> void:
	var raw := (at - _center) / _radius
	if axis_only:
		raw.y = 0.0
	var reach := raw.length()
	var amount := clampf((reach - DEAD) / (1.0 - DEAD), 0.0, 1.0)
	value = raw / reach * amount if amount > 0.0 else Vector2.ZERO
	if not axis_only:
		if reach >= LOCK_AT and not sprint_lock and not Settings.get_value("controls/sprint_toggle"):
			sprint_lock = true
			Controls.vibrate(18)
			hold("sprint")
		elif sprint_lock and reach < 0.35:
			sprint_lock = false
			let_go("sprint")
	_axis("move_left", "move_right", value.x)
	if not axis_only:
		_axis("move_forward", "move_back", value.y)
	queue_redraw()


## `Controls.move_vector` desconta a zona morta do analógico físico; aqui ela é
## somada de volta para o começo do curso não se perder.
func _axis(negative: String, positive: String, v: float) -> void:
	var on := positive if v > 0.0 else negative
	var off := negative if v > 0.0 else positive
	let_go(off)
	if is_zero_approx(v):
		let_go(on)
		return
	var length := value.length()
	var lifted := v if axis_only else v / length * lerpf(Controls.DEADZONE, 1.0, length)
	hold(on, clampf(absf(lifted), 0.0, 1.0))


func _draw() -> void:
	var c := _center if is_held() else _home
	var on := is_held()
	_batch.circle(c, _radius, Color(UiKit.INK, 0.42), 48)
	var ring := UiKit.YELLOW if sprint_lock else Color(UiKit.PAPER, 0.7 if on else 0.45)
	_batch.arc(c, _radius, 0, TAU, 48, ring, 4.0)
	if axis_only:
		for x: float in [-1.0, 1.0]:
			var tip := c + Vector2(x * _radius * 0.78, 0)
			for y: float in [-14.0, 14.0]:
				_batch.capsule(tip, tip + Vector2(-x * 12, y), 5.0, Color(UiKit.PAPER, 0.7))
	else:
		# Quatro marcas de mira, como no alvo de crash-test.
		for i in 4:
			var d := Vector2.from_angle(PI * 0.5 * i)
			_batch.line(c + d * _radius * 0.82, c + d * _radius, 4.0, ring)
	var knob := c + value * _radius * (0.62 if not sprint_lock else 0.8)
	var side := _radius * 0.42
	_batch.circle(knob, side, UiKit.YELLOW if on else Color(UiKit.PAPER, 0.85), 40)
	_batch.flush(self)
	if sprint_lock:
		draw_texture_rect(_run, Rect2(knob - Vector2.ONE * side * 0.7, Vector2.ONE * side * 1.4), false, UiKit.INK)
