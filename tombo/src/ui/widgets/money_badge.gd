class_name MoneyBadge
extends HBoxContainer
## Saldo do jogador: moeda e valor. Conta sozinho quando o dinheiro muda e
## mostra por um instante quanto entrou ou saiu.

var _value: CountLabel
var _delta: Label
var _tween: Tween


func _init(font_size := 32) -> void:
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	_delta = UiKit.label("", roundi(font_size * 0.72), UiKit.GREEN, true)
	_delta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_delta.modulate.a = 0.0
	add_child(_delta)
	add_child(UiKit.icon("moeda", font_size * 1.05, UiKit.YELLOW))
	_value = CountLabel.make(font_size, UiKit.PAPER)
	_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_value)


func _ready() -> void:
	_value.set_instant(Profile.money())
	Events.money_changed.connect(_on_money)


func _on_money(total: int, delta: int) -> void:
	_value.count_to(total, 0.6)
	if delta == 0:
		return
	_delta.text = ("+" if delta > 0 else "-") + UiKit.number(absi(delta))
	_delta.add_theme_color_override("font_color", UiKit.GREEN if delta > 0 else UiKit.RED)
	if _tween:
		_tween.kill()
	_delta.modulate.a = 1.0
	_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_interval(1.1)
	_tween.tween_property(_delta, "modulate:a", 0.0, 0.3)
