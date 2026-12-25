class_name ScorePanel
extends VBoxContainer
## Pontos da tentativa, multiplicador e saldo.

var _score: CountLabel
var _multi: Label
var _multi_box: PanelContainer
var _money: MoneyBadge
var _row: HBoxContainer


func _init() -> void:
	add_theme_constant_override("separation", 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row = UiKit.box(false, 12) as HBoxContainer
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_score = CountLabel.make(58, UiKit.PAPER)
	HudInfo.outline(_score, 9)
	_row.add_child(_score)
	_multi_box = PanelContainer.new()
	var plate := PlateBox.make(UiKit.YELLOW, UiKit.INK, 7, 2, 4.0)
	plate.set_margins(12, 2)
	_multi_box.add_theme_stylebox_override("panel", plate)
	_multi_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_multi_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_multi = UiKit.label("x1", 30, UiKit.INK, true)
	_multi_box.add_child(_multi)
	_row.add_child(_multi_box)
	_money = MoneyBadge.new(26)
	_money.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(_money)
	# O valor que entrou aparece depois do saldo, não antes.
	_money.move_child(_money.get_child(0), -1)
	for c: Node in _money.get_children():
		if c is Label:
			HudInfo.outline(c)
	_multi_box.visible = false


func _ready() -> void:
	Events.score_changed.connect(_on_score)


## Sem fase, os pontos só aparecem quando alguém pontua; no Sandbox o dinheiro
## é infinito e não diz nada.
func setup(mode: Game.Mode) -> void:
	_row.visible = mode == Game.Mode.CAREER
	_money.visible = mode != Game.Mode.SANDBOX
	_score.set_instant(0)


func _on_score(score: int, multiplier: float) -> void:
	if score > 0:
		_row.visible = true
	if score < _score.target:
		_score.set_instant(score)
	else:
		_score.count_to(score, 0.35)
	var on := multiplier > 1.01
	var text := "x" + ("%d" % int(multiplier) if is_equal_approx(multiplier, roundf(multiplier)) else ("%.1f" % multiplier).replace(".", ","))
	if on and text != _multi.text:
		_multi_box.offset_transform_enabled = true
		_multi_box.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
		_multi_box.offset_transform_scale = Vector2.ONE * 1.35
		_multi_box.create_tween().tween_property(_multi_box, "offset_transform_scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_multi.text = text
	_multi_box.visible = on
