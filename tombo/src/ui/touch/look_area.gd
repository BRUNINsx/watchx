class_name LookArea
extends Control
## Fundo da tela: o dedo que não pegou botão nenhum gira a câmera. Mede em
## polegadas de verdade (DPI), então o giro é igual em qualquer aparelho.

## Radianos por polegada de dedo, antes da sensibilidade do jogador.
const RAD_PER_INCH := 1.55

var _finger := -1
var _per_px := 0.01


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_per_px = RAD_PER_INCH / clampf(float(DisplayServer.screen_get_dpi()), 96.0, 640.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0:
			_finger = event.index
		elif not event.pressed and event.index == _finger:
			_finger = -1
	elif event is InputEventScreenDrag and event.index == _finger:
		var moved: Vector2 = event.screen_relative if event.screen_relative != Vector2.ZERO else event.relative
		Controls.add_look(moved * _per_px)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_VISIBILITY_CHANGED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_finger = -1
