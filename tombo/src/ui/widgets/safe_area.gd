class_name SafeArea
extends MarginContainer
## Margens que fogem do entalhe da câmera e dos cantos arredondados.

## Respiro mínimo além da área segura (esquerda/direita, cima/baixo).
var pad := Vector2(24, 16)


func _init(padding := Vector2(24, 16)) -> void:
	pad = padding
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	get_viewport().size_changed.connect(_apply)
	# Virar o aparelho de ponta-cabeça troca o lado do entalhe sem mudar o tamanho.
	if DisplayServer.has_signal(&"orientation_changed"):
		DisplayServer.connect(&"orientation_changed", _apply.unbind(1), CONNECT_DEFERRED)
	_apply()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready():
		_apply()


func _apply() -> void:
	var m := insets(get_viewport())
	add_theme_constant_override("margin_left", ceili(maxf(m.position.x, pad.x)))
	add_theme_constant_override("margin_top", ceili(maxf(m.position.y, pad.y)))
	add_theme_constant_override("margin_right", ceili(maxf(m.size.x, pad.x)))
	add_theme_constant_override("margin_bottom", ceili(maxf(m.size.y, pad.y)))


## Recuo da área segura em px da interface: position = esquerda/topo, size = direita/base.
static func insets(vp: Viewport) -> Rect2:
	if not OS.has_feature("mobile"):
		return Rect2()
	var win := Rect2(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	return compute(Rect2(DisplayServer.get_display_safe_area()), win, vp.get_visible_rect().size)


static func compute(safe: Rect2, win: Rect2, ui: Vector2) -> Rect2:
	if not win.has_area() or not safe.intersection(win).has_area():
		return Rect2()
	var inner := safe.intersection(win)
	var units := ui / win.size
	return Rect2((inner.position - win.position) * units, (win.end - inner.end) * units)
