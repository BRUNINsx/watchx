class_name CountLabel
extends Label
## Número que conta até o valor novo em vez de trocar de repente.

var shown := 0.0
var target := 0.0
var format := func(v: int) -> String: return UiKit.number(v)
var _tween: Tween


static func make(size_px: int, color: Color, fmt := Callable()) -> CountLabel:
	var l := CountLabel.new()
	l.add_theme_font_override("font", load(UiKit.FONT_TITLE))
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	if fmt.is_valid():
		l.format = fmt
	l._show(0.0)
	return l


func set_instant(v: float) -> void:
	if _tween:
		_tween.kill()
	target = v
	_show(v)


func count_to(v: float, time := 0.5) -> void:
	if v == target and shown == v:
		return
	target = v
	if not is_inside_tree():
		_show(v)
		return
	if _tween:
		_tween.kill()
	_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale()
	_tween.tween_method(_show, shown, v, time).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _show(v: float) -> void:
	shown = v
	text = format.call(roundi(v))
